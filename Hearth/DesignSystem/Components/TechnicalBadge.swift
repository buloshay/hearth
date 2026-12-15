import SwiftUI

/// 【职责说明】：工程印章式状态微标组件（例如 `READY`、`ACTIVE`、`IN SERVICE`），替代系统默认圆角胶囊标签。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 抽象工厂消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，所有色值与字体均从 `hearthTheme` 获取。
public struct TechnicalBadge: View {
    /// 印章视觉语义极性。
    public enum Tone: Sendable {
        /// 普通普鲁士蓝墨框。
        case neutral
        /// 暖陶土铜强调框。
        case copper
        /// 氧化铜绿健康框。
        case patina
        /// 红铅笔警告框。
        case alert
        /// 陈旧黄铜估值/档期框。
        case brass
    }

    @Environment(\.hearthTheme) private var theme
    private let text: String
    private let tone: Tone
    private let isDashed: Bool
    private let systemImage: String?
    private let showsDot: Bool

    /// 【业务意图】：构造工程印章标签，支持可选前置图标与信号脉冲小圆点。
    /// 【边界条件】：建议传入简短大写英文或中文状态码（如 `"READY"`、`"保修中"`）。
    /// 【副作用说明】：纯只读视图渲染。
    public init(
        _ text: String,
        tone: Tone = .neutral,
        isDashed: Bool = false,
        systemImage: String? = nil,
        showsDot: Bool = false
    ) {
        self.text = text
        self.tone = tone
        self.isDashed = isDashed
        self.systemImage = systemImage
        self.showsDot = showsDot
    }

    /// 【业务意图】：渲染带细边框与等宽技术字体的印章标记。
    /// 【边界条件】：自动适配当前主题工厂提供的明暗色彩。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let accent = resolveToneColor(colors: colors)

        HStack(spacing: spacing.xxs) {
            if showsDot {
                Circle()
                    .fill(accent)
                    .frame(width: 5, height: 5)
            }
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: BlueprintIconScale.micro.rawValue, weight: .semibold))
            }
            Text(text)
                .font(typo.technicalCode)
                .tracking(0.8)
        }
        .foregroundStyle(accent)
        .padding(.horizontal, spacing.xs)
        .padding(.vertical, spacing.xxs)
        .background(
            RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                .fill(accent.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                .strokeBorder(
                    accent.opacity(0.65),
                    style: StrokeStyle(
                        lineWidth: spacing.hairlineWidth,
                        dash: isDashed ? [3, 2] : []
                    )
                )
        )
    }

    /// 【业务意图】：根据语义极性映射到当前主题令牌色彩。
    /// 【边界条件】：覆盖所有 `Tone` 分支。
    /// 【副作用说明】：无副作用。
    private func resolveToneColor(colors: BlueprintColorTokens) -> Color {
        switch tone {
        case .neutral:
            return colors.blueprintInk
        case .copper:
            return colors.hearthCopper
        case .patina:
            return colors.patinaGreen
        case .alert:
            return colors.redPencilAlert
        case .brass:
            return colors.agedBrass
        }
    }
}
