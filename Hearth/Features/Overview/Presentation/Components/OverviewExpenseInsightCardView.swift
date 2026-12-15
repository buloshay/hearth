import SwiftUI

/// 【职责说明】：总览统计洞察 · 家庭支出分析卡片（`FIG.A5`），汇总购入支出、维保耗材与维修费用，支持按时间、品类与房间维度及时间范围切换。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 设计系统堆叠柱图消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct OverviewExpenseInsightCardView: View {
    @Environment(\.hearthTheme) private var theme

    private let analysis: OverviewExpenseAnalysis
    private let selectedRange: OverviewExpenseTimeRange
    @Binding private var selectedGrouping: OverviewExpenseGrouping
    private let onSelectRange: (OverviewExpenseTimeRange) -> Void

    /// 【业务意图】：构造支出分析洞察卡片。
    /// 【边界条件】：无支出记录时展示清晰空态引导。
    /// 【副作用说明】：维度切换修改 `selectedGrouping` 绑定；时间窗切换通过 `onSelectRange` 回调触发重算。
    public init(
        analysis: OverviewExpenseAnalysis,
        selectedRange: OverviewExpenseTimeRange,
        selectedGrouping: Binding<OverviewExpenseGrouping>,
        onSelectRange: @escaping (OverviewExpenseTimeRange) -> Void
    ) {
        self.analysis = analysis
        self.selectedRange = selectedRange
        self._selectedGrouping = selectedGrouping
        self.onSelectRange = onSelectRange
    }

    /// 【业务意图】：渲染支出三元汇总读数、时间窗/分组维度切换器与设计系统 `BlueprintStackedBarChart`。
    /// 【边界条件】：自适应亮暗蓝图主题。
    /// 【副作用说明】：无持久化写入副作用。
    public var body: some View {
        let spacing = theme.makeSpacing()
        let activeBuckets = analysis.buckets(for: selectedGrouping)
        let groups: [BlueprintBarGroup] = activeBuckets.map { bucket in
            BlueprintBarGroup(
                id: bucket.id,
                code: bucket.code,
                label: bucket.label,
                segments: [
                    BlueprintBarSegment(
                        id: "\(bucket.id).buy",
                        code: "BUY",
                        label: "购入",
                        value: Double(bucket.purchaseSpend.minorUnits) / 100.0,
                        displayValue: bucket.purchaseSpend.formattedDisplay,
                        tone: .copper
                    ),
                    BlueprintBarSegment(
                        id: "\(bucket.id).mnt",
                        code: "MNT",
                        label: "维保耗材",
                        value: Double(bucket.maintenanceSpend.minorUnits) / 100.0,
                        displayValue: bucket.maintenanceSpend.formattedDisplay,
                        tone: .brass
                    ),
                    BlueprintBarSegment(
                        id: "\(bucket.id).rpr",
                        code: "RPR",
                        label: "维修费用",
                        value: Double(bucket.repairSpend.minorUnits) / 100.0,
                        displayValue: bucket.repairSpend.formattedDisplay,
                        tone: .alert
                    )
                ],
                totalValue: Double(bucket.totalSpend.minorUnits) / 100.0,
                totalDisplay: bucket.totalSpend.formattedDisplay
            )
        }

        BlueprintCard(
            figureCode: "FIG.A5",
            title: "统计洞察 · 家庭支出分析",
            subtitle: "购入成本 + 维保耗材 + 售后维修（\(analysis.baseCurrencyCode)）",
            badgeText: analysis.grandTotalSpend.formattedDisplay,
            badgeTone: .brass
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                // 分组维度切换（按时间 / 按品类 / 按房间）
                BlueprintSegmentedControl(
                    options: [
                        BlueprintSegmentOption(
                            value: OverviewExpenseGrouping.byTime,
                            code: "TIME",
                            title: "按时间",
                            accessibilityID: "overview.expenseGroup.time"
                        ),
                        BlueprintSegmentOption(
                            value: OverviewExpenseGrouping.byCategory,
                            code: "CAT",
                            title: "按品类",
                            accessibilityID: "overview.expenseGroup.category"
                        ),
                        BlueprintSegmentOption(
                            value: OverviewExpenseGrouping.byRoom,
                            code: "ROOM",
                            title: "按房间",
                            accessibilityID: "overview.expenseGroup.room"
                        )
                    ],
                    selection: $selectedGrouping
                )

                // 时间窗芯片
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: spacing.xs) {
                        ForEach(OverviewExpenseTimeRange.allCases) { range in
                            BlueprintTagChip(
                                code: range.shortCode,
                                title: range.title,
                                isSelected: selectedRange == range
                            ) {
                                onSelectRange(range)
                            }
                            .accessibilityIdentifier("overview.expenseRange.\(range.rawValue)")
                        }
                    }
                }

                // 三项分项支出读数卡
                HStack(spacing: spacing.xs) {
                    MetricReadout(
                        code: "BUY",
                        label: "购入支出",
                        value: analysis.totalPurchaseSpend.formattedDisplay,
                        accentCopper: true
                    )
                    MetricReadout(
                        code: "MNT",
                        label: "维保耗材",
                        value: analysis.totalMaintenanceSpend.formattedDisplay,
                        tone: .brass
                    )
                    MetricReadout(
                        code: "RPR",
                        label: "维修费用",
                        value: analysis.totalRepairSpend.formattedDisplay,
                        tone: analysis.totalRepairSpend.minorUnits > 0 ? .alert : .patina
                    )
                }

                BlueprintStackedBarChart(
                    groups: groups,
                    style: selectedGrouping == .byTime ? .verticalStacked : .horizontalStacked,
                    chartHeight: 162
                )
                .accessibilityIdentifier("overview.expenseStackedChart")
            }
        }
    }
}
