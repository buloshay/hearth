import SwiftUI

/// 【职责说明】：工程仪表盘式圆形进度环，融合外圈虚线参考轨、刻度分度点与高刷阻尼圆弧扫描动画。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintProgressRing: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let progress: Double
    private let code: String
    private let valueText: String
    private let label: String
    private let tone: TechnicalBadge.Tone
    private let diameter: CGFloat

    /// 【业务意图】：构造精密刻度进度环。
    /// 【边界条件】：`progress` 自动钳位至 `0.0...1.0`；`diameter` 最小钳位 `72pt`。
    /// 【副作用说明】：纯展示组件，无副作用。
    public init(
        progress: Double,
        code: String,
        valueText: String,
        label: String,
        tone: TechnicalBadge.Tone = .copper,
        diameter: CGFloat = 112
    ) {
        self.progress = min(max(0.0, progress), 1.0)
        self.code = code
        self.valueText = valueText
        self.label = label
        self.tone = tone
        self.diameter = max(72, diameter)
    }

    /// 【业务意图】：绘制分度虚线轨道、实色进度圆弧与中心等宽数字读数。
    /// 【边界条件】：支持系统减弱动态效果时平滑过渡。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let motion = theme.makeMotion()
        let accent = resolveToneColor(colors: colors)

        ZStack {
            // 外圈 12 分度工程刻度点
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let radius = min(size.width, size.height) * 0.48
                for idx in 0..<12 {
                    let angle = (Double(idx) / 12.0) * 2.0 * .pi - .pi / 2
                    let pt = CGPoint(
                        x: center.x + cos(angle) * radius,
                        y: center.y + sin(angle) * radius
                    )
                    let dot = Path(ellipseIn: CGRect(x: pt.x - 1.25, y: pt.y - 1.25, width: 2.5, height: 2.5))
                    context.fill(dot, with: .color(colors.mutedInk.opacity(0.45)))
                }
            }

            // 底轨虚线环
            Circle()
                .stroke(
                    colors.hairlineBorder,
                    style: StrokeStyle(lineWidth: 6, lineCap: .butt, dash: [4, 3])
                )
                .padding(10)

            // 扫描进度圆弧
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    accent,
                    style: StrokeStyle(lineWidth: 6.5, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .padding(10)
                .animation(motion.gaugeSweep.animation(reduceMotion: reduceMotion), value: progress)

            // 中心读数铭牌
            VStack(spacing: 1) {
                Text(code)
                    .font(typo.microStamp)
                    .foregroundStyle(colors.mutedInk)
                Text(valueText)
                    .font(typo.metricDisplay)
                    .foregroundStyle(colors.blueprintInk)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(label)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(colors.mutedInk)
                    .lineLimit(1)
            }
            .padding(.horizontal, 16)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) \(valueText)")
    }

    private func resolveToneColor(colors: BlueprintColorTokens) -> Color {
        switch tone {
        case .neutral: return colors.blueprintInk
        case .copper: return colors.hearthCopper
        case .patina: return colors.patinaGreen
        case .alert: return colors.redPencilAlert
        case .brass: return colors.agedBrass
        }
    }
}

/// 【职责说明】：水平工程线性计量仪表，提供分格刻度条、阈值预警标线与左右等宽读数。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintLinearGauge: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let code: String
    private let title: String
    private let valueText: String
    private let progress: Double
    private let warningThreshold: Double?
    private let tone: TechnicalBadge.Tone

    /// 【业务意图】：构造水平工程仪表条。
    /// 【边界条件】：`progress` 钳位在 `0.0...1.0`；可选 `warningThreshold` 绘制红铅笔警戒标尺线。
    /// 【副作用说明】：无副作用。
    public init(
        code: String,
        title: String,
        valueText: String,
        progress: Double,
        warningThreshold: Double? = nil,
        tone: TechnicalBadge.Tone = .patina
    ) {
        self.code = code
        self.title = title
        self.valueText = valueText
        self.progress = min(max(0.0, progress), 1.0)
        self.warningThreshold = warningThreshold.map { min(max(0.0, $0), 1.0) }
        self.tone = tone
    }

    /// 【业务意图】：渲染标题读数、凹槽刻度条与阈值标记。
    /// 【边界条件】：自适应不同宽度。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()
        let fillColor = resolveToneColor(colors: colors)

        VStack(alignment: .leading, spacing: spacing.xxs) {
            HStack(alignment: .firstTextBaseline) {
                Text(code)
                    .font(typo.microStamp)
                    .foregroundStyle(colors.mutedInk)
                Text(title)
                    .font(typo.captionText)
                    .foregroundStyle(colors.blueprintInk)
                Spacer()
                Text(valueText)
                    .font(typo.monoBody)
                    .fontWeight(.semibold)
                    .foregroundStyle(fillColor)
                    .monospacedDigit()
            }

            GeometryReader { proxy in
                let width = max(1, proxy.size.width)
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                        .fill(colors.recessedSurface)
                        .frame(height: 12)
                        .overlay(
                            RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                        )

                    RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                        .fill(fillColor)
                        .frame(width: max(4, width * progress), height: 12)
                        .animation(motion.gaugeSweep.animation(reduceMotion: reduceMotion), value: progress)

                    // 10 等分刻度网格线
                    Canvas { context, size in
                        var path = Path()
                        for i in 1..<10 {
                            let x = size.width * CGFloat(i) / 10.0
                            path.move(to: CGPoint(x: x, y: 1))
                            path.addLine(to: CGPoint(x: x, y: size.height - 1))
                        }
                        context.stroke(path, with: .color(colors.vellumSurface.opacity(0.45)), lineWidth: 0.75)
                    }
                    .frame(height: 12)

                    if let threshold = warningThreshold {
                        Rectangle()
                            .fill(colors.redPencilAlert)
                            .frame(width: 2, height: 16)
                            .offset(x: max(0, min(width - 2, width * threshold)))
                    }
                }
            }
            .frame(height: 16)
        }
    }

    private func resolveToneColor(colors: BlueprintColorTokens) -> Color {
        switch tone {
        case .neutral: return colors.blueprintInk
        case .copper: return colors.hearthCopper
        case .patina: return colors.patinaGreen
        case .alert: return colors.redPencilAlert
        case .brass: return colors.agedBrass
        }
    }
}
