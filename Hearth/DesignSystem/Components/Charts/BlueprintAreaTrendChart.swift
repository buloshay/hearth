import SwiftUI

/// 【职责说明】：纯自建 `Canvas` 折线与面积渐变趋势图组件，支持主/次双曲线对比、点击坐标巡检与无快照基线回退视图。
/// 【设计模式】：复合视图组件模式 (Composite Component) + Canvas 矢量制图。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，零第三方图表依赖。
public struct BlueprintAreaTrendChart: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let points: [BlueprintAreaSeriesPoint]
    private let primaryTitle: String
    private let secondaryTitle: String?
    private let primaryTone: BlueprintChartTone
    private let secondaryTone: BlueprintChartTone
    private let fallbackBaselineDisplay: String?
    private let fallbackBaselineNote: String?
    private let chartHeight: CGFloat

    @State private var inspectedIndex: Int?

    /// 【业务意图】：构造纯 SwiftUI `Canvas` 折线/面积趋势图。
    /// 【边界条件】：
    /// - `points` 为空时若提供 `fallbackBaselineDisplay`，绘制居中实时基线虚线与说明标签；
    /// - `points.count == 1` 时水平居中渲染单点锚环而不除零；
    /// - 最大最小值相等时自动增加上下留白区间。
    /// 【副作用说明】：点击图表定位巡检节点时触发 `.dialStep` 感官反馈。
    public init(
        points: [BlueprintAreaSeriesPoint],
        primaryTitle: String,
        secondaryTitle: String? = nil,
        primaryTone: BlueprintChartTone = .copper,
        secondaryTone: BlueprintChartTone = .patina,
        fallbackBaselineDisplay: String? = nil,
        fallbackBaselineNote: String? = nil,
        chartHeight: CGFloat = 156
    ) {
        self.points = points
        self.primaryTitle = primaryTitle
        self.secondaryTitle = secondaryTitle
        self.primaryTone = primaryTone
        self.secondaryTone = secondaryTone
        self.fallbackBaselineDisplay = fallbackBaselineDisplay
        self.fallbackBaselineNote = fallbackBaselineNote
        self.chartHeight = max(112, chartHeight)
    }

    /// 【业务意图】：渲染巡检读数头、矢量 `Canvas` 面积折线画布、X 轴标尺与双线图例。
    /// 【边界条件】：自适应亮暗蓝图主题。
    /// 【副作用说明】：点击切换 `inspectedIndex`。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let primaryColor = primaryTone.resolveColor(in: colors)
        let secondaryColor = secondaryTone.resolveColor(in: colors)

        VStack(alignment: .leading, spacing: spacing.xs) {
            if points.isEmpty {
                emptyOrBaselineCanvas(
                    colors: colors,
                    typo: typo,
                    spacing: spacing,
                    primaryColor: primaryColor
                )
            } else {
                let activeIdx = resolvedActiveIndex
                let activePoint = activeIdx.flatMap { idx in
                    points.indices.contains(idx) ? points[idx] : nil
                }

                // 顶部巡检读数条
                HStack(spacing: spacing.xs) {
                    if let activePoint {
                        TechnicalBadge(
                            activePoint.detailLabel ?? activePoint.xLabel,
                            tone: .copper,
                            showsDot: true
                        )
                        Text(activePoint.displayPrimary)
                            .font(typo.monoBody)
                            .fontWeight(.bold)
                            .foregroundStyle(colors.blueprintInk)
                            .monospacedDigit()
                        if let secDisplay = activePoint.displaySecondary, !secDisplay.isEmpty {
                            Text("/ \(secDisplay)")
                                .font(typo.captionText)
                                .foregroundStyle(colors.mutedInk)
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                    Text(inspectedIndex == nil ? "点按曲线巡检" : "再点复归最新")
                        .font(typo.microStamp)
                        .foregroundStyle(inspectedIndex == nil ? colors.mutedInk : colors.hearthCopper)
                }

                GeometryReader { proxy in
                    let insets = EdgeInsets(top: 14, leading: 12, bottom: 16, trailing: 12)
                    let bounds = computeScaleBounds()

                    Canvas { context, size in
                        let plotW = max(1, size.width - insets.leading - insets.trailing)
                        let plotH = max(1, size.height - insets.top - insets.bottom)

                        // 1. 工程水平虚线参考网格（4 档）
                        for step in 0...3 {
                            let y = insets.top + plotH * CGFloat(step) / 3.0
                            var grid = Path()
                            grid.move(to: CGPoint(x: insets.leading, y: y))
                            grid.addLine(to: CGPoint(x: size.width - insets.trailing, y: y))
                            context.stroke(
                                grid,
                                with: .color(colors.blueprintInk.opacity(0.11)),
                                style: StrokeStyle(lineWidth: 0.75, dash: [3, 3])
                            )
                        }

                        // 2. 右上角/右下角刻度极值水印
                        let topText = Text(bounds.maxLabel)
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(colors.mutedInk.opacity(0.78))
                        context.draw(topText, at: CGPoint(x: size.width - insets.trailing - 2, y: insets.top - 6), anchor: .trailing)

                        let bottomText = Text(bounds.minLabel)
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(colors.mutedInk.opacity(0.78))
                        context.draw(bottomText, at: CGPoint(x: size.width - insets.trailing - 2, y: size.height - insets.bottom + 8), anchor: .trailing)

                        func xPos(for index: Int) -> CGFloat {
                            if points.count == 1 {
                                return insets.leading + plotW * 0.5
                            }
                            return insets.leading + plotW * CGFloat(index) / CGFloat(points.count - 1)
                        }

                        func yPos(for value: Double) -> CGFloat {
                            let norm = (value - bounds.minValue) / bounds.span
                            return insets.top + plotH * (1.0 - CGFloat(min(max(0, norm), 1)))
                        }

                        // 3. 主曲线面积渐变填充
                        if points.count >= 2 {
                            var areaPath = Path()
                            let baseY = insets.top + plotH
                            for (idx, pt) in points.enumerated() {
                                let cgPt = CGPoint(x: xPos(for: idx), y: yPos(for: pt.primaryValue))
                                if idx == 0 {
                                    areaPath.move(to: CGPoint(x: cgPt.x, y: baseY))
                                    areaPath.addLine(to: cgPt)
                                } else {
                                    areaPath.addLine(to: cgPt)
                                }
                            }
                            let lastX = xPos(for: points.count - 1)
                            areaPath.addLine(to: CGPoint(x: lastX, y: baseY))
                            areaPath.closeSubpath()

                            context.fill(
                                areaPath,
                                with: .linearGradient(
                                    Gradient(colors: [
                                        primaryColor.opacity(0.26),
                                        primaryColor.opacity(0.03)
                                    ]),
                                    startPoint: CGPoint(x: 0, y: insets.top),
                                    endPoint: CGPoint(x: 0, y: baseY)
                                )
                            )
                        }

                        // 4. 次对比虚线（如重置成本）
                        let secondaryEntries = points.enumerated().compactMap { idx, pt -> (Int, Double)? in
                            guard let val = pt.secondaryValue else { return nil }
                            return (idx, val)
                        }
                        if secondaryEntries.count >= 2 {
                            var secPath = Path()
                            for (offset, item) in secondaryEntries.enumerated() {
                                let cgPt = CGPoint(x: xPos(for: item.0), y: yPos(for: item.1))
                                if offset == 0 { secPath.move(to: cgPt) } else { secPath.addLine(to: cgPt) }
                            }
                            context.stroke(
                                secPath,
                                with: .color(secondaryColor),
                                style: StrokeStyle(lineWidth: 1.7, lineCap: .round, dash: [5, 3])
                            )
                        }

                        // 5. 主曲线实线
                        if points.count >= 2 {
                            var linePath = Path()
                            for (idx, pt) in points.enumerated() {
                                let cgPt = CGPoint(x: xPos(for: idx), y: yPos(for: pt.primaryValue))
                                if idx == 0 { linePath.move(to: cgPt) } else { linePath.addLine(to: cgPt) }
                            }
                            context.stroke(
                                linePath,
                                with: .color(primaryColor),
                                style: StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round)
                            )
                        }

                        // 6. 巡检十字引导线
                        if let activeIdx, points.indices.contains(activeIdx) {
                            let activePt = points[activeIdx]
                            let ax = xPos(for: activeIdx)
                            let ay = yPos(for: activePt.primaryValue)

                            var vGuide = Path()
                            vGuide.move(to: CGPoint(x: ax, y: insets.top))
                            vGuide.addLine(to: CGPoint(x: ax, y: insets.top + plotH))
                            context.stroke(
                                vGuide,
                                with: .color(primaryColor.opacity(0.42)),
                                style: StrokeStyle(lineWidth: 1.0, dash: [3, 2])
                            )

                            let outerRing = Path(ellipseIn: CGRect(x: ax - 6.5, y: ay - 6.5, width: 13, height: 13))
                            context.fill(outerRing, with: .color(primaryColor.opacity(0.22)))
                        }

                        // 7. 节点锚点
                        for (idx, pt) in points.enumerated() {
                            let px = xPos(for: idx)
                            if let secVal = pt.secondaryValue {
                                let sy = yPos(for: secVal)
                                context.fill(
                                    Path(ellipseIn: CGRect(x: px - 2.6, y: sy - 2.6, width: 5.2, height: 5.2)),
                                    with: .color(secondaryColor)
                                )
                            }
                            let py = yPos(for: pt.primaryValue)
                            let radius: CGFloat = (idx == activeIdx) ? 4.2 : 3.0
                            context.fill(
                                Path(ellipseIn: CGRect(x: px - radius, y: py - radius, width: radius * 2, height: radius * 2)),
                                with: .color(primaryColor)
                            )
                        }
                    }
                    .contentShape(Rectangle())
                    .gesture(
                        SpatialTapGesture()
                            .onEnded { value in
                                selectNearestPoint(
                                    atX: value.location.x,
                                    totalWidth: proxy.size.width,
                                    insets: insets
                                )
                            }
                    )
                }
                .frame(height: chartHeight)
                .background(colors.draftingCanvas)
                .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                        .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                )

                // X 轴首/中/末日期标尺
                xAxisLabels(colors: colors, typo: typo)

                // 图例
                HStack(spacing: spacing.md) {
                    HStack(spacing: 4) {
                        Circle().fill(primaryColor).frame(width: 7, height: 7)
                        Text(primaryTitle)
                            .font(typo.microStamp)
                            .foregroundStyle(colors.mutedInk)
                    }
                    if let secondaryTitle, points.contains(where: { $0.secondaryValue != nil }) {
                        HStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 1)
                                .fill(secondaryColor)
                                .frame(width: 11, height: 2.5)
                            Text(secondaryTitle)
                                .font(typo.microStamp)
                                .foregroundStyle(colors.mutedInk)
                        }
                    }
                    Spacer()
                    Text("\(points.count) 个快照节点")
                        .font(typo.microStamp)
                        .foregroundStyle(colors.mutedInk)
                }
            }
        }
    }

    @ViewBuilder
    private func emptyOrBaselineCanvas(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens,
        primaryColor: Color
    ) -> some View {
        if let fallbackBaselineDisplay {
            ZStack {
                Canvas { context, size in
                    let padX: CGFloat = 14
                    let midY = size.height * 0.54
                    for step in 0...2 {
                        let y = 16 + (size.height - 32) * CGFloat(step) / 2.0
                        var g = Path()
                        g.move(to: CGPoint(x: padX, y: y))
                        g.addLine(to: CGPoint(x: size.width - padX, y: y))
                        context.stroke(
                            g,
                            with: .color(colors.blueprintInk.opacity(0.09)),
                            style: StrokeStyle(lineWidth: 0.75, dash: [3, 3])
                        )
                    }

                    var baseline = Path()
                    baseline.move(to: CGPoint(x: padX, y: midY))
                    baseline.addLine(to: CGPoint(x: size.width - padX, y: midY))
                    context.stroke(
                        baseline,
                        with: .color(primaryColor.opacity(0.85)),
                        style: StrokeStyle(lineWidth: 2, dash: [6, 4])
                    )

                    let cx = size.width * 0.5
                    context.fill(
                        Path(ellipseIn: CGRect(x: cx - 5, y: midY - 5, width: 10, height: 10)),
                        with: .color(primaryColor.opacity(0.22))
                    )
                    context.fill(
                        Path(ellipseIn: CGRect(x: cx - 3, y: midY - 3, width: 6, height: 6)),
                        with: .color(primaryColor)
                    )
                }

                VStack(spacing: 4) {
                    TechnicalBadge("LIVE BASELINE · \(fallbackBaselineDisplay)", tone: .copper, showsDot: true)
                    Text(fallbackBaselineNote ?? "暂无历史快照，当前显示实时估值基线；定格首个快照后即可生成趋势曲线。")
                        .font(typo.captionText)
                        .foregroundStyle(colors.mutedInk)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, spacing.md)
                }
                .padding(.vertical, spacing.sm)
            }
            .frame(height: max(116, chartHeight * 0.8))
            .frame(maxWidth: .infinity)
            .background(colors.draftingCanvas)
            .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .strokeBorder(colors.hairlineBorder, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            )
        } else {
            Text("当前时间范围内暂无估值快照记录。")
                .font(typo.captionText)
                .foregroundStyle(colors.mutedInk)
                .padding(.vertical, spacing.sm)
        }
    }

    private func xAxisLabels(colors: BlueprintColorTokens, typo: BlueprintTypographyTokens) -> some View {
        HStack {
            if let first = points.first {
                Text(first.xLabel)
                    .font(typo.microStamp)
                    .foregroundStyle(colors.mutedInk)
            }
            Spacer()
            if points.count >= 3 {
                Text(points[points.count / 2].xLabel)
                    .font(typo.microStamp)
                    .foregroundStyle(colors.mutedInk)
                Spacer()
            }
            if points.count >= 2, let last = points.last {
                Text(last.xLabel)
                    .font(typo.microStamp)
                    .foregroundStyle(colors.mutedInk)
            }
        }
    }

    private var resolvedActiveIndex: Int? {
        guard !points.isEmpty else { return nil }
        if let inspectedIndex, points.indices.contains(inspectedIndex) {
            return inspectedIndex
        }
        return points.count - 1
    }

    private func selectNearestPoint(atX tapX: CGFloat, totalWidth: CGFloat, insets: EdgeInsets) {
        guard !points.isEmpty else { return }
        if points.count == 1 {
            inspectedIndex = (inspectedIndex == 0) ? nil : 0
            sensory.emit(.dialStep)
            return
        }
        let plotW = max(1, totalWidth - insets.leading - insets.trailing)
        let ratio = min(max(0, (tapX - insets.leading) / plotW), 1)
        let candidate = Int((ratio * CGFloat(points.count - 1)).rounded())
        if inspectedIndex == candidate {
            inspectedIndex = nil
        } else {
            inspectedIndex = candidate
        }
        sensory.emit(.dialStep)
    }

    private func computeScaleBounds() -> (minValue: Double, span: Double, minLabel: String, maxLabel: String) {
        var values: [Double] = []
        values.reserveCapacity(points.count * 2)
        for pt in points {
            values.append(pt.primaryValue)
            if let sec = pt.secondaryValue {
                values.append(sec)
            }
        }
        let rawMin = values.min() ?? 0
        let rawMax = values.max() ?? 1
        let minVal: Double
        let maxVal: Double
        if abs(rawMax - rawMin) < 0.001 {
            let pad = max(10.0, abs(rawMax) * 0.12)
            minVal = max(0, rawMin - pad)
            maxVal = rawMax + pad
        } else {
            let pad = (rawMax - rawMin) * 0.10
            minVal = max(0, rawMin - pad)
            maxVal = rawMax + pad
        }
        let span = max(1.0, maxVal - minVal)
        return (
            minValue: minVal,
            span: span,
            minLabel: formatCompactAxisValue(minVal),
            maxLabel: formatCompactAxisValue(maxVal)
        )
    }

    private func formatCompactAxisValue(_ value: Double) -> String {
        if value >= 10_000 {
            return String(format: "%.1fw", value / 10_000.0)
        }
        if value >= 1_000 {
            return String(format: "%.1fk", value / 1_000.0)
        }
        return String(format: "%.0f", value)
    }
}
