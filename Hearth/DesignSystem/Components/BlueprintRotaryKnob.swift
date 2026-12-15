import SwiftUI

/// 【职责说明】：精密工业旋钮控件，通过 270° 径向刻度、滚花金属指针与垂直/圆周拖拽实现机械参数调节与双击归零。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintRotaryKnob: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let code: String
    private let title: String
    @Binding private var value: Double
    private let range: ClosedRange<Double>
    private let step: Double
    private let defaultValue: Double
    private let unitLabel: String

    @State private var dragOriginValue: Double?
    @State private var lastDetentStep: Int?
    @State private var isEngaged: Bool = false

    /// 【业务意图】：构造工业机械刻度旋钮。
    /// 【边界条件】：默认垂直滑动 180pt 覆盖全量程，双击旋钮可快速恢复 `defaultValue`。
    /// 【副作用说明】：跨越刻度线时触发 `.dialStep` 触觉棘轮与微响。
    public init(
        code: String,
        title: String,
        value: Binding<Double>,
        in range: ClosedRange<Double> = 0...100,
        step: Double = 5,
        defaultValue: Double = 50,
        unitLabel: String = ""
    ) {
        self.code = code
        self.title = title
        self._value = value
        self.range = range
        self.step = max(0.0001, step)
        self.defaultValue = min(max(range.lowerBound, defaultValue), range.upperBound)
        self.unitLabel = unitLabel
    }

    /// 【业务意图】：绘制径向刻度盘、铜色激活弧、中心机械旋钮及指针刻线。
    /// 【边界条件】：兼容暗色与亮色蓝图主题。
    /// 【副作用说明】：拖动或双击复位时更新绑定值。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()

        let span = max(0.0001, range.upperBound - range.lowerBound)
        let normalized = min(max(0, (value - range.lowerBound) / span), 1)
        // 旋转角度范围：-135° 到 +135°（顶部为 0°）
        let angleDegrees = -135.0 + normalized * 270.0

        VStack(spacing: spacing.xs) {
            Text(code)
                .font(typo.microStamp)
                .foregroundStyle(colors.mutedInk)

            ZStack {
                // 外圈 270° 刻度线与激活弧
                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let outerRadius = min(size.width, size.height) * 0.45
                    let tickInner = outerRadius - 6

                    let totalTicks = 24
                    for idx in 0...totalTicks {
                        let ratio = Double(idx) / Double(totalTicks)
                        let deg = -225.0 + ratio * 270.0
                        let rad = deg * .pi / 180.0
                        let p1 = CGPoint(
                            x: center.x + cos(rad) * tickInner,
                            y: center.y + sin(rad) * tickInner
                        )
                        let p2 = CGPoint(
                            x: center.x + cos(rad) * outerRadius,
                            y: center.y + sin(rad) * outerRadius
                        )
                        var tick = Path()
                        tick.move(to: p1)
                        tick.addLine(to: p2)
                        let active = ratio <= normalized + 0.001
                        context.stroke(
                            tick,
                            with: .color(active ? colors.hearthCopper : colors.hairlineBorder),
                            lineWidth: idx % 6 == 0 ? 1.5 : 0.9
                        )
                    }
                }

                // 中心金属旋钮体
                Circle()
                    .fill(colors.vellumSurface)
                    .frame(width: 66, height: 66)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                isEngaged ? colors.hearthCopper : colors.blueprintInk.opacity(0.45),
                                lineWidth: isEngaged ? 1.6 : 1.0
                            )
                    )
                    .shadow(color: colors.elevationShadow.opacity(0.35), radius: 4, x: 0, y: 2)

                // 旋钮内部凹槽与指针刻线
                ZStack {
                    Circle()
                        .strokeBorder(colors.hairlineBorder, lineWidth: 0.75)
                        .frame(width: 52, height: 52)

                    VStack {
                        RoundedRectangle(cornerRadius: 1)
                            .fill(colors.hearthCopper)
                            .frame(width: 3, height: 14)
                            .padding(.top, 5)
                        Spacer()
                    }
                    .frame(width: 52, height: 52)
                }
                .rotationEffect(.degrees(angleDegrees))
                .animation(motion.dialDetent.animation(reduceMotion: reduceMotion), value: angleDegrees)

                // 中心数值读数
                Text("\(Int(value.rounded()))\(unitLabel)")
                    .font(typo.microStamp)
                    .foregroundStyle(colors.blueprintInk)
                    .monospacedDigit()
            }
            .frame(width: 108, height: 108)
            .scaleEffect(isEngaged ? 1.04 : 1.0)
            .animation(motion.mechanicalSnap.animation(reduceMotion: reduceMotion), value: isEngaged)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { gesture in
                        if dragOriginValue == nil {
                            dragOriginValue = value
                            isEngaged = true
                        }
                        let base = dragOriginValue ?? value
                        // 向上推或向右拉增大数值
                        let deltaRatio = Double(-gesture.translation.height + gesture.translation.width * 0.5) / 160.0
                        let raw = base + deltaRatio * span
                        let stepped = (raw / step).rounded() * step
                        let clamped = min(max(range.lowerBound, stepped), range.upperBound)

                        let stepIndex = Int(((clamped - range.lowerBound) / step).rounded())
                        if lastDetentStep != stepIndex {
                            if lastDetentStep != nil {
                                sensory.emit(.dialStep)
                            }
                            lastDetentStep = stepIndex
                        }
                        value = clamped
                    }
                    .onEnded { _ in
                        dragOriginValue = nil
                        lastDetentStep = nil
                        isEngaged = false
                    }
            )
            .onTapGesture(count: 2) {
                sensory.emit(.primaryAction)
                withAnimation(motion.mechanicalSnap.animation(reduceMotion: reduceMotion)) {
                    value = defaultValue
                }
            }

            Text(title)
                .font(typo.captionText)
                .foregroundStyle(colors.mutedInk)
                .lineLimit(1)
        }
        .accessibilityLabel("\(title) 旋钮，当前值 \(Int(value.rounded()))\(unitLabel)")
    }
}
