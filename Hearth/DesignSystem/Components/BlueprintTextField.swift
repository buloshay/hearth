import SwiftUI
import UIKit

/// 【职责说明】：纯自建蓝图工程单行文本输入控件，替代系统默认灰底 `TextField`，配备等宽前缀码、标题标签、聚焦铜框动画、单位后缀与红铅笔错误态。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintTextField: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isFocused: Bool

    private let code: String
    private let title: String
    @Binding private var text: String
    private let placeholder: String
    private let unitLabel: String?
    private let errorMessage: String?
    private let keyboardType: UIKeyboardType
    private let autocapitalization: TextInputAutocapitalization
    private let accessibilityID: String?

    /// 【业务意图】：构造工程蓝图单行输入框。
    /// 【边界条件】：`errorMessage` 非空时切换红铅笔边框并展示内联校验说明。
    /// 【副作用说明】：编辑并触发清空钮时发出轻触感官反馈。
    public init(
        code: String,
        title: String,
        text: Binding<String>,
        placeholder: String = "",
        unitLabel: String? = nil,
        errorMessage: String? = nil,
        keyboardType: UIKeyboardType = .default,
        autocapitalization: TextInputAutocapitalization = .sentences,
        accessibilityID: String? = nil
    ) {
        self.code = code
        self.title = title
        self._text = text
        self.placeholder = placeholder
        self.unitLabel = unitLabel
        self.errorMessage = errorMessage
        self.keyboardType = keyboardType
        self.autocapitalization = autocapitalization
        self.accessibilityID = accessibilityID
    }

    /// 【业务意图】：渲染带标签、凹槽硫酸纸输入框与校验提示条的完整组件。
    /// 【边界条件】：自适应明暗模式对比度与 44pt 最小触控高度。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()
        let hasError = !(errorMessage?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)

        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(code)
                    .font(typo.microStamp)
                    .foregroundStyle(hasError ? colors.redPencilAlert : colors.hearthCopper)
                Text(title)
                    .font(typo.bodyStrong)
                    .foregroundStyle(colors.blueprintInk)
            }

            HStack(spacing: spacing.xs) {
                fieldBody(colors: colors, typo: typo)

                if let unitLabel, !unitLabel.isEmpty {
                    Text(unitLabel)
                        .font(typo.technicalCode)
                        .foregroundStyle(colors.mutedInk)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                                .fill(colors.vellumSurface)
                        )
                }

                if !text.isEmpty {
                    Button {
                        sensory.emit(.buttonTap)
                        text = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(colors.mutedInk)
                            .padding(4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("清空\(title)")
                }
            }
            .padding(.horizontal, spacing.sm)
            .frame(minHeight: spacing.minTouchTarget)
            .background(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .fill(isFocused ? colors.vellumSurface : colors.recessedSurface.opacity(0.75))
            )
            .overlay(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .strokeBorder(
                        hasError ? colors.redPencilAlert : (isFocused ? colors.hearthCopper : colors.hairlineBorder),
                        lineWidth: (isFocused || hasError) ? spacing.technicalStrokeWidth : spacing.hairlineWidth
                    )
            )
            .animation(motion.mechanicalSnap.animation(reduceMotion: reduceMotion), value: isFocused)

            if let errorMessage, hasError {
                HStack(spacing: 4) {
                    Image(systemName: HearthSymbolCatalog.Action.alert)
                        .font(.system(size: 10, weight: .semibold))
                    Text(errorMessage)
                        .font(typo.captionText)
                }
                .foregroundStyle(colors.redPencilAlert)
            }
        }
    }

    @ViewBuilder
    private func fieldBody(colors: BlueprintColorTokens, typo: BlueprintTypographyTokens) -> some View {
        let base = TextField(
            "",
            text: $text,
            prompt: Text(placeholder).foregroundStyle(colors.mutedInk.opacity(0.72))
        )
        .font(typo.bodyText)
        .foregroundStyle(colors.blueprintInk)
        .tint(colors.hearthCopper)
        .keyboardType(keyboardType)
        .textInputAutocapitalization(autocapitalization)
        .autocorrectionDisabled()
        .focused($isFocused)

        if let accessibilityID {
            base.accessibilityIdentifier(accessibilityID)
        } else {
            base
        }
    }
}

/// 【职责说明】：纯自建蓝图多行工程备注文本域控件，配备等宽角标、字符计数器与硫酸纸凹槽底面。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintTextEditor: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var isFocused: Bool

    private let code: String
    private let title: String
    @Binding private var text: String
    private let placeholder: String
    private let minHeight: CGFloat

    /// 【业务意图】：构造工程蓝图多行文本编辑框。
    /// 【边界条件】：`minHeight` 最小 88pt。
    /// 【副作用说明】：修改外部文本绑定。
    public init(
        code: String,
        title: String,
        text: Binding<String>,
        placeholder: String = "",
        minHeight: CGFloat = 96
    ) {
        self.code = code
        self.title = title
        self._text = text
        self.placeholder = placeholder
        self.minHeight = max(88, minHeight)
    }

    /// 【业务意图】：渲染多行备注区域与占位提示层。
    /// 【边界条件】：自适配明暗背景，屏蔽原生 `TextEditor` 白色系统衬底。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()

        VStack(alignment: .leading, spacing: 6) {
            HStack {
                HStack(spacing: 6) {
                    Text(code)
                        .font(typo.microStamp)
                        .foregroundStyle(colors.hearthCopper)
                    Text(title)
                        .font(typo.bodyStrong)
                        .foregroundStyle(colors.blueprintInk)
                }
                Spacer()
                Text("\(text.count) 字")
                    .font(typo.microStamp)
                    .foregroundStyle(colors.mutedInk)
            }

            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder)
                        .font(typo.bodyText)
                        .foregroundStyle(colors.mutedInk.opacity(0.72))
                        .padding(.horizontal, spacing.sm)
                        .padding(.vertical, spacing.sm)
                        .allowsHitTesting(false)
                }

                TextEditor(text: $text)
                    .font(typo.bodyText)
                    .foregroundStyle(colors.blueprintInk)
                    .tint(colors.hearthCopper)
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, spacing.xs)
                    .padding(.vertical, 4)
                    .focused($isFocused)
                    .frame(minHeight: minHeight)
            }
            .background(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .fill(isFocused ? colors.vellumSurface : colors.recessedSurface.opacity(0.75))
            )
            .overlay(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .strokeBorder(
                        isFocused ? colors.hearthCopper : colors.hairlineBorder,
                        lineWidth: isFocused ? spacing.technicalStrokeWidth : spacing.hairlineWidth
                    )
            )
            .animation(motion.mechanicalSnap.animation(reduceMotion: reduceMotion), value: isFocused)
        }
    }
}
