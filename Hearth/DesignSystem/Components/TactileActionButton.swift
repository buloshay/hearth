import SwiftUI

/// 【职责说明】：纯自建机械阻尼触觉按钮组件，彻底替代系统默认 `ButtonStyle`，提供多层级变体、按压缩放与感官反馈联动。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 策略模式消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct TactileActionButton: View {
    /// 按钮视觉层级样式。
    public enum Variant: Sendable {
        /// 暖陶土铜实心主操作按钮。
        case primaryCopper
        /// 普鲁士蓝线框次级操作按钮。
        case blueprintOutline
        /// 透明幽灵线稿按钮（适合次要辅助操作）。
        case ghostInk
        /// 红铅笔警示/高危破坏性操作按钮。
        case destructiveAlert
    }

    /// 按钮尺寸密度。
    public enum Size: Sendable {
        /// 紧凑尺寸（适合工具栏与卡片内副按钮）。
        case compact
        /// 标准尺寸（最小 44pt 触控热区）。
        case regular
        /// 醒目主控尺寸（适合引导页确认与主动作）。
        case large
    }

    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let code: String
    private let title: String
    private let systemImage: String
    private let variant: Variant
    private let size: Size
    private let isLoading: Bool
    private let isDisabled: Bool
    private let sensoryEvent: SensoryInteractionEvent?
    private let action: () -> Void

    /// 【业务意图】：构造可交互的工程机械按键，保持兼容原有 5 参数便捷调用同时支持加载/禁用/尺寸与自定义感官事件。
    /// 【边界条件】：禁用或加载中点击被安全拦截，不执行回调。
    /// 【副作用说明】：点击自动通过 `hearthSensory` 触发相应触觉与机械音反馈，并执行外部 `action`。
    public init(
        code: String,
        title: String,
        systemImage: String,
        variant: Variant = .blueprintOutline,
        size: Size = .regular,
        isLoading: Bool = false,
        isDisabled: Bool = false,
        sensoryEvent: SensoryInteractionEvent? = nil,
        action: @escaping () -> Void
    ) {
        self.code = code
        self.title = title
        self.systemImage = systemImage
        self.variant = variant
        self.size = size
        self.isLoading = isLoading
        self.isDisabled = isDisabled
        self.sensoryEvent = sensoryEvent
        self.action = action
    }

    /// 【业务意图】：渲染自定义按键结构并绑定机械按压阻尼样式。
    /// 【边界条件】：常规与大号尺寸严格保证不低于 44pt 最小可触控高度。
    /// 【副作用说明】：触发感官协调器事件并回调 `action`。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()
        let palette = resolvePalette(colors: colors)
        let effectiveDisabled = isDisabled || isLoading

        Button {
            guard !effectiveDisabled else { return }
            let event = sensoryEvent ?? defaultSensoryEvent
            sensory.emit(event)
            action()
        } label: {
            HStack(spacing: spacing.xs) {
                if !code.isEmpty {
                    Text(code)
                        .font(typo.technicalCode)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                                .fill(palette.codeBackground)
                        )
                }

                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .tint(palette.foreground)
                } else {
                    Image(systemName: systemImage)
                        .font(.system(size: size == .compact ? 12 : 13, weight: .semibold))
                }

                Text(title)
                    .font(.system(size: size == .compact ? 13 : 14, weight: .semibold))
                    .lineLimit(1)

                Spacer(minLength: 0)

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 11, weight: .semibold))
                    .opacity(effectiveDisabled ? 0.35 : 0.72)
            }
            .foregroundStyle(palette.foreground)
            .padding(.horizontal, size == .compact ? spacing.xs : spacing.sm)
            .padding(.vertical, size == .compact ? spacing.xs : spacing.sm)
            .frame(minHeight: minHeight(spacing: spacing))
            .background(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .fill(palette.background)
            )
            .overlay(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .strokeBorder(palette.border, lineWidth: spacing.technicalStrokeWidth)
            )
            .opacity(effectiveDisabled ? 0.56 : 1.0)
        }
        .buttonStyle(
            MechanicalPressButtonStyle(
                springAnimation: motion.mechanicalSnap.animation(reduceMotion: reduceMotion)
            )
        )
        .disabled(effectiveDisabled)
    }

    /// 根据按钮变体推导默认感官联动事件。
    private var defaultSensoryEvent: SensoryInteractionEvent {
        switch variant {
        case .primaryCopper:
            return .primaryAction
        case .blueprintOutline, .ghostInk:
            return .buttonTap
        case .destructiveAlert:
            return .warning
        }
    }

    /// 根据尺寸密度确定最小触控高度。
    private func minHeight(spacing: BlueprintSpacingTokens) -> CGFloat {
        switch size {
        case .compact: return 36
        case .regular: return spacing.minTouchTarget
        case .large: return 50
        }
    }

    /// 映射各变体的前景色、底色、边框与前缀码衬底。
    private func resolvePalette(
        colors: BlueprintColorTokens
    ) -> (foreground: Color, background: Color, border: Color, codeBackground: Color) {
        switch variant {
        case .primaryCopper:
            return (
                colors.inverseInk,
                colors.hearthCopper,
                colors.hearthCopper,
                colors.inverseInk.opacity(0.18)
            )
        case .blueprintOutline:
            return (
                colors.blueprintInk,
                colors.vellumSurface,
                colors.blueprintInk.opacity(0.35),
                colors.hearthCopperWash
            )
        case .ghostInk:
            return (
                colors.blueprintInk,
                Color.clear,
                colors.hairlineBorder,
                colors.recessedSurface
            )
        case .destructiveAlert:
            return (
                colors.redPencilAlert,
                colors.redPencilWash,
                colors.redPencilAlert.opacity(0.65),
                colors.redPencilAlert.opacity(0.16)
            )
        }
    }
}

/// 【职责说明】：机械按压阻尼按钮样式，提供 0.975 微缩回弹与清晰按压不透明度反馈。
/// 【设计模式】：策略模式 (Strategy / SwiftUI `ButtonStyle`)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MechanicalPressButtonStyle: ButtonStyle {
    private let springAnimation: Animation

    /// 【业务意图】：构造可自定义弹簧曲线的按压样式。
    /// 【边界条件】：默认使用标准机械回弹动画。
    /// 【副作用说明】：无副作用。
    public init(springAnimation: Animation = .spring(response: 0.22, dampingFraction: 0.72)) {
        self.springAnimation = springAnimation
    }

    /// 【业务意图】：根据按压态驱动弹簧缩放动画。
    /// 【边界条件】：微动画持续时长克制，保证高刷下跟手顺滑。
    /// 【副作用说明】：无副作用。
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(springAnimation, value: configuration.isPressed)
    }
}
