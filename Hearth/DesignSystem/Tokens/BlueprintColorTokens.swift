import SwiftUI
import UIKit

/// 【职责说明】：定义「工业蓝图 × 温暖家居」自适应明暗双色的颜色设计令牌集合，涵盖纸张基底、结构墨线、语义强调与骨架/遮罩层级。
/// 【设计模式】：抽象工厂模式 (Abstract Factory) 的色彩产品族。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)，所有颜色均以语义化令牌暴露，严禁业务视图硬编码十六进制色值。
public struct BlueprintColorTokens: Sendable {
    /// 主画布底色（亮色：温润亚麻工程图纸 `#F4EFE6`；暗色：深海晒图底 `#0F1C2E`）。
    public let draftingCanvas: Color
    /// 卡片/面板背景（亮色：硫酸描图纸 `#FCF9F2`；暗色：蓝图深墨层 `#16263D`）。
    public let vellumSurface: Color
    /// 浮层与弹出面板高架表面色。
    public let elevatedVellum: Color
    /// 次级凹槽/铭牌底色（亮色：`#EAE3D5`；暗色：`#1D314D`）。
    public let recessedSurface: Color
    /// 主墨水文本与主结构线色（亮色：普鲁士蓝图墨 `#1B365D`；暗色：白墨制图线 `#F2ECE1`）。
    public let blueprintInk: Color
    /// 次级说明与辅助刻度文字色（亮色：`#52647A`；暗色：`#9FB1C7`）。
    public let mutedInk: Color
    /// 背景蓝图方格线颜色。
    public let gridLine: Color
    /// 细工程边界线框色。
    public let hairlineBorder: Color
    /// 主强调色——暖陶土铜（象征 Hearth 炉火与核心交互焦点）。
    public let hearthCopper: Color
    /// 铜色柔和填充底（用于选中高亮或印章背景）。
    public let hearthCopperWash: Color
    /// 次强调色——陈旧黄铜（用于资产估值、保修档期读数）。
    public let agedBrass: Color
    /// 黄铜柔和填充底。
    public let agedBrassWash: Color
    /// 健康/在保/完成状态色——氧化铜绿。
    public let patinaGreen: Color
    /// 氧化铜绿柔和填充底。
    public let patinaGreenWash: Color
    /// 临期/逾期/红铅笔批注警示色。
    public let redPencilAlert: Color
    /// 红铅笔警告柔和填充底。
    public let redPencilWash: Color
    /// 反色按钮文字色（通常用于铜色或深墨实底按钮上）。
    public let inverseInk: Color
    /// 模态弹窗或抽屉背后半透明制图墨幕色。
    public let scrimOverlay: Color
    /// 铜色或工程墨水偏移投影基色。
    public let elevationShadow: Color
    /// 骨架屏基础填充色。
    public let skeletonBase: Color
    /// 骨架屏扫描高亮色。
    public let skeletonHighlight: Color

    /// 【业务意图】：构造一套完整的蓝图色彩令牌家族，兼容旧版 13 参数调用同时提供拓展层默认衍生色。
    /// 【边界条件】：所有参数均为自适应或语义明确的 SwiftUI `Color`。
    /// 【副作用说明】：无副作用。
    public init(
        draftingCanvas: Color,
        vellumSurface: Color,
        recessedSurface: Color,
        blueprintInk: Color,
        mutedInk: Color,
        gridLine: Color,
        hairlineBorder: Color,
        hearthCopper: Color,
        hearthCopperWash: Color,
        agedBrass: Color,
        patinaGreen: Color,
        redPencilAlert: Color,
        inverseInk: Color,
        elevatedVellum: Color? = nil,
        agedBrassWash: Color? = nil,
        patinaGreenWash: Color? = nil,
        redPencilWash: Color? = nil,
        scrimOverlay: Color? = nil,
        elevationShadow: Color? = nil,
        skeletonBase: Color? = nil,
        skeletonHighlight: Color? = nil
    ) {
        self.draftingCanvas = draftingCanvas
        self.vellumSurface = vellumSurface
        self.recessedSurface = recessedSurface
        self.blueprintInk = blueprintInk
        self.mutedInk = mutedInk
        self.gridLine = gridLine
        self.hairlineBorder = hairlineBorder
        self.hearthCopper = hearthCopper
        self.hearthCopperWash = hearthCopperWash
        self.agedBrass = agedBrass
        self.patinaGreen = patinaGreen
        self.redPencilAlert = redPencilAlert
        self.inverseInk = inverseInk
        self.elevatedVellum = elevatedVellum ?? vellumSurface
        self.agedBrassWash = agedBrassWash ?? agedBrass.opacity(0.14)
        self.patinaGreenWash = patinaGreenWash ?? patinaGreen.opacity(0.14)
        self.redPencilWash = redPencilWash ?? redPencilAlert.opacity(0.14)
        self.scrimOverlay = scrimOverlay ?? Color.black.opacity(0.42)
        self.elevationShadow = elevationShadow ?? blueprintInk.opacity(0.16)
        self.skeletonBase = skeletonBase ?? recessedSurface.opacity(0.75)
        self.skeletonHighlight = skeletonHighlight ?? vellumSurface.opacity(0.92)
    }

    /// 【业务意图】：构造默认「工业蓝图 × 温暖家居」自适应明暗色彩方案（亚麻图纸 × 普鲁士蓝 × 暖陶土铜）。
    /// 【边界条件】：自动随系统 `UIUserInterfaceStyle` 实时切换。
    /// 【副作用说明】：无副作用。
    public static let industrialWarm = BlueprintColorTokens(
        draftingCanvas: adaptiveColor(lightHex: 0xF4EFE6, darkHex: 0x0F1C2E),
        vellumSurface: adaptiveColor(lightHex: 0xFCF9F2, darkHex: 0x16263D),
        recessedSurface: adaptiveColor(lightHex: 0xEAE3D5, darkHex: 0x1D314D),
        blueprintInk: adaptiveColor(lightHex: 0x1B365D, darkHex: 0xF2ECE1),
        mutedInk: adaptiveColor(lightHex: 0x52647A, darkHex: 0x9FB1C7),
        gridLine: adaptiveColor(lightHex: 0x1B365D, lightAlpha: 0.065, darkHex: 0xE6EEF8, darkAlpha: 0.075),
        hairlineBorder: adaptiveColor(lightHex: 0x1B365D, lightAlpha: 0.18, darkHex: 0xC6D5E8, darkAlpha: 0.22),
        hearthCopper: adaptiveColor(lightHex: 0xC85A32, darkHex: 0xE07148),
        hearthCopperWash: adaptiveColor(lightHex: 0xC85A32, lightAlpha: 0.12, darkHex: 0xE07148, darkAlpha: 0.18),
        agedBrass: adaptiveColor(lightHex: 0xB5893D, darkHex: 0xD2A95B),
        patinaGreen: adaptiveColor(lightHex: 0x3B6E5C, darkHex: 0x5EA88E),
        redPencilAlert: adaptiveColor(lightHex: 0xB33A3A, darkHex: 0xE06565),
        inverseInk: adaptiveColor(lightHex: 0xFCF9F2, darkHex: 0x0F1C2E),
        elevatedVellum: adaptiveColor(lightHex: 0xFFFDF8, darkHex: 0x1B2F4A),
        agedBrassWash: adaptiveColor(lightHex: 0xB5893D, lightAlpha: 0.13, darkHex: 0xD2A95B, darkAlpha: 0.19),
        patinaGreenWash: adaptiveColor(lightHex: 0x3B6E5C, lightAlpha: 0.13, darkHex: 0x5EA88E, darkAlpha: 0.20),
        redPencilWash: adaptiveColor(lightHex: 0xB33A3A, lightAlpha: 0.12, darkHex: 0xE06565, darkAlpha: 0.20),
        scrimOverlay: adaptiveColor(lightHex: 0x0F1C2E, lightAlpha: 0.44, darkHex: 0x060C14, darkAlpha: 0.64),
        elevationShadow: adaptiveColor(lightHex: 0x1B365D, lightAlpha: 0.14, darkHex: 0x03070D, darkAlpha: 0.45),
        skeletonBase: adaptiveColor(lightHex: 0xE5DDD0, darkHex: 0x1D3049),
        skeletonHighlight: adaptiveColor(lightHex: 0xFAF6EE, darkHex: 0x294161)
    )

    /// 【业务意图】：构造「经典蓝晒档案」皮肤色板（冷蓝晒图纸 × 精炼黄铜 × 深海夜蓝），用于多主题扩展验证。
    /// 【边界条件】：自动响应系统明暗外观模式。
    /// 【副作用说明】：无副作用。
    public static let cyanotypeMidnight = BlueprintColorTokens(
        draftingCanvas: adaptiveColor(lightHex: 0xEBF1F7, darkHex: 0x0A1524),
        vellumSurface: adaptiveColor(lightHex: 0xF7FAFD, darkHex: 0x112238),
        recessedSurface: adaptiveColor(lightHex: 0xDCE6F1, darkHex: 0x182E4A),
        blueprintInk: adaptiveColor(lightHex: 0x123257, darkHex: 0xE9F1FA),
        mutedInk: adaptiveColor(lightHex: 0x4A6380, darkHex: 0x91A9C4),
        gridLine: adaptiveColor(lightHex: 0x123257, lightAlpha: 0.075, darkHex: 0x9AC1EB, darkAlpha: 0.085),
        hairlineBorder: adaptiveColor(lightHex: 0x123257, lightAlpha: 0.20, darkHex: 0x9AC1EB, darkAlpha: 0.24),
        hearthCopper: adaptiveColor(lightHex: 0x1E65A6, darkHex: 0x4DA3E8),
        hearthCopperWash: adaptiveColor(lightHex: 0x1E65A6, lightAlpha: 0.12, darkHex: 0x4DA3E8, darkAlpha: 0.18),
        agedBrass: adaptiveColor(lightHex: 0xB8862D, darkHex: 0xE2B65C),
        patinaGreen: adaptiveColor(lightHex: 0x2F7468, darkHex: 0x55B8A6),
        redPencilAlert: adaptiveColor(lightHex: 0xC1403D, darkHex: 0xEE726F),
        inverseInk: adaptiveColor(lightHex: 0xF7FAFD, darkHex: 0x0A1524),
        elevatedVellum: adaptiveColor(lightHex: 0xFFFFFF, darkHex: 0x162C47),
        agedBrassWash: adaptiveColor(lightHex: 0xB8862D, lightAlpha: 0.13, darkHex: 0xE2B65C, darkAlpha: 0.19),
        patinaGreenWash: adaptiveColor(lightHex: 0x2F7468, lightAlpha: 0.13, darkHex: 0x55B8A6, darkAlpha: 0.20),
        redPencilWash: adaptiveColor(lightHex: 0xC1403D, lightAlpha: 0.12, darkHex: 0xEE726F, darkAlpha: 0.20),
        scrimOverlay: adaptiveColor(lightHex: 0x0A1524, lightAlpha: 0.45, darkHex: 0x040912, darkAlpha: 0.66),
        elevationShadow: adaptiveColor(lightHex: 0x123257, lightAlpha: 0.14, darkHex: 0x02060B, darkAlpha: 0.48),
        skeletonBase: adaptiveColor(lightHex: 0xD8E3EE, darkHex: 0x172B44),
        skeletonHighlight: adaptiveColor(lightHex: 0xF5F9FD, darkHex: 0x233E5F)
    )

    /// 【业务意图】：构造「暖木工坊」皮肤色板（胡桃木纸 × 炭灰油墨 × 窑变红陶），强化居家手账温润感。
    /// 【边界条件】：自动响应系统明暗外观模式。
    /// 【副作用说明】：无副作用。
    public static let studioTimber = BlueprintColorTokens(
        draftingCanvas: adaptiveColor(lightHex: 0xF6F0E6, darkHex: 0x191613),
        vellumSurface: adaptiveColor(lightHex: 0xFDF9F3, darkHex: 0x231F1B),
        recessedSurface: adaptiveColor(lightHex: 0xEBE1D3, darkHex: 0x2D2823),
        blueprintInk: adaptiveColor(lightHex: 0x2C2520, darkHex: 0xF1E8DC),
        mutedInk: adaptiveColor(lightHex: 0x6B6057, darkHex: 0xAFA294),
        gridLine: adaptiveColor(lightHex: 0x4A3A2C, lightAlpha: 0.06, darkHex: 0xE6D8C8, darkAlpha: 0.065),
        hairlineBorder: adaptiveColor(lightHex: 0x4A3A2C, lightAlpha: 0.18, darkHex: 0xD7C8B6, darkAlpha: 0.22),
        hearthCopper: adaptiveColor(lightHex: 0xB84A27, darkHex: 0xE06D48),
        hearthCopperWash: adaptiveColor(lightHex: 0xB84A27, lightAlpha: 0.12, darkHex: 0xE06D48, darkAlpha: 0.18),
        agedBrass: adaptiveColor(lightHex: 0xA67B33, darkHex: 0xCFA252),
        patinaGreen: adaptiveColor(lightHex: 0x486E50, darkHex: 0x70A87B),
        redPencilAlert: adaptiveColor(lightHex: 0xAD3434, darkHex: 0xDC6262),
        inverseInk: adaptiveColor(lightHex: 0xFDF9F3, darkHex: 0x191613),
        elevatedVellum: adaptiveColor(lightHex: 0xFFFCF7, darkHex: 0x2B2621),
        agedBrassWash: adaptiveColor(lightHex: 0xA67B33, lightAlpha: 0.14, darkHex: 0xCFA252, darkAlpha: 0.18),
        patinaGreenWash: adaptiveColor(lightHex: 0x486E50, lightAlpha: 0.13, darkHex: 0x70A87B, darkAlpha: 0.20),
        redPencilWash: adaptiveColor(lightHex: 0xAD3434, lightAlpha: 0.12, darkHex: 0xDC6262, darkAlpha: 0.20),
        scrimOverlay: adaptiveColor(lightHex: 0x191613, lightAlpha: 0.45, darkHex: 0x0A0807, darkAlpha: 0.65),
        elevationShadow: adaptiveColor(lightHex: 0x2C2520, lightAlpha: 0.13, darkHex: 0x050403, darkAlpha: 0.46),
        skeletonBase: adaptiveColor(lightHex: 0xE8DEC8, darkHex: 0x2B2520),
        skeletonHighlight: adaptiveColor(lightHex: 0xFAF4EA, darkHex: 0x3A332C)
    )

    /// 【业务意图】：依据浅色与深色模式十六进制值生成自适应动态 `Color`。
    /// 【边界条件】：十六进制按 `0xRRGGBB` 掩码解析，透明度钳位在 `0.0...1.0`。
    /// 【副作用说明】：无副作用。
    public static func adaptiveColor(
        lightHex: UInt32,
        lightAlpha: Double = 1.0,
        darkHex: UInt32,
        darkAlpha: Double = 1.0
    ) -> Color {
        Color(
            uiColor: UIColor { traitCollection in
                let isDark = traitCollection.userInterfaceStyle == .dark
                let hex = isDark ? darkHex : lightHex
                let alpha = isDark ? darkAlpha : lightAlpha
                return uiColor(hex: hex, alpha: alpha)
            }
        )
    }

    /// 【业务意图】：将 24 位 RGB 十六进制整数转为 `UIColor`。
    /// 【边界条件】：透明度钳位至 `0.0...1.0`。
    /// 【副作用说明】：无副作用。
    private static func uiColor(hex: UInt32, alpha: Double) -> UIColor {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: CGFloat(min(max(0.0, alpha), 1.0)))
    }

    /// 【业务意图】：将领域房间语义色标映射至当前主题色彩令牌中的实体色与柔和衬底色。
    /// 【边界条件】：全面覆盖 `RoomAccentTone` 枚举，零硬编码十六进制色值。
    /// 【副作用说明】：无副作用。
    public func resolveRoomAccent(_ tone: RoomAccentTone) -> (solid: Color, wash: Color) {
        switch tone {
        case .copper:
            return (hearthCopper, hearthCopperWash)
        case .blueprint:
            return (blueprintInk, blueprintInk.opacity(0.12))
        case .brass:
            return (agedBrass, agedBrassWash)
        case .patina:
            return (patinaGreen, patinaGreenWash)
        case .slate:
            return (mutedInk, mutedInk.opacity(0.14))
        case .alert:
            return (redPencilAlert, redPencilWash)
        }
    }
}
