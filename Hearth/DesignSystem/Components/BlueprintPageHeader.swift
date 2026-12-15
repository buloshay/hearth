import SwiftUI

/// 【职责说明】：工程图纸页眉组件，渲染图号编码（如 `SHEET A-01`）、衬线主标题、技术副标、可选右侧操作栏及比例刻度线。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintPageHeader<TrailingContent: View>: View {
    @Environment(\.hearthTheme) private var theme
    private let sheetCode: String
    private let title: String
    private let subtitle: String
    private let statusCode: String
    private let statusTone: TechnicalBadge.Tone
    private let trailingContent: TrailingContent

    /// 【业务意图】：构造带自定义右侧工具区插槽的工程图纸页眉。
    /// 【边界条件】：所有文本支持自适应换行，右侧区域保持紧凑单行对齐。
    /// 【副作用说明】：纯展示容器，无副作用。
    public init(
        sheetCode: String,
        title: String,
        subtitle: String,
        statusCode: String = "LIVE",
        statusTone: TechnicalBadge.Tone = .patina,
        @ViewBuilder trailingContent: () -> TrailingContent
    ) {
        self.sheetCode = sheetCode
        self.title = title
        self.subtitle = subtitle
        self.statusCode = statusCode
        self.statusTone = statusTone
        self.trailingContent = trailingContent()
    }

    /// 【业务意图】：绘制双层图纸标头与底部刻度尺分隔线。
    /// 【边界条件】：自适应明暗模式色彩。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        VStack(alignment: .leading, spacing: spacing.xs) {
            HStack(alignment: .center, spacing: spacing.xs) {
                HStack(spacing: spacing.xs) {
                    Rectangle()
                        .fill(colors.hearthCopper)
                        .frame(width: 10, height: 2)
                    Text(sheetCode)
                        .font(typo.technicalCode)
                        .tracking(1.1)
                        .foregroundStyle(colors.mutedInk)
                        .lineLimit(1)
                }

                Spacer()

                TechnicalBadge(statusCode, tone: statusTone, showsDot: true)
            }

            HStack(alignment: .center, spacing: spacing.sm) {
                Text(title)
                    .font(typo.sheetTitle)
                    .foregroundStyle(colors.blueprintInk)
                    .layoutPriority(1)

                Spacer(minLength: spacing.xs)

                trailingContent
            }

            Text(subtitle)
                .font(typo.captionText)
                .foregroundStyle(colors.mutedInk)

            // 工程比例刻度分割线
            Canvas { context, size in
                var baseLine = Path()
                baseLine.move(to: CGPoint(x: 0, y: size.height - 1))
                baseLine.addLine(to: CGPoint(x: size.width, y: size.height - 1))
                context.stroke(baseLine, with: .color(colors.hairlineBorder), lineWidth: 1.0)

                var ticks = Path()
                let step: CGFloat = 12
                var x: CGFloat = 0
                var index = 0
                while x <= size.width {
                    let tickHeight: CGFloat = (index % 5 == 0) ? 6 : 3
                    ticks.move(to: CGPoint(x: x, y: size.height - 1))
                    ticks.addLine(to: CGPoint(x: x, y: size.height - 1 - tickHeight))
                    x += step
                    index += 1
                }
                context.stroke(ticks, with: .color(colors.blueprintInk.opacity(0.28)), lineWidth: 0.75)
            }
            .frame(height: 8)
            .padding(.top, spacing.xxs)
        }
    }
}

public extension BlueprintPageHeader where TrailingContent == EmptyView {
    /// 【业务意图】：构造无右侧工具插槽的标准工程图纸页眉（向后兼容初代签名）。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    init(
        sheetCode: String,
        title: String,
        subtitle: String,
        statusCode: String = "LIVE",
        statusTone: TechnicalBadge.Tone = .patina
    ) {
        self.init(
            sheetCode: sheetCode,
            title: title,
            subtitle: subtitle,
            statusCode: statusCode,
            statusTone: statusTone
        ) {
            EmptyView()
        }
    }
}
