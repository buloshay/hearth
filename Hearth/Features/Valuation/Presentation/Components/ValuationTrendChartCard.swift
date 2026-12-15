import SwiftUI

/// 【职责说明】：纯 SwiftUI `Canvas` 绘制的工业蓝图估值历史走势图与快照记录卡片，支持时间窗切换、一键定格快照与删除管理。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 自定义矢量画布。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct ValuationTrendChartCard: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let snapshots: [ValuationSnapshotEntity]
    private let trendSummary: ValuationTrendSummary?
    @Binding private var selectedRange: ValuationTrendRange
    private let onCaptureSnapshot: () -> Void
    private let onDeleteSnapshot: (ValuationSnapshotEntity) -> Void

    /// 【业务意图】：构造估值快照历史趋势卡片。
    /// 【边界条件】：无快照时展示引导定格首份快照的空态。
    /// 【副作用说明】：按钮点击触发父级快照命令调度。
    public init(
        snapshots: [ValuationSnapshotEntity],
        trendSummary: ValuationTrendSummary?,
        selectedRange: Binding<ValuationTrendRange>,
        onCaptureSnapshot: @escaping () -> Void,
        onDeleteSnapshot: @escaping (ValuationSnapshotEntity) -> Void
    ) {
        self.snapshots = snapshots
        self.trendSummary = trendSummary
        self._selectedRange = selectedRange
        self.onCaptureSnapshot = onCaptureSnapshot
        self.onDeleteSnapshot = onDeleteSnapshot
    }

    /// 【业务意图】：渲染趋势折线图画布、时间窗芯片、残值净变动徽章及快照时间轴列表。
    /// 【边界条件】：单点快照以居中锚点渲染而不除零；多点快照自动缩放纵轴区间。
    /// 【副作用说明】：无直接持久化副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let points = trendSummary?.points ?? []

        BlueprintCard(
            figureCode: "TREND-01",
            title: "资产估值历史快照与趋势",
            subtitle: "按时间戳留档全屋残值与重置走势（支持第 8 步总览同步消费）",
            badgeText: "\(snapshots.count) SNAPS",
            badgeTone: snapshots.isEmpty ? .neutral : .patina
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                HStack(spacing: spacing.xs) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: spacing.xs) {
                            ForEach(ValuationTrendRange.allCases) { range in
                                BlueprintTagChip(
                                    code: range.shortCode,
                                    title: range.title,
                                    isSelected: selectedRange == range
                                ) {
                                    selectedRange = range
                                }
                            }
                        }
                    }

                    TactileActionButton(
                        code: "SNAP",
                        title: "定格快照",
                        systemImage: "camera.metering.spot",
                        variant: .primaryCopper,
                        size: .compact
                    ) {
                        onCaptureSnapshot()
                    }
                    .frame(minWidth: 118, idealWidth: 124)
                    .accessibilityIdentifier("valuation.captureSnapshotButton")
                }

                if points.isEmpty {
                    HStack(spacing: spacing.sm) {
                        Image(systemName: "waveform.path.ecg.rectangle")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(colors.hearthCopper)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("尚未定格估值历史快照")
                                .font(typo.cardTitle)
                                .foregroundStyle(colors.blueprintInk)
                            Text("点击右侧「定格快照」，将此刻全屋残值、重置成本与建议投保额落盘存档。")
                                .font(typo.captionText)
                                .foregroundStyle(colors.mutedInk)
                        }
                    }
                    .padding(spacing.sm)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(colors.draftingCanvas)
                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                            .strokeBorder(colors.hairlineBorder, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    )
                } else {
                    if let summary = trendSummary {
                        trendHeaderBadges(summary: summary, colors: colors, typo: typo, spacing: spacing)
                    }

                    trendCanvas(points: points, colors: colors, spacing: spacing)
                        .frame(height: 128)
                        .accessibilityIdentifier("valuation.trendCanvas")

                    // 图例说明
                    HStack(spacing: spacing.md) {
                        HStack(spacing: 4) {
                            Circle().fill(colors.hearthCopper).frame(width: 7, height: 7)
                            Text("当前残值")
                                .font(typo.microStamp)
                                .foregroundStyle(colors.mutedInk)
                        }
                        HStack(spacing: 4) {
                            Circle().fill(colors.patinaGreen).frame(width: 7, height: 7)
                            Text("重置成本")
                                .font(typo.microStamp)
                                .foregroundStyle(colors.mutedInk)
                        }
                        Spacer()
                        Text("共 \(points.count) 个节点")
                            .font(typo.microStamp)
                            .foregroundStyle(colors.mutedInk)
                    }

                    // 最近 4 条快照列表
                    VStack(spacing: 0) {
                        ForEach(Array(snapshots.prefix(4).enumerated()), id: \.element.id) { idx, snap in
                            HStack(spacing: spacing.xs) {
                                Text(String(format: "S%02d", idx + 1))
                                    .font(typo.microStamp)
                                    .foregroundStyle(colors.hearthCopper)
                                    .frame(width: 28, alignment: .leading)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(formatTimestamp(snap.capturedAt)) · \(snap.includedAssetCount) 件")
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundStyle(colors.blueprintInk)
                                    Text("残值 \(snap.totalResidualValue.formattedDisplay) · 投保 \(snap.recommendedInsuredTotal.formattedDisplay)")
                                        .font(typo.captionText)
                                        .foregroundStyle(colors.mutedInk)
                                        .lineLimit(1)
                                }

                                Spacer()

                                Button {
                                    sensory.emit(.warning)
                                    onDeleteSnapshot(snap)
                                } label: {
                                    Image(systemName: HearthSymbolCatalog.Action.clear)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(colors.mutedInk)
                                        .frame(width: 30, height: 30)
                                        .background(colors.vellumSurface)
                                        .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
                                }
                                .buttonStyle(MechanicalPressButtonStyle())
                                .accessibilityIdentifier("valuation.deleteSnapshot.\(idx)")
                                .accessibilityLabel("删除该估值快照")
                            }
                            .padding(.vertical, 6)
                            .overlay(alignment: .bottom) {
                                if idx < min(snapshots.count, 4) - 1 {
                                    Rectangle()
                                        .fill(colors.hairlineBorder)
                                        .frame(height: spacing.hairlineWidth)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func trendHeaderBadges(
        summary: ValuationTrendSummary,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let baseCurrency = summary.latestSnapshot?.baseCurrencyCode ?? "CNY"
        let deltaAmount = MonetaryAmount(minorUnits: summary.residualDeltaMinorUnits, currencyCode: baseCurrency)
        let prefix = summary.residualDeltaMinorUnits > 0 ? "+" : ""
        let ratioText: String = {
            guard let r = summary.residualDeltaRatio else { return "" }
            return String(format: " (%+.1f%%)", r * 100.0)
        }()

        return HStack(spacing: spacing.xs) {
            TechnicalBadge(
                "残值变动 \(prefix)\(deltaAmount.formattedDisplay)\(ratioText)",
                tone: summary.residualDeltaMinorUnits >= 0 ? .patina : .copper,
                showsDot: true
            )
            Spacer()
            if let latest = summary.latestSnapshot {
                Text("最新 \(formatShortDate(latest.capturedAt))")
                    .font(typo.microStamp)
                    .foregroundStyle(colors.mutedInk)
            }
        }
    }

    private func trendCanvas(
        points: [ValuationTrendPoint],
        colors: BlueprintColorTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        Canvas { ctx, size in
            let padX: CGFloat = 12
            let padY: CGFloat = 14
            let plotW = max(1, size.width - padX * 2)
            let plotH = max(1, size.height - padY * 2)

            // 蓝图水平网格参考线
            for step in 0...3 {
                let y = padY + plotH * CGFloat(step) / 3.0
                var gridPath = Path()
                gridPath.move(to: CGPoint(x: padX, y: y))
                gridPath.addLine(to: CGPoint(x: size.width - padX, y: y))
                ctx.stroke(gridPath, with: .color(colors.blueprintInk.opacity(0.10)), lineWidth: 0.7)
            }

            let allValues = points.flatMap { [Double($0.totalResidual.minorUnits), Double($0.totalReplacement.minorUnits)] }
            let minVal = allValues.min() ?? 0
            let maxVal = max(allValues.max() ?? 1, minVal + 1)
            let span = max(1.0, maxVal - minVal)

            func pointPosition(index: Int, value: Double) -> CGPoint {
                let x: CGFloat
                if points.count == 1 {
                    x = padX + plotW * 0.5
                } else {
                    x = padX + plotW * CGFloat(index) / CGFloat(points.count - 1)
                }
                let normalizedY = (value - minVal) / span
                let y = padY + plotH * (1.0 - CGFloat(normalizedY))
                return CGPoint(x: x, y: y)
            }

            // 重置成本虚线
            if points.count >= 2 {
                var repPath = Path()
                for (i, pt) in points.enumerated() {
                    let cgPt = pointPosition(index: i, value: Double(pt.totalReplacement.minorUnits))
                    if i == 0 { repPath.move(to: cgPt) } else { repPath.addLine(to: cgPt) }
                }
                ctx.stroke(
                    repPath,
                    with: .color(colors.patinaGreen),
                    style: StrokeStyle(lineWidth: 1.6, dash: [4, 3])
                )
            }

            // 残值实线
            if points.count >= 2 {
                var resPath = Path()
                for (i, pt) in points.enumerated() {
                    let cgPt = pointPosition(index: i, value: Double(pt.totalResidual.minorUnits))
                    if i == 0 { resPath.move(to: cgPt) } else { resPath.addLine(to: cgPt) }
                }
                ctx.stroke(resPath, with: .color(colors.hearthCopper), lineWidth: 2.2)
            }

            // 节点圆点
            for (i, pt) in points.enumerated() {
                let repPt = pointPosition(index: i, value: Double(pt.totalReplacement.minorUnits))
                ctx.fill(
                    Path(ellipseIn: CGRect(x: repPt.x - 3, y: repPt.y - 3, width: 6, height: 6)),
                    with: .color(colors.patinaGreen)
                )
                let resPt = pointPosition(index: i, value: Double(pt.totalResidual.minorUnits))
                ctx.fill(
                    Path(ellipseIn: CGRect(x: resPt.x - 3.5, y: resPt.y - 3.5, width: 7, height: 7)),
                    with: .color(colors.hearthCopper)
                )
            }
        }
        .background(colors.draftingCanvas)
        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
        )
    }

    private func formatTimestamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "MM-dd HH:mm"
        return f.string(from: date)
    }

    private func formatShortDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}
