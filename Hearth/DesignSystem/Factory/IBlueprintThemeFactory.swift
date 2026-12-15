import SwiftUI

/// 【职责说明】：蓝图主题抽象工厂契约，统一生产色彩、字体、间距、阴影海拔、动效弹簧及视觉装饰器，杜绝视图内散落的风格分支判断。
/// 【设计模式】：抽象工厂模式 (Abstract Factory)。
/// 【设计原则】：遵循开闭原则(OCP)与依赖倒置原则(DIP)，新增主题皮肤只需新增实现并向 `BlueprintThemeRegistry` 注册。
public protocol IBlueprintThemeFactory: Sendable {
    /// 主题全局唯一键（用于注册表检索与本地持久化，例如 `"industrial.warm"`）。
    var themeID: String { get }
    /// 主题旧版兼容代号（例如 `"IndustrialWarmBlueprint"`）。
    var themeName: String { get }
    /// 面向中文界面的主题展示名称。
    var displayName: String { get }
    /// 主题质感与设计流派简短描述。
    var subtitle: String { get }
    /// 供主题选择器展示的三原色样本（背景、主墨水、主强调铜/蓝）。
    var previewSwatches: [Color] { get }

    /// 【业务意图】：创建当前主题的自适应色彩令牌族。
    /// 【边界条件】：需保证明暗双模式下对比度符合可读性要求。
    /// 【副作用说明】：纯工厂读取，无副作用。
    func makeColors() -> BlueprintColorTokens

    /// 【业务意图】：创建当前主题的字体排版令牌族。
    /// 【边界条件】：无特殊边界条件。
    /// 【副作用说明】：纯工厂读取，无副作用。
    func makeTypography() -> BlueprintTypographyTokens

    /// 【业务意图】：创建当前主题的工程间距与线宽尺度族。
    /// 【边界条件】：无特殊边界条件。
    /// 【副作用说明】：纯工厂读取，无副作用。
    func makeSpacing() -> BlueprintSpacingTokens

    /// 【业务意图】：创建当前主题的海拔投影与材质肌理令牌族。
    /// 【边界条件】：无特殊边界条件。
    /// 【副作用说明】：纯工厂读取，无副作用。
    func makeElevation() -> BlueprintElevationTokens

    /// 【业务意图】：创建当前主题的机械阻尼动效参数库。
    /// 【边界条件】：无特殊边界条件。
    /// 【副作用说明】：纯工厂读取，无副作用。
    func makeMotion() -> BlueprintMotionTokens

    /// 【业务意图】：为任意核心展示画布提供默认的工程网格背景装饰器。
    /// 【边界条件】：返回纯视图修饰装饰器实例。
    /// 【副作用说明】：无副作用。
    @MainActor
    func makeCanvasGridDecorator() -> BlueprintGridDecorator

    /// 【业务意图】：为卡片容器提供四角定位标线装饰器。
    /// 【边界条件】：可通过参数控制定位标线长度。
    /// 【副作用说明】：无副作用。
    @MainActor
    func makeFrameDecorator() -> ArchitecturalFrameDecorator

    /// 【业务意图】：按指定海拔等级生成工程投影装饰器。
    /// 【边界条件】：透传当前主题 `elevationShadow` 与 `makeElevation()`。
    /// 【副作用说明】：无副作用。
    @MainActor
    func makeElevationDecorator(level: BlueprintElevationLevel) -> BlueprintElevationDecorator
}

public extension IBlueprintThemeFactory {
    /// 默认主题 ID 回退为小写的 `themeName`。
    var themeID: String { themeName.lowercased() }
    /// 默认中文展示名称回退为 `themeName`。
    var displayName: String { themeName }
    /// 默认简介文案。
    var subtitle: String { "自定义扩展工程蓝图皮肤" }
    /// 默认色板预览点。
    var previewSwatches: [Color] {
        let colors = makeColors()
        return [colors.draftingCanvas, colors.blueprintInk, colors.hearthCopper]
    }

    /// 【业务意图】：默认海拔与材质令牌提供实现，保障历史自定义主题工厂无缝兼容。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    func makeElevation() -> BlueprintElevationTokens {
        .industrialWarm
    }

    /// 【业务意图】：默认动效弹簧参数库提供实现。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    func makeMotion() -> BlueprintMotionTokens {
        .industrialWarm
    }

    /// 【业务意图】：根据指定海拔等级快速拼装投影装饰器。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    @MainActor
    func makeElevationDecorator(level: BlueprintElevationLevel) -> BlueprintElevationDecorator {
        BlueprintElevationDecorator(
            level: level,
            shadowColor: makeColors().elevationShadow,
            elevationTokens: makeElevation()
        )
    }
}
