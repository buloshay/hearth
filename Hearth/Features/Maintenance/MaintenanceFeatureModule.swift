import SwiftUI

/// 【职责说明】：「维保计划」垂直功能模块插件入口，覆盖周期性保养任务与物品保修追踪。
/// 【设计模式】：插件注册表模式 (Plugin Registry) + 工厂方法模式 (Factory Method)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public struct MaintenanceFeatureModule: IFeatureModule {
    public let moduleID: String = "feature.maintenance"
    public let tabDestination: AppTabDestination = .maintenance
    public let tabIndexCode: String = "03"
    public let tabTitle: String = "维保"
    public let sheetCode: String = "SHEET C-03 // MAINTENANCE & WARRANTY"
    public let iconSystemName: String = "wrench.and.screwdriver"

    /// 【业务意图】：初始化维保计划模块描述符。
    /// 【边界条件】：无前置条件。
    /// 【副作用说明】：无副作用。
    public init() {}

    /// 【业务意图】：构建「维保计划」模块完整根视图。
    /// 【边界条件】：在主线程执行构建。
    /// 【副作用说明】：返回 `AnyView`。
    @MainActor
    public func makeRootView(container: AppDependencyContainer) -> AnyView {
        AnyView(
            MaintenanceRootView(
                sheetCode: sheetCode,
                container: container
            )
        )
    }
}
