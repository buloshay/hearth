import SwiftUI

/// 【职责说明】：主导航 Tab 目的地枚举，标识应用四大核心业务域入口。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum AppTabDestination: String, CaseIterable, Hashable, Sendable {
    /// 家庭系统总览与预警雷达。
    case overview
    /// 房间 × 物品资产台账与折旧估值。
    case assets
    /// 周期性维保计划、打卡与保修追踪。
    case maintenance
    /// 文档归档库、估值导出与系统设置。
    case profile
}

/// 【职责说明】：垂直功能模块接入协议，使新增或替换业务模块无需修改根导航壳代码。
/// 【设计模式】：插件注册表模式 (Plugin Registry) + 抽象工厂模式 (Abstract Factory)。
/// 【设计原则】：遵循开闭原则(OCP)、接口隔离原则(ISP)与依赖倒置原则(DIP)。
public protocol IFeatureModule: Sendable {
    /// 模块全局唯一标识。
    var moduleID: String { get }
    /// 模块绑定的主导航目标页签。
    var tabDestination: AppTabDestination { get }
    /// 导航序号标识（例如 `"01"`）。
    var tabIndexCode: String { get }
    /// 导航展示标题（例如 `"总览"`）。
    var tabTitle: String { get }
    /// 工程图纸图号前缀（例如 `"SHEET A-01"`）。
    var sheetCode: String { get }
    /// SF Symbols 导航图标名称。
    var iconSystemName: String { get }

    /// 【业务意图】：使用应用依赖组装容器构造该模块的根视图。
    /// 【边界条件】：必须在主线程调用；返回类型擦除的 `AnyView` 以支持异构模块插件化组装。
    /// 【副作用说明】：按需懒构建模块视图树。
    @MainActor
    func makeRootView(container: AppDependencyContainer) -> AnyView
}

/// 【职责说明】：功能模块注册中心，统一维护已启用的垂直功能模块清单及 Tab 展示顺序。
/// 【设计模式】：注册表模式 (Registry) + 中介者模式 (Mediator)。
/// 【设计原则】：遵循开闭原则(OCP)与单一职责原则(SRP)。
public final class FeatureModuleRegistry: Sendable {
    /// 按注册顺序排列的已激活模块列表。
    public let modules: [any IFeatureModule]

    /// 【业务意图】：以指定模块数组初始化注册中心。
    /// 【边界条件】：自动去重重复的 `tabDestination`，保留首个注册实现。
    /// 【副作用说明】：纯内存初始化，无外部副作用。
    public init(modules: [any IFeatureModule]) {
        var seen = Set<AppTabDestination>()
        var deduplicated: [any IFeatureModule] = []
        for module in modules where !seen.contains(module.tabDestination) {
            seen.insert(module.tabDestination)
            deduplicated.append(module)
        }
        self.modules = deduplicated
    }

    /// 【业务意图】：根据目的地查找对应已注册的功能模块。
    /// 【边界条件】：未找到时返回 `nil`。
    /// 【副作用说明】：只读检索。
    public func module(for destination: AppTabDestination) -> (any IFeatureModule)? {
        modules.first { $0.tabDestination == destination }
    }

    /// 【业务意图】：导出供 `BlueprintTabBar` 渲染的导航描述条目列表，隔离底部栏与模块实现类型。
    /// 【边界条件】：保持与 `modules` 相同的有序顺序。
    /// 【副作用说明】：纯投影转换，无副作用。
    public func makeTabDescriptors() -> [BlueprintTabItemDescriptor] {
        modules.map { module in
            BlueprintTabItemDescriptor(
                id: module.tabDestination.rawValue,
                indexCode: module.tabIndexCode,
                title: module.tabTitle,
                iconSystemName: module.iconSystemName
            )
        }
    }
}
