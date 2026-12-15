import SwiftUI

/// 【职责说明】：蓝图空状态引导卡片，采用矢量定位准星图元、图号标头与主/次操作按钮，明确告知当前无数据原因与下一步路径。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintEmptyStateView: View {
    @Environment(\.hearthTheme) private var theme

    private let figureCode: String
    private let systemImage: String
    private let title: String
    private let message: String
    private let primaryActionTitle: String?
    private let primaryActionCode: String
    private let primaryActionSymbol: String
    private let onPrimaryAction: (() -> Void)?
    private let secondaryActionTitle: String?
    private let onSecondaryAction: (() -> Void)?

    /// 【业务意图】：构造工程风格空状态缺省面板。
    /// 【边界条件】：主次按钮均可选，仅在传入标题与回调时呈现。
    /// 【副作用说明】：纯展示容器，操作透传至外部回调。
    public init(
        figureCode: String = "EMPTY-00",
        systemImage: String = "square.dashed",
        title: String,
        message: String,
        primaryActionTitle: String? = nil,
        primaryActionCode: String = "LOAD",
        primaryActionSymbol: String = "tray.and.arrow.down",
        onPrimaryAction: (() -> Void)? = nil,
        secondaryActionTitle: String? = nil,
        onSecondaryAction: (() -> Void)? = nil
    ) {
        self.figureCode = figureCode
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.primaryActionTitle = primaryActionTitle
        self.primaryActionCode = primaryActionCode
        self.primaryActionSymbol = primaryActionSymbol
        self.onPrimaryAction = onPrimaryAction
        self.secondaryActionTitle = secondaryActionTitle
        self.onSecondaryAction = onSecondaryAction
    }

    /// 【业务意图】：渲染居中工程空画布插图、标题文案与操作按钮区。
    /// 【边界条件】：自动适应不同容器宽度。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        VStack(spacing: spacing.md) {
            ZStack {
                Circle()
                    .stroke(
                        colors.hairlineBorder,
                        style: StrokeStyle(lineWidth: 1, dash: [4, 4])
                    )
                    .frame(width: 78, height: 78)

                BlueprintCrosshairMark(color: colors.hearthCopper.opacity(0.35), size: 68)

                Image(systemName: systemImage)
                    .font(.system(size: BlueprintIconScale.hero.rawValue, weight: .light))
                    .foregroundStyle(colors.blueprintInk)
            }

            VStack(spacing: spacing.xs) {
                TechnicalBadge(figureCode, tone: .neutral, isDashed: true)

                Text(title)
                    .font(typo.sectionTitle)
                    .foregroundStyle(colors.blueprintInk)
                    .multilineTextAlignment(.center)

                Text(message)
                    .font(typo.captionText)
                    .foregroundStyle(colors.mutedInk)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let primaryActionTitle, let onPrimaryAction {
                TactileActionButton(
                    code: primaryActionCode,
                    title: primaryActionTitle,
                    systemImage: primaryActionSymbol,
                    variant: .primaryCopper,
                    action: onPrimaryAction
                )
            }

            if let secondaryActionTitle, let onSecondaryAction {
                TactileActionButton(
                    code: "ALT",
                    title: secondaryActionTitle,
                    systemImage: HearthSymbolCatalog.Action.spark,
                    variant: .blueprintOutline,
                    size: .compact,
                    action: onSecondaryAction
                )
            }
        }
        .padding(spacing.lg)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous)
                .fill(colors.vellumSurface.opacity(0.9))
        )
        .overlay(
            RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous)
                .strokeBorder(
                    colors.hairlineBorder,
                    style: StrokeStyle(lineWidth: spacing.hairlineWidth, dash: [6, 4])
                )
        )
    }
}
