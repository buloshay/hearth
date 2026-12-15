import SwiftUI

/// 【职责说明】：等宽数字核心指标读数器，用于在蓝图卡片中精确展示资产估值、件数与维保倒计时。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct MetricReadout: View {
    @Environment(\.hearthTheme) private var theme
    private let code: String
    private let label: String
    private let value: String
    private let unit: String?
    private let accentCopper: Bool
    private let footnote: String?
    private let tone: TechnicalBadge.Tone?

    /// 【业务意图】：构造工程数字读数器面板，兼容旧参数同时支持可选语义极性色与底注趋势说明。
    /// 【边界条件】：`unit` 可选；`value` 使用等宽数字字体确保动态更新时零抖动。
    /// 【副作用说明】：纯展示组件，无副作用。
    public init(
        code: String,
        label: String,
        value: String,
        unit: String? = nil,
        accentCopper: Bool = false,
        footnote: String? = nil,
        tone: TechnicalBadge.Tone? = nil
    ) {
        self.code = code
        self.label = label
        self.value = value
        self.unit = unit
        self.accentCopper = accentCopper
        self.footnote = footnote
        self.tone = tone
    }

    /// 【业务意图】：渲染带编号下标、读数、单位角标与可选脚注的仪表盘单元格。
    /// 【边界条件】：支持多尺寸屏幕自动收缩文本防止截断。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let valueColor = resolveValueColor(colors: colors)

        VStack(alignment: .leading, spacing: spacing.xxs) {
            Text(code)
                .font(typo.technicalCode)
                .foregroundStyle(colors.mutedInk)

            HStack(alignment: .firstTextBaseline, spacing: spacing.xxs) {
                Text(value)
                    .font(typo.metricDisplay)
                    .foregroundStyle(valueColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)

                if let unit, !unit.isEmpty {
                    Text(unit)
                        .font(typo.technicalCode)
                        .foregroundStyle(colors.mutedInk)
                }
            }

            Text(label)
                .font(typo.captionText)
                .foregroundStyle(colors.mutedInk)
                .lineLimit(1)

            if let footnote, !footnote.isEmpty {
                Text(footnote)
                    .font(typo.microStamp)
                    .foregroundStyle(valueColor.opacity(0.85))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                .fill(colors.recessedSurface.opacity(0.65))
        )
        .overlay(
            RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
        )
    }

    /// 根据显式语义极性或铜色开关解析读数主色调。
    private func resolveValueColor(colors: BlueprintColorTokens) -> Color {
        if let tone {
            switch tone {
            case .neutral: return colors.blueprintInk
            case .copper: return colors.hearthCopper
            case .patina: return colors.patinaGreen
            case .alert: return colors.redPencilAlert
            case .brass: return colors.agedBrass
            }
        }
        return accentCopper ? colors.hearthCopper : colors.blueprintInk
    }
}
