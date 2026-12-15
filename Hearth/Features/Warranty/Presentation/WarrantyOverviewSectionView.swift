import SwiftUI

/// 【职责说明】：保修追踪总览工作台视图，提供五态健康度总览、按状态/品类/到期日筛选分组排序、同订单批量登记入口与无保修资产一键补登。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 外观消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct WarrantyOverviewSectionView: View {
    @Environment(\.hearthTheme) private var theme

    private let viewModel: WarrantyViewModel
    private let onSelectWarranty: (UUID) -> Void
    private let onCreateWarranty: (AssetEntity?) -> Void
    private let onBatchRegister: (() -> Void)?
    private let onManageRules: (() -> Void)?

    /// 【业务意图】：构造保修追踪总览工作台片段。
    /// 【边界条件】：支持传入 `onCreateWarranty(AssetEntity?)` 预选无保修资产，以及批量建保/规则管理回调。
    /// 【副作用说明】：交互动作通过回调透传给宿主视图。
    public init(
        viewModel: WarrantyViewModel,
        onSelectWarranty: @escaping (UUID) -> Void,
        onCreateWarranty: @escaping (AssetEntity?) -> Void,
        onBatchRegister: (() -> Void)? = nil,
        onManageRules: (() -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.onSelectWarranty = onSelectWarranty
        self.onCreateWarranty = onCreateWarranty
        self.onBatchRegister = onBatchRegister
        self.onManageRules = onManageRules
    }

    /// 【业务意图】：渲染保修通知权限提示、健康度与保障价值仪表、快捷动作、多维筛选排序与分组列表。
    /// 【边界条件】：列表为空时提供「一键装载家庭示例数据」与「立即登记保修单」双入口。
    /// 【副作用说明】：无直接写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let spacing = theme.makeSpacing()
        let summary = viewModel.metricsSummary
        let buckets = viewModel.statusBuckets
        let uninsured = viewModel.uninsuredAssets
        let isShowingUninsuredOnly = viewModel.criteria.state == .noWarranty

        VStack(alignment: .leading, spacing: spacing.md) {
            WarrantyNotificationBannerCard(
                authStatus: viewModel.notificationAuthStatus,
                pendingReminderCount: viewModel.pendingReminderCount,
                onRequestPermission: {
                    Task { @MainActor in
                        await viewModel.requestNotificationPermission()
                    }
                },
                onOpenSettings: {
                    viewModel.openSystemNotificationSettings()
                }
            )

            if viewModel.isLoading && viewModel.warranties.isEmpty {
                BlueprintSkeletonList(cardCount: 3)
            } else if viewModel.warranties.isEmpty && viewModel.assets.isEmpty {
                emptyWarrantyView(spacing: spacing)
            } else {
                WarrantySummaryDashboardCard(summary: summary)

                if onBatchRegister != nil || onManageRules != nil {
                    HStack(spacing: spacing.xs) {
                        if let onBatchRegister {
                            TactileActionButton(
                                code: "BATCH",
                                title: "同订单批量登记",
                                systemImage: "square.stack.3d.up",
                                variant: .primaryCopper,
                                size: .compact
                            ) {
                                onBatchRegister()
                            }
                            .accessibilityIdentifier("warranty.batchRegisterButton")
                        }

                        if let onManageRules {
                            TactileActionButton(
                                code: "RULES",
                                title: "保修规则引擎",
                                systemImage: "slider.horizontal.3",
                                variant: .blueprintOutline,
                                size: .compact
                            ) {
                                onManageRules()
                            }
                            .accessibilityIdentifier("warranty.rulesButton")
                        }
                    }
                }

                filterPanelCard(colors: colors, spacing: spacing)

                let groupingBinding = Binding<WarrantyBrowseGrouping>(
                    get: { viewModel.browseGrouping },
                    set: { viewModel.browseGrouping = $0 }
                )

                BlueprintSegmentedControl(
                    options: WarrantyBrowseGrouping.allCases.map {
                        BlueprintSegmentOption(value: $0, title: $0.title)
                    },
                    selection: groupingBinding
                )

                let showsUninsuredCard = !uninsured.isEmpty
                    && (viewModel.criteria.state == nil || isShowingUninsuredOnly)
                    && viewModel.browseGrouping != .byExpiration

                if viewModel.filteredWarranties.isEmpty && !showsUninsuredCard {
                    BlueprintEmptyStateView(
                        figureCode: "WRT-0",
                        systemImage: "shield.slash",
                        title: "没有符合条件的保修档案",
                        message: "尝试清空关键词或切换状态/品类筛选条件。",
                        primaryActionTitle: "重置筛选条件",
                        primaryActionCode: "RST",
                        primaryActionSymbol: HearthSymbolCatalog.Action.refresh
                    ) {
                        viewModel.criteria = WarrantyFilterCriteria()
                    }
                } else {
                    switch viewModel.browseGrouping {
                    case .byStatus:
                        byStatusView(buckets: buckets, uninsured: uninsured, isShowingUninsuredOnly: isShowingUninsuredOnly)
                    case .byCategory:
                        byCategoryView(uninsured: uninsured, isShowingUninsuredOnly: isShowingUninsuredOnly)
                    case .byExpiration:
                        byExpirationListView(items: viewModel.sortedFilteredWarranties)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func byStatusView(
        buckets: WarrantyStatusBuckets,
        uninsured: [UninsuredAssetItem],
        isShowingUninsuredOnly: Bool
    ) -> some View {
        if !buckets.expiringSoon.isEmpty {
            bucketCard(
                figureCode: "WRT-30D",
                title: "临期预警",
                items: buckets.expiringSoon,
                tone: .brass
            )
        }

        if !buckets.extended.isEmpty {
            bucketCard(
                figureCode: "WRT-EXT",
                title: "延保中",
                items: buckets.extended,
                tone: .copper
            )
        }

        if !buckets.active.isEmpty {
            bucketCard(
                figureCode: "WRT-ACT",
                title: "在保中",
                items: buckets.active,
                tone: .patina
            )
        }

        if !buckets.expired.isEmpty {
            bucketCard(
                figureCode: "WRT-EXP",
                title: "已过期",
                items: buckets.expired,
                tone: .alert
            )
        }

        if !buckets.noWarranty.isEmpty {
            bucketCard(
                figureCode: "WRT-0M",
                title: "无保修（零月登记）",
                items: buckets.noWarranty,
                tone: .neutral
            )
        }

        if !uninsured.isEmpty && (viewModel.criteria.state == nil || isShowingUninsuredOnly) {
            uninsuredAssetsCard(items: uninsured)
        }
    }

    @ViewBuilder
    private func byCategoryView(
        uninsured: [UninsuredAssetItem],
        isShowingUninsuredOnly: Bool
    ) -> some View {
        let groups = viewModel.categoryGroups
        let showsUninsured = !uninsured.isEmpty && (viewModel.criteria.state == nil || isShowingUninsuredOnly)
        if groups.isEmpty && !showsUninsured {
            BlueprintEmptyStateView(
                figureCode: "CAT-0",
                systemImage: "square.grid.2x2",
                title: "当前品类下暂无保修档案",
                message: "可切换其他筛选条件或立即登记新保修单。",
                primaryActionTitle: "重置筛选",
                primaryActionCode: "RST",
                primaryActionSymbol: HearthSymbolCatalog.Action.refresh
            ) {
                viewModel.criteria = WarrantyFilterCriteria()
            }
        } else {
            ForEach(groups) { group in
                bucketCard(
                    figureCode: "CAT",
                    title: "\(HearthSymbolCatalog.label(for: group.category)) · 保额 \(group.coveredValue.formattedDisplay)",
                    items: group.items,
                    tone: group.expiringSoonCount > 0 ? .brass : .patina
                )
            }

            if showsUninsured {
                uninsuredAssetsCard(items: uninsured)
            }
        }
    }

    @ViewBuilder
    private func byExpirationListView(items: [WarrantyEvaluatedItem]) -> some View {
        if !items.isEmpty {
            bucketCard(
                figureCode: viewModel.sortOption.shortCode,
                title: "保修到期日清单（\(viewModel.sortOption.title)）",
                items: items,
                tone: .copper
            )
        }
    }

    private func filterPanelCard(
        colors: BlueprintColorTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let criteriaBinding = Binding<WarrantyFilterCriteria>(
            get: { viewModel.criteria },
            set: { viewModel.criteria = $0 }
        )

        return BlueprintCard(
            figureCode: "WRT-FLT",
            title: "状态筛选、品类与到期排序",
            badgeText: "\(viewModel.filteredWarranties.count)/\(viewModel.warranties.count)",
            badgeTone: .neutral
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                BlueprintSearchBar(
                    text: criteriaBinding.searchText,
                    code: "WRT",
                    placeholder: "搜设备名、承保方、订单号、维修商或更换零件..."
                )

                // 五态筛选芯片
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: spacing.xs) {
                        BlueprintTagChip(
                            code: "ALL",
                            title: "全部状态",
                            isSelected: viewModel.criteria.state == nil
                        ) {
                            viewModel.criteria.state = nil
                        }
                        ForEach([WarrantyCoverageState.expiringSoon, .active, .extended, .expired, .noWarranty], id: \.rawValue) { st in
                            let disp = HearthSymbolCatalog.display(for: st)
                            BlueprintTagChip(
                                code: disp.code,
                                title: disp.label,
                                isSelected: viewModel.criteria.state == st
                            ) {
                                viewModel.criteria.state = (viewModel.criteria.state == st) ? nil : st
                            }
                        }
                    }
                }

                // 排序方式芯片
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: spacing.xs) {
                        ForEach(WarrantySortOption.allCases, id: \.rawValue) { opt in
                            BlueprintTagChip(
                                code: opt.shortCode,
                                title: opt.title,
                                isSelected: viewModel.sortOption == opt
                            ) {
                                viewModel.sortOption = opt
                            }
                        }
                    }
                }

                // 资产品类筛选芯片
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: spacing.xs) {
                        BlueprintTagChip(
                            code: "CAT",
                            title: "全部品类",
                            isSelected: viewModel.criteria.assetCategory == nil
                        ) {
                            viewModel.criteria.assetCategory = nil
                        }
                        ForEach(AssetCategory.allCases, id: \.rawValue) { cat in
                            BlueprintTagChip(
                                title: HearthSymbolCatalog.label(for: cat),
                                systemImage: HearthSymbolCatalog.symbol(for: cat),
                                isSelected: viewModel.criteria.assetCategory == cat
                            ) {
                                viewModel.criteria.assetCategory = (viewModel.criteria.assetCategory == cat) ? nil : cat
                            }
                        }
                    }
                }
            }
        }
    }

    private func bucketCard(
        figureCode: String,
        title: String,
        items: [WarrantyEvaluatedItem],
        tone: TechnicalBadge.Tone
    ) -> some View {
        BlueprintCard(
            figureCode: figureCode,
            title: title,
            badgeText: "\(items.count) 份",
            badgeTone: tone
        ) {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                    let eval = item.evaluation
                    let disp = HearthSymbolCatalog.display(for: eval.coverageState)
                    let countdown: String = {
                        if eval.coverageState == .noWarranty { return "无保修" }
                        if eval.remainingDays < 0 { return "过期 \(abs(eval.remainingDays)) 天" }
                        if eval.remainingDays == 0 { return "今日到期" }
                        return "余 \(eval.remainingDays) 天"
                    }()
                    let claimsSuffix = item.record.claims.isEmpty ? "" : " · \(item.record.claims.count) 次报修"

                    BlueprintListCell(
                        indexCode: String(format: "%02d", idx + 1),
                        title: "\(item.assetName) · \(item.record.providerName)",
                        subtitle: "\(HearthSymbolCatalog.label(for: item.assetCategory)) · 到期 \(eval.coverageState == .noWarranty ? "—" : HouseholdSnapshotProjector.formatShortDate(eval.expirationDate))\(claimsSuffix)",
                        metaCode: item.record.policyNumber.isEmpty ? (item.record.orderNumber.isEmpty ? nil : "订单 \(item.record.orderNumber)") : "保单 \(item.record.policyNumber)",
                        trailingValue: countdown,
                        badgeText: disp.label,
                        badgeTone: badgeTone(for: eval.coverageState),
                        showsChevron: true,
                        showsDivider: idx < items.count - 1
                    ) {
                        onSelectWarranty(item.record.id)
                    }
                }
            }
        }
    }

    private func uninsuredAssetsCard(items: [UninsuredAssetItem]) -> some View {
        BlueprintCard(
            figureCode: "UNINS",
            title: "无保修设备（未登记保修单）",
            badgeText: "\(items.count) 件",
            badgeTone: .neutral
        ) {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, entry in
                    BlueprintListCell(
                        indexCode: "NONE",
                        title: entry.asset.name,
                        subtitle: "\(HearthSymbolCatalog.label(for: entry.asset.category)) · \(entry.roomName ?? "未分配空间") · 点击按规则登记保修",
                        trailingValue: entry.assetValue.minorUnits > 0 ? entry.assetValue.formattedDisplay : nil,
                        badgeText: "无保修",
                        badgeTone: .neutral,
                        showsChevron: true,
                        showsDivider: idx < items.count - 1
                    ) {
                        onCreateWarranty(entry.asset)
                    }
                }
            }
        }
    }

    private func emptyWarrantyView(spacing: BlueprintSpacingTokens) -> some View {
        VStack(spacing: spacing.md) {
            BlueprintEmptyStateView(
                figureCode: "WRT-00",
                systemImage: "shield.checkered",
                title: "暂未建立家庭保修台账",
                message: "把「买完就忘」变成「规则自动推算、临期自动预警、报修成本留痕」。可一键装载示例档案，或立即登记保修单。",
                primaryActionTitle: "一键装载家庭示例数据",
                primaryActionCode: "SEED",
                primaryActionSymbol: "tray.and.arrow.down",
                onPrimaryAction: {
                    Task { @MainActor in
                        await viewModel.loadSampleData()
                    }
                }
            )
            .accessibilityIdentifier("warranty.seedSampleButton")

            TactileActionButton(
                code: "WRT+",
                title: "登记第一份设备保修单",
                systemImage: HearthSymbolCatalog.Action.add,
                variant: .blueprintOutline,
                size: .regular
            ) {
                onCreateWarranty(nil)
            }
        }
    }

    private func badgeTone(for state: WarrantyCoverageState) -> TechnicalBadge.Tone {
        switch state {
        case .active: return .patina
        case .expiringSoon: return .brass
        case .expired: return .alert
        case .extended: return .copper
        case .noWarranty: return .neutral
        }
    }
}
