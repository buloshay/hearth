import SwiftUI

/// 【职责说明】：UI 视图装饰器抽象契约，基于 SwiftUI `ViewModifier` 实现零类型擦除的动态视觉修饰叠加（蓝图网格、定位框与纸张肌理）。
/// 【设计模式】：装饰器模式 (Decorator)。
/// 【设计原则】：遵循开闭原则(OCP)与单一职责原则(SRP)，保持基础业务视图纯净。
public protocol IViewDecorator: ViewModifier, Sendable {}

public extension View {
    /// 【业务意图】：以链式声明语法为任意视图应用指定的视觉装饰器。
    /// 【边界条件】：`decorator` 需实现 `IViewDecorator`。
    /// 【副作用说明】：纯视图树组合，无副作用。
    @MainActor
    func decorated<Decorator: IViewDecorator>(by decorator: Decorator) -> some View {
        modifier(decorator)
    }
}
