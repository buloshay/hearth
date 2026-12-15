import Foundation

/// 【职责说明】：开放式蓝图皮肤主题注册中心，支持动态注册与按 ID 检索任意 `IBlueprintThemeFactory` 实现。
/// 【设计模式】：注册表模式 (Registry) + 抽象工厂目录。
/// 【设计原则】：遵循开闭原则(OCP)与单一职责原则(SRP)，后续新增节日皮肤或高对比度主题无需修改现有视图与核心逻辑。
@MainActor
public final class BlueprintThemeRegistry {
    private var orderedIDs: [String] = []
    private var storage: [String: any IBlueprintThemeFactory] = [:]

    /// 【业务意图】：初始化注册中心，默认预注册 3 套内置原创工程皮肤。
    /// 【边界条件】：传入空数组时仍可通过 `register(_:)` 后续追加。
    /// 【副作用说明】：纯内存初始化。
    public init(factories: [any IBlueprintThemeFactory] = [
        IndustrialBlueprintThemeFactory(),
        CyanotypeDraftingThemeFactory(),
        StudioTimberThemeFactory()
    ]) {
        for factory in factories {
            register(factory)
        }
    }

    /// 按注册先后顺序排列的全部可用主题工厂列表。
    public var allFactories: [any IBlueprintThemeFactory] {
        orderedIDs.compactMap { storage[$0] }
    }

    /// 默认回退主题（优先取首个注册主题，保底返回 `IndustrialBlueprintThemeFactory`）。
    public var defaultFactory: any IBlueprintThemeFactory {
        if let firstID = orderedIDs.first, let first = storage[firstID] {
            return first
        }
        return IndustrialBlueprintThemeFactory()
    }

    /// 【业务意图】：向注册中心注册或覆盖一套主题工厂实现。
    /// 【边界条件】：若同一 `themeID` 已存在，保持原排序位置并更新其工厂实例。
    /// 【副作用说明】：修改注册中心内部存储映射。
    public func register(_ factory: any IBlueprintThemeFactory) {
        if storage[factory.themeID] == nil {
            orderedIDs.append(factory.themeID)
        }
        storage[factory.themeID] = factory
    }

    /// 【业务意图】：按 `themeID` 精确查找已注册主题工厂。
    /// 【边界条件】：未找到时返回 `nil`。
    /// 【副作用说明】：只读检索。
    public func factory(forID themeID: String) -> (any IBlueprintThemeFactory)? {
        storage[themeID]
    }
}
