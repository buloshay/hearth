import SwiftUI

/// 【职责说明】：「04 我的 / 文档金库与估值」垂直业务模块根视图，统一承载文档加密金库、资产清单与保险 TCO 报告导出、以及主题皮肤/多感官/设置/陈列室工作台。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 外观消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，所有持久化与领域计算均经由 `DocumentVaultViewModel` 与组合根注入。
public struct DocumentVaultRootView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let sheetCode: String
    @State private var viewModel: DocumentVaultViewModel
    @State private var selectedDocumentID: UUID?
    @State private var isShowingEditor: Bool = false
    @State private var exportedPDF: ExportedBlueprintPDFArtifact?
    @State private var exportStudioPresetKind: ValuationExportReportKind?
    @State private var isShowingSettings: Bool = false
    @State private var isShowingShowcase: Bool = false
    @State private var dialogSpec: BlueprintDialogSpec?

    /// 【业务意图】：注入组合根容器与图纸编号构造「文档金库与工作台」根视图。
    /// 【边界条件】：默认展示「文档金库」工作台分段；监听 `experienceState.pendingDocumentID` 支持从全局搜索或深链直达文档详情。
    /// 【副作用说明】：视图挂载时异步刷新全量文档、资产、维保日志与保修快照。
    public init(sheetCode: String, container: AppDependencyContainer) {
        self.sheetCode = sheetCode
        self._viewModel = State(initialValue: DocumentVaultViewModel(container: container))
    }

    /// 【业务意图】：渲染顶部页眉、三段式工作台切换、子面板内容以及详情/编辑器/PDF 导出预览导航路由。
    /// 【边界条件】：隐藏系统导航条并保留底部悬浮 `BlueprintTabBar` 安全空间。
    /// 【副作用说明】：无直接持久化写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let spacing = theme.makeSpacing()
        let metrics = viewModel.vaultMetrics

        NavigationStack {
            VStack(spacing: 0) {
                BlueprintPageHeader(
                    sheetCode: sheetCode,
                    title: "文档金库与估值",
                    subtitle: "说明书 · 发票 · 保单沙盒归档 · 清单与保险 TCO 导出",
                    statusCode: viewModel.container.bootstrapState == .ready ? "\(metrics.totalCount) DOCS" : "DEGRADED",
                    statusTone: viewModel.container.bootstrapState == .ready ? .patina : .alert
                ) {
                    HStack(spacing: spacing.xs) {
                        if viewModel.canUndo {
                            Button {
                                sensory.emit(.buttonTap)
                                Task { @MainActor in
                                    await viewModel.undoLastCommand()
                                }
                            } label: {
                                Image(systemName: HearthSymbolCatalog.Action.undo)
                                    .font(.system(size: BlueprintIconScale.standard.rawValue, weight: .semibold))
                                    .foregroundStyle(colors.hearthCopper)
                                    .frame(width: 36, height: 36)
                                    .background(colors.hearthCopperWash)
                                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                            }
                            .buttonStyle(MechanicalPressButtonStyle())
                            .accessibilityIdentifier("documentVault.undoButton")
                            .accessibilityLabel("撤销上一步文档操作")
                        }

                        if viewModel.canRedo {
                            Button {
                                sensory.emit(.buttonTap)
                                Task { @MainActor in
                                    await viewModel.redoLastCommand()
                                }
                            } label: {
                                Image(systemName: "arrow.uturn.forward")
                                    .font(.system(size: BlueprintIconScale.standard.rawValue, weight: .semibold))
                                    .foregroundStyle(colors.blueprintInk)
                                    .frame(width: 36, height: 36)
                                    .background(colors.vellumSurface)
                                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                            .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                                    )
                            }
                            .buttonStyle(MechanicalPressButtonStyle())
                            .accessibilityIdentifier("documentVault.redoButton")
                            .accessibilityLabel("重做文档操作")
                        }

                        Button {
                            sensory.emit(.sheetOpen)
                            isShowingEditor = true
                        } label: {
                            Image(systemName: HearthSymbolCatalog.Action.add)
                                .font(.system(size: BlueprintIconScale.standard.rawValue, weight: .semibold))
                                .foregroundStyle(colors.inverseInk)
                                .frame(width: 36, height: 36)
                                .background(colors.hearthCopper)
                                .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                        }
                        .buttonStyle(MechanicalPressButtonStyle())
                        .accessibilityIdentifier("documentVault.addButton")
                        .accessibilityLabel("归档新文档")

                        Button {
                            sensory.emit(.buttonTap)
                            isShowingSettings = true
                        } label: {
                            Image(systemName: HearthSymbolCatalog.Action.settings)
                                .font(.system(size: BlueprintIconScale.standard.rawValue, weight: .semibold))
                                .foregroundStyle(colors.blueprintInk)
                                .frame(width: 36, height: 36)
                                .background(colors.vellumSurface)
                                .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                        .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                                )
                        }
                        .buttonStyle(MechanicalPressButtonStyle())
                        .accessibilityIdentifier("documentVault.settingsButton")
                        .accessibilityLabel("打开系统设置")
                    }
                }
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.sm)
                .padding(.bottom, spacing.xs)

                Rectangle()
                    .fill(colors.hairlineBorder)
                    .frame(height: spacing.hairlineWidth)

                BlueprintPullToRefreshScrollView(onRefresh: {
                    await viewModel.reload(showToast: true)
                }) {
                    let workspaceBinding = Binding<DocumentVaultWorkspaceMode>(
                        get: { viewModel.workspaceMode },
                        set: { viewModel.workspaceMode = $0 }
                    )

                    BlueprintSegmentedControl(
                        options: DocumentVaultWorkspaceMode.allCases.map {
                            BlueprintSegmentOption(value: $0, code: $0.shortCode, title: $0.title)
                        },
                        selection: workspaceBinding
                    )

                    switch viewModel.workspaceMode {
                    case .vault:
                        DocumentVaultListSectionView(
                            viewModel: viewModel,
                            onSelectDocument: { docID in
                                selectedDocumentID = docID
                            },
                            onArchiveNew: {
                                isShowingEditor = true
                            }
                        )

                    case .valuation:
                        AssetValuationExportSectionView(
                            viewModel: viewModel,
                            onExportInventory: {
                                Task { @MainActor in
                                    exportedPDF = await viewModel.exportAssetInventoryPDF()
                                }
                            },
                            onExportInsuranceTCO: {
                                Task { @MainActor in
                                    exportedPDF = await viewModel.exportInsuranceValuationPDF()
                                }
                            },
                            onOpenExportStudio: { kind in
                                exportStudioPresetKind = kind
                            }
                        )

                    case .workbench:
                        quickThemeAndSensoryCard(spacing: spacing)
                        frameworkNavigationCard(spacing: spacing)
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $selectedDocumentID) { docID in
                DocumentDetailView(documentID: docID, viewModel: viewModel)
            }
            .navigationDestination(isPresented: $isShowingSettings) {
                SettingsFrameworkView(container: viewModel.container)
            }
            .navigationDestination(isPresented: $isShowingShowcase) {
                DesignSystemShowcaseView(container: viewModel.container)
            }
        }
        .blueprintDialog(item: $dialogSpec)
        .sheet(isPresented: $isShowingEditor) {
            DocumentEditorSheetView(viewModel: viewModel)
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: viewModel.container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(item: $exportedPDF) { artifact in
            BlueprintPDFReportPreviewSheet(
                title: artifact.title,
                figureCode: artifact.figureCode,
                pdfData: artifact.data,
                shareFileURL: artifact.fileURL
            )
            .decorated(by: theme.makeCanvasGridDecorator())
            .blueprintToastHost(center: viewModel.container.toastCenter)
            .hearthTheme(theme)
            .hearthSensory(sensory)
            .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(item: $exportStudioPresetKind) { kind in
            ValuationExportStudioSheetView(
                container: viewModel.container,
                initialKind: kind,
                initialOptions: ValuationExportOptions(
                    includeArchived: viewModel.includeArchivedInValuation,
                    baseCurrencyCode: viewModel.valuationBaseCurrencyCode,
                    insuranceTier: viewModel.valuationInsuranceTier
                )
            )
            .decorated(by: theme.makeCanvasGridDecorator())
            .blueprintToastHost(center: viewModel.container.toastCenter)
            .hearthTheme(theme)
            .hearthSensory(sensory)
            .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .task(id: viewModel.container.experienceState.dataRevision) {
            await viewModel.reload(showToast: false)
            consumePendingDocumentNavigationIfNeeded()
        }
        .onChange(of: viewModel.container.experienceState.pendingDocumentID) { _, newValue in
            guard newValue != nil else { return }
            consumePendingDocumentNavigationIfNeeded()
        }
    }

    @ViewBuilder
    private func quickThemeAndSensoryCard(spacing: BlueprintSpacingTokens) -> some View {
        BlueprintCard(
            figureCode: "FIG.D2",
            title: "蓝图皮肤与感官切换",
            badgeText: viewModel.container.themeStore.activeFactory.displayName,
            badgeTone: .copper
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: spacing.xs) {
                        ForEach(viewModel.container.themeStore.availableFactories, id: \.themeID) { factory in
                            BlueprintTagChip(
                                title: factory.displayName,
                                isSelected: factory.themeID == viewModel.container.themeStore.activeThemeID
                            ) {
                                viewModel.container.themeStore.selectTheme(id: factory.themeID)
                                viewModel.container.toastCenter.show(
                                    code: "THEME",
                                    message: "已切换至「\(factory.displayName)」皮肤",
                                    tone: .info
                                )
                            }
                        }
                    }
                }

                BlueprintSegmentedControl(
                    options: AppearanceMode.allCases.map {
                        BlueprintSegmentOption(value: $0, code: $0.technicalCode, title: $0.displayName)
                    },
                    selection: Binding(
                        get: { viewModel.container.themeStore.appearanceMode },
                        set: { viewModel.container.themeStore.selectAppearanceMode($0) }
                    )
                )

                BlueprintToggleSwitch(
                    code: "HAP",
                    title: "Taptic 机械触觉反馈",
                    isOn: Binding(
                        get: { viewModel.container.sensoryCoordinator.isHapticsEnabled },
                        set: { viewModel.container.sensoryCoordinator.isHapticsEnabled = $0 }
                    )
                )

                BlueprintToggleSwitch(
                    code: "SFX",
                    title: "合成机械声学反馈池",
                    isOn: Binding(
                        get: { viewModel.container.sensoryCoordinator.isSoundEnabled },
                        set: { viewModel.container.sensoryCoordinator.isSoundEnabled = $0 }
                    )
                )
            }
        }
    }

    @ViewBuilder
    private func frameworkNavigationCard(spacing: BlueprintSpacingTokens) -> some View {
        BlueprintCard(
            figureCode: "FIG.D3",
            title: "工作台扩展与样本控制",
            badgeText: "TOOLS",
            badgeTone: .neutral
        ) {
            VStack(spacing: spacing.xs) {
                TactileActionButton(
                    code: "SET-01",
                    title: "进入完整系统设置框架",
                    systemImage: HearthSymbolCatalog.Action.settings,
                    variant: .blueprintOutline
                ) {
                    isShowingSettings = true
                }

                TactileActionButton(
                    code: "UI-18",
                    title: "打开 DesignSystem 控件陈列室",
                    systemImage: "swatchpalette",
                    variant: .blueprintOutline
                ) {
                    isShowingShowcase = true
                }

                TactileActionButton(
                    code: "OB-00",
                    title: "重播首次启动引导流程",
                    systemImage: "sparkles.rectangle.stack",
                    variant: .ghostInk
                ) {
                    viewModel.container.experienceState.isShowingOnboardingReplay = true
                }

                if viewModel.hasSampleLoaded {
                    TactileActionButton(
                        code: "CLR",
                        title: "清空预置示例数据（验证空态）",
                        systemImage: HearthSymbolCatalog.Action.clear,
                        variant: .destructiveAlert,
                        sensoryEvent: .warning
                    ) {
                        dialogSpec = BlueprintDialogSpec(
                            code: "CONFIRM",
                            title: "清空全部示范蓝图？",
                            message: "此操作仅精确删除预置样本房间、资产、维保、保修与文档索引，不会误删任何自建条目。",
                            confirmTitle: "确认清空",
                            confirmCode: "DEL",
                            isDestructive: true
                        ) {
                            Task { @MainActor in
                                await viewModel.clearSampleData()
                            }
                        }
                    }
                } else {
                    TactileActionButton(
                        code: "SEED",
                        title: "装载全套家庭示范档案",
                        systemImage: "tray.and.arrow.down",
                        variant: .primaryCopper
                    ) {
                        Task { @MainActor in
                            await viewModel.loadSampleData()
                        }
                    }
                }
            }
        }
    }

    private func consumePendingDocumentNavigationIfNeeded() {
        guard let pendingID = viewModel.container.experienceState.pendingDocumentID else { return }
        viewModel.container.experienceState.pendingDocumentID = nil
        viewModel.workspaceMode = .vault
        selectedDocumentID = pendingID
    }
}
