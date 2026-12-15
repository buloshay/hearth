import SwiftUI

/// 【职责说明】：纯自建蓝图工程搜索栏组件，替代系统默认 `.searchable` 灰色输入栏，提供凹槽硫酸纸背景、焦点铜框与清除按钮。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintSearchBar: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isFocused: Bool

    @Binding private var text: String
    private let code: String
    private let placeholder: String
    private let showsCancelWhenFocused: Bool
    private let onSubmit: (() -> Void)?

    /// 【业务意图】：构造工程蓝图搜索输入框。
    /// 【边界条件】：清空或提交时发出轻微机械触觉反馈。
    /// 【副作用说明】：修改输入文本绑定并控制焦点状态。
    public init(
        text: Binding<String>,
        code: String = "QRY",
        placeholder: String = "检索资产名称、品牌、房间或维保单...",
        showsCancelWhenFocused: Bool = true,
        onSubmit: (() -> Void)? = nil
    ) {
        self._text = text
        self.code = code
        self.placeholder = placeholder
        self.showsCancelWhenFocused = showsCancelWhenFocused
        self.onSubmit = onSubmit
    }

    /// 【业务意图】：渲染带焦点铜框切换动画的自建搜索栏。
    /// 【边界条件】：自适应明暗模式对比度与 44pt 触控高度。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()

        HStack(spacing: spacing.xs) {
            HStack(spacing: spacing.xs) {
                Image(systemName: HearthSymbolCatalog.Action.search)
                    .font(.system(size: BlueprintIconScale.compact.rawValue, weight: .semibold))
                    .foregroundStyle(isFocused ? colors.hearthCopper : colors.mutedInk)

                Text(code)
                    .font(typo.microStamp)
                    .foregroundStyle(isFocused ? colors.hearthCopper : colors.mutedInk)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                            .fill(isFocused ? colors.hearthCopperWash : colors.vellumSurface)
                    )

                TextField(
                    "",
                    text: $text,
                    prompt: Text(placeholder).foregroundStyle(colors.mutedInk.opacity(0.78))
                )
                .font(typo.bodyText)
                .foregroundStyle(colors.blueprintInk)
                .tint(colors.hearthCopper)
                .focused($isFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .onSubmit {
                    sensory.emit(.buttonTap)
                    onSubmit?()
                }

                if !text.isEmpty {
                    Button {
                        sensory.emit(.buttonTap)
                        text = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(colors.mutedInk)
                            .padding(4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("清空搜索内容")
                }
            }
            .padding(.horizontal, spacing.sm)
            .frame(minHeight: spacing.minTouchTarget)
            .background(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .fill(isFocused ? colors.vellumSurface : colors.recessedSurface.opacity(0.85))
            )
            .overlay(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .strokeBorder(
                        isFocused ? colors.hearthCopper : colors.hairlineBorder,
                        lineWidth: isFocused ? spacing.technicalStrokeWidth : spacing.hairlineWidth
                    )
            )
            .animation(motion.mechanicalSnap.animation(reduceMotion: reduceMotion), value: isFocused)

            if showsCancelWhenFocused && (isFocused || !text.isEmpty) {
                Button {
                    sensory.emit(.buttonTap)
                    text = ""
                    isFocused = false
                } label: {
                    Text("取消")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(colors.hearthCopper)
                        .padding(.horizontal, spacing.xs)
                        .frame(minHeight: spacing.minTouchTarget)
                }
                .buttonStyle(.plain)
                .transition(.opacity.combined(with: .move(edge: .trailing)))
            }
        }
        .animation(motion.mechanicalSnap.animation(reduceMotion: reduceMotion), value: isFocused || !text.isEmpty)
    }
}
