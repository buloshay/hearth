import CoreGraphics

/// 【职责说明】：定义以 4pt 为基准模数的工程蓝图间距、线宽、圆角与最小触控热区令牌。
/// 【设计模式】：抽象工厂模式 (Abstract Factory) 的尺度度量产品族。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintSpacingTokens: Sendable {
    /// 最小微距（4pt）。
    public let xxs: CGFloat
    /// 紧凑内距（8pt）。
    public let xs: CGFloat
    /// 标准内距（12pt）。
    public let sm: CGFloat
    /// 模块外距与页面安全边（16pt）。
    public let md: CGFloat
    /// 区块分隔间距（24pt）。
    public let lg: CGFloat
    /// 大型章节分隔间距（32pt）。
    public let xl: CGFloat
    /// 顶部/底部留白缓冲尺度（44pt）。
    public let xxl: CGFloat
    /// 主网格步长（24pt，用于蓝图画布背景格子）。
    public let blueprintMajorGrid: CGFloat
    /// 次网格步长（6pt，对应 4 等分细分刻度）。
    public let blueprintMinorGrid: CGFloat
    /// 极细工程描边线宽（0.75pt）。
    public let hairlineWidth: CGFloat
    /// 强调框描边线宽（1.25pt）。
    public let technicalStrokeWidth: CGFloat
    /// 锐利工程角标圆角（2pt）。
    public let sharpRadius: CGFloat
    /// 卡片容器圆角（6pt，克制不软塌）。
    public let cardRadius: CGFloat
    /// 胶囊与按钮圆角（8pt）。
    public let controlRadius: CGFloat
    /// 底部抽屉与模态框圆角（14pt）。
    public let sheetRadius: CGFloat
    /// 全圆角胶囊标识半径（999pt）。
    public let pillRadius: CGFloat
    /// Apple HIG 最小触控热区标准（44pt）。
    public let minTouchTarget: CGFloat

    /// 【业务意图】：构造工程几何尺度令牌集，保持与初代参数兼容的同时补全大尺度与模态圆角规范。
    /// 【边界条件】：所有度量值应保持正值。
    /// 【副作用说明】：无副作用。
    public init(
        xxs: CGFloat = 4,
        xs: CGFloat = 8,
        sm: CGFloat = 12,
        md: CGFloat = 16,
        lg: CGFloat = 24,
        xl: CGFloat = 32,
        xxl: CGFloat = 44,
        blueprintMajorGrid: CGFloat = 24,
        blueprintMinorGrid: CGFloat = 6,
        hairlineWidth: CGFloat = 0.75,
        technicalStrokeWidth: CGFloat = 1.25,
        sharpRadius: CGFloat = 2,
        cardRadius: CGFloat = 6,
        controlRadius: CGFloat = 8,
        sheetRadius: CGFloat = 14,
        pillRadius: CGFloat = 999,
        minTouchTarget: CGFloat = 44
    ) {
        self.xxs = xxs
        self.xs = xs
        self.sm = sm
        self.md = md
        self.lg = lg
        self.xl = xl
        self.xxl = xxl
        self.blueprintMajorGrid = blueprintMajorGrid
        self.blueprintMinorGrid = blueprintMinorGrid
        self.hairlineWidth = hairlineWidth
        self.technicalStrokeWidth = technicalStrokeWidth
        self.sharpRadius = sharpRadius
        self.cardRadius = cardRadius
        self.controlRadius = controlRadius
        self.sheetRadius = sheetRadius
        self.pillRadius = pillRadius
        self.minTouchTarget = minTouchTarget
    }

    /// 【业务意图】：默认标准 4pt 模数工程尺度方案。
    /// 【边界条件】：无特殊前置条件。
    /// 【副作用说明】：无副作用。
    public static let industrialWarm = BlueprintSpacingTokens()
}
