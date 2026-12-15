import SwiftUI

/// 【职责说明】：蓝图骨架屏占位块与卡片列表组件，采用柔和呼吸高亮脉冲避免异步加载时的布局跳动。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与可访问性规范（支持 Reduce Motion 静止显示）。
public struct BlueprintSkeletonBlock: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let width: CGFloat?
    private let height: CGFloat
    @State private var shimmerHighlighted: Bool = false

    /// 【业务意图】：构造单条矩形骨架占位块。
    /// 【边界条件】：`width` 为 `nil` 时自动撑满可用宽度。
    /// 【副作用说明】：开启轻量循环脉冲动画。
    public init(width: CGFloat? = nil, height: CGFloat = 14) {
        self.width = width
        self.height = max(6, height)
    }

    /// 【业务意图】：渲染在 `skeletonBase` 与 `skeletonHighlight` 间呼吸过渡的占位块。
    /// 【边界条件】：减弱动态效果开启时保持静态底色。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()

        RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
            .fill(shimmerHighlighted ? colors.skeletonHighlight : colors.skeletonBase)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(
                    .easeInOut(duration: motion.skeletonPulseDuration)
                        .repeatForever(autoreverses: true)
                ) {
                    shimmerHighlighted = true
                }
            }
    }
}

/// 【职责说明】：带工程卡框的骨架屏卡片组合组件，在仓储读取期间提前占稳页面节奏。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintSkeletonCard: View {
    @Environment(\.hearthTheme) private var theme
    private let lineCount: Int

    /// 【业务意图】：构造指定行数骨架卡片。
    /// 【边界条件】：`lineCount` 钳位至 `1...6`。
    /// 【副作用说明】：无副作用。
    public init(lineCount: Int = 3) {
        self.lineCount = min(max(1, lineCount), 6)
    }

    /// 【业务意图】：渲染模拟蓝图卡片结构的占位骨架。
    /// 【边界条件】：复用主题边框装饰器，与真实卡片视觉一致。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let spacing = theme.makeSpacing()

        VStack(alignment: .leading, spacing: spacing.sm) {
            HStack(spacing: spacing.xs) {
                BlueprintSkeletonBlock(width: 52, height: 18)
                BlueprintSkeletonBlock(width: 140, height: 18)
                Spacer()
                BlueprintSkeletonBlock(width: 60, height: 18)
            }

            Rectangle()
                .fill(colors.hairlineBorder)
                .frame(height: spacing.hairlineWidth)

            ForEach(0..<lineCount, id: \.self) { idx in
                BlueprintSkeletonBlock(
                    width: idx == lineCount - 1 ? 180 : nil,
                    height: idx == 0 ? 20 : 13
                )
            }
        }
        .padding(spacing.md)
        .background(
            RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous)
                .fill(colors.vellumSurface)
        )
        .decorated(by: theme.makeFrameDecorator())
    }
}

/// 【职责说明】：多卡组合骨架列表，用于全页首次载入缓冲。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintSkeletonList: View {
    @Environment(\.hearthTheme) private var theme
    private let cardCount: Int

    /// 【业务意图】：构造包含若干张骨架卡片的列表。
    /// 【边界条件】：`cardCount` 钳位在 `1...5`。
    /// 【副作用说明】：无副作用。
    public init(cardCount: Int = 3) {
        self.cardCount = min(max(1, cardCount), 5)
    }

    /// 【业务意图】：垂直堆叠骨架卡片。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let spacing = theme.makeSpacing()
        VStack(spacing: spacing.md) {
            ForEach(0..<cardCount, id: \.self) { idx in
                BlueprintSkeletonCard(lineCount: idx == 0 ? 4 : 2)
            }
        }
    }
}
