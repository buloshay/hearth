import Foundation
import SwiftData

/// 【职责说明】：家庭资产估值快照的 SwiftData 持久化记录，用于历史估值趋势追踪与第 8 步总览仪表盘消费。
/// 【设计模式】：数据映射器模式 (Data Mapper) 的持久化存储载体。
/// 【设计原则】：遵循单一职责原则(SRP)与 CloudKit 前瞻兼容原则（无 `@Attribute(.unique)`、非可选字段全部赋默认值）。
@Model
public final class ValuationSnapshotRecord {
    /// 快照唯一标识。
    public var id: UUID = UUID()
    /// 快照定格时间戳。
    public var capturedAt: Date = Date()
    /// 报表流水号。
    public var reportCode: String = ""
    /// 基准结算币种代码。
    public var baseCurrencyCode: String = "CNY"
    /// 投保档位原始字符串。
    public var insuranceTierRaw: String = InsuranceCoverageTier.recommendedReplacement.rawValue
    /// 是否包含已归档资产。
    public var includeArchived: Bool = false
    /// 纳入核算资产件数。
    public var includedAssetCount: Int = 0
    /// 覆盖家庭房间数量。
    public var roomCount: Int = 0
    /// 零价或未填购入价资产件数。
    public var zeroPricedAssetCount: Int = 0
    /// 取得成本总额（分）。
    public var totalOriginalMinorUnits: Int64 = 0
    /// 当前残值总额（分）。
    public var totalResidualMinorUnits: Int64 = 0
    /// 当前重置成本总额（分）。
    public var totalReplacementMinorUnits: Int64 = 0
    /// 建议投保总额（分）。
    public var recommendedInsuredMinorUnits: Int64 = 0
    /// 累计折旧总额（分）。
    public var totalDepreciatedMinorUnits: Int64 = 0
    /// 累计维保费用（分）。
    public var totalMaintenanceSpendMinorUnits: Int64 = 0
    /// 累计报修自付费用（分）。
    public var totalRepairSpendMinorUnits: Int64 = 0
    /// 全生命周期 TCO 总额（分）。
    public var totalTCOMinorUnits: Int64 = 0
    /// 有效保修覆盖原值（分）。
    public var insuredCoveredMinorUnits: Int64 = 0
    /// 净值保留率（0.0...1.0）。
    public var retentionRatio: Double = 0.0
    /// 分房间汇总 JSON。
    public var roomSummariesJSON: String = "[]"
    /// 分品类汇总 JSON。
    public var categorySummariesJSON: String = "[]"
    /// 分保修状态汇总 JSON。
    public var warrantySummariesJSON: String = "[]"
    /// 分维保健康度汇总 JSON。
    public var maintenanceSummariesJSON: String = "[]"
    /// 快照备注。
    public var note: String = ""
    /// 记录创建时间戳。
    public var createdAt: Date = Date()

    /// 【业务意图】：构造默认估值快照持久化记录。
    /// 【边界条件】：所有字段均设默认值以满足 SwiftData / CloudKit 兼容要求。
    /// 【副作用说明】：无副作用。
    public init(
        id: UUID = UUID(),
        capturedAt: Date = Date(),
        reportCode: String = "",
        baseCurrencyCode: String = "CNY",
        insuranceTierRaw: String = InsuranceCoverageTier.recommendedReplacement.rawValue,
        includeArchived: Bool = false,
        includedAssetCount: Int = 0,
        roomCount: Int = 0,
        zeroPricedAssetCount: Int = 0,
        totalOriginalMinorUnits: Int64 = 0,
        totalResidualMinorUnits: Int64 = 0,
        totalReplacementMinorUnits: Int64 = 0,
        recommendedInsuredMinorUnits: Int64 = 0,
        totalDepreciatedMinorUnits: Int64 = 0,
        totalMaintenanceSpendMinorUnits: Int64 = 0,
        totalRepairSpendMinorUnits: Int64 = 0,
        totalTCOMinorUnits: Int64 = 0,
        insuredCoveredMinorUnits: Int64 = 0,
        retentionRatio: Double = 0.0,
        roomSummariesJSON: String = "[]",
        categorySummariesJSON: String = "[]",
        warrantySummariesJSON: String = "[]",
        maintenanceSummariesJSON: String = "[]",
        note: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.capturedAt = capturedAt
        self.reportCode = reportCode
        self.baseCurrencyCode = baseCurrencyCode
        self.insuranceTierRaw = insuranceTierRaw
        self.includeArchived = includeArchived
        self.includedAssetCount = includedAssetCount
        self.roomCount = roomCount
        self.zeroPricedAssetCount = zeroPricedAssetCount
        self.totalOriginalMinorUnits = totalOriginalMinorUnits
        self.totalResidualMinorUnits = totalResidualMinorUnits
        self.totalReplacementMinorUnits = totalReplacementMinorUnits
        self.recommendedInsuredMinorUnits = recommendedInsuredMinorUnits
        self.totalDepreciatedMinorUnits = totalDepreciatedMinorUnits
        self.totalMaintenanceSpendMinorUnits = totalMaintenanceSpendMinorUnits
        self.totalRepairSpendMinorUnits = totalRepairSpendMinorUnits
        self.totalTCOMinorUnits = totalTCOMinorUnits
        self.insuredCoveredMinorUnits = insuredCoveredMinorUnits
        self.retentionRatio = retentionRatio
        self.roomSummariesJSON = roomSummariesJSON
        self.categorySummariesJSON = categorySummariesJSON
        self.warrantySummariesJSON = warrantySummariesJSON
        self.maintenanceSummariesJSON = maintenanceSummariesJSON
        self.note = note
        self.createdAt = createdAt
    }
}
