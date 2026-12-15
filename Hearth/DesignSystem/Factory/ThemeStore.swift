import Foundation
import Observation
import SwiftUI

/// 【职责说明】：外观明暗显示模式枚举，允许在跟随系统、固定浅色工程纸与固定深海晒图模式间自由切换。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum AppearanceMode: String, CaseIterable, Codable, Sendable, Identifiable {
    /// 自动跟随 iOS 系统深浅模式。
    case system
    /// 锁定浅色工程纸模式。
    case light
    /// 锁定深海晒图夜间模式。
    case dark

    /// 唯一标识。
    public var id: String { rawValue }

    /// 【业务意图】：映射为 SwiftUI `.preferredColorScheme(_:)` 所需参数。
    /// 【边界条件】：`.system` 返回 `nil` 以交还系统控制。
    /// 【副作用说明】：无副作用。
    public var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    /// 【业务意图】：返回中文设置界面展示标题。
    /// 【边界条件】：覆盖全部分支。
    /// 【副作用说明】：无副作用。
    public var displayName: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色图纸"
        case .dark: return "深海晒图"
        }
    }

    /// 【业务意图】：返回等宽工程短码。
    /// 【边界条件】：覆盖全部分支。
    /// 【副作用说明】：无副作用。
    public var technicalCode: String {
        switch self {
        case .system: return "AUTO"
        case .light: return "DAY"
        case .dark: return "NIGHT"
        }
    }
}

/// 【职责说明】：可观察主题状态存储器，衔接 `BlueprintThemeRegistry` 与视图环境，支持即时切换皮肤与外观模式并持久化。
/// 【设计模式】：状态观察者 (`@Observable`) + 门面模式 (Facade)。
/// 【设计原则】：遵循单一职责原则(SRP)、开闭原则(OCP)与依赖倒置原则(DIP)。
@MainActor
@Observable
public final class ThemeStore {
    private enum PreferenceKey {
        static let activeThemeID = "hearth.design.activeThemeID"
        static let appearanceMode = "hearth.design.appearanceMode"
    }

    /// 开放式主题注册表。
    public let registry: BlueprintThemeRegistry

    /// 当前激活的主题 ID（若 ID 未注册则自动安全回退默认主题）。
    public private(set) var activeThemeID: String
    /// 当前外观明暗模式。
    public private(set) var appearanceMode: AppearanceMode

    private let userDefaults: UserDefaults

    /// 【业务意图】：构造主题存储器并从持久化读取上次选用的皮肤与明暗模式。
    /// 【边界条件】：若持久化中记录了已被移除的主题 ID，安全降级为 `registry.defaultFactory.themeID`。
    /// 【副作用说明】：读取本地 `UserDefaults` 偏好。
    public init(
        registry: BlueprintThemeRegistry,
        userDefaults: UserDefaults = .standard
    ) {
        self.registry = registry
        self.userDefaults = userDefaults

        let savedID = userDefaults.string(forKey: PreferenceKey.activeThemeID)
        if let savedID, registry.factory(forID: savedID) != nil {
            self.activeThemeID = savedID
        } else {
            self.activeThemeID = registry.defaultFactory.themeID
        }

        if let rawAppearance = userDefaults.string(forKey: PreferenceKey.appearanceMode),
           let parsed = AppearanceMode(rawValue: rawAppearance) {
            self.appearanceMode = parsed
        } else {
            self.appearanceMode = .system
        }
    }

    /// 当前正在生效的抽象主题工厂实例。
    public var activeFactory: any IBlueprintThemeFactory {
        registry.factory(forID: activeThemeID) ?? registry.defaultFactory
    }

    /// 全部已注册主题工厂快照。
    public var availableFactories: [any IBlueprintThemeFactory] {
        registry.allFactories
    }

    /// 【业务意图】：切换到指定 `themeID` 对应的主题皮肤并写入偏好。
    /// 【边界条件】：若目标 `themeID` 未注册则返回 `false` 且不破坏当前生效主题。
    /// 【副作用说明】：更新 `activeThemeID` 并持久化至 `UserDefaults`。
    @discardableResult
    public func selectTheme(id themeID: String) -> Bool {
        guard registry.factory(forID: themeID) != nil else {
            return false
        }
        activeThemeID = themeID
        userDefaults.set(themeID, forKey: PreferenceKey.activeThemeID)
        return true
    }

    /// 【业务意图】：切换明暗外观模式并写入偏好。
    /// 【边界条件】：覆盖所有 `AppearanceMode` 枚举值。
    /// 【副作用说明】：更新 `appearanceMode` 并持久化。
    public func selectAppearanceMode(_ mode: AppearanceMode) {
        appearanceMode = mode
        userDefaults.set(mode.rawValue, forKey: PreferenceKey.appearanceMode)
    }
}
