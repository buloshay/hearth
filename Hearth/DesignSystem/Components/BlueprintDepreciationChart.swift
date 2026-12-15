import SwiftUI

/// 【职责说明】：纯自建工程蓝图折旧曲线可视化组件，绘制寿命网格、主曲线、对比虚线、残值底线与交互式十字巡检游标。
/// 【设计模式】：复合视图组件模式 (Composite Component) + Canvas 矢量图表渲染。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，零外部图表库依赖。
public struct BlueprintDepreciationChart: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let primaryPoints: [DepreciationCurvePoint]
    private let comparisonPoints: [DepreciationCurvePoint]
    private let comparisonLabel: String?
    private let elapsedMonths: Int
    private let salvageRate: Double

    @State private var inspectedIndex: Int?

    /// 【业务意图】：构造交互式折旧曲线可视化面板。
    /// 【边界条件】：`primaryPoints` 少于 2 个点时安全展示提示占位；支持可选对比折旧策略叠加。
    /// 【副作用说明】：拖动图表巡检时间节点时触发轻量 `.dialStep` 棘轮反馈。
    public init(
        primaryPoints: [DepreciationCurvePoint],
        comparisonPoints: [DepreciationCurvePoint] = [],
        comparisonLabel: String? = nil,
        elapsedMonths: Int = 0,
        salvageRate: Double = 0.05
    ) {
        self.primaryPoints = primaryPoints
        self.comparisonPoints = comparisonPoints
        self.comparisonLabel = comparisonLabel
        self.elapsedMonths = max(0, elapsedMonths)
        self.salvageRate = min(max(0.0, salvageRate), 0.5)
    }

    /// 【业务意图】：渲染顶部读数铭牌、`Canvas` 双曲线制图区与图例刻度脚标。
    /// 【边界条件】：自适应亮暗主题色板。
    /// 【副作用说明】：更新内部 `inspectedIndex` 状态。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        if primaryPoints.count < 2 {
            Text("录入购入价格与寿命月数后，此处将自动绘制全生命周期折旧曲线。")
                .font(typo.captionText)
                .foregroundStyle(colors.mutedInk)
                .padding(.vertical, spacing.sm)
        } else {
            let activePoint = resolveActivePoint()
            let maxMinor = max(1.0, Double(primaryPoints.map(\.residualValue.minorUnits).max() ?? 1))
            let maxMonths = max(1, primaryPoints.last?.monthOffset ?? 1)

            VStack(alignment: .leading, spacing: spacing.xs) {
                // 顶部交互巡检读数条
                HStack(spacing: spacing.xs) {
                    if let activePoint {
                        TechnicalBadge("M+\(activePoint.monthOffset)", tone: .copper, showsDot: true)
                        Text(activePoint.residualValue.formattedDisplay)
                            .font(typo.monoBody)
                            .fontWeight(.bold)
                            .foregroundStyle(colors.blueprintInk)
                            .monospacedDigit()
                        Text("(\(Int((activePoint.retentionRatio * 100).rounded()))%)")
                            .font(typo.technicalCode)
                            .foregroundStyle(colors.mutedInk)
                    }
                    Spacer()
                    if inspectedIndex != nil {
                        Text("松手复归当前")
                            .font(typo.microStamp)
                            .foregroundStyle(colors.hearthCopper)
                    } else {
                        Text("拖按曲线可巡检")
                            .font(typo.microStamp)
                            .foregroundStyle(colors.mutedInk)
                    }
                }

                GeometryReader { proxy in
                    let plotInsets = EdgeInsets(top: 12, leading: 10, bottom: 20, trailing: 10)
                    let width = max(1, proxy.size.width - plotInsets.leading - plotInsets.trailing)
                    let height = max(1, proxy.size.height - plotInsets.top - plotInsets.bottom)

                    Canvas { context, _ in
                        func pointFor(_ item: DepreciationCurvePoint) -> CGPoint {
                            let xRatio = Double(item.monthOffset) / Double(maxMonths)
                            let yRatio = Double(item.residualValue.minorUnits) / maxMinor
                            let x = plotInsets.leading + CGFloat(xRatio) * width
                            let y = plotInsets.top + (1.0 - CGFloat(yRatio)) * height
                            return CGPoint(x: x, y: y)
                        }

                        // 水平标尺网格线 (0%, 25%, 50%, 75%, 100%)
                        for step in 0...4 {
                            let y = plotInsets.top + CGFloat(step) / 4.0 * height
                            var grid = Path()
                            grid.move(to: CGPoint(x: plotInsets.leading, y: y))
                            grid.addLine(to: CGPoint(x: plotInsets.leading + width, y: y))
                            context.stroke(
                                grid,
                                with: .color(colors.hairlineBorder.opacity(step == 4 ? 0.85 : 0.45)),
                                style: StrokeStyle(lineWidth: 0.75, dash: step == 4 ? [] : [3, 3])
                            )
                        }

                        // 净残值底线虚线标尺
                        if salvageRate > 0.001 {
                            let salvageY = plotInsets.top + (1.0 - CGFloat(salvageRate)) * height
                            var salvageLine = Path()
                            salvageLine.move(to: CGPoint(x: plotInsets.leading, y: salvageY))
                            salvageLine.addLine(to: CGPoint(x: plotInsets.leading + width, y: salvageY))
                            context.stroke(
                                salvageLine,
                                with: .color(colors.agedBrass.opacity(0.85)),
                                style: StrokeStyle(lineWidth: 1.0, dash: [5, 4])
                            )
                        }

                        // 可选对比策略虚线
                        if comparisonPoints.count >= 2 {
                            var comparePath = Path()
                            for (idx, pt) in comparisonPoints.enumerated() {
                                let cgPt = pointFor(pt)
                                if idx == 0 {
                                    comparePath.move(to: cgPt)
                                } else {
                                    comparePath.addLine(to: cgPt)
                                }
                            }
                            context.stroke(
                                comparePath,
                                with: .color(colors.blueprintInk.opacity(0.45)),
                                style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])
                            )
                        }

                        // 主曲线渐变填充面积
                        let mainCGPoints = primaryPoints.map(pointFor)
                        if let first = mainCGPoints.first, let last = mainCGPoints.last {
                            var areaPath = Path()
                            areaPath.move(to: CGPoint(x: first.x, y: plotInsets.top + height))
                            for pt in mainCGPoints {
                                areaPath.addLine(to: pt)
                            }
                            areaPath.addLine(to: CGPoint(x: last.x, y: plotInsets.top + height))
                            areaPath.closeSubpath()

                            context.fill(
                                areaPath,
                                with: .linearGradient(
                                    Gradient(colors: [colors.hearthCopper.opacity(0.26), colors.hearthCopper.opacity(0.02)]),
                                    startPoint: CGPoint(x: 0, y: plotInsets.top),
                                    endPoint: CGPoint(x: 0, y: plotInsets.top + height)
                                )
                            )
                        }

                        // 主折旧曲线描边
                        var linePath = Path()
                        for (idx, pt) in mainCGPoints.enumerated() {
                            if idx == 0 {
                                linePath.move(to: pt)
                            } else {
                                linePath.addLine(to: pt)
                            }
                        }
                        context.stroke(
                            linePath,
                            with: .color(colors.hearthCopper),
                            style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
                        )

                        // 当前服役时刻垂直参照标线
                        let currentRatio = min(max(0.0, Double(elapsedMonths) / Double(maxMonths)), 1.0)
                        let nowX = plotInsets.leading + CGFloat(currentRatio) * width
                        var nowGuide = Path()
                        nowGuide.move(to: CGPoint(x: nowX, y: plotInsets.top))
                        nowGuide.addLine(to: CGPoint(x: nowX, y: plotInsets.top + height))
                        context.stroke(
                            nowGuide,
                            with: .color(colors.patinaGreen.opacity(0.75)),
                            style: StrokeStyle(lineWidth: 1.1, dash: [3, 2])
                        )

                        // 关键采样节点小圆点与当前选中游标准星
                        for (idx, pt) in mainCGPoints.enumerated() {
                            let isFirstOrLast = idx == 0 || idx == mainCGPoints.count - 1
                            if isFirstOrLast {
                                let dot = Path(ellipseIn: CGRect(x: pt.x - 3, y: pt.y - 3, width: 6, height: 6))
                                context.fill(dot, with: .color(colors.hearthCopper))
                            }
                        }

                        if let activePoint {
                            let targetCG = pointFor(activePoint)
                            var cross = Path()
                            cross.move(to: CGPoint(x: targetCG.x, y: plotInsets.top))
                            cross.addLine(to: CGPoint(x: targetCG.x, y: plotInsets.top + height))
                            context.stroke(cross, with: .color(colors.hearthCopper.opacity(0.4)), lineWidth: 1)

                            let outer = Path(ellipseIn: CGRect(x: targetCG.x - 6, y: targetCG.y - 6, width: 12, height: 12))
                            context.fill(outer, with: .color(colors.elevatedVellum))
                            context.stroke(outer, with: .color(colors.hearthCopper), lineWidth: 2)

                            let inner = Path(ellipseIn: CGRect(x: targetCG.x - 2.5, y: targetCG.y - 2.5, width: 5, height: 5))
                            context.fill(inner, with: .color(colors.hearthCopper))
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                            .fill(colors.recessedSurface.opacity(0.5))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                            .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                    )
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let relX = min(max(0, (value.location.x - plotInsets.leading) / width), 1)
                                let index = Int((relX * CGFloat(primaryPoints.count - 1)).rounded())
                                if inspectedIndex != index {
                                    inspectedIndex = index
                                    sensory.emit(.dialStep)
                                }
                            }
                            .onEnded { _ in
                                inspectedIndex = nil
                            }
                    )
                }
                .frame(height: 152)

                // 底部图例与起点/终点月数刻度
                HStack(spacing: spacing.sm) {
                    HStack(spacing: 4) {
                        Circle().fill(colors.hearthCopper).frame(width: 7, height: 7)
                        Text("当前算法")
                            .font(typo.microStamp)
                            .foregroundStyle(colors.blueprintInk)
                    }

                    if let comparisonLabel, !comparisonPoints.isEmpty {
                        HStack(spacing: 4) {
                            Rectangle()
                                .fill(colors.blueprintInk.opacity(0.55))
                                .frame(width: 12, height: 1.5)
                            Text(comparisonLabel)
                                .font(typo.microStamp)
                                .foregroundStyle(colors.mutedInk)
                        }
                    }

                    HStack(spacing: 4) {
                        Rectangle()
                            .fill(colors.agedBrass)
                            .frame(width: 10, height: 1.5)
                        Text("净残值 \(Int((salvageRate * 100).rounded()))%")
                            .font(typo.microStamp)
                            .foregroundStyle(colors.agedBrass)
                    }

                    Spacer()

                    Text("0M → \(maxMonths)M")
                        .font(typo.microStamp)
                        .foregroundStyle(colors.mutedInk)
                }
            }
        }
    }

    private func resolveActivePoint() -> DepreciationCurvePoint? {
        if let inspectedIndex, primaryPoints.indices.contains(inspectedIndex) {
            return primaryPoints[inspectedIndex]
        }
        // 默认锚定到最接近当前已服役月数的采样点
        return primaryPoints.min(by: { abs($0.monthOffset - elapsedMonths) < abs($1.monthOffset - elapsedMonths) })
    }
}
