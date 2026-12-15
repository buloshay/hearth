import SwiftUI

/// 【职责说明】：设计系统自绘图表通用语义色调枚举，映射到蓝图色彩令牌家族而严禁硬编码十六进制色值。
/// 【设计模式】：策略键枚举 (Tone Token Key)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public enum BlueprintChartTone: String, CaseIterable, Hashable, Sendable, Identifiable {
    /// 暖陶土铜（核心估值、购入或主指标）。
    case copper
    /// 陈旧黄铜（重置成本、保修、或维保耗材支出）。
    case brass
    /// 氧化铜绿（健康、在保、文档齐备）。
    case patina
    /// 普鲁士蓝图墨（主结构与基准系列）。
    case ink
    /// 红铅笔警示（逾期、维修费用、高危缺口）。
    case alert
    /// 次级辅助灰墨（其他/长尾品类）。
    case muted

    /// 唯一标识。
    public var id: String { rawValue }

    /// 【业务意图】：将图表色调映射为当前主题对应的实色前景色。
    /// 【边界条件】：覆盖全部枚举分支。
    /// 【副作用说明】：纯只读映射。
    public func resolveColor(in colors: BlueprintColorTokens) -> Color {
        switch self {
        case .copper: return colors.hearthCopper
        case .brass: return colors.agedBrass
        case .patina: return colors.patinaGreen
        case .ink: return colors.blueprintInk
        case .alert: return colors.redPencilAlert
        case .muted: return colors.mutedInk
        }
    }

    /// 【业务意图】：将图表色调映射为对应的柔和淡彩填充底色。
    /// 【边界条件】：覆盖全部枚举分支。
    /// 【副作用说明】：纯只读映射。
    public func resolveWashColor(in colors: BlueprintColorTokens) -> Color {
        switch self {
        case .copper: return colors.hearthCopperWash
        case .brass: return colors.agedBrassWash
        case .patina: return colors.patinaGreenWash
        case .ink: return colors.blueprintInk.opacity(0.12)
        case .alert: return colors.redPencilWash
        case .muted: return colors.recessedSurface
        }
    }
}

/// 【职责说明】：折线/面积图通用时间采样点值对象，支持主序列与可选次序列对比绘制。
/// 【设计模式】：值对象模式 (Value Object DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintAreaSeriesPoint: Identifiable, Hashable, Sendable {
    /// 采样点唯一标识。
    public let id: String
    /// 横轴日期或时段短标签（例如 `"12-08"`）。
    public let xLabel: String
    /// 主系列数值。
    public let primaryValue: Double
    /// 可选对比系列数值（例如重置成本或建议投保额）。
    public let secondaryValue: Double?
    /// 主系列格式化展示文本（例如 `"¥42,800.00"`）。
    public let displayPrimary: String
    /// 可选对比系列格式化展示文本。
    public let displaySecondary: String?
    /// 巡检卡片展示的完整节点标题。
    public let detailLabel: String?

    /// 【业务意图】：构造折线面积图通用采样点。
    /// 【边界条件】：数值保证有限值，非有限数自动归零。
    /// 【副作用说明】：无副作用。
    public init(
        id: String,
        xLabel: String,
        primaryValue: Double,
        secondaryValue: Double? = nil,
        displayPrimary: String,
        displaySecondary: String? = nil,
        detailLabel: String? = nil
    ) {
        self.id = id
        self.xLabel = xLabel
        self.primaryValue = primaryValue.isFinite ? primaryValue : 0
        if let secondaryValue, secondaryValue.isFinite {
            self.secondaryValue = secondaryValue
        } else {
            self.secondaryValue = nil
        }
        self.displayPrimary = displayPrimary
        self.displaySecondary = displaySecondary
        self.detailLabel = detailLabel
    }
}

/// 【职责说明】：堆叠柱图或横向堆叠条的单段分量值对象。
/// 【设计模式】：值对象模式 (Value Object DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintBarSegment: Identifiable, Hashable, Sendable {
    /// 分段唯一标识。
    public let id: String
    /// 工程短码（如 `"BUY"` / `"MNT"` / `"RPR"`）。
    public let code: String
    /// 分段名称（如 `"购入支出"`）。
    public let label: String
    /// 非负数值。
    public let value: Double
    /// 格式化展示文本。
    public let displayValue: String
    /// 分段语义色调。
    public let tone: BlueprintChartTone

    /// 【业务意图】：构造堆叠柱图分段数据。
    /// 【边界条件】：`value` 钳位为非负有限值。
    /// 【副作用说明】：无副作用。
    public init(
        id: String,
        code: String,
        label: String,
        value: Double,
        displayValue: String,
        tone: BlueprintChartTone
    ) {
        self.id = id
        self.code = code
        self.label = label
        self.value = value.isFinite ? max(0, value) : 0
        self.displayValue = displayValue
        self.tone = tone
    }
}

/// 【职责说明】：堆叠柱状图中的单个柱体或横向分组条目值对象。
/// 【设计模式】：值对象模式 (Value Object DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintBarGroup: Identifiable, Hashable, Sendable {
    /// 组唯一标识。
    public let id: String
    /// 工程短码或轴标签。
    public let code: String
    /// 组中文展示名称（如 `"12月"` / `"家用电器"` / `"1F · 客厅"`）。
    public let label: String
    /// 组内堆叠分段列表。
    public let segments: [BlueprintBarSegment]
    /// 合计值。
    public let totalValue: Double
    /// 合计值格式化展示文本。
    public let totalDisplay: String

    /// 【业务意图】：构造堆叠柱图数据组。
    /// 【边界条件】：`totalValue` 钳位为非负有限值。
    /// 【副作用说明】：无副作用。
    public init(
        id: String,
        code: String,
        label: String,
        segments: [BlueprintBarSegment],
        totalValue: Double? = nil,
        totalDisplay: String
    ) {
        self.id = id
        self.code = code
        self.label = label
        self.segments = segments
        let computed = segments.reduce(0.0) { $0 + $1.value }
        let resolved = totalValue ?? computed
        self.totalValue = resolved.isFinite ? max(0, resolved) : 0
        self.totalDisplay = totalDisplay
    }
}

/// 【职责说明】：环形分布图切片值对象，供品类分布、房间分布与其它结构占比图表共用。
/// 【设计模式】：值对象模式 (Value Object DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintDonutSlice: Identifiable, Hashable, Sendable {
    /// 切片唯一标识。
    public let id: String
    /// 工程短码。
    public let code: String
    /// 切片名称。
    public let label: String
    /// 指标金额或度量值。
    public let value: Double
    /// 格式化展示值（如 `"¥18,200.00"`）。
    public let displayValue: String
    /// 辅助数量说明（如 `"3 件"`）。
    public let countText: String
    /// 占比（`0.0...1.0`）。
    public let shareRatio: Double
    /// 切片语义色调。
    public let tone: BlueprintChartTone

    /// 【业务意图】：构造环形分布图切片。
    /// 【边界条件】：`value` 钳位非负，`shareRatio` 钳位至 `0.0...1.0`。
    /// 【副作用说明】：无副作用。
    public init(
        id: String,
        code: String,
        label: String,
        value: Double,
        displayValue: String,
        countText: String,
        shareRatio: Double,
        tone: BlueprintChartTone
    ) {
        self.id = id
        self.code = code
        self.label = label
        self.value = value.isFinite ? max(0, value) : 0
        self.displayValue = displayValue
        self.countText = countText
        self.shareRatio = shareRatio.isFinite ? min(max(0, shareRatio), 1.0) : 0
        self.tone = tone
    }
}

/// 【职责说明】：三重同心健康度环形仪表盘的单环指标值对象。
/// 【设计模式】：值对象模式 (Value Object DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintHealthRingItem: Identifiable, Hashable, Sendable {
    /// 指标唯一标识。
    public let id: String
    /// 工程短码（如 `"MNT"` / `"WRT"` / `"DOC"`）。
    public let code: String
    /// 指标中文名（如 `"维保履约率"`）。
    public let label: String
    /// 进度比例（`0.0...1.0`）。
    public let progress: Double
    /// 百分比展示文案（如 `"92%"`）。
    public let valueText: String
    /// 分母明细文案（如 `"5/6 按期"`）。
    public let detailText: String
    /// 语义色调。
    public let tone: BlueprintChartTone

    /// 【业务意图】：构造同心圆环健康度单项数据。
    /// 【边界条件】：`progress` 自动钳位至 `0.0...1.0`。
    /// 【副作用说明】：无副作用。
    public init(
        id: String,
        code: String,
        label: String,
        progress: Double,
        valueText: String,
        detailText: String,
        tone: BlueprintChartTone
    ) {
        self.id = id
        self.code = code
        self.label = label
        self.progress = progress.isFinite ? min(max(0, progress), 1.0) : 0
        self.valueText = valueText
        self.detailText = detailText
        self.tone = tone
    }
}
