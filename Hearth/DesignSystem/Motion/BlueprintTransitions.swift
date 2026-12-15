import SwiftUI

/// 【职责说明】：统一管理工程蓝图页面、抽屉、弹窗与提示条转场动画，全面适配系统 `accessibilityReduceMotion`。
/// 【设计模式】：策略工厂 (Transition Factory)。
/// 【设计原则】：遵循单一职责原则(SRP)与可访问性优先原则。
public enum BlueprintTransitions {
    /// 【业务意图】：底部工程抽屉或 ActionSheet 滑入滑出转场。
    /// 【边界条件】：开启减弱动态效果时降级为纯透明度渐隐。
    /// 【副作用说明】：无副作用。
    public static func blueprintSheetSlide(reduceMotion: Bool) -> AnyTransition {
        if reduceMotion {
            return .opacity
        }
        return .asymmetric(
            insertion: .move(edge: .bottom).combined(with: .opacity),
            removal: .move(edge: .bottom).combined(with: .opacity)
        )
    }

    /// 【业务意图】：卡片或状态区展开/插入时的制图纸展开转场。
    /// 【边界条件】：支持减弱动态降级。
    /// 【副作用说明】：无副作用。
    public static func draftingCardReveal(reduceMotion: Bool) -> AnyTransition {
        if reduceMotion {
            return .opacity
        }
        return .asymmetric(
            insertion: .scale(scale: 0.96, anchor: .top).combined(with: .opacity),
            removal: .scale(scale: 0.98, anchor: .top).combined(with: .opacity)
        )
    }

    /// 【业务意图】：居中工程对话框缩放聚焦转场。
    /// 【边界条件】：支持减弱动态降级。
    /// 【副作用说明】：无副作用。
    public static func technicalModalScale(reduceMotion: Bool) -> AnyTransition {
        if reduceMotion {
            return .opacity
        }
        return .asymmetric(
            insertion: .scale(scale: 0.91).combined(with: .opacity),
            removal: .scale(scale: 0.94).combined(with: .opacity)
        )
    }

    /// 【业务意图】：顶部全局横幅下坠显隐转场。
    /// 【边界条件】：支持减弱动态降级。
    /// 【副作用说明】：无副作用。
    public static func bannerDropDown(reduceMotion: Bool) -> AnyTransition {
        if reduceMotion {
            return .opacity
        }
        return .asymmetric(
            insertion: .move(edge: .top).combined(with: .opacity),
            removal: .move(edge: .top).combined(with: .opacity)
        )
    }

    /// 【业务意图】：顶部 Toast 浮窗弹出转场。
    /// 【边界条件】：支持减弱动态降级。
    /// 【副作用说明】：无副作用。
    public static func toastFloat(reduceMotion: Bool) -> AnyTransition {
        if reduceMotion {
            return .opacity
        }
        return .asymmetric(
            insertion: .move(edge: .top).combined(with: .scale(scale: 0.94)).combined(with: .opacity),
            removal: .move(edge: .top).combined(with: .opacity)
        )
    }

    /// 【业务意图】：标签页与引导步进内容轻量水平切换转场。
    /// 【边界条件】：支持减弱动态降级。
    /// 【副作用说明】：无副作用。
    public static func blueprintStepShift(forward: Bool, reduceMotion: Bool) -> AnyTransition {
        if reduceMotion {
            return .opacity
        }
        let insertionEdge: Edge = forward ? .trailing : .leading
        let removalEdge: Edge = forward ? .leading : .trailing
        return .asymmetric(
            insertion: .move(edge: insertionEdge).combined(with: .opacity),
            removal: .move(edge: removalEdge).combined(with: .opacity)
        )
    }
}

/// 【职责说明】：共享元素几何匹配转场修饰器，统一封装 `matchedGeometryEffect` 与主题弹簧参数。
/// 【设计模式】：装饰器模式 (Decorator / `ViewModifier`)。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)。
public struct BlueprintSharedElementModifier<ID: Hashable>: ViewModifier {
    private let id: ID
    private let namespace: Namespace.ID
    private let properties: MatchedGeometryProperties
    private let anchor: UnitPoint
    private let isSource: Bool

    /// 【业务意图】：构造共享元素匹配修饰器。
    /// 【边界条件】：同一命名空间中仅允许一个源节点设置 `isSource = true`。
    /// 【副作用说明】：无副作用。
    public init(
        id: ID,
        namespace: Namespace.ID,
        properties: MatchedGeometryProperties = .frame,
        anchor: UnitPoint = .center,
        isSource: Bool = true
    ) {
        self.id = id
        self.namespace = namespace
        self.properties = properties
        self.anchor = anchor
        self.isSource = isSource
    }

    /// 【业务意图】：向视图注入 SwiftUI `matchedGeometryEffect`。
    /// 【边界条件】：依赖父视图生命周期提供的 `@Namespace`。
    /// 【副作用说明】：无副作用。
    public func body(content: Content) -> some View {
        content.matchedGeometryEffect(
            id: id,
            in: namespace,
            properties: properties,
            anchor: anchor,
            isSource: isSource
        )
    }
}

public extension View {
    /// 【业务意图】：为视图打上共享元素转场标记，用于游标滑动、分段滑块及卡片转场。
    /// 【边界条件】：需配合相同 `namespace` 中的状态切换动画使用。
    /// 【副作用说明】：修饰视图几何锚点。
    func blueprintSharedElement<ID: Hashable>(
        id: ID,
        in namespace: Namespace.ID,
        properties: MatchedGeometryProperties = .frame,
        anchor: UnitPoint = .center,
        isSource: Bool = true
    ) -> some View {
        modifier(
            BlueprintSharedElementModifier(
                id: id,
                namespace: namespace,
                properties: properties,
                anchor: anchor,
                isSource: isSource
            )
        )
    }
}
