import SwiftUI

/// 【职责说明】：蓝图标签筛选芯片控件，支持等宽前缀码、图标、选中反色与感官触觉联动，用于房间筛选与状态过滤条。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintTagChip: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let code: String?
    private let title: String
    private let systemImage: String?
    private let isSelected: Bool
    private let onTap: () -> Void

    /// 【业务意图】：构造可交互的筛选标签芯片。
    /// 【边界条件】：默认展示最小 34pt 高度保证横向滚动栏舒适触控。
    /// 【副作用说明】：点击触发 `.buttonTap` 感官事件并执行 `onTap`。
    public init(
        code: String? = nil,
        title: String,
        systemImage: String? = nil,
        isSelected: Bool = false,
        onTap: @escaping () -> Void
    ) {
        self.code = code
        self.title = title
        self.systemImage = systemImage
        self.isSelected = isSelected
        self.onTap = onTap
    }

    /// 【业务意图】：渲染选中铜色底或未选中硫酸纸描边芯片。
    /// 【边界条件】：自适应明暗模式对比度。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()

        Button {
            sensory.emit(.buttonTap)
            onTap()
        } label: {
            HStack(spacing: 5) {
                if let code, !code.isEmpty {
                    Text(code)
                        .font(typo.microStamp)
                        .foregroundStyle(isSelected ? colors.inverseInk.opacity(0.88) : colors.hearthCopper)
                }

                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: BlueprintIconScale.micro.rawValue, weight: .semibold))
                }

                Text(title)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? colors.inverseInk : colors.blueprintInk)
            .padding(.horizontal, spacing.sm)
            .frame(minHeight: 34)
            .background(
                RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                    .fill(isSelected ? colors.hearthCopper : colors.vellumSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                    .strokeBorder(
                        isSelected ? colors.hearthCopper : colors.hairlineBorder,
                        lineWidth: isSelected ? 1.25 : spacing.hairlineWidth
                    )
            )
        }
        .buttonStyle(
            MechanicalPressButtonStyle(
                springAnimation: motion.mechanicalSnap.animation(reduceMotion: reduceMotion)
            )
        )
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}
