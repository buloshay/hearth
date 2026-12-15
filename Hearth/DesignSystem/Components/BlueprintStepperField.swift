import SwiftUI

/// 【职责说明】：工程游标数字步进调节控件，替代系统默认 `Stepper`，配备等宽角标、中心读数与机械棘轮触觉联动。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintStepperField: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let code: String
    private let title: String
    @Binding private var value: Int
    private let range: ClosedRange<Int>
    private let step: Int
    private let unitLabel: String

    /// 【业务意图】：构造整数工程步进调节条。
    /// 【边界条件】：`step` 至少为 1；到达边界值时对应步进按钮安全禁用。
    /// 【副作用说明】：加减操作触发 `.dialStep` 感官反馈。
    public init(
        code: String,
        title: String,
        value: Binding<Int>,
        in range: ClosedRange<Int>,
        step: Int = 1,
        unitLabel: String = ""
    ) {
        self.code = code
        self.title = title
        self._value = value
        self.range = range
        self.step = max(1, step)
        self.unitLabel = unitLabel
    }

    /// 【业务意图】：渲染标签与左右步进机械按钮组。
    /// 【边界条件】：保证 44pt 以上高度与等宽数字防抖动显示。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        HStack(spacing: spacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text(code)
                    .font(typo.microStamp)
                    .foregroundStyle(colors.hearthCopper)
                Text(title)
                    .font(typo.bodyStrong)
                    .foregroundStyle(colors.blueprintInk)
            }

            Spacer(minLength: spacing.xs)

            HStack(spacing: 0) {
                stepButton(symbol: "minus", disabled: value <= range.lowerBound, colors: colors) {
                    value = max(range.lowerBound, value - step)
                }

                Text(unitLabel.isEmpty ? "\(value)" : "\(value) \(unitLabel)")
                    .font(typo.monoBody)
                    .fontWeight(.bold)
                    .foregroundStyle(colors.blueprintInk)
                    .monospacedDigit()
                    .frame(minWidth: 74)
                    .padding(.horizontal, spacing.xs)

                stepButton(symbol: "plus", disabled: value >= range.upperBound, colors: colors) {
                    value = min(range.upperBound, value + step)
                }
            }
            .frame(minHeight: 40)
            .background(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .fill(colors.recessedSurface.opacity(0.85))
            )
            .overlay(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
            )
        }
        .padding(.horizontal, spacing.sm)
        .padding(.vertical, spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                .fill(colors.vellumSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
        )
    }

    private func stepButton(
        symbol: String,
        disabled: Bool,
        colors: BlueprintColorTokens,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            guard !disabled else { return }
            sensory.emit(.dialStep)
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(disabled ? colors.mutedInk.opacity(0.35) : colors.hearthCopper)
                .frame(width: 38, height: 38)
                .contentShape(Rectangle())
        }
        .buttonStyle(MechanicalPressButtonStyle())
        .disabled(disabled)
    }
}
