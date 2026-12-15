import SwiftUI

/// 【职责说明】：「01 总览」全 App 驾驶舱主视图，整合家庭资产估值卡、跨模块统一待办流、健康度三环面板及自绘统计洞察图表（估值趋势 / 支出分析 / 品类与房间分布）。
/// 【设计模式】：MVVM 视图壳 + 复合视图组件模式 (Composite Component) + 依赖注入消费端。
/// 【设计原则】：遵循单一职责原则(SRP)、依赖倒置原则(DIP)与迪米特法则(LoD)，视图层不直接查询 SwiftData 或计算折旧公式。
public struct OverviewShellView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let sheetCode: String
    @State private var viewModel: OverviewDashboardViewModel
    @State private var activeActionSheet: BlueprintActionSheetSpec?

    /// 【业务意图】：构造总览驾驶舱主视图。
    /// 【边界条件】：保持与 `OverviewFeatureModule` 注册契约完全兼容。
    /// 【副作用说明】：挂载时异步初始化聚合数据并启动五模块事件总线监听。
    public init(sheetCode: String, container: AppDependencyContainer) {
        self.sheetCode = sheetCode
        self._viewModel = State(initialValue: OverviewDashboardViewModel(container: container))
    }

    /// 【业务意图】：渲染总览驾驶舱，支持骨架缓冲态、空库首次引导态与全模块填充驾驶舱。
    /// 【边界条件】：监听 `dataRevision`、`pendingOpenWarrantyOverview` 与跨五模块领域事件自动刷新。
    /// 【副作用说明】：下拉刷新与视图切换仅执行只读聚合（除用户明确点击装载示例或定格快照）。
    public var body: some View {
        let colors = theme.makeColors()
        let spacing = theme.makeSpacing()
        let container = viewModel.container

        NavigationStack {
            BlueprintPullToRefreshScrollView(onRefresh: {
                await viewModel.reload(showToast: true)
            }) {
                BlueprintPageHeader(
                    sheetCode: sheetCode,
                    title: "家庭系统总览",
                    subtitle: "我家值多少 · 什么快到期 · 什么该保养 · 一键导出",
                    statusCode: container.bootstrapState.statusCode,
                    statusTone: container.bootstrapState == .ready ? .patina : .alert
                ) {
                    HStack(spacing: spacing.xs) {
                        headerIconButton(
                            symbol: HearthSymbolCatalog.Action.refresh,
                            label: "刷新总览数据",
                            colors: colors,
                            spacing: spacing
                        ) {
                            Task { @MainActor in
                                await viewModel.reload(showToast: true)
                            }
                        }
                        .accessibilityIdentifier("overview.refreshButton")

                        headerIconButton(
                            symbol: HearthSymbolCatalog.Action.search,
                            label: "打开全局搜索",
                            colors: colors,
                            spacing: spacing
                        ) {
                            container.experienceState.isShowingGlobalSearch = true
                        }
                        .accessibilityIdentifier("overview.searchButton")
                    }
                }

                if case .degraded(let reason) = container.bootstrapState {
                    BlueprintBanner(
                        code: "DEGRADED",
                        title: "本地容器安全降级模式",
                        message: "磁盘数据库初始化异常（\(reason)），当前已回退内存安全模式运行。",
                        tone: .alert
                    )
                } else if let projection = viewModel.projection,
                          projection.hasSampleDataLoaded,
                          !container.experienceState.isDemoBannerDismissed {
                    BlueprintBanner(
                        code: "DEMO MODE",
                        title: "示例数据预览模式运行中",
                        message: "当前展示为预置示范家庭蓝图，支持体验估值口径切换、快照走势与跨模块待办直达。",
                        tone: .copper,
                        actionTitle: "管理样本",
                        onAction: {
                            presentDemoControlSheet()
                        },
                        onDismiss: {
                            container.experienceState.isDemoBannerDismissed = true
                        }
                    )
                }

                if viewModel.isLoading && viewModel.projection == nil {
                    BlueprintSkeletonList(cardCount: 4)
                } else if let projection = viewModel.projection, !projection.isEmptyHousehold {
                    populatedDashboardContent(projection: projection, spacing: spacing)
                } else {
                    OverviewEmptyOnboardingView(
                        onLoadSampleData: {
                            Task { @MainActor in
                                await viewModel.loadSampleData()
                            }
                        },
                        onJumpToAssets: {
                            viewModel.navigate(to: .assetsTab)
                        }
                    )
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $viewModel.isShowingWarrantyOverview) {
                WarrantyOverviewPageView(container: container)
            }
        }
        .blueprintActionSheet(item: $activeActionSheet)
        .task {
            await viewModel.startObservingEvents()
            viewModel.consumePendingOverviewNavigationIfNeeded()
        }
        .task(id: container.experienceState.dataRevision) {
            await viewModel.reload(showToast: false)
            viewModel.consumePendingOverviewNavigationIfNeeded()
        }
        .onChange(of: container.experienceState.pendingOpenWarrantyOverview) { _, newValue in
            if newValue {
                viewModel.consumePendingOverviewNavigationIfNeeded()
            }
        }
        .onDisappear {
            Task { @MainActor in
                await viewModel.stopObservingEvents()
            }
        }
    }

    // MARK: - 驾驶舱填充态（估值卡 + 统一待办 + 健康度 + 三大统计洞察）

    @ViewBuilder
    private func populatedDashboardContent(
        projection: OverviewDashboardProjection,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        // 1. 核心驾驶舱：家庭资产估值卡（支持口径切换 / 快照 / 导出工作室深链）
        OverviewValuationCardView(
            projection: projection,
            selectedMetricMode: viewModel.selectedMetricMode,
            selectedInsuranceTier: viewModel.selectedInsuranceTier,
            onSelectMetricMode: { mode in
                Task { @MainActor in
                    await viewModel.selectMetricMode(mode)
                }
            },
            onSelectInsuranceTier: { tier in
                Task { @MainActor in
                    await viewModel.selectInsuranceTier(tier)
                }
            },
            onCaptureSnapshot: {
                Task { @MainActor in
                    await viewModel.captureSnapshotNow()
                }
            },
            onOpenExportStudio: {
                viewModel.openExportStudio(kind: .insuranceValuationReport)
            }
        )

        // 2. 今日 / 本周统一待办聚合流（维保 / 保修 / 文档点击直达详情）
        OverviewTodoFeedCardView(
            summary: projection.todoSummary,
            selectedHorizon: $viewModel.selectedTodoHorizon,
            selectedSource: $viewModel.selectedTodoSource,
            isShowingAll: $viewModel.isShowingAllTodos,
            onSelectTodo: { item in
                viewModel.openTodoItem(item)
            }
        )

        // 3. 家庭系统健康度（维保履约 / 保修覆盖 / 文档齐备三环 + 对应模块直达）
        OverviewHealthCardView(
            metrics: projection.healthMetrics,
            insuredCoveredValue: projection.valuationDigest.liveReport.insuredCoveredValue,
            expiringWarrantyCount: projection.todoSummary.warrantyCount,
            onNavigate: { deepLink in
                viewModel.navigate(to: deepLink)
            }
        )

        // 4. 统计洞察 I：家庭资产估值趋势折线/面积图（支持时间范围切换与无快照回退基线）
        OverviewTrendInsightCardView(
            digest: projection.valuationDigest,
            fallbackMode: projection.snapshotFallbackMode,
            selectedRange: viewModel.selectedTrendRange,
            onSelectRange: { range in
                Task { @MainActor in
                    await viewModel.selectTrendRange(range)
                }
            },
            onCaptureSnapshot: {
                Task { @MainActor in
                    await viewModel.captureSnapshotNow()
                }
            }
        )

        // 5. 统计洞察 II：支出分析（购入 / 维保耗材 / 维修费用 × 时间 / 品类 / 房间）
        OverviewExpenseInsightCardView(
            analysis: projection.expenseAnalysis,
            selectedRange: viewModel.selectedExpenseRange,
            selectedGrouping: $viewModel.selectedExpenseGrouping,
            onSelectRange: { range in
                Task { @MainActor in
                    await viewModel.selectExpenseRange(range)
                }
            }
        )

        // 6. 统计洞察 III：品类分布与房间分布自绘环形图
        OverviewDistributionInsightCardView(
            metricMode: viewModel.selectedMetricMode,
            report: projection.valuationDigest.liveReport,
            categoryItems: projection.categoryDistribution,
            roomItems: projection.roomDistribution,
            selectedDimension: $viewModel.selectedDistributionDimension,
            onOpenAssets: {
                viewModel.navigate(to: .assetsTab)
            }
        )
    }

    private func headerIconButton(
        symbol: String,
        label: String,
        colors: BlueprintColorTokens,
        spacing: BlueprintSpacingTokens,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            sensory.emit(.buttonTap)
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: BlueprintIconScale.standard.rawValue, weight: .semibold))
                .foregroundStyle(colors.blueprintInk)
                .frame(width: 38, height: 38)
                .background(
                    RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                        .fill(colors.vellumSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                        .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                )
        }
        .buttonStyle(MechanicalPressButtonStyle())
        .accessibilityLabel(label)
    }

    private func presentDemoControlSheet() {
        activeActionSheet = BlueprintActionSheetSpec(
            sheetCode: "ACT-DEMO",
            title: "示例预览模式控制",
            message: "你可以随时清空预置样本，验证空白引导态并录入真实家庭数据。",
            actions: [
                BlueprintSheetAction(
                    code: "CLR",
                    title: "立即清空示例数据",
                    subtitle: "保留结构并清除示例样本",
                    systemImage: HearthSymbolCatalog.Action.clear,
                    role: .destructive
                ) {
                    Task { @MainActor in
                        await viewModel.clearSampleData()
                    }
                }
            ]
        )
    }
}
