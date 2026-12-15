import SwiftUI

/// 【职责说明】：定义「衬线温暖标题 × 等宽工程技术编号」全尺度字体排版令牌体系。
/// 【设计模式】：抽象工厂模式 (Abstract Factory) 的排版产品族。
/// 【设计原则】：遵循单一职责原则(SRP)与接口隔离原则(ISP)。
public struct BlueprintTypographyTokens: Sendable {
    /// 首启大字或全景摘要标题（32pt 粗衬线）。
    public let heroTitle: Font
    /// 工程图框页眉主标题（26pt 半粗衬线）。
    public let sheetTitle: Font
    /// 卡片与模块区块标题（17pt 半粗衬线）。
    public let sectionTitle: Font
    /// 次级条目主标题（16pt 半粗衬线）。
    public let cardTitle: Font
    /// 技术图号与印章微标（11pt 等宽字体，例如 `SHEET A-01`）。
    public let technicalCode: Font
    /// 微型角标与刻度编号（10pt 粗等宽字体）。
    public let microStamp: Font
    /// 资产估值/件数等核心指标大读数（24pt 等宽数字对齐）。
    public let metricDisplay: Font
    /// 全景仪表盘超大规模读数（30pt 粗等宽数字对齐）。
    public let metricLarge: Font
    /// 正文可读内容（14pt）。
    public let bodyText: Font
    /// 强调正文（14pt 半粗体）。
    public let bodyStrong: Font
    /// 等宽正文技术参数（13pt 等宽字体）。
    public let monoBody: Font
    /// 辅助图注与工程刻度说明（12pt）。
    public let captionText: Font
    /// 底部导航栏标签文字（11pt）。
    public let tabLabel: Font

    /// 【业务意图】：构造字体排版令牌集，兼容旧版 7 参数调用同时支持扩展字号标尺。
    /// 【边界条件】：所有字体使用系统内置字族，零第三方字体版权风险。
    /// 【副作用说明】：无副作用。
    public init(
        sheetTitle: Font,
        sectionTitle: Font,
        technicalCode: Font,
        metricDisplay: Font,
        bodyText: Font,
        captionText: Font,
        tabLabel: Font,
        heroTitle: Font = .system(size: 32, weight: .bold, design: .serif),
        cardTitle: Font = .system(size: 16, weight: .semibold, design: .serif),
        microStamp: Font = .system(size: 10, weight: .bold, design: .monospaced),
        metricLarge: Font = .system(size: 30, weight: .bold, design: .monospaced).monospacedDigit(),
        bodyStrong: Font = .system(size: 14, weight: .semibold, design: .default),
        monoBody: Font = .system(size: 13, weight: .regular, design: .monospaced)
    ) {
        self.heroTitle = heroTitle
        self.sheetTitle = sheetTitle
        self.sectionTitle = sectionTitle
        self.cardTitle = cardTitle
        self.technicalCode = technicalCode
        self.microStamp = microStamp
        self.metricDisplay = metricDisplay
        self.metricLarge = metricLarge
        self.bodyText = bodyText
        self.bodyStrong = bodyStrong
        self.monoBody = monoBody
        self.captionText = captionText
        self.tabLabel = tabLabel
    }

    /// 【业务意图】：提供「工业蓝图 × 温暖家居」标准排版规格。
    /// 【边界条件】：使用系统内置 `.serif` 与 `.monospaced` 设计族，无第三方字体版权风险。
    /// 【副作用说明】：无副作用。
    public static let industrialWarm = BlueprintTypographyTokens(
        sheetTitle: .system(size: 26, weight: .semibold, design: .serif),
        sectionTitle: .system(size: 17, weight: .semibold, design: .serif),
        technicalCode: .system(size: 11, weight: .medium, design: .monospaced),
        metricDisplay: .system(size: 24, weight: .bold, design: .monospaced).monospacedDigit(),
        bodyText: .system(size: 14, weight: .regular, design: .default),
        captionText: .system(size: 12, weight: .regular, design: .default),
        tabLabel: .system(size: 11, weight: .medium, design: .default)
    )
}
