import SwiftUI

/// 【职责说明】：「资产台账」主导航 Tab 根视图，统筹空间与资产全量展示、检索排序过滤、估值总览、示例数据一键装载及增删改撤销闭环。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 外观消费端 + 依赖注入消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，仅通过 `AssetsLedgerViewModel` 协调业务动作。
public struct AssetsLedgerRootView: View {
    private struct AssetEditorTarget: Identifiable {
        let id = UUID()
        let editingAsset: AssetEntity?
        let initialRoomID: UUID?
    }

    private struct RoomEditorTarget: Identifiable {
        let id = UUID()
        let editingRoom: RoomEntity?
    }

    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let sheetCode: String
    @State private var viewModel: AssetsLedgerViewModel
    @State private var warrantyViewModel: WarrantyViewModel
    @State private var selectedAssetID: UUID?
    @State private var assetEditorTarget: AssetEditorTarget?
    @State private var roomEditorTarget: RoomEditorTarget?
    @State private var isShowingRoomManager: Bool = false
    @State private var isShowingWarrantyOverview: Bool = false
    @State private var isShowingBatchWarranty: Bool = false
    @State private var valuationExportPresetKind: ValuationExportReportKind?
    @State private var actionSheetSpec: BlueprintActionSheetSpec?

    /// 【业务意图】：使用图号标识与依赖容器构造资产台账模块主视图。
    /// 【边界条件】：视图状态由 `AssetsLedgerViewModel` 托管。
    /// 【副作用说明】：首次挂载与全局 `dataRevision` 变更时自动刷新持久化快照。
    public init(sheetCode: String, container: AppDependencyContainer) {
        self.sheetCode = sheetCode
        self._viewModel = State(initialValue: AssetsLedgerViewModel(container: container))
        self._warrantyViewModel = State(initialValue: WarrantyViewModel(container: container))
    }

    /// 【业务意图】：渲染带原创图纸页眉、空状态引导、筛选估值仪表、多模式列表与各类模态编辑器入口的主视图。
    /// 【边界条件】：隐藏系统导航条，底部安全留白避开 `BlueprintTabBar`。
    /// 【副作用说明】：无直接写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let spacing = theme.makeSpacing()

        NavigationStack {
            BlueprintPullToRefreshScrollView(onRefresh: {
                await viewModel.reload(showToast: true)
            }) {
                BlueprintPageHeader(
                    sheetCode: sheetCode,
                    title: "家庭资产台账",
                    subtitle: "空间 × 物品 · 折旧残值测算 · 序列号档案 · 实物留存",
                    statusCode: viewModel.snapshot.assets.isEmpty ? "EMPTY" : "\(viewModel.snapshot.assets.count) ITEMS",
                    statusTone: viewModel.snapshot.assets.isEmpty ? .neutral : .patina
                ) {
                    headerToolbar(colors: colors, spacing: spacing)
                }

                if viewModel.isLoading && viewModel.isLedgerEmpty {
                    BlueprintSkeletonList(cardCount: 3)
                } else if viewModel.isLedgerEmpty {
                    emptyLedgerView
                } else {
                    populatedBody(colors: colors, spacing: spacing)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $selectedAssetID) { assetID in
                AssetDetailView(assetID: assetID, viewModel: viewModel)
            }
            .navigationDestination(isPresented: $isShowingWarrantyOverview) {
                WarrantyOverviewPageView(container: viewModel.container)
            }
        }
        .blueprintActionSheet(item: $actionSheetSpec)
        .sheet(isPresented: $isShowingBatchWarranty) {
            WarrantyBatchRegisterSheetView(viewModel: warrantyViewModel)
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: viewModel.container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(item: $assetEditorTarget) { target in
            AssetEditorSheetView(
                viewModel: viewModel,
                editingAsset: target.editingAsset,
                initialRoomID: target.initialRoomID
            )
            .decorated(by: theme.makeCanvasGridDecorator())
            .blueprintToastHost(center: viewModel.container.toastCenter)
            .hearthTheme(theme)
            .hearthSensory(sensory)
            .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(item: $roomEditorTarget) { target in
            RoomEditorSheetView(viewModel: viewModel, editingRoom: target.editingRoom)
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: viewModel.container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(isPresented: $isShowingRoomManager) {
            RoomManagerSheetView(viewModel: viewModel)
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: viewModel.container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(item: $valuationExportPresetKind) { kind in
            ValuationExportStudioSheetView(
                container: viewModel.container,
                initialKind: kind,
                initialOptions: ValuationExportOptions(includeArchived: viewModel.criteria.includeArchived)
            )
            .decorated(by: theme.makeCanvasGridDecorator())
            .blueprintToastHost(center: viewModel.container.toastCenter)
            .hearthTheme(theme)
            .hearthSensory(sensory)
            .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .task(id: viewModel.container.experienceState.dataRevision) {
            await viewModel.reload(showToast: false)
            await warrantyViewModel.reload(showToast: false)
            consumePendingAssetNavigationIfNeeded()
        }
        .onChange(of: viewModel.container.experienceState.pendingAssetID) { _, newValue in
            guard newValue != nil else { return }
            consumePendingAssetNavigationIfNeeded()
        }
    }

    private func consumePendingAssetNavigationIfNeeded() {
        guard let pendingID = viewModel.container.experienceState.pendingAssetID else { return }
        viewModel.container.experienceState.pendingAssetID = nil
        selectedAssetID = pendingID
    }

    private func headerToolbar(colors: BlueprintColorTokens, spacing: BlueprintSpacingTokens) -> some View {
        HStack(spacing: spacing.xs) {
            if viewModel.canUndo {
                Button {
                    sensory.emit(.buttonTap)
                    Task { @MainActor in
                        await viewModel.undoLastCommand()
                    }
                } label: {
                    Image(systemName: HearthSymbolCatalog.Action.undo)
                        .font(.system(size: BlueprintIconScale.compact.rawValue, weight: .semibold))
                        .foregroundStyle(colors.hearthCopper)
                        .frame(width: 38, height: 38)
                        .background(colors.hearthCopperWash)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                .strokeBorder(colors.hearthCopper.opacity(0.45), lineWidth: spacing.hairlineWidth)
                        )
                }
                .buttonStyle(MechanicalPressButtonStyle())
                .accessibilityIdentifier("assets.undoButton")
                .accessibilityLabel("撤销上一项操作")
            }

            if viewModel.canRedo {
                Button {
                    sensory.emit(.buttonTap)
                    Task { @MainActor in
                        await viewModel.redoLastCommand()
                    }
                } label: {
                    Image(systemName: "arrow.uturn.forward")
                        .font(.system(size: BlueprintIconScale.compact.rawValue, weight: .semibold))
                        .foregroundStyle(colors.blueprintInk)
                        .frame(width: 38, height: 38)
                        .background(colors.vellumSurface)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                        )
                }
                .buttonStyle(MechanicalPressButtonStyle())
                .accessibilityIdentifier("assets.redoButton")
                .accessibilityLabel("重做上一项操作")
            }

            Button {
                sensory.emit(.buttonTap)
                viewModel.container.experienceState.isShowingGlobalSearch = true
            } label: {
                Image(systemName: HearthSymbolCatalog.Action.search)
                    .font(.system(size: BlueprintIconScale.standard.rawValue, weight: .semibold))
                    .foregroundStyle(colors.blueprintInk)
                    .frame(width: 38, height: 38)
                    .background(colors.vellumSurface)
                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                            .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                    )
            }
            .buttonStyle(MechanicalPressButtonStyle())
            .accessibilityLabel("全局搜索")

            Button {
                sensory.emit(.sheetOpen)
                presentAddEntrySheet()
            } label: {
                Image(systemName: HearthSymbolCatalog.Action.add)
                    .font(.system(size: BlueprintIconScale.standard.rawValue, weight: .semibold))
                    .foregroundStyle(colors.inverseInk)
                    .frame(width: 38, height: 38)
                    .background(colors.hearthCopper)
                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
            }
            .buttonStyle(MechanicalPressButtonStyle())
            .accessibilityIdentifier("assets.addButton")
            .accessibilityLabel("新增资产或空间")
        }
    }

    private var emptyLedgerView: some View {
        BlueprintEmptyStateView(
            figureCode: "SHEET B-00",
            systemImage: "square.grid.2x2",
            title: "尚未登记家庭空间与资产",
            message: "按房间建立您的家庭物品档案，自动追踪购入价、实时折旧残值、序列号与保修凭证。你可以先一键装载示范数据，或立即新建首件资产。",
            primaryActionTitle: "一键装载家庭示例数据",
            primaryActionCode: "SEED",
            primaryActionSymbol: "tray.and.arrow.down",
            onPrimaryAction: {
                Task { @MainActor in
                    await viewModel.loadSampleData()
                }
            },
            secondaryActionTitle: "新建首件资产 / 空间",
            onSecondaryAction: {
                presentAddEntrySheet()
            }
        )
    }

    @ViewBuilder
    private func populatedBody(colors: BlueprintColorTokens, spacing: BlueprintSpacingTokens) -> some View {
        let typo = theme.makeTypography()
        let filtered = viewModel.filteredAssets
        let unassignedCount = viewModel.snapshot.assets.filter { asset in
            (!viewModel.criteria.includeArchived ? !asset.isArchived : true) && asset.roomID == nil
        }.count

        AssetLedgerFilterBarView(
            criteria: $viewModel.criteria,
            browseMode: $viewModel.browseMode,
            hierarchyNodes: viewModel.hierarchyNodes,
            unassignedCount: unassignedCount,
            onOpenRoomManager: { isShowingRoomManager = true },
            onOpenSortSheet: { presentSortSheet() },
            onOpenStateSheet: { presentStateFilterSheet() },
            onResetFilters: { viewModel.resetFilters() }
        )

        let valuationReport = viewModel.container.householdValuationEngine.buildReport(
            rooms: viewModel.snapshot.rooms,
            assets: viewModel.snapshot.assets,
            maintenanceTasks: viewModel.snapshot.tasks,
            maintenanceLogs: viewModel.maintenanceLogs,
            warranties: viewModel.snapshot.warranties,
            documents: viewModel.snapshot.documents,
            includeArchived: viewModel.criteria.includeArchived,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            asOf: viewModel.container.clock.now()
        )

        AssetValuationSummaryCard(
            summary: viewModel.valuationSummary,
            hasNarrowingFilters: viewModel.criteria.hasNarrowingFilters,
            recommendedInsuredTotal: valuationReport.recommendedInsuredTotal,
            onOpenValuationExport: {
                valuationExportPresetKind = .insuranceValuationReport
            },
            onQuickExportCSV: {
                valuationExportPresetKind = .assetInventoryCSV
            }
        )

        warrantyEntryCard(colors: colors, typo: typo, spacing: spacing)

        if viewModel.browseMode == .byRoom {
            let sections = viewModel.roomSections
            if sections.isEmpty {
                noMatchEmptyView
            } else {
                ForEach(sections) { section in
                    RoomSectionCardView(
                        section: section,
                        viewModel: viewModel,
                        onSelectAsset: { selectedAssetID = $0 },
                        onEditRoom: { room in
                            roomEditorTarget = RoomEditorTarget(editingRoom: room)
                        },
                        onAddAssetInRoom: { roomID in
                            assetEditorTarget = AssetEditorTarget(editingAsset: nil, initialRoomID: roomID)
                        }
                    )
                }
            }
        } else if filtered.isEmpty {
            noMatchEmptyView
        } else if viewModel.browseMode == .byCategory {
            let categories = viewModel.categorySections
            ForEach(categories) { catSection in
                BlueprintCard(
                    figureCode: "CAT",
                    title: HearthSymbolCatalog.label(for: catSection.category),
                    subtitle: "残值小计 \(catSection.residualTotal.formattedDisplay)",
                    badgeText: "\(catSection.assets.count) 件",
                    badgeTone: .copper
                ) {
                    VStack(spacing: 0) {
                        ForEach(Array(catSection.assets.enumerated()), id: \.element.id) { index, asset in
                            AssetLedgerRowView(
                                asset: asset,
                                roomName: viewModel.room(byID: asset.roomID)?.name ?? "未分配空间",
                                viewModel: viewModel,
                                showsDivider: index < catSection.assets.count - 1
                            ) {
                                selectedAssetID = asset.id
                            }
                        }
                    }
                }
            }
        } else {
            BlueprintCard(
                figureCode: "LIST-B",
                title: "全量家庭资产清单",
                subtitle: "排序方式：\(viewModel.criteria.sortOption.title)",
                badgeText: "\(filtered.count) 件",
                badgeTone: .neutral
            ) {
                VStack(spacing: 0) {
                    ForEach(Array(filtered.enumerated()), id: \.element.id) { index, asset in
                        AssetLedgerRowView(
                            asset: asset,
                            roomName: viewModel.room(byID: asset.roomID)?.name ?? "未分配空间",
                            viewModel: viewModel,
                            showsDivider: index < filtered.count - 1
                        ) {
                            selectedAssetID = asset.id
                        }
                    }
                }
            }
        }

        Text("提示：下拉刷新可即时重新核对折旧估值；点击任意资产进入详情，右滑或编辑支持安全修改与撤销。")
            .font(typo.captionText)
            .foregroundStyle(colors.mutedInk)
    }

    @ViewBuilder
    private var noMatchEmptyView: some View {
        if !viewModel.criteria.hasNarrowingFilters && viewModel.snapshot.assets.isEmpty {
            BlueprintEmptyStateView(
                figureCode: "AST-00",
                systemImage: "shippingbox",
                title: "空间已就绪，尚未登记物品",
                message: "您已建好家庭空间档案，现在可以为各房间添加家电、数码或家居资产。",
                primaryActionTitle: "立即登记首件物品",
                primaryActionCode: "ADD",
                primaryActionSymbol: HearthSymbolCatalog.Action.add,
                onPrimaryAction: {
                    let targetRoom: UUID? = {
                        if case .room(let rid) = viewModel.criteria.roomFilter { return rid }
                        return nil
                    }()
                    assetEditorTarget = AssetEditorTarget(editingAsset: nil, initialRoomID: targetRoom)
                },
                secondaryActionTitle: "打开空间管理中心",
                onSecondaryAction: {
                    isShowingRoomManager = true
                }
            )
        } else {
            BlueprintEmptyStateView(
                figureCode: "FILTER-0",
                systemImage: HearthSymbolCatalog.Action.search,
                title: "未命中匹配的资产记录",
                message: "请尝试调整搜索词、放开分类/状态筛选，或点击重置筛选条件。",
                primaryActionTitle: "重置所有筛选条件",
                primaryActionCode: "RST",
                primaryActionSymbol: HearthSymbolCatalog.Action.refresh,
                onPrimaryAction: {
                    viewModel.resetFilters()
                },
                secondaryActionTitle: "立即登记新物品",
                onSecondaryAction: {
                    let targetRoom: UUID? = {
                        if case .room(let rid) = viewModel.criteria.roomFilter { return rid }
                        return nil
                    }()
                    assetEditorTarget = AssetEditorTarget(editingAsset: nil, initialRoomID: targetRoom)
                }
            )
        }
    }

    private func presentAddEntrySheet() {
        let currentRoomID: UUID? = {
            if case .room(let rid) = viewModel.criteria.roomFilter { return rid }
            return nil
        }()

        actionSheetSpec = BlueprintActionSheetSpec(
            sheetCode: "LEDGER-NEW",
            title: "台账新建与空间管理",
            message: "选择要登记的新条目或空间管理入口",
            actions: [
                BlueprintSheetAction(
                    code: "AST",
                    title: "登记新物品 / 家庭资产",
                    subtitle: "填写品牌型号、购置价、折旧策略、序列号与照片",
                    systemImage: HearthSymbolCatalog.Action.add,
                    role: .primary
                ) {
                    assetEditorTarget = AssetEditorTarget(editingAsset: nil, initialRoomID: currentRoomID)
                },
                BlueprintSheetAction(
                    code: "RM+",
                    title: "新建家庭房间 / 分区",
                    subtitle: "自定义空间图标、色标、面积与最多 3 级层级",
                    systemImage: "square.grid.2x2",
                    role: .standard
                ) {
                    roomEditorTarget = RoomEditorTarget(editingRoom: nil)
                },
                BlueprintSheetAction(
                    code: "MGR",
                    title: "打开空间管理中心",
                    subtitle: "调整房间展示顺序、批量查看空间残值",
                    systemImage: HearthSymbolCatalog.Action.roomManage,
                    role: .standard
                ) {
                    isShowingRoomManager = true
                },
                BlueprintSheetAction(
                    code: "WRT+",
                    title: "同订单批量登记保修",
                    subtitle: "同一订单多件商品一次性按规则推算建立保修档案",
                    systemImage: "shield.checkered",
                    role: .standard
                ) {
                    isShowingBatchWarranty = true
                },
                BlueprintSheetAction(
                    code: "WRT",
                    title: "打开保修总览与规则库",
                    subtitle: "按状态/品类查看全家庭保修健康度与临期清单",
                    systemImage: "shield.lefthalf.filled",
                    role: .standard
                ) {
                    isShowingWarrantyOverview = true
                },
                BlueprintSheetAction(
                    code: "EXP",
                    title: "导出家庭资产清单与保险估值报告",
                    subtitle: "支持 CSV / 蓝图 PDF 实时口径预览、系统分享与存至文件",
                    systemImage: "doc.richtext",
                    role: .standard
                ) {
                    valuationExportPresetKind = .insuranceValuationReport
                }
            ]
        )
    }

    private func warrantyEntryCard(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let wSummary = viewModel.warrantyMetricsSummary
        return BlueprintCard(
            figureCode: "WRT-HUB",
            title: "保修追踪与保障总览",
            badgeText: wSummary.expiringSoonCount > 0 ? "\(wSummary.expiringSoonCount) 临期" : "\(wSummary.coveredCount) 在保",
            badgeTone: wSummary.expiringSoonCount > 0 ? .brass : .patina
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                HStack(spacing: spacing.xs) {
                    MetricReadout(
                        code: "INS",
                        label: "在保 / 总保障价值",
                        value: wSummary.totalCoveredValue.formattedDisplay,
                        accentCopper: true
                    )
                    MetricReadout(
                        code: "30D",
                        label: "临期 / 无保修",
                        value: "\(wSummary.expiringSoonCount) / \(wSummary.noWarrantyCount)",
                        tone: wSummary.expiringSoonCount > 0 ? .brass : .patina
                    )
                }

                HStack(spacing: spacing.xs) {
                    TactileActionButton(
                        code: "HUB",
                        title: "保修总览",
                        systemImage: "shield.checkered",
                        variant: .primaryCopper,
                        size: .compact
                    ) {
                        isShowingWarrantyOverview = true
                    }
                    .accessibilityIdentifier("assets.openWarrantyOverviewButton")

                    TactileActionButton(
                        code: "BATCH",
                        title: "同单批量保修",
                        systemImage: "square.stack.3d.up",
                        variant: .blueprintOutline,
                        size: .compact
                    ) {
                        isShowingBatchWarranty = true
                    }
                    .accessibilityIdentifier("assets.batchWarrantyButton")
                }
            }
        }
    }

    private func presentSortSheet() {
        actionSheetSpec = BlueprintActionSheetSpec(
            sheetCode: "SORT-BY",
            title: "选择台账排序规则",
            actions: AssetSortOption.allCases.map { option in
                BlueprintSheetAction(
                    code: option.shortCode,
                    title: option.title,
                    systemImage: viewModel.criteria.sortOption == option ? HearthSymbolCatalog.Action.check : HearthSymbolCatalog.Action.sort,
                    role: viewModel.criteria.sortOption == option ? .primary : .standard
                ) {
                    viewModel.criteria.sortOption = option
                }
            }
        )
    }

    private func presentStateFilterSheet() {
        var actions: [BlueprintSheetAction] = [
            BlueprintSheetAction(
                code: "ALL",
                title: "全部服役状态",
                systemImage: viewModel.criteria.lifecycleState == nil ? HearthSymbolCatalog.Action.check : "circle.grid.2x2",
                role: viewModel.criteria.lifecycleState == nil ? .primary : .standard
            ) {
                viewModel.criteria.lifecycleState = nil
            }
        ]

        for state in AssetLifecycleState.allCases {
            let isSelected = viewModel.criteria.lifecycleState == state
            actions.append(
                BlueprintSheetAction(
                    code: "STS",
                    title: HearthSymbolCatalog.label(for: state),
                    systemImage: isSelected ? HearthSymbolCatalog.Action.check : "circle",
                    role: isSelected ? .primary : .standard
                ) {
                    viewModel.criteria.lifecycleState = state
                }
            )
        }

        actionSheetSpec = BlueprintActionSheetSpec(
            sheetCode: "STATE-FLT",
            title: "按资产生命周期状态筛选",
            actions: actions
        )
    }
}
