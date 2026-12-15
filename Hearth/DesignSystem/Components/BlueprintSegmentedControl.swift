import SwiftUI

/// 【职责说明】：工程分段控制器描述符，支持可选等宽编号前缀与可读文本。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintSegmentOption<SelectionValue: Hashable & Sendable>: Identifiable, Sendable {
    /// 选中绑定的底层值。
    public let value: SelectionValue
    /// 可选等宽前缀编号（例如 `"01"`）。
    public let code: String?
    /// 展示文本标题。
    public let title: String
    /// 可选无障碍测试标识符。
    public let accessibilityID: String?

    /// 唯一标识。
    public var id: SelectionValue { value }

    /// 【业务意图】：构造分段选择项描述。
    /// 【边界条件】：`title` 建议简短单行展示。
    /// 【副作用说明】：无副作用。
    public init(value: SelectionValue, code: String? = nil, title: String, accessibilityID: String? = nil) {
        self.value = value
        self.code = code
        self.title = title
        self.accessibilityID = accessibilityID
    }
}

/// 【职责说明】：纯自建导轨游标式分段选择控件，替代系统默认 `Picker(.segmented)`，内置共享游标滑块与感官联动。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 共享几何元素转场。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public struct BlueprintSegmentedControl<SelectionValue: Hashable & Sendable>: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var indicatorNamespace

    private let options: [BlueprintSegmentOption<SelectionValue>]
    @Binding private var selection: SelectionValue

    /// 【业务意图】：构造工程导轨分段选择器。
    /// 【边界条件】：建议选项数量控制在 `2...5` 项以保持清晰单手点击面积。
    /// 【副作用说明】：切换选项时更新绑定值并触发 `.tabSwitch` 触觉与滑动音效。
    public init(
        options: [BlueprintSegmentOption<SelectionValue>],
        selection: Binding<SelectionValue>
    ) {
        self.options = options
        self._selection = selection
    }

    /// 【业务意图】：渲染机械凹槽底板与可动画滑动的选中标尺块。
    /// 【边界条件】：自适应明暗主题与减弱动态效果设置。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()

        HStack(spacing: spacing.xxs) {
            ForEach(options) { option in
                let isSelected = option.value == selection
                Button {
                    guard !isSelected else { return }
                    sensory.emit(.tabSwitch)
                    withAnimation(motion.cursorGlide.animation(reduceMotion: reduceMotion)) {
                        selection = option.value
                    }
                } label: {
                    HStack(spacing: 4) {
                        if let code = option.code, !code.isEmpty {
                            Text(code)
                                .font(typo.microStamp)
                                .foregroundStyle(isSelected ? colors.hearthCopper : colors.mutedInk.opacity(0.8))
                        }

                        Text(option.title)
                            .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? colors.blueprintInk : colors.mutedInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 36)
                    .padding(.horizontal, spacing.xs)
                    .background(
                        ZStack {
                            if isSelected {
                                RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                                    .fill(colors.vellumSurface)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                                            .strokeBorder(colors.hearthCopper.opacity(0.65), lineWidth: spacing.hairlineWidth)
                                    )
                                    .blueprintSharedElement(id: "SegmentActiveThumb", in: indicatorNamespace)
                            }
                        }
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                .modifier(OptionalAccessibilityIdentifierModifier(identifier: option.accessibilityID))
            }
        }
        .padding(spacing.xxs)
        .background(
            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                .fill(colors.recessedSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
        )
    }
}

private struct OptionalAccessibilityIdentifierModifier: ViewModifier {
    let identifier: String?

    func body(content: Content) -> some View {
        if let identifier, !identifier.isEmpty {
            content.accessibilityIdentifier(identifier)
        } else {
            content
        }
    }
}
