import SwiftUI

/// 【职责说明】：「经典蓝晒档案」内置主题抽象工厂实现，呈现冷蓝制图底纸与黄铜仪表高亮气质。
/// 【设计模式】：抽象工厂模式 (Abstract Factory) 的扩展具体工厂。
/// 【设计原则】：遵循开闭原则(OCP)与里氏替换原则(LSP)，不修改现有代码即可无缝替换全局皮肤。
public struct CyanotypeDraftingThemeFactory: IBlueprintThemeFactory {
    /// 主题唯一注册 ID。
    public let themeID: String = "cyanotype.midnight"
    /// 主题代号。
    public let themeName: String = "CyanotypeMidnightBlueprint"
    /// 中文展示名称。
    public let displayName: String = "经典蓝晒档案"
    /// 主题视觉描述。
    public let subtitle: String = "冷蓝工程图纸 × 深蓝夜墨 × 精炼黄铜"

    private let colors: BlueprintColorTokens
    private let typography: BlueprintTypographyTokens
    private let spacing: BlueprintSpacingTokens
    private let elevation: BlueprintElevationTokens
    private let motion: BlueprintMotionTokens

    /// 【业务意图】：构造经典蓝晒档案主题工厂。
    /// 【边界条件】：默认采用 `cyanotypeMidnight` 色板。
    /// 【副作用说明】：无副作用。
    public init(
        colors: BlueprintColorTokens = .cyanotypeMidnight,
        typography: BlueprintTypographyTokens = .industrialWarm,
        spacing: BlueprintSpacingTokens = .industrialWarm,
        elevation: BlueprintElevationTokens = .industrialWarm,
        motion: BlueprintMotionTokens = .industrialWarm
    ) {
        self.colors = colors
        self.typography = typography
        self.spacing = spacing
        self.elevation = elevation
        self.motion = motion
    }

    /// 【业务意图】：返回蓝晒主题自适应色彩令牌。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public func makeColors() -> BlueprintColorTokens { colors }

    /// 【业务意图】：返回字体排版令牌。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public func makeTypography() -> BlueprintTypographyTokens { typography }

    /// 【业务意图】：返回工程尺度令牌。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public func makeSpacing() -> BlueprintSpacingTokens { spacing }

    /// 【业务意图】：返回海拔阴影与材质令牌。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public func makeElevation() -> BlueprintElevationTokens { elevation }

    /// 【业务意图】：返回动效弹簧参数库。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public func makeMotion() -> BlueprintMotionTokens { motion }

    /// 【业务意图】：构建蓝晒方格背景装饰器。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    @MainActor
    public func makeCanvasGridDecorator() -> BlueprintGridDecorator {
        BlueprintGridDecorator(
            canvasColor: colors.draftingCanvas,
            gridColor: colors.gridLine,
            majorStep: spacing.blueprintMajorGrid
        )
    }

    /// 【业务意图】：构建蓝晒四角定位装饰框（角标采用黄铜高亮点缀）。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    @MainActor
    public func makeFrameDecorator() -> ArchitecturalFrameDecorator {
        ArchitecturalFrameDecorator(
            strokeColor: colors.hairlineBorder,
            cornerAccentColor: colors.agedBrass,
            cornerRadius: spacing.cardRadius,
            lineWidth: spacing.hairlineWidth,
            tickLength: elevation.material.cornerTickLength
        )
    }
}

/// 【职责说明】：「暖木工坊手账」内置主题抽象工厂实现，强调原木纸张温润质感与红陶标印。
/// 【设计模式】：抽象工厂模式 (Abstract Factory) 的扩展具体工厂。
/// 【设计原则】：遵循开闭原则(OCP)与里氏替换原则(LSP)。
public struct StudioTimberThemeFactory: IBlueprintThemeFactory {
    /// 主题唯一注册 ID。
    public let themeID: String = "studio.timber"
    /// 主题代号。
    public let themeName: String = "StudioTimberWorkshop"
    /// 中文展示名称。
    public let displayName: String = "暖木工坊手账"
    /// 主题视觉描述。
    public let subtitle: String = "胡桃米纸 × 炭灰油墨 × 窑变红陶"

    private let colors: BlueprintColorTokens
    private let typography: BlueprintTypographyTokens
    private let spacing: BlueprintSpacingTokens
    private let elevation: BlueprintElevationTokens
    private let motion: BlueprintMotionTokens

    /// 【业务意图】：构造暖木工坊主题工厂。
    /// 【边界条件】：默认采用 `studioTimber` 色板。
    /// 【副作用说明】：无副作用。
    public init(
        colors: BlueprintColorTokens = .studioTimber,
        typography: BlueprintTypographyTokens = .industrialWarm,
        spacing: BlueprintSpacingTokens = .industrialWarm,
        elevation: BlueprintElevationTokens = .industrialWarm,
        motion: BlueprintMotionTokens = .industrialWarm
    ) {
        self.colors = colors
        self.typography = typography
        self.spacing = spacing
        self.elevation = elevation
        self.motion = motion
    }

    /// 【业务意图】：返回暖木工坊自适应色彩令牌。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public func makeColors() -> BlueprintColorTokens { colors }

    /// 【业务意图】：返回字体排版令牌。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public func makeTypography() -> BlueprintTypographyTokens { typography }

    /// 【业务意图】：返回工程尺度令牌。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public func makeSpacing() -> BlueprintSpacingTokens { spacing }

    /// 【业务意图】：返回海拔阴影与材质令牌。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public func makeElevation() -> BlueprintElevationTokens { elevation }

    /// 【业务意图】：返回动效弹簧参数库。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public func makeMotion() -> BlueprintMotionTokens { motion }

    /// 【业务意图】：构建方格背景装饰器。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    @MainActor
    public func makeCanvasGridDecorator() -> BlueprintGridDecorator {
        BlueprintGridDecorator(
            canvasColor: colors.draftingCanvas,
            gridColor: colors.gridLine,
            majorStep: spacing.blueprintMajorGrid
        )
    }

    /// 【业务意图】：构建四角定位装饰框。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    @MainActor
    public func makeFrameDecorator() -> ArchitecturalFrameDecorator {
        ArchitecturalFrameDecorator(
            strokeColor: colors.hairlineBorder,
            cornerAccentColor: colors.hearthCopper,
            cornerRadius: spacing.cardRadius,
            lineWidth: spacing.hairlineWidth,
            tickLength: elevation.material.cornerTickLength
        )
    }
}
