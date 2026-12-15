import SwiftUI

/// 【职责说明】：SwiftUI 环境变量键，用于在视图树中无侵入传递当前激活的蓝图主题抽象工厂与多感官协调桥。
/// 【设计模式】：抽象工厂模式 (Abstract Factory) + 环境依赖注入。
/// 【设计原则】：遵循依赖倒置原则(DIP)与迪米特法则(LoD)。
private struct HearthThemeFactoryKey: EnvironmentKey {
    static let defaultValue: any IBlueprintThemeFactory = IndustrialBlueprintThemeFactory()
}

/// 【职责说明】：SwiftUI 环境变量键，向任意设计系统控件安全下发多感官协调桥。
/// 【设计模式】：环境注入键 (EnvironmentKey)。
/// 【设计原则】：遵循依赖倒置原则(DIP)，未注入时回退为空操作静默桥接，杜绝预览或单元测试崩溃。
private struct HearthSensoryBridgeKey: EnvironmentKey {
    static let defaultValue: SensoryFeedbackBridge = .silent
}

public extension EnvironmentValues {
    /// 【业务意图】：读取或注入当前视图子树所使用的 `IBlueprintThemeFactory`。
    /// 【边界条件】：未显式注入时回退为 `IndustrialBlueprintThemeFactory()`。
    /// 【副作用说明】：纯环境值读写。
    var hearthTheme: any IBlueprintThemeFactory {
        get { self[HearthThemeFactoryKey.self] }
        set { self[HearthThemeFactoryKey.self] = newValue }
    }

    /// 【业务意图】：读取或注入当前视图子树所使用的 `SensoryFeedbackBridge`。
    /// 【边界条件】：未显式注入时默认回退为 `.silent`。
    /// 【副作用说明】：纯环境值读写。
    var hearthSensory: SensoryFeedbackBridge {
        get { self[HearthSensoryBridgeKey.self] }
        set { self[HearthSensoryBridgeKey.self] = newValue }
    }
}

public extension View {
    /// 【业务意图】：向视图子树注入指定主题工厂实例。
    /// 【边界条件】：建议在 `RootShellView` 顶层统一注入。
    /// 【副作用说明】：修饰视图环境字典。
    func hearthTheme(_ factory: any IBlueprintThemeFactory) -> some View {
        environment(\.hearthTheme, factory)
    }

    /// 【业务意图】：向视图子树注入多感官反馈桥。
    /// 【边界条件】：建议在 `RootShellView` 顶层统一注入。
    /// 【副作用说明】：修饰视图环境字典。
    func hearthSensory(_ bridge: SensoryFeedbackBridge) -> some View {
        environment(\.hearthSensory, bridge)
    }
}
