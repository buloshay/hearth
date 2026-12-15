import SwiftUI

/// 【职责说明】：纯自建工业机械拨动闸刀开关组件，彻底替代系统默认 `Toggle` 椭圆开关，具备 I/O 刻度、防滑纹滑块与切换咔哒反馈。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintToggleSwitch: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let code: String?
    private let title: String
    private let subtitle: String?
    @Binding private var isOn: Bool
    private let isDisabled: Bool

    /// 【业务意图】：构造带工程编号与说明行的机械拨动开关。
    /// 【边界条件】：`isDisabled` 为 `true` 时锁定交互并降低对比度。
    /// 【副作用说明】：切换开关状态时更新绑定并发出 `.toggleSwitch` 触觉与机械音反馈。
    public init(
        code: String? = nil,
        title: String,
        subtitle: String? = nil,
        isOn: Binding<Bool>,
        isDisabled: Bool = false
    ) {
        self.code = code
        self.title = title
        self.subtitle = subtitle
        self._isOn = isOn
        self.isDisabled = isDisabled
    }

    /// 【业务意图】：渲染标签文字区与右侧带金属刻度框的物理拨杆开关。
    /// 【边界条件】：整行点击或点击开关均保持 44pt+ 舒适触控区。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()

        Button {
            guard !isDisabled else { return }
            sensory.emit(.toggleSwitch)
            withAnimation(motion.mechanicalSnap.animation(reduceMotion: reduceMotion)) {
                isOn.toggle()
            }
        } label: {
            HStack(alignment: .center, spacing: spacing.sm) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: spacing.xs) {
                        if let code, !code.isEmpty {
                            Text(code)
                                .font(typo.microStamp)
                                .foregroundStyle(isOn ? colors.hearthCopper : colors.mutedInk)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(
                                    RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                                        .fill(isOn ? colors.hearthCopperWash : colors.recessedSurface)
                                )
                        }

                        Text(title)
                            .font(typo.bodyStrong)
                            .foregroundStyle(colors.blueprintInk)
                            .lineLimit(1)
                    }

                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(typo.captionText)
                            .foregroundStyle(colors.mutedInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: spacing.sm)

                // 纯自建机械导轨开关本体
                ZStack {
                    RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                        .fill(isOn ? colors.hearthCopper : colors.recessedSurface)

                    RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                        .strokeBorder(
                            isOn ? colors.hearthCopper : colors.blueprintInk.opacity(0.35),
                            lineWidth: spacing.technicalStrokeWidth
                        )

                    HStack {
                        Text("I")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(colors.inverseInk.opacity(isOn ? 0.9 : 0.0))
                            .frame(width: 18)

                        Spacer(minLength: 0)

                        Text("O")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(colors.mutedInk.opacity(isOn ? 0.0 : 0.85))
                            .frame(width: 18)
                    }
                    .padding(.horizontal, 4)

                    // 可滑动金属防滑块
                    HStack {
                        if isOn { Spacer(minLength: 0) }
                        ZStack {
                            RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                                .fill(colors.vellumSurface)
                                .overlay(
                                    RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                                        .strokeBorder(colors.blueprintInk.opacity(0.32), lineWidth: 0.75)
                                )

                            // 三道机械防滑纹
                            HStack(spacing: 2) {
                                ForEach(0..<3, id: \.self) { _ in
                                    Rectangle()
                                        .fill(colors.mutedInk.opacity(0.55))
                                        .frame(width: 1, height: 11)
                                }
                            }
                        }
                        .frame(width: 24, height: 22)
                        if !isOn { Spacer(minLength: 0) }
                    }
                    .padding(3)
                }
                .frame(width: 56, height: 28)
            }
            .frame(minHeight: spacing.minTouchTarget)
            .contentShape(Rectangle())
            .opacity(isDisabled ? 0.55 : 1.0)
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .accessibilityValue(isOn ? "已开启" : "已关闭")
        .accessibilityAddTraits(.isButton)
    }
}
