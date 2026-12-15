import SwiftUI

/// 【职责说明】：纯自建 `Canvas` 环形分布图组件，带 24 分度外圈工程刻度、扇区间隙、点击高亮切片与图例交互列表。
/// 【设计模式】：复合视图组件模式 (Composite Component) + Canvas 矢量制图。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，零第三方图表依赖。
public struct BlueprintDonutDistributionChart: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let slices: [BlueprintDonutSlice]
    private let centerCode: String
    private let centerTotalDisplay: String
    private let centerSubtitle: String
    private let emptyMessage: String
    private let onSelectSlice: ((BlueprintDonutSlice) -> Void)?

    @State private var selectedSliceID: String?

    /// 【业务意图】：构造工业蓝图环形分布图表。
    /// 【边界条件】：
    /// - `slices` 为空时呈现虚线空态框；
    /// - 当所有切片 `value == 0` 但存在 `shareRatio > 0`（如全屋为零价资产）时自动按 `shareRatio` 绘制圆环而不出错。
    /// 【副作用说明】：点击切片触发 `.dialStep` 感官反馈与可选外部回调。
    public init(
        slices: [BlueprintDonutSlice],
        centerCode: String,
        centerTotalDisplay: String,
        centerSubtitle: String,
        emptyMessage: String = "暂无分布数据。",
        onSelectSlice: ((BlueprintDonutSlice) -> Void)? = nil
    ) {
        self.slices = slices
        self.centerCode = centerCode
        self.centerTotalDisplay = centerTotalDisplay
        self.centerSubtitle = centerSubtitle
        self.emptyMessage = emptyMessage
        self.onSelectSlice = onSelectSlice
    }

    /// 【业务意图】：渲染环形分布 `Canvas` 画布与右侧交互式图例条。
    /// 【边界条件】：自适应不同屏幕宽度，中心文本自动缩放防截断。
    /// 【副作用说明】：切换选中切片 ID。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        if slices.isEmpty {
            Text(emptyMessage)
                .font(typo.captionText)
                .foregroundStyle(colors.mutedInk)
                .padding(spacing.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(colors.draftingCanvas)
                .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
        } else {
            let activeSlice = slices.first(where: { $0.id == selectedSliceID })

            VStack(alignment: .leading, spacing: spacing.sm) {
                HStack(alignment: .center, spacing: spacing.md) {
                    donutRingCanvas(activeSlice: activeSlice, colors: colors, typo: typo)
                        .frame(width: 144, height: 144)

                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(slices) { slice in
                            let isSelected = slice.id == selectedSliceID
                            Button {
                                selectedSliceID = (selectedSliceID == slice.id) ? nil : slice.id
                                sensory.emit(.dialStep)
                                onSelectSlice?(slice)
                            } label: {
                                HStack(spacing: 6) {
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(slice.tone.resolveColor(in: colors))
                                        .frame(width: 8, height: 8)
                                    Text(slice.label)
                                        .font(.system(size: 12, weight: isSelected ? .bold : .medium))
                                        .foregroundStyle(colors.blueprintInk)
                                        .lineLimit(1)
                                    Spacer(minLength: 4)
                                    Text("\(Int((slice.shareRatio * 100).rounded()))%")
                                        .font(typo.microStamp)
                                        .foregroundStyle(isSelected ? colors.hearthCopper : colors.mutedInk)
                                        .monospacedDigit()
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 4)
                                .background(
                                    RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                                        .fill(isSelected ? slice.tone.resolveWashColor(in: colors) : Color.clear)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                // 底部当前焦点摘要明细条
                if let activeSlice {
                    HStack(spacing: spacing.xs) {
                        TechnicalBadge(activeSlice.code, tone: .copper, showsDot: true)
                        Text(activeSlice.label)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(colors.blueprintInk)
                        Spacer()
                        Text("\(activeSlice.displayValue) · \(activeSlice.countText)")
                            .font(typo.captionText)
                            .foregroundStyle(colors.mutedInk)
                            .monospacedDigit()
                    }
                    .padding(.horizontal, spacing.xs)
                    .padding(.vertical, 5)
                    .background(colors.recessedSurface.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
                }
            }
        }
    }

    private func donutRingCanvas(
        activeSlice: BlueprintDonutSlice?,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens
    ) -> some View {
        let totalShare = slices.reduce(0.0) { $0 + max(0, $1.shareRatio) }
        let normalizedDenominator = totalShare > 0 ? totalShare : Double(max(1, slices.count))

        return ZStack {
            Canvas { context, size in
                let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                let outerTickRadius = min(size.width, size.height) * 0.48
                let ringRadius = min(size.width, size.height) * 0.36

                // 24 分度外圈制图刻度短线
                for idx in 0..<24 {
                    let angle = (Double(idx) / 24.0) * 2.0 * .pi - .pi / 2
                    let innerR = outerTickRadius - (idx % 6 == 0 ? 5.0 : 2.5)
                    let p1 = CGPoint(x: center.x + cos(angle) * innerR, y: center.y + sin(angle) * innerR)
                    let p2 = CGPoint(x: center.x + cos(angle) * outerTickRadius, y: center.y + sin(angle) * outerTickRadius)
                    var tick = Path()
                    tick.move(to: p1)
                    tick.addLine(to: p2)
                    context.stroke(tick, with: .color(colors.mutedInk.opacity(idx % 6 == 0 ? 0.55 : 0.28)), lineWidth: 1.0)
                }

                // 环形切片弧段
                let gapDegrees: Double = slices.count > 1 ? 2.4 : 0.0
                var startDegrees: Double = -90.0

                for slice in slices {
                    let weight = totalShare > 0 ? max(0, slice.shareRatio) : 1.0
                    let fullSweep = (weight / normalizedDenominator) * 360.0
                    let visibleSweep = max(1.5, fullSweep - gapDegrees)
                    let endDegrees = startDegrees + visibleSweep
                    let isSelected = (slice.id == activeSlice?.id)
                    let dimmed = (activeSlice != nil && !isSelected)

                    var arc = Path()
                    arc.addArc(
                        center: center,
                        radius: ringRadius,
                        startAngle: .degrees(startDegrees),
                        endAngle: .degrees(endDegrees),
                        clockwise: false
                    )

                    let strokeColor = slice.tone.resolveColor(in: colors)
                        .opacity(dimmed ? 0.35 : 1.0)
                    context.stroke(
                        arc,
                        with: .color(strokeColor),
                        style: StrokeStyle(lineWidth: isSelected ? 18.0 : 14.0, lineCap: .butt)
                    )
                    startDegrees += fullSweep
                }
            }

            VStack(spacing: 1) {
                Text(activeSlice?.code ?? centerCode)
                    .font(typo.microStamp)
                    .foregroundStyle(colors.mutedInk)
                Text(activeSlice?.displayValue ?? centerTotalDisplay)
                    .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(colors.blueprintInk)
                    .minimumScaleFactor(0.55)
                    .lineLimit(1)
                    .padding(.horizontal, 18)
                Text(activeSlice.map { "\(Int(($0.shareRatio * 100).rounded()))%" } ?? centerSubtitle)
                    .font(typo.microStamp)
                    .foregroundStyle(colors.hearthCopper)
                    .lineLimit(1)
            }
        }
    }
}
