import SwiftUI

/// 【职责说明】：总览驾驶舱核心资产估值卡（`FIG.A1`），展示总残值/重置/建议投保/TCO 多口径切换、取得成本、快照时间戳及一键定格与导出工作室深链入口。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)，仅接收只读投影与意图回调。
public struct OverviewValuationCardView: View {
    @Environment(\.hearthTheme) private var theme

    private let projection: OverviewDashboardProjection
    private let selectedMetricMode: OverviewValuationMetricMode
    private let selectedInsuranceTier: InsuranceCoverageTier
    private let onSelectMetricMode: (OverviewValuationMetricMode) -> Void
    private let onSelectInsuranceTier: (InsuranceCoverageTier) -> Void
    private let onCaptureSnapshot: () -> Void
    private let onOpenExportStudio: () -> Void

    /// 【业务意图】：构造家庭资产估值核心卡。
    /// 【边界条件】：无快照时明确展示「实时测算基线」提示而非空白时间。
    /// 【副作用说明】：交互操作通过回调透传给 ViewModel。
    public init(
        projection: OverviewDashboardProjection,
        selectedMetricMode: OverviewValuationMetricMode,
        selectedInsuranceTier: InsuranceCoverageTier,
        onSelectMetricMode: @escaping (OverviewValuationMetricMode) -> Void,
        onSelectInsuranceTier: @escaping (InsuranceCoverageTier) -> Void,
        onCaptureSnapshot: @escaping () -> Void,
        onOpenExportStudio: @escaping () -> Void
    ) {
        self.projection = projection
        self.selectedMetricMode = selectedMetricMode
        self.selectedInsuranceTier = selectedInsuranceTier
        self.onSelectMetricMode = onSelectMetricMode
        self.onSelectInsuranceTier = onSelectInsuranceTier
        self.onCaptureSnapshot = onCaptureSnapshot
        self.onOpenExportStudio = onOpenExportStudio
    }

    /// 【业务意图】：渲染家庭估值主金额读数、快照对比信息、口径切换器及快照/导出双主按钮。
    /// 【边界条件】：自适应明暗蓝图主题。
    /// 【副作用说明】：无直接持久化副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        let digest = projection.valuationDigest
        let report = digest.liveReport
        let primaryAmount = selectedMetricMode.extractAmount(from: report)

        let metricBinding = Binding<OverviewValuationMetricMode>(
            get: { selectedMetricMode },
            set: { newValue in
                onSelectMetricMode(newValue)
            }
        )

        BlueprintCard(
            figureCode: "FIG.A1",
            title: "家庭资产估值总览",
            subtitle: snapshotSubtitle(digest: digest),
            badgeText: projection.hasSampleDataLoaded ? "DEMO" : "LIVE",
            badgeTone: .copper
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                // 口径切换器（残值 / 重置 / 投保 / TCO）
                BlueprintSegmentedControl(
                    options: [
                        BlueprintSegmentOption(
                            value: OverviewValuationMetricMode.residualValue,
                            code: "NET",
                            title: "残值",
                            accessibilityID: "overview.metric.residual"
                        ),
                        BlueprintSegmentOption(
                            value: OverviewValuationMetricMode.replacementCost,
                            code: "REP",
                            title: "重置",
                            accessibilityID: "overview.metric.replacement"
                        ),
                        BlueprintSegmentOption(
                            value: OverviewValuationMetricMode.recommendedInsured,
                            code: "INS",
                            title: "投保",
                            accessibilityID: "overview.metric.insured"
                        ),
                        BlueprintSegmentOption(
                            value: OverviewValuationMetricMode.totalTCO,
                            code: "TCO",
                            title: "TCO",
                            accessibilityID: "overview.metric.tco"
                        )
                    ],
                    selection: metricBinding
                )

                // 核心主金额读数与对比读数
                HStack(alignment: .top, spacing: spacing.sm) {
                    MetricReadout(
                        code: selectedMetricMode.shortCode,
                        label: "\(selectedMetricMode.title)（\(report.baseCurrencyCode)）",
                        value: primaryAmount.formattedDisplay,
                        accentCopper: true,
                        footnote: "取得成本 \(report.totalOriginalValue.formattedDisplay)"
                    )

                    MetricReadout(
                        code: "INV-CNT",
                        label: "空间 / 资产",
                        value: "\(projection.roomCount) / \(report.includedAssetCount)",
                        unit: "件",
                        footnote: "累计折旧 \(report.totalAccumulatedDepreciation.formattedDisplay)"
                    )
                }

                // 净值保留率计量条
                BlueprintLinearGauge(
                    code: "RETENTION",
                    title: "全屋净值保留率（\(report.insuranceTier.displayName)）",
                    valueText: "\(Int((report.retentionRatio * 100).rounded()))%",
                    progress: report.retentionRatio,
                    warningThreshold: 0.35,
                    tone: .brass
                )

                // 投保档位快捷切换与最近快照涨跌标识
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: spacing.xs) {
                        ForEach(InsuranceCoverageTier.allCases) { tier in
                            BlueprintTagChip(
                                code: tier.shortCode,
                                title: tier.displayName,
                                isSelected: selectedInsuranceTier == tier
                            ) {
                                onSelectInsuranceTier(tier)
                            }
                        }
                    }
                }

                // 快照时间与预警提示条
                HStack(spacing: spacing.xs) {
                    if let delta = digest.residualChangeSinceLastSnapshot {
                        let sign = delta.minorUnits > 0 ? "+" : ""
                        TechnicalBadge(
                            "较上期残值 \(sign)\(delta.formattedDisplay)",
                            tone: delta.minorUnits >= 0 ? .patina : .brass,
                            showsDot: true
                        )
                    } else {
                        TechnicalBadge("尚未定格快照", tone: .neutral, isDashed: true)
                    }

                    Spacer()

                    if digest.unpricedAssetCount > 0 {
                        Text("\(digest.unpricedAssetCount) 件未填原价")
                            .font(typo.microStamp)
                            .foregroundStyle(colors.mutedInk)
                    }
                }

                // 操作区：定格快照 + 直达导出工作室
                HStack(spacing: spacing.xs) {
                    TactileActionButton(
                        code: "SNAP",
                        title: "定格估值快照",
                        systemImage: "camera.metering.spot",
                        variant: .blueprintOutline,
                        size: .compact
                    ) {
                        onCaptureSnapshot()
                    }
                    .accessibilityIdentifier("overview.captureSnapshotButton")

                    TactileActionButton(
                        code: "EXP",
                        title: "导出报表工作室",
                        systemImage: "square.and.arrow.up",
                        variant: .primaryCopper,
                        size: .compact
                    ) {
                        onOpenExportStudio()
                    }
                    .accessibilityIdentifier("overview.openExportStudioButton")
                }
            }
        }
    }

    private func snapshotSubtitle(digest: HouseholdValuationOverviewDigest) -> String {
        if let latest = digest.latestSnapshot {
            return "最近快照 \(formatTimestamp(latest.capturedAt)) · \(latest.reportCode)"
        }
        return "实时推算口径 · 尚无快照存档"
    }

    private func formatTimestamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "MM-dd HH:mm"
        return f.string(from: date)
    }
}
