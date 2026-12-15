import SwiftUI

/// 【职责说明】：带工程图纸编号头（例如 `FIG.01`）与四角定位标线的核心蓝图卡片容器，支持海拔深度与可选点击按压反馈。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 装饰器模式 (Decorator)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)，将边框、阴影与纸张肌理交由主题工厂生产的装饰器完成。
public struct BlueprintCard<Content: View>: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let figureCode: String
    private let title: String
    private let subtitle: String?
    private let badgeText: String?
    private let badgeTone: TechnicalBadge.Tone
    private let elevation: BlueprintElevationLevel
    private let onTap: (() -> Void)?
    private let content: Content

    /// 【业务意图】：构建一张带图号抬头与自定义内容插槽的蓝图卡片，兼容原有调用签名并支持可选副标题、海拔与点击触发。
    /// 【边界条件】：`badgeText` 为空时不渲染右侧印章；`onTap` 非空时启用机械阻尼按压反馈。
    /// 【副作用说明】：纯视图渲染，点击时仅触发感官反馈与外部回调。
    public init(
        figureCode: String,
        title: String,
        subtitle: String? = nil,
        badgeText: String? = nil,
        badgeTone: TechnicalBadge.Tone = .neutral,
        elevation: BlueprintElevationLevel = .drafted,
        onTap: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.figureCode = figureCode
        self.title = title
        self.subtitle = subtitle
        self.badgeText = badgeText
        self.badgeTone = badgeTone
        self.elevation = elevation
        self.onTap = onTap
        self.content = content()
    }

    /// 【业务意图】：渲染卡片主体并根据是否提供 `onTap` 决定使用交互按钮包裹或静态容器。
    /// 【边界条件】：自适应当前 `hearthTheme` 主题色彩。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let motion = theme.makeMotion()

        if let onTap {
            Button {
                sensory.emit(.buttonTap)
                onTap()
            } label: {
                cardSurface
            }
            .buttonStyle(
                MechanicalPressButtonStyle(
                    springAnimation: motion.mechanicalSnap.animation(reduceMotion: reduceMotion)
                )
            )
        } else {
            cardSurface
        }
    }

    /// 卡片真实视觉结构（含图号铭牌、分割线、纸张肌理、海拔投影及定位角标）。
    @ViewBuilder
    private var cardSurface: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let material = theme.makeElevation().material

        VStack(alignment: .leading, spacing: spacing.sm) {
            HStack(alignment: .center, spacing: spacing.xs) {
                Text(figureCode)
                    .font(typo.technicalCode)
                    .foregroundStyle(colors.hearthCopper)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(colors.hearthCopperWash)
                    .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(typo.sectionTitle)
                        .foregroundStyle(colors.blueprintInk)
                        .lineLimit(1)

                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(typo.captionText)
                            .foregroundStyle(colors.mutedInk)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: spacing.xs)

                if let badgeText {
                    TechnicalBadge(badgeText, tone: badgeTone)
                }
            }

            Rectangle()
                .fill(colors.hairlineBorder)
                .frame(height: spacing.hairlineWidth)

            content
        }
        .padding(spacing.md)
        .background(
            RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous)
                .fill(colors.vellumSurface)
        )
        .decorated(by: WarmPaperGrainDecorator(grainColor: colors.blueprintInk, opacity: material.paperGrainOpacity))
        .decorated(by: theme.makeFrameDecorator())
        .decorated(by: theme.makeElevationDecorator(level: elevation))
    }
}
