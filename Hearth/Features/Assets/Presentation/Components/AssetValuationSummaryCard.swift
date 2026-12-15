import SwiftUI

/// 【职责说明】：资产台账顶部估值汇总蓝图卡片，展示当前筛选范围内的购置原值、实时折旧残值、累计折旧差额与净值保留率刻度条。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct AssetValuationSummaryCard: View {
    @Environment(\.hearthTheme) private var theme

    private let summary: HouseholdAssetValuationSummary
    private let hasNarrowingFilters: Bool
    private let recommendedInsuredTotal: MonetaryAmount?
    private let onOpenValuationExport: (() -> Void)?
    private let onQuickExportCSV: (() -> Void)?

    /// 【业务意图】：注入领域估值汇总结果及可选导出回调构造资产估值仪表卡片。
    /// 【边界条件】：全零金额时保持稳定读数显示；导出回调缺省时不渲染底部操作条以保持既有布局兼容。
    /// 【副作用说明】：纯只读视图渲染。
    public init(
        summary: HouseholdAssetValuationSummary,
        hasNarrowingFilters: Bool,
        recommendedInsuredTotal: MonetaryAmount? = nil,
        onOpenValuationExport: (() -> Void)? = nil,
        onQuickExportCSV: (() -> Void)? = nil
    ) {
        self.summary = summary
        self.hasNarrowingFilters = hasNarrowingFilters
        self.recommendedInsuredTotal = recommendedInsuredTotal
        self.onOpenValuationExport = onOpenValuationExport
        self.onQuickExportCSV = onQuickExportCSV
    }

    /// 【业务意图】：渲染原值/残值双列读数、累计折旧/建议保额副注、净值保留率线性仪表及紧凑导出操作条。
    /// 【边界条件】：自适应小屏数字缩放防截断，紧凑排布确保不挤压下方首屏房间资产列表。
    /// 【副作用说明】：点击导出按钮触发对应回调。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let insuredText = recommendedInsuredTotal.map { " · 建议保额 \($0.formattedDisplay)" } ?? ""

        BlueprintCard(
            figureCode: "FIG.B1",
            title: hasNarrowingFilters ? "当前筛选估值口径" : "全屋资产估值总览",
            subtitle: "折旧 \(summary.totalDepreciated.formattedDisplay) · \(summary.activeAssetCount) 件活跃\(insuredText)",
            badgeText: "\(summary.totalAssetCount) ITEMS",
            badgeTone: .brass
        ) {
            VStack(spacing: spacing.sm) {
                HStack(spacing: spacing.sm) {
                    MetricReadout(
                        code: "ORG",
                        label: "购置原值总计",
                        value: summary.totalOriginal.formattedDisplay
                    )
                    MetricReadout(
                        code: "NET",
                        label: "实时折旧残值",
                        value: summary.totalResidual.formattedDisplay,
                        accentCopper: true
                    )
                }

                BlueprintLinearGauge(
                    code: "RET",
                    title: "资产净值保留比率",
                    valueText: "\(Int((summary.retentionRatio * 100).rounded()))%",
                    progress: summary.retentionRatio,
                    tone: summary.retentionRatio >= 0.5 ? .patina : .brass
                )

                if onOpenValuationExport != nil || onQuickExportCSV != nil {
                    HStack(spacing: spacing.xs) {
                        if let onOpenValuationExport {
                            TactileActionButton(
                                code: "EXP",
                                title: "清单与保险报告",
                                systemImage: "doc.richtext",
                                variant: .primaryCopper,
                                size: .compact
                            ) {
                                onOpenValuationExport()
                            }
                            .accessibilityIdentifier("assets.openValuationExportButton")
                        }

                        if let onQuickExportCSV {
                            TactileActionButton(
                                code: "CSV",
                                title: "资产清单 CSV",
                                systemImage: "tablecells",
                                variant: .blueprintOutline,
                                size: .compact
                            ) {
                                onQuickExportCSV()
                            }
                            .accessibilityIdentifier("assets.quickExportCSVButton")
                        }
                    }
                }

                if summary.archivedAssetCount > 0 {
                    HStack {
                        Image(systemName: HearthSymbolCatalog.Action.archive)
                            .font(.system(size: 11, weight: .semibold))
                        Text("当前结果包含 \(summary.archivedAssetCount) 件已归档资产")
                            .font(typo.microStamp)
                        Spacer()
                    }
                    .foregroundStyle(colors.mutedInk)
                }
            }
        }
    }
}
