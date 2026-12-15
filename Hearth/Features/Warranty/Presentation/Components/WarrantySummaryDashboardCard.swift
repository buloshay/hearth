import SwiftUI

/// 【职责说明】：全家庭保修健康度总览仪表盘卡，呈现保修健康度圆环、有效在保/临期/无保修件数、总保障价值与累计报修维修支出。
/// 【设计模式】：展示组件模式 (Presentational Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct WarrantySummaryDashboardCard: View {
    @Environment(\.hearthTheme) private var theme

    private let summary: WarrantyMetricsSummary

    /// 【业务意图】：构造保修健康度总览仪表卡片。
    /// 【边界条件】：指标来源于 `WarrantyQueryEngine.summarizeMetrics`。
    /// 【副作用说明】：无副作用。
    public init(summary: WarrantyMetricsSummary) {
        self.summary = summary
    }

    /// 【业务意图】：渲染全屋保修健康度环形仪表、总保障价值与五态数量读数矩阵。
    /// 【边界条件】：适配明暗模式主题令牌。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let spacing = theme.makeSpacing()

        BlueprintCard(
            figureCode: "WRT-SLA",
            title: "全家庭保修健康度总览",
            badgeText: summary.expiringSoonCount > 0 ? "\(summary.expiringSoonCount) EXPIRING" : "HEALTHY",
            badgeTone: summary.expiringSoonCount > 0 ? .brass : (summary.healthScore >= 0.7 ? .patina : .copper)
        ) {
            VStack(alignment: .leading, spacing: spacing.md) {
                HStack(spacing: spacing.md) {
                    BlueprintProgressRing(
                        progress: summary.healthScore,
                        code: "HLT",
                        valueText: "\(Int((summary.healthScore * 100).rounded()))%",
                        label: "保修健康度",
                        tone: summary.healthScore >= 0.75 ? .patina : (summary.healthScore >= 0.5 ? .brass : .alert),
                        diameter: 104
                    )

                    VStack(spacing: spacing.xs) {
                        MetricReadout(
                            code: "INSURED",
                            label: "总保障资产价值",
                            value: summary.totalCoveredValue.formattedDisplay,
                            accentCopper: true,
                            footnote: summary.expiringSoonValue.minorUnits > 0
                                ? "临期资产 \(summary.expiringSoonValue.formattedDisplay)"
                                : "覆盖 \(summary.coveredCount) 份有效保单"
                        )

                        HStack(spacing: spacing.xs) {
                            MetricReadout(
                                code: "ACT",
                                label: "在保/延保",
                                value: String(format: "%02d", summary.activeCount + summary.extendedCount),
                                tone: .patina
                            )
                            MetricReadout(
                                code: "30D",
                                label: "临期预警",
                                value: String(format: "%02d", summary.expiringSoonCount),
                                tone: summary.expiringSoonCount > 0 ? .brass : .patina
                            )
                        }
                    }
                }

                HStack(spacing: spacing.xs) {
                    MetricReadout(
                        code: "EXP",
                        label: "已过期",
                        value: String(format: "%02d", summary.expiredCount),
                        tone: summary.expiredCount > 0 ? .alert : .patina
                    )
                    MetricReadout(
                        code: "NONE",
                        label: "无保修",
                        value: String(format: "%02d", summary.noWarrantyCount),
                        tone: summary.noWarrantyCount > 0 ? .brass : .patina
                    )
                    MetricReadout(
                        code: "REPAIR",
                        label: "报修 \(summary.totalClaimsCount) 次",
                        value: summary.totalClaimSpend.formattedDisplay,
                        tone: summary.totalClaimSpend.minorUnits > 0 ? .copper : .patina
                    )
                }

                BlueprintLinearGauge(
                    code: "VALID",
                    title: "保单有效在保率 \(summary.coveredCount)/\(summary.totalCount) 份（无保修待补登 \(summary.noWarrantyCount) 项）",
                    valueText: "\(Int((summary.coverageRatio * 100).rounded()))%",
                    progress: summary.coverageRatio,
                    warningThreshold: 0.4,
                    tone: summary.coverageRatio >= 0.7 ? .patina : .brass
                )
            }
        }
    }
}
