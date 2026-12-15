import SwiftUI

/// 【职责说明】：融合下拉刷新标定反馈与蓝图滚动安全留白的统一滚动容器，刷新完成后触发机械锁定触觉与声学提示。
/// 【设计模式】：复合视图容器模式 (Composite Container)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintPullToRefreshScrollView<Content: View>: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let bottomPadding: CGFloat
    private let onRefresh: @Sendable () async -> Void
    private let content: Content

    /// 【业务意图】：构造带下拉刷新校准感官反馈的工程页面滚动容器。
    /// 【边界条件】：默认底部预留 `108pt` 以躲避自建悬浮底部导航栏。
    /// 【副作用说明】：下拉释放后异步执行 `onRefresh` 并在结束时触发 `.refreshComplete`。
    public init(
        bottomPadding: CGFloat = 108,
        onRefresh: @escaping @Sendable () async -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.bottomPadding = bottomPadding
        self.onRefresh = onRefresh
        self.content = content()
    }

    /// 【业务意图】：渲染隐藏滚动条的垂直滚动区并挂载 `.refreshable` 标定行为。
    /// 【边界条件】：刷新回调需支持结构化并发任务取消。
    /// 【副作用说明】：执行注入的刷新操作并触发感官反馈。
    public var body: some View {
        let colors = theme.makeColors()
        let spacing = theme.makeSpacing()

        ScrollView {
            VStack(alignment: .leading, spacing: spacing.md) {
                content
            }
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.sm)
            .padding(.bottom, bottomPadding)
        }
        .scrollIndicators(.hidden)
        .tint(colors.hearthCopper)
        .refreshable {
            await onRefresh()
            sensory.emit(.refreshComplete)
        }
    }
}
