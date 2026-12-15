import SwiftUI

/// 【职责说明】：游标卡尺风格工程精密滑块控件，配备底部刻度尺、实时等宽读数与跨越步长棘轮触觉/声学反馈。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintSlider: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let code: String
    private let title: String
    @Binding private var value: Double
    private let range: ClosedRange<Double>
    private let step: Double
    private let unitLabel: String
    private let valueFormatter: (Double) -> String

    @State private var lastDetentStep: Int?
    @State private var isDragging: Bool = false

    /// 【业务意图】：构造游标卡尺风格刻度滑块。
    /// 【边界条件】：`range.upperBound > range.lowerBound`；若未指定 `step` 则按范围的 1/20 分格产生棘轮感。
    /// 【副作用说明】：拖动改变数值并跨格时触发 `.dialStep` 感官事件。
    public init(
        code: String,
        title: String,
        value: Binding<Double>,
        in range: ClosedRange<Double> = 0...100,
        step: Double = 1,
        unitLabel: String = "%",
        valueFormatter: @escaping (Double) -> String = { String(format: "%.0f", $0) }
    ) {
        self.code = code
        self.title = title
        self._value = value
        self.range = range
        self.step = max(0.0001, step)
        self.unitLabel = unitLabel
        self.valueFormatter = valueFormatter
    }

    /// 【业务意图】：渲染标题读数栏、刻度轨道与可拖动机械准星滑块。
    /// 【边界条件】：拖拽时钳位在 `range` 内并按 `step` 对齐。
    /// 【副作用说明】：更新绑定值并分发感官棘轮事件。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()

        let span = max(0.0001, range.upperBound - range.lowerBound)
        let normalized = min(max(0, (value - range.lowerBound) / span), 1)

        VStack(alignment: .leading, spacing: spacing.xs) {
            HStack(alignment: .firstTextBaseline) {
                Text(code)
                    .font(typo.microStamp)
                    .foregroundStyle(colors.hearthCopper)
                Text(title)
                    .font(typo.bodyStrong)
                    .foregroundStyle(colors.blueprintInk)
                Spacer()
                Text("\(valueFormatter(value))\(unitLabel)")
                    .font(typo.monoBody)
                    .fontWeight(.bold)
                    .foregroundStyle(isDragging ? colors.hearthCopper : colors.blueprintInk)
                    .monospacedDigit()
            }

            GeometryReader { proxy in
                let width = max(1, proxy.size.width)
                let thumbWidth: CGFloat = 20
                let usableWidth = max(1, width - thumbWidth)
                let thumbOffset = usableWidth * normalized

                ZStack(alignment: .leading) {
                    // 刻度尺背景
                    Canvas { context, size in
                        var ruler = Path()
                        let tickCount = 24
                        for idx in 0...tickCount {
                            let x = (size.width - thumbWidth) * (CGFloat(idx) / CGFloat(tickCount)) + thumbWidth / 2
                            let height: CGFloat = (idx % 6 == 0) ? 10 : (idx % 2 == 0 ? 6 : 3.5)
                            ruler.move(to: CGPoint(x: x, y: size.height - 2))
                            ruler.addLine(to: CGPoint(x: x, y: size.height - 2 - height))
                        }
                        context.stroke(ruler, with: .color(colors.mutedInk.opacity(0.45)), lineWidth: 0.75)
                    }

                    // 导轨槽
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(colors.recessedSurface)
                        .frame(height: 5)
                        .overlay(
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .strokeBorder(colors.hairlineBorder, lineWidth: 0.5)
                        )

                    // 铜色激活轨
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(colors.hearthCopper)
                        .frame(width: max(4, thumbOffset + thumbWidth / 2), height: 5)

                    // 机械游标滑块
                    ZStack {
                        RoundedRectangle(cornerRadius: spacing.sharpRadius + 1, style: .continuous)
                            .fill(colors.vellumSurface)
                            .overlay(
                                RoundedRectangle(cornerRadius: spacing.sharpRadius + 1, style: .continuous)
                                    .strokeBorder(
                                        isDragging ? colors.hearthCopper : colors.blueprintInk,
                                        lineWidth: isDragging ? 1.5 : 1.0
                                    )
                            )
                        Rectangle()
                            .fill(colors.hearthCopper)
                            .frame(width: 2, height: 14)
                    }
                    .frame(width: thumbWidth, height: 26)
                    .scaleEffect(isDragging ? 1.08 : 1.0)
                    .offset(x: thumbOffset)
                    .animation(motion.dialDetent.animation(reduceMotion: reduceMotion), value: isDragging)
                }
                .frame(height: 36)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            if !isDragging {
                                isDragging = true
                            }
                            let clampedX = min(max(0, gesture.location.x - thumbWidth / 2), usableWidth)
                            let ratio = clampedX / usableWidth
                            let rawValue = range.lowerBound + Double(ratio) * span
                            let stepped = (rawValue / step).rounded() * step
                            let clampedValue = min(max(range.lowerBound, stepped), range.upperBound)

                            let discreteIndex = Int(((clampedValue - range.lowerBound) / step).rounded())
                            if lastDetentStep != discreteIndex {
                                if lastDetentStep != nil {
                                    sensory.emit(.dialStep)
                                }
                                lastDetentStep = discreteIndex
                            }
                            value = clampedValue
                        }
                        .onEnded { _ in
                            isDragging = false
                            lastDetentStep = nil
                        }
                )
            }
            .frame(height: 36)
        }
    }
}
