import SwiftUI

/// 【职责说明】：「工业蓝图 × 温暖家居」默认主题抽象工厂实现，统一生产温暖工程图纸质感的全部视觉产品。
/// 【设计模式】：抽象工厂模式 (Abstract Factory) 的默认具体工厂。
/// 【设计原则】：遵循单一职责原则(SRP)与里氏替换原则(LSP)。
public struct IndustrialBlueprintThemeFactory: IBlueprintThemeFactory {
    /// 主题唯一注册 ID。
    public let themeID: String = "industrial.warm"
    /// 主题代号。
    public let themeName: String = "IndustrialWarmBlueprint"
    /// 中文展示名称。
    public let displayName: String = "亚麻暖铜蓝图"
    /// 主题视觉描述。
    public let subtitle: String = "亚麻工程纸 × 普鲁士蓝墨 × 暖陶土铜"

    private let colors: BlueprintColorTokens
    private let typography: BlueprintTypographyTokens
    private let spacing: BlueprintSpacingTokens
    private let elevation: BlueprintElevationTokens
    private let motion: BlueprintMotionTokens

    /// 【业务意图】：构造默认工业蓝图主题工厂，支持在特殊可访问性或测试场景注入自定义令牌。
    /// 【边界条件】：默认使用标准 `industrialWarm` 令牌家族。
    /// 【副作用说明】：无副作用。
    public init(
        colors: BlueprintColorTokens = .industrialWarm,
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

    /// 【业务意图】：产出工业蓝图色彩令牌。
    /// 【边界条件】：无特殊前置限制。
    /// 【副作用说明】：无副作用。
    public func makeColors() -> BlueprintColorTokens {
        colors
    }

    /// 【业务意图】：产出工业蓝图字体令牌。
    /// 【边界条件】：无特殊前置限制。
    /// 【副作用说明】：无副作用。
    public func makeTypography() -> BlueprintTypographyTokens {
        typography
    }

    /// 【业务意图】：产出工业蓝图几何尺度令牌。
    /// 【边界条件】：无特殊前置限制。
    /// 【副作用说明】：无副作用。
    public func makeSpacing() -> BlueprintSpacingTokens {
        spacing
    }

    /// 【业务意图】：产出阴影海拔与纸张材质令牌。
    /// 【边界条件】：无特殊前置限制。
    /// 【副作用说明】：无副作用。
    public func makeElevation() -> BlueprintElevationTokens {
        elevation
    }

    /// 【业务意图】：产出机械阻尼动效参数库。
    /// 【边界条件】：无特殊前置限制。
    /// 【副作用说明】：无副作用。
    public func makeMotion() -> BlueprintMotionTokens {
        motion
    }

    /// 【业务意图】：构建与主题间距及网格色绑定的工程蓝图网格背景装饰器。
    /// 【边界条件】：网格线严格对齐 `spacing.blueprintMajorGrid`。
    /// 【副作用说明】：无副作用。
    @MainActor
    public func makeCanvasGridDecorator() -> BlueprintGridDecorator {
        BlueprintGridDecorator(
            canvasColor: colors.draftingCanvas,
            gridColor: colors.gridLine,
            majorStep: spacing.blueprintMajorGrid
        )
    }

    /// 【业务意图】：构建建筑制图四角十字定位框装饰器。
    /// 【边界条件】：描边颜色沿用 `colors.hairlineBorder`。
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
