import Foundation

/// 【职责说明】：估值快照内单维度（房间/品类/保修状态/维保健康度）紧凑聚合摘要，用于持久化留档与趋势对比。
/// 【设计模式】：值对象模式 (Value Object DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct ValuationSnapshotDimensionSummary: Identifiable, Hashable, Codable, Sendable {
    /// 维度唯一键（例如房间 UUID、品类 rawValue、保修状态 rawValue）。
    public var id: String { key }
    /// 维度键。
    public let key: String
    /// 维度中文展示标题。
    public let title: String
    /// 该维度下的资产件数。
    public let assetCount: Int
    /// 取得成本合计（以基准币种最小单位计）。
    public let originalMinorUnits: Int64
    /// 当前残值合计。
    public let residualMinorUnits: Int64
    /// 重置成本合计。
    public let replacementMinorUnits: Int64
    /// 建议投保总额合计。
    public let recommendedInsuredMinorUnits: Int64

    /// 【业务意图】：构造单维度估值快照聚合摘要。
    /// 【边界条件】：`assetCount` 与金额均钳位非负。
    /// 【副作用说明】：无副作用。
    public init(
        key: String,
        title: String,
        assetCount: Int,
        originalMinorUnits: Int64,
        residualMinorUnits: Int64,
        replacementMinorUnits: Int64,
        recommendedInsuredMinorUnits: Int64
    ) {
        self.key = key
        self.title = title
        self.assetCount = max(0, assetCount)
        self.originalMinorUnits = max(0, originalMinorUnits)
        self.residualMinorUnits = max(0, residualMinorUnits)
        self.replacementMinorUnits = max(0, replacementMinorUnits)
        self.recommendedInsuredMinorUnits = max(0, recommendedInsuredMinorUnits)
    }
}

/// 【职责说明】：带时间戳落库的家庭资产估值快照领域实体，记录定格时刻的多口径估值总额与四维分布明细。
/// 【设计模式】：领域实体 / 备忘录快照 (Domain Entity / Memento Snapshot)。
/// 【设计原则】：遵循单一职责原则(SRP)，完全独立于 SwiftData `@Model`。
public struct ValuationSnapshotEntity: Identifiable, Hashable, Codable, Sendable {
    /// 快照唯一标识。
    public let id: UUID
    /// 快照定格基准时间戳。
    public let capturedAt: Date
    /// 关联估值报表工程流水号（如 `VAL-20261208`）。
    public let reportCode: String
    /// 统一核算结算币种（默认 `"CNY"`）。
    public let baseCurrencyCode: String
    /// 测算采用的投保档位。
    public let insuranceTier: InsuranceCoverageTier
    /// 本次快照是否包含已归档历史资产。
    public let includeArchived: Bool
    /// 纳入核算的资产总数。
    public let includedAssetCount: Int
    /// 覆盖的家庭空间数量。
    public let roomCount: Int
    /// 其中零价或未填购入价的资产件数。
    public let zeroPricedAssetCount: Int
    /// 取得成本总计（购入原价汇总）。
    public let totalOriginalValue: MonetaryAmount
    /// 当前估算折旧残值总计。
    public let totalResidualValue: MonetaryAmount
    /// 当前重置成本总计。
    public let totalReplacementCost: MonetaryAmount
    /// 建议投保总额。
    public let recommendedInsuredTotal: MonetaryAmount
    /// 累计已折旧金额总计。
    public let totalAccumulatedDepreciation: MonetaryAmount
    /// 累计周期维保费用。
    public let totalMaintenanceSpend: MonetaryAmount
    /// 累计售后报修自付费。
    public let totalRepairSpend: MonetaryAmount
    /// 全生命周期总持有成本 TCO。
    public let totalTCO: MonetaryAmount
    /// 处于有效保修期资产的取得原值总计。
    public let insuredCoveredValue: MonetaryAmount
    /// 净值保留率（`0.0...1.0`）。
    public let retentionRatio: Double
    /// 按房间维度聚合分布。
    public let roomSummaries: [ValuationSnapshotDimensionSummary]
    /// 按品类维度聚合分布。
    public let categorySummaries: [ValuationSnapshotDimensionSummary]
    /// 按保修状态维度聚合分布。
    public let warrantyStatusSummaries: [ValuationSnapshotDimensionSummary]
    /// 按维保健康度维度聚合分布。
    public let maintenanceHealthSummaries: [ValuationSnapshotDimensionSummary]
    /// 快照备注（如“2026 年度投保前核验”）。
    public let note: String
    /// 落库创建时间戳。
    public let createdAt: Date

    /// 【业务意图】：构造一条完整的家庭资产估值快照领域实体。
    /// 【边界条件】：计数值钳位非负，`retentionRatio` 钳位在 `0.0...1.0`。
    /// 【副作用说明】：纯内存值类型构造。
    public init(
        id: UUID,
        capturedAt: Date,
        reportCode: String,
        baseCurrencyCode: String = "CNY",
        insuranceTier: InsuranceCoverageTier = .recommendedReplacement,
        includeArchived: Bool = false,
        includedAssetCount: Int,
        roomCount: Int,
        zeroPricedAssetCount: Int = 0,
        totalOriginalValue: MonetaryAmount,
        totalResidualValue: MonetaryAmount,
        totalReplacementCost: MonetaryAmount,
        recommendedInsuredTotal: MonetaryAmount,
        totalAccumulatedDepreciation: MonetaryAmount,
        totalMaintenanceSpend: MonetaryAmount,
        totalRepairSpend: MonetaryAmount,
        totalTCO: MonetaryAmount,
        insuredCoveredValue: MonetaryAmount,
        retentionRatio: Double,
        roomSummaries: [ValuationSnapshotDimensionSummary] = [],
        categorySummaries: [ValuationSnapshotDimensionSummary] = [],
        warrantyStatusSummaries: [ValuationSnapshotDimensionSummary] = [],
        maintenanceHealthSummaries: [ValuationSnapshotDimensionSummary] = [],
        note: String = "",
        createdAt: Date
    ) {
        self.id = id
        self.capturedAt = capturedAt
        self.reportCode = reportCode
        self.baseCurrencyCode = baseCurrencyCode
        self.insuranceTier = insuranceTier
        self.includeArchived = includeArchived
        self.includedAssetCount = max(0, includedAssetCount)
        self.roomCount = max(0, roomCount)
        self.zeroPricedAssetCount = max(0, zeroPricedAssetCount)
        self.totalOriginalValue = totalOriginalValue
        self.totalResidualValue = totalResidualValue
        self.totalReplacementCost = totalReplacementCost
        self.recommendedInsuredTotal = recommendedInsuredTotal
        self.totalAccumulatedDepreciation = totalAccumulatedDepreciation
        self.totalMaintenanceSpend = totalMaintenanceSpend
        self.totalRepairSpend = totalRepairSpend
        self.totalTCO = totalTCO
        self.insuredCoveredValue = insuredCoveredValue
        self.retentionRatio = min(max(0.0, retentionRatio), 1.0)
        self.roomSummaries = roomSummaries
        self.categorySummaries = categorySummaries
        self.warrantyStatusSummaries = warrantyStatusSummaries
        self.maintenanceHealthSummaries = maintenanceHealthSummaries
        self.note = note
        self.createdAt = createdAt
    }
}

/// 【职责说明】：估值历史趋势查询时间窗枚举，供趋势图与第 8 步总览仪表盘过滤消费。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum ValuationTrendRange: String, CaseIterable, Sendable, Identifiable {
    /// 近 30 天。
    case last30Days
    /// 近 90 天。
    case last90Days
    /// 近 1 年。
    case last1Year
    /// 全部历史记录。
    case all

    /// 唯一标识。
    public var id: String { rawValue }

    /// 【业务意图】：返回中文时间窗标签。
    /// 【边界条件】：覆盖全部分支。
    /// 【副作用说明】：无副作用。
    public var title: String {
        switch self {
        case .last30Days: return "近 30 天"
        case .last90Days: return "近 90 天"
        case .last1Year: return "近 1 年"
        case .all: return "全部历史"
        }
    }

    /// 【业务意图】：返回图纸短码。
    /// 【边界条件】：覆盖全部分支。
    /// 【副作用说明】：无副作用。
    public var shortCode: String {
        switch self {
        case .last30Days: return "30D"
        case .last90Days: return "90D"
        case .last1Year: return "1Y"
        case .all: return "ALL"
        }
    }

    /// 【业务意图】：根据基准日计算查询起始时间边界。
    /// 【边界条件】：`.all` 返回 `nil`。
    /// 【副作用说明】：纯计算函数。
    public func startDate(relativeTo referenceDate: Date, calendar: Calendar = Calendar(identifier: .gregorian)) -> Date? {
        switch self {
        case .last30Days:
            return calendar.date(byAdding: .day, value: -30, to: referenceDate)
        case .last90Days:
            return calendar.date(byAdding: .day, value: -90, to: referenceDate)
        case .last1Year:
            return calendar.date(byAdding: .year, value: -1, to: referenceDate)
        case .all:
            return nil
        }
    }
}

/// 【职责说明】：估值历史趋势曲线上的单个时间采样点值对象。
/// 【设计模式】：值对象模式 (Value Object DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct ValuationTrendPoint: Identifiable, Hashable, Sendable {
    /// 快照唯一标识。
    public var id: UUID { snapshotID }
    /// 来源快照 ID。
    public let snapshotID: UUID
    /// 快照定格时间。
    public let capturedAt: Date
    /// 取得成本总计。
    public let totalOriginal: MonetaryAmount
    /// 当前残值总计。
    public let totalResidual: MonetaryAmount
    /// 重置成本总计。
    public let totalReplacement: MonetaryAmount
    /// 建议投保总额。
    public let recommendedInsured: MonetaryAmount
    /// 在册资产件数。
    public let assetCount: Int

    /// 【业务意图】：构造估值趋势采样点。
    /// 【边界条件】：`assetCount` 非负。
    /// 【副作用说明】：无副作用。
    public init(
        snapshotID: UUID,
        capturedAt: Date,
        totalOriginal: MonetaryAmount,
        totalResidual: MonetaryAmount,
        totalReplacement: MonetaryAmount,
        recommendedInsured: MonetaryAmount,
        assetCount: Int
    ) {
        self.snapshotID = snapshotID
        self.capturedAt = capturedAt
        self.totalOriginal = totalOriginal
        self.totalResidual = totalResidual
        self.totalReplacement = totalReplacement
        self.recommendedInsured = recommendedInsured
        self.assetCount = max(0, assetCount)
    }
}

/// 【职责说明】：面向趋势折线图与第 8 步总览仪表盘的估值历史走势汇总。
/// 【设计模式】：只读视图投影 (Read-Model Projection DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct ValuationTrendSummary: Hashable, Sendable {
    /// 查询时间窗。
    public let range: ValuationTrendRange
    /// 按 `capturedAt` 升序排列的趋势采样点。
    public let points: [ValuationTrendPoint]
    /// 区间内最新快照。
    public let latestSnapshot: ValuationSnapshotEntity?
    /// 区间内最早快照。
    public let earliestSnapshot: ValuationSnapshotEntity?
    /// 区间内残值绝对变化量（分，正值表示净增值，负值表示净折旧减值）。
    public let residualDeltaMinorUnits: Int64
    /// 区间内残值相对变化率（最早残值为 0 时为 `nil`）。
    public let residualDeltaRatio: Double?
    /// 区间内重置成本变化量（分）。
    public let replacementDeltaMinorUnits: Int64
    /// 区间内建议投保额变化量（分）。
    public let recommendedInsuredDeltaMinorUnits: Int64

    /// 【业务意图】：构造历史趋势汇总投影。
    /// 【边界条件】：点集少于 2 条时变化量为 0。
    /// 【副作用说明】：无副作用。
    public init(
        range: ValuationTrendRange,
        points: [ValuationTrendPoint],
        latestSnapshot: ValuationSnapshotEntity?,
        earliestSnapshot: ValuationSnapshotEntity?,
        residualDeltaMinorUnits: Int64,
        residualDeltaRatio: Double?,
        replacementDeltaMinorUnits: Int64,
        recommendedInsuredDeltaMinorUnits: Int64
    ) {
        self.range = range
        self.points = points
        self.latestSnapshot = latestSnapshot
        self.earliestSnapshot = earliestSnapshot
        self.residualDeltaMinorUnits = residualDeltaMinorUnits
        self.residualDeltaRatio = residualDeltaRatio
        self.replacementDeltaMinorUnits = replacementDeltaMinorUnits
        self.recommendedInsuredDeltaMinorUnits = recommendedInsuredDeltaMinorUnits
    }
}

/// 【职责说明】：专为第 8 步「01 总览仪表盘」预置的一站式家庭估值与趋势消费摘要模型。
/// 【设计模式】：聚合只读投影 (Aggregate Read Projection DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)，避免第 8 步总览页面自行拼接多个仓储或重算公式。
public struct HouseholdValuationOverviewDigest: Hashable, Sendable {
    /// 实时全屋估值与保险报告。
    public let liveReport: HouseholdInsuranceValuationReport
    /// 最近一次落库的估值快照（可能为空）。
    public let latestSnapshot: ValuationSnapshotEntity?
    /// 所选时间窗的历史走势汇总。
    public let trendSummary: ValuationTrendSummary
    /// 当前实时残值相对最近快照残值的变化额（无历史快照时为 `nil`）。
    public let residualChangeSinceLastSnapshot: MonetaryAmount?
    /// 未填购入价或零价资产件数。
    public let unpricedAssetCount: Int
    /// 无有效保修覆盖的在役资产件数。
    public let uninsuredAssetCount: Int
    /// 存在逾期维保任务的资产件数。
    public let overdueMaintenanceAssetCount: Int

    /// 【业务意图】：构造第 8 步总览仪表盘消费的标准化估值摘要。
    /// 【边界条件】：计数值均非负。
    /// 【副作用说明】：无副作用。
    public init(
        liveReport: HouseholdInsuranceValuationReport,
        latestSnapshot: ValuationSnapshotEntity?,
        trendSummary: ValuationTrendSummary,
        residualChangeSinceLastSnapshot: MonetaryAmount?,
        unpricedAssetCount: Int,
        uninsuredAssetCount: Int,
        overdueMaintenanceAssetCount: Int
    ) {
        self.liveReport = liveReport
        self.latestSnapshot = latestSnapshot
        self.trendSummary = trendSummary
        self.residualChangeSinceLastSnapshot = residualChangeSinceLastSnapshot
        self.unpricedAssetCount = max(0, unpricedAssetCount)
        self.uninsuredAssetCount = max(0, uninsuredAssetCount)
        self.overdueMaintenanceAssetCount = max(0, overdueMaintenanceAssetCount)
    }
}
