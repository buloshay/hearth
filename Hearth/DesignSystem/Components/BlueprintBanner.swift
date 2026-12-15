import SwiftUI

/// 【职责说明】：页内全局状态横幅组件，用于醒目呈现「示例数据预览模式」、存储降级警告或系统巡检提示。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintBanner: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let code: String
    private let title: String
    private let message: String
    private let tone: TechnicalBadge.Tone
    private let actionTitle: String?
    private let onAction: (() -> Void)?
    private let onDismiss: (() -> Void)?

    /// 【业务意图】：构造工程图纸内嵌提示横幅。
    /// 【边界条件】：动作按钮与关闭按钮均为可选。
    /// 【副作用说明】：点击动作或关闭按钮时触发感官反馈与回调。
    public init(
        code: String,
        title: String,
        message: String,
        tone: TechnicalBadge.Tone = .copper,
        actionTitle: String? = nil,
        onAction: (() -> Void)? = nil,
        onDismiss: (() -> Void)? = nil
    ) {
        self.code = code
        self.title = title
        self.message = message
        self.tone = tone
        self.actionTitle = actionTitle
        self.onAction = onAction
        self.onDismiss = onDismiss
    }

    /// 【业务意图】：渲染左端色条、等宽技术角标、横幅标题正文及操作链接。
    /// 【边界条件】：自适应明暗模式色彩与宽度换行。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let accent = resolveToneColor(colors: colors)

        HStack(alignment: .top, spacing: spacing.sm) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(accent)
                .frame(width: 3.5)

            VStack(alignment: .leading, spacing: spacing.xs) {
                HStack(spacing: spacing.xs) {
                    TechnicalBadge(code, tone: tone, showsDot: true)

                    Text(title)
                        .font(typo.bodyStrong)
                        .foregroundStyle(colors.blueprintInk)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    if let onDismiss {
                        Button {
                            sensory.emit(.buttonTap)
                            onDismiss()
                        } label: {
                            Image(systemName: HearthSymbolCatalog.Action.close)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(colors.mutedInk)
                                .padding(4)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("收起横幅")
                    }
                }

                Text(message)
                    .font(typo.captionText)
                    .foregroundStyle(colors.mutedInk)
                    .fixedSize(horizontal: false, vertical: true)

                if let actionTitle, let onAction {
                    Button {
                        sensory.emit(.buttonTap)
                        onAction()
                    } label: {
                        HStack(spacing: 4) {
                            Text(actionTitle)
                                .font(.system(size: 12, weight: .semibold))
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(accent)
                        .padding(.top, 2)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous)
                .fill(accent.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous)
                .strokeBorder(accent.opacity(0.42), lineWidth: spacing.hairlineWidth)
        )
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
