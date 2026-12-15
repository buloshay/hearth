import SwiftUI

/// 【职责说明】：「资产台账」垂直功能模块插件入口。
/// 【设计模式】：插件注册表模式 (Plugin Registry) + 工厂方法模式 (Factory Method)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public struct AssetsFeatureModule: IFeatureModule {
    public let moduleID: String = "feature.assets"
    public let tabDestination: AppTabDestination = .assets
    public let tabIndexCode: String = "02"
    public let tabTitle: String = "资产"
    public let sheetCode: String = "SHEET B-02 // ROOM × ASSET"
    public let iconSystemName: String = "square.grid.2x2"

    /// 【业务意图】：初始化资产台账模块描述符。
    /// 【边界条件】：无前置条件。
    /// 【副作用说明】：无副作用。
    public init() {}

    /// 【业务意图】：构建「资产台账」真实业务模块根视图。
    /// 【边界条件】：在主线程执行视图构建。
    /// 【副作用说明】：返回类型擦除后的 `AnyView`。
    @MainActor
    public func makeRootView(container: AppDependencyContainer) -> AnyView {
        AnyView(
            AssetsLedgerRootView(
                sheetCode: sheetCode,
                container: container
            )
        )
    }
}
