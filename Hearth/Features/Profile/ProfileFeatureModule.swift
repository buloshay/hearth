import SwiftUI

/// 【职责说明】：「我的」垂直功能模块插件入口，承接家庭文档归档库、资产保险估值导出及本地引擎诊断。
/// 【设计模式】：插件注册表模式 (Plugin Registry) + 工厂方法模式 (Factory Method)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public struct ProfileFeatureModule: IFeatureModule {
    public let moduleID: String = "feature.profile"
    public let tabDestination: AppTabDestination = .profile
    public let tabIndexCode: String = "04"
    public let tabTitle: String = "我的"
    public let sheetCode: String = "SHEET D-04 // VAULT & PROFILE"
    public let iconSystemName: String = "archivebox"

    /// 【业务意图】：初始化「我的」模块描述符。
    /// 【边界条件】：无前置条件。
    /// 【副作用说明】：无副作用。
    public init() {}

    /// 【业务意图】：构建「文档金库与资产估值」根视图。
    /// 【边界条件】：在主线程执行构建。
    /// 【副作用说明】：返回 `AnyView`。
    @MainActor
    public func makeRootView(container: AppDependencyContainer) -> AnyView {
        AnyView(
            DocumentVaultRootView(
                sheetCode: sheetCode,
                container: container
            )
        )
    }
}
