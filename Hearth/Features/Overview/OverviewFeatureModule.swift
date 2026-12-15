import SwiftUI

/// 【职责说明】：「总览」垂直功能模块插件入口，负责向导航注册中心暴露图号、标签信息及根视图构造器。
/// 【设计模式】：插件注册表模式 (Plugin Registry) + 工厂方法模式 (Factory Method)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public struct OverviewFeatureModule: IFeatureModule {
    public let moduleID: String = "feature.overview"
    public let tabDestination: AppTabDestination = .overview
    public let tabIndexCode: String = "01"
    public let tabTitle: String = "总览"
    public let sheetCode: String = "SHEET A-01 // HOME OVERVIEW"
    public let iconSystemName: String = "house.and.flag"

    /// 【业务意图】：初始化总览模块注册描述符。
    /// 【边界条件】：无前置条件。
    /// 【副作用说明】：无副作用。
    public init() {}

    /// 【业务意图】：构建「总览」占位根视图并注入依赖容器。
    /// 【边界条件】：仅传递模块所需的环境状态与触觉策略。
    /// 【副作用说明】：返回类型擦除后的 `AnyView`。
    @MainActor
    public func makeRootView(container: AppDependencyContainer) -> AnyView {
        AnyView(
            OverviewShellView(
                sheetCode: sheetCode,
                container: container
            )
        )
    }
}
