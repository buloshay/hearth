import SwiftUI

/// 【职责说明】：纯自建 `Canvas` 三重同心工程健康度环形仪表盘，直观呈现维保履约率、保修覆盖率与文档齐备率及综合健康分。
/// 【设计模式】：复合视图组件模式 (Composite Component) + Canvas 矢量仪表盘。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，零第三方图表依赖。
public struct BlueprintConcentricHealthRings: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let rings: [BlueprintHealthRingItem]
    private let centerCode: String
    private let centerScoreText: String
    private let centerLabel: String
    private let diameter: CGFloat

    /// 【业务意图】：构造三重同心健康度仪表盘。
    /// 【边界条件】：支持 1~3 个环，越靠前的环位于越外层；`diameter` 最小钳位 `108pt`。
    /// 【副作用说明】：纯展示组件，无持久化副作用。
    public init(
        rings: [BlueprintHealthRingItem],
        centerCode: String = "HLTH-IDX",
        centerScoreText: String,
        centerLabel: String = "健康分",
        diameter: CGFloat = 148
    ) {
        self.rings = Array(rings.prefix(3))
        self.centerCode = centerCode
        self.centerScoreText = centerScoreText
        self.centerLabel = centerLabel
        self.diameter = max(108, diameter)
    }

    /// 【业务意图】：渲染外圈刻度点、同心虚线轨道与渐进扫描圆弧。
    /// 【边界条件】：支持系统减弱动态效果开关。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let motion = theme.makeMotion()

        ZStack {
            Canvas { context, size in
                let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                let baseRadius = min(size.width, size.height) * 0.47

                // 最外圈 12 分度工程校准点
                for idx in 0..<12 {
                    let angle = (Double(idx) / 12.0) * 2.0 * .pi - .pi / 2
                    let pt = CGPoint(
                        x: center.x + cos(angle) * baseRadius,
                        y: center.y + sin(angle) * baseRadius
                    )
                    context.fill(
                        Path(ellipseIn: CGRect(x: pt.x - 1.25, y: pt.y - 1.25, width: 2.5, height: 2.5)),
                        with: .color(colors.mutedInk.opacity(0.45))
                    )
                }

                // 每一层虚线工程底轨
                for (index, _) in rings.enumerated() {
                    let ringRadius = max(18.0, baseRadius - 9.0 - CGFloat(index) * 14.0)
                    var track = Path()
                    track.addArc(
                        center: center,
                        radius: ringRadius,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360),
                        clockwise: false
                    )
                    context.stroke(
                        track,
                        with: .color(colors.hairlineBorder),
                        style: StrokeStyle(lineWidth: 7.5, lineCap: .butt, dash: [3, 2.5])
                    )
                }
            }

            // 实色进度圆弧（用 SwiftUI Circle.trim 配合旋转实现高刷平滑过渡）
            ForEach(Array(rings.enumerated()), id: \.element.id) { index, ring in
                let inset = 9.0 + CGFloat(index) * 14.0
                Circle()
                    .trim(from: 0, to: ring.progress)
                    .stroke(
                        ring.tone.resolveColor(in: colors),
                        style: StrokeStyle(lineWidth: 8.0, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .padding(inset)
                    .animation(motion.gaugeSweep.animation(reduceMotion: reduceMotion), value: ring.progress)
            }

            // 环心数字读数
            VStack(spacing: 1) {
                Text(centerCode)
                    .font(typo.microStamp)
                    .foregroundStyle(colors.mutedInk)
                Text(centerScoreText)
                    .font(.system(size: 22, weight: .bold, design: .monospaced))
                    .foregroundStyle(colors.blueprintInk)
                    .monospacedDigit()
                Text(centerLabel)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(colors.mutedInk)
            }
        }
        .frame(width: diameter, height: diameter)
    }
}
