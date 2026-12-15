import SwiftUI

/// 【职责说明】：总览统计洞察 · 品类与房间分布可视化卡片（`FIG.A6`），使用设计系统 `BlueprintDonutDistributionChart` 自绘环形分布图与结构占比。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 设计系统图表消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)。
public struct OverviewDistributionInsightCardView: View {
    @Environment(\.hearthTheme) private var theme

    private let metricMode: OverviewValuationMetricMode
    private let report: HouseholdInsuranceValuationReport
    private let categoryItems: [OverviewDistributionItem]
    private let roomItems: [OverviewDistributionItem]
    @Binding private var selectedDimension: OverviewDistributionDimension
    private let onOpenAssets: () -> Void

    /// 【业务意图】：构造品类与房间结构分布卡片。
    /// 【边界条件】：当品类或房间为空时展示友好引导并支持直达「02 资产台账」。
    /// 【副作用说明】：维度切换更新外部绑定；点击跳转通过 `onOpenAssets` 路由。
    public init(
        metricMode: OverviewValuationMetricMode,
        report: HouseholdInsuranceValuationReport,
        categoryItems: [OverviewDistributionItem],
        roomItems: [OverviewDistributionItem],
        selectedDimension: Binding<OverviewDistributionDimension>,
        onOpenAssets: @escaping () -> Void
    ) {
        self.metricMode = metricMode
        self.report = report
        self.categoryItems = categoryItems
        self.roomItems = roomItems
        self._selectedDimension = selectedDimension
        self.onOpenAssets = onOpenAssets
    }

    /// 【业务意图】：渲染双维主力摘要、维度分段控制器、环形分布画布与资产台账深链入口。
    /// 【边界条件】：严格保持与主估值卡同一 `metricMode` 口径。
    /// 【副作用说明】：无持久化写入副作用。
    public var body: some View {
        let spacing = theme.makeSpacing()

        let activeItems = (selectedDimension == .category) ? categoryItems : roomItems
        let totalAmount = metricMode.extractAmount(from: report)
        let slices: [BlueprintDonutSlice] = activeItems.map { item in
            BlueprintDonutSlice(
                id: item.id,
                code: item.code,
                label: item.label,
                value: Double(item.amount.minorUnits) / 100.0,
                displayValue: item.amount.formattedDisplay,
                countText: "\(item.assetCount) 件",
                shareRatio: item.shareRatio,
                tone: item.tone
            )
        }

        BlueprintCard(
            figureCode: "FIG.A6",
            title: "统计洞察 · 品类与房间分布",
            subtitle: "当前口径：\(metricMode.title) · 共 \(report.includedAssetCount) 件资产",
            badgeText: "\(activeItems.count) \(selectedDimension == .category ? "CATS" : "ROOMS")",
            badgeTone: .patina
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                BlueprintSegmentedControl(
                    options: [
                        BlueprintSegmentOption(
                            value: OverviewDistributionDimension.category,
                            code: "CAT",
                            title: "品类分布",
                            accessibilityID: "overview.distribution.category"
                        ),
                        BlueprintSegmentOption(
                            value: OverviewDistributionDimension.room,
                            code: "ROOM",
                            title: "房间分布",
                            accessibilityID: "overview.distribution.room"
                        )
                    ],
                    selection: $selectedDimension
                )

                // 主力品类与主力房间双维摘要
                HStack(spacing: spacing.xs) {
                    if let topCat = categoryItems.first {
                        MetricReadout(
                            code: "TOP-CAT",
                            label: "主力品类 · \(topCat.label)",
                            value: "\(Int((topCat.shareRatio * 100).rounded()))%",
                            accentCopper: true,
                            footnote: "\(topCat.amount.formattedDisplay) · \(topCat.assetCount) 件"
                        )
                    }
                    if let topRoom = roomItems.first {
                        MetricReadout(
                            code: "TOP-RM",
                            label: "核心空间 · \(topRoom.label)",
                            value: "\(Int((topRoom.shareRatio * 100).rounded()))%",
                            footnote: "\(topRoom.amount.formattedDisplay) · \(topRoom.assetCount) 件",
                            tone: .patina
                        )
                    }
                }

                BlueprintDonutDistributionChart(
                    slices: slices,
                    centerCode: metricMode.shortCode,
                    centerTotalDisplay: totalAmount.formattedDisplay,
                    centerSubtitle: "\(report.includedAssetCount) 件资产",
                    emptyMessage: "录入空间与资产后自动绘制品类与房间结构占比环图。"
                )
                .accessibilityIdentifier("overview.distributionDonutChart")

                TactileActionButton(
                    code: "AST",
                    title: "前往资产台账管理空间与明细",
                    systemImage: "shippingbox",
                    variant: .blueprintOutline,
                    size: .compact
                ) {
                    onOpenAssets()
                }
                .accessibilityIdentifier("overview.openAssetsFromDistributionButton")
            }
        }
    }
}
