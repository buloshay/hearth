import SwiftUI

/// 【职责说明】：总览统计洞察 · 估值趋势图卡片（`FIG.A4`），采用设计系统 `BlueprintAreaTrendChart` 渲染快照时间序列与缺失回退基线。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 设计系统图表消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct OverviewTrendInsightCardView: View {
    @Environment(\.hearthTheme) private var theme

    private let digest: HouseholdValuationOverviewDigest
    private let fallbackMode: OverviewSnapshotFallbackMode
    private let selectedRange: ValuationTrendRange
    private let onSelectRange: (ValuationTrendRange) -> Void
    private let onCaptureSnapshot: () -> Void

    /// 【业务意图】：构造估值趋势统计洞察卡。
    /// 【边界条件】：无快照与单点快照时均优雅展示回退提示并允许就地定格快照。
    /// 【副作用说明】：切换时间范围或定格快照由外部回调执行。
    public init(
        digest: HouseholdValuationOverviewDigest,
        fallbackMode: OverviewSnapshotFallbackMode,
        selectedRange: ValuationTrendRange,
        onSelectRange: @escaping (ValuationTrendRange) -> Void,
        onCaptureSnapshot: @escaping () -> Void
    ) {
        self.digest = digest
        self.fallbackMode = fallbackMode
        self.selectedRange = selectedRange
        self.onSelectRange = onSelectRange
        self.onCaptureSnapshot = onCaptureSnapshot
    }

    /// 【业务意图】：渲染时间范围芯片、涨跌幅印章与自绘 `Canvas` 折线面积图。
    /// 【边界条件】：严禁在视图内自行重算折旧，仅投影 `trendSummary.points`。
    /// 【副作用说明】：无直接持久化副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        let trend = digest.trendSummary
        let chartPoints: [BlueprintAreaSeriesPoint] = trend.points.map { pt in
            BlueprintAreaSeriesPoint(
                id: pt.id.uuidString,
                xLabel: formatShortDate(pt.capturedAt),
                primaryValue: Double(pt.totalResidual.minorUnits) / 100.0,
                secondaryValue: Double(pt.totalReplacement.minorUnits) / 100.0,
                displayPrimary: pt.totalResidual.formattedDisplay,
                displaySecondary: pt.totalReplacement.formattedDisplay,
                detailLabel: formatDetailTimestamp(pt.capturedAt)
            )
        }

        let badgeTuple = resolveBadge(trend: trend)

        BlueprintCard(
            figureCode: "FIG.A4",
            title: "统计洞察 · 家庭资产估值趋势",
            subtitle: "按估值快照时间序列追踪残值与重置成本走势",
            badgeText: badgeTuple.text,
            badgeTone: badgeTuple.tone
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: spacing.xs) {
                        ForEach(ValuationTrendRange.allCases) { range in
                            BlueprintTagChip(
                                code: range.shortCode,
                                title: range.title,
                                isSelected: selectedRange == range
                            ) {
                                onSelectRange(range)
                            }
                            .accessibilityIdentifier("overview.trendRange.\(range.rawValue)")
                        }
                    }
                }

                BlueprintAreaTrendChart(
                    points: chartPoints,
                    primaryTitle: "当前残值",
                    secondaryTitle: "重置成本",
                    primaryTone: .copper,
                    secondaryTone: .patina,
                    fallbackBaselineDisplay: digest.liveReport.totalResidualValue.formattedDisplay,
                    fallbackBaselineNote: "暂无该区间历史快照，点击上方「定格估值快照」或下方按钮记录首份趋势锚点。",
                    chartHeight: 158
                )
                .accessibilityIdentifier("overview.trendChartCanvas")

                if case .liveBaselineFallback = fallbackMode {
                    HStack(spacing: spacing.xs) {
                        Text("提示：定格 2 个及以上快照后将自动绘制折线走势与区间涨跌幅。")
                            .font(typo.captionText)
                            .foregroundStyle(colors.mutedInk)
                        Spacer()
                        TactileActionButton(
                            code: "SNAP",
                            title: "立即定格",
                            systemImage: "camera.metering.spot",
                            variant: .blueprintOutline,
                            size: .compact
                        ) {
                            onCaptureSnapshot()
                        }
                        .frame(width: 110)
                    }
                } else if case .singleSnapshotWithLiveBaseline = fallbackMode {
                    Text("已定格 1 份快照基线，当前实时残值为 \(digest.liveReport.totalResidualValue.formattedDisplay)；再次定格即可对比波动曲线。")
                        .font(typo.captionText)
                        .foregroundStyle(colors.mutedInk)
                }
            }
        }
    }

    private func resolveBadge(trend: ValuationTrendSummary) -> (text: String, tone: TechnicalBadge.Tone) {
        if trend.points.count < 2 {
            return ("\(trend.points.count) PTS", .neutral)
        }
        let currency = trend.latestSnapshot?.baseCurrencyCode ?? "CNY"
        let delta = MonetaryAmount(minorUnits: trend.residualDeltaMinorUnits, currencyCode: currency)
        let prefix = trend.residualDeltaMinorUnits > 0 ? "+" : ""
        let ratio = trend.residualDeltaRatio.map { String(format: " %+.1f%%", $0 * 100.0) } ?? ""
        return ("\(prefix)\(delta.formattedDisplay)\(ratio)", trend.residualDeltaMinorUnits >= 0 ? .patina : .copper)
    }

    private func formatShortDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "MM-dd"
        return f.string(from: date)
    }

    private func formatDetailTimestamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: date)
    }
}
