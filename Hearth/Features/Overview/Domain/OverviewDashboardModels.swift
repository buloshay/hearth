import Foundation

/// 【职责说明】：总览仪表盘主估值卡片支持的估值口径切换枚举，复用第 7 步多口径估值结果。
/// 【设计模式】：策略选择键枚举 (Metric Mode Key)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public enum OverviewValuationMetricMode: String, CaseIterable, Codable, Sendable, Identifiable {
    /// 当前估算折旧残值。
    case residualValue
    /// 当前重购重置成本。
    case replacementCost
    /// 建议投保总额。
    case recommendedInsured
    /// 全生命周期总持有成本 TCO。
    case totalTCO

    /// 唯一标识。
    public var id: String { rawValue }

    /// 【业务意图】：返回中文口径标题。
    /// 【边界条件】：覆盖全部枚举分支。
    /// 【副作用说明】：无副作用。
    public var title: String {
        switch self {
        case .residualValue: return "当前残值"
        case .replacementCost: return "重置成本"
        case .recommendedInsured: return "建议投保"
        case .totalTCO: return "全周期TCO"
        }
    }

    /// 【业务意图】：返回工程图号读数短码。
    /// 【边界条件】：覆盖全部枚举分支。
    /// 【副作用说明】：无副作用。
    public var shortCode: String {
        switch self {
        case .residualValue: return "VAL-NET"
        case .replacementCost: return "VAL-REP"
        case .recommendedInsured: return "VAL-INS"
        case .totalTCO: return "VAL-TCO"
        }
    }

    /// 【业务意图】：从全屋估值报告读取对应口径的总金额。
    /// 【边界条件】：始终与第 7 步 `HouseholdInsuranceValuationReport` 保持 100% 口径一致。
    /// 【副作用说明】：无副作用。
    public func extractAmount(from report: HouseholdInsuranceValuationReport) -> MonetaryAmount {
        switch self {
        case .residualValue: return report.totalResidualValue
        case .replacementCost: return report.totalReplacementCost
        case .recommendedInsured: return report.recommendedInsuredTotal
        case .totalTCO: return report.totalTCO
        }
    }

    /// 【业务意图】：从房间分布明细提取对应口径金额。
    /// 【边界条件】：无副作用。
    /// 【副作用说明】：纯读取映射。
    public func extractAmount(from room: RoomTCOValuationBreakdown) -> MonetaryAmount {
        switch self {
        case .residualValue: return room.residualTotal
        case .replacementCost: return room.replacementTotal
        case .recommendedInsured: return room.recommendedInsuredTotal
        case .totalTCO: return room.totalTCO
        }
    }

    /// 【业务意图】：从品类分布明细提取对应口径金额。
    /// 【边界条件】：无副作用。
    /// 【副作用说明】：纯读取映射。
    public func extractAmount(from category: CategoryValuationBreakdownItem) -> MonetaryAmount {
        switch self {
        case .residualValue: return category.residualTotal
        case .replacementCost: return category.replacementTotal
        case .recommendedInsured: return category.recommendedInsuredTotal
        case .totalTCO: return category.totalTCO
        }
    }
}

/// 【职责说明】：总览统一待办流的数据来源模块标识。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum OverviewTodoSource: String, CaseIterable, Codable, Sendable, Identifiable {
    /// 维保周期计划临期或逾期。
    case maintenance
    /// 物品保修临期预警。
    case warranty
    /// 家庭文档（如保单、合同）临期或已过期。
    case document

    /// 唯一标识。
    public var id: String { rawValue }

    /// 中文来源标签。
    public var title: String {
        switch self {
        case .maintenance: return "维保"
        case .warranty: return "保修"
        case .document: return "文档"
        }
    }

    /// 工程短码。
    public var shortCode: String {
        switch self {
        case .maintenance: return "MNT"
        case .warranty: return "WRT"
        case .document: return "DOC"
        }
    }
}

/// 【职责说明】：统一待办条目紧急程度等级（支持按紧急度确定性排序）。
/// 【设计模式】：可比值对象枚举 (Comparable Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum OverviewTodoUrgency: Int, CaseIterable, Comparable, Codable, Sendable {
    /// 已逾期 / 已过期，需优先处理。
    case overdue = 0
    /// 今日到期。
    case today = 1
    /// 本周（未来 7 天内）到期。
    case thisWeek = 2
    /// 临期预警窗口内（超出 7 天但在 30 天等预警窗内）。
    case expiringSoon = 3

    /// 比较排序实现。
    public static func < (lhs: OverviewTodoUrgency, rhs: OverviewTodoUrgency) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// 中文紧急度印章文案。
    public var badgeLabel: String {
        switch self {
        case .overdue: return "已逾期"
        case .today: return "今日到期"
        case .thisWeek: return "本周待办"
        case .expiringSoon: return "临期预警"
        }
    }

    /// 工程短码。
    public var shortCode: String {
        switch self {
        case .overdue: return "OVR"
        case .today: return "TOD"
        case .thisWeek: return "7D"
        case .expiringSoon: return "WARN"
        }
    }
}

/// 【职责说明】：总览统一待办流的时间窗口筛选条件。
/// 【设计模式】：筛选规格枚举 (Filter Specification Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum OverviewTodoHorizonFilter: String, CaseIterable, Sendable, Identifiable {
    /// 全部待办（含逾期/今日/本周/临期预警）。
    case all
    /// 仅今日与已逾期。
    case todayAndOverdue
    /// 今日与本周（7 天内 + 逾期）。
    case thisWeek
    /// 仅临期预警窗口（30 天等）。
    case upcoming30Days

    /// 唯一标识。
    public var id: String { rawValue }

    /// 中文筛选标题。
    public var title: String {
        switch self {
        case .all: return "全部待办"
        case .todayAndOverdue: return "今日/逾期"
        case .thisWeek: return "本周"
        case .upcoming30Days: return "临期预警"
        }
    }

    /// 工程短码。
    public var shortCode: String {
        switch self {
        case .all: return "ALL"
        case .todayAndOverdue: return "NOW"
        case .thisWeek: return "WK"
        case .upcoming30Days: return "SOON"
        }
    }
}

/// 【职责说明】：总览统一待办流单条投影项，封装来源模块、紧迫度、关联资产与直达详情页的统一深链。
/// 【设计模式】：读模型投影 DTO (Read-Model Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)。
public struct OverviewTodoItem: Identifiable, Hashable, Sendable {
    /// 复合唯一键（来源 + 目标记录 ID）。
    public let id: String
    /// 源记录 UUID。
    public let targetID: UUID
    /// 来源模块（维保 / 保修 / 文档）。
    public let source: OverviewTodoSource
    /// 紧急程度分级。
    public let urgency: OverviewTodoUrgency
    /// 标题。
    public let title: String
    /// 副标题上下文说明。
    public let subtitle: String
    /// 关键到期日期（无日期时为 `nil`）。
    public let dueDate: Date?
    /// 相对基准日的剩余天数（负数为已逾期/过期天数）。
    public let daysDelta: Int
    /// 状态印章文案。
    public let badgeText: String
    /// 关联资产 ID（可选）。
    public let linkedAssetID: UUID?
    /// 关联资产名称（可选）。
    public let linkedAssetName: String?
    /// 点击卡片直达对应详情页的全局统一深链。
    public let deepLink: HearthDeepLink

    /// 【业务意图】：构造统一待办流项目。
    /// 【边界条件】：自动以 `source` 与 `targetID` 拼装稳定唯一键。
    /// 【副作用说明】：无副作用。
    public init(
        targetID: UUID,
        source: OverviewTodoSource,
        urgency: OverviewTodoUrgency,
        title: String,
        subtitle: String,
        dueDate: Date?,
        daysDelta: Int,
        badgeText: String,
        linkedAssetID: UUID? = nil,
        linkedAssetName: String? = nil,
        deepLink: HearthDeepLink
    ) {
        self.id = "\(source.rawValue).\(targetID.uuidString)"
        self.targetID = targetID
        self.source = source
        self.urgency = urgency
        self.title = title
        self.subtitle = subtitle
        self.dueDate = dueDate
        self.daysDelta = daysDelta
        self.badgeText = badgeText
        self.linkedAssetID = linkedAssetID
        self.linkedAssetName = linkedAssetName
        self.deepLink = deepLink
    }
}

/// 【职责说明】：跨维保/保修/文档三模块待办聚合汇总模型，提供统计计数与组合筛选能力。
/// 【设计模式】：聚合读模型投影 (Aggregate Read Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct OverviewTodoSummary: Hashable, Sendable {
    /// 全量按优先级排好序的统一待办列表。
    public let items: [OverviewTodoItem]
    /// 逾期/过期条数。
    public let overdueCount: Int
    /// 今日到期条数。
    public let todayCount: Int
    /// 本周（1...7 天）到期条数。
    public let thisWeekCount: Int
    /// 临期预警条数。
    public let expiringSoonCount: Int
    /// 维保待办条数。
    public let maintenanceCount: Int
    /// 保修待办条数。
    public let warrantyCount: Int
    /// 文档待办条数。
    public let documentCount: Int

    /// 合计待办条数。
    public var totalCount: Int { items.count }

    /// 今日与本周需优先处理的条数（含逾期）。
    public var todayAndWeekActionableCount: Int {
        overdueCount + todayCount + thisWeekCount
    }

    /// 【业务意图】：构造待办聚合摘要。
    /// 【边界条件】：自动从 `items` 计算或校验非负统计。
    /// 【副作用说明】：无副作用。
    public init(items: [OverviewTodoItem]) {
        self.items = items
        self.overdueCount = items.filter { $0.urgency == .overdue }.count
        self.todayCount = items.filter { $0.urgency == .today }.count
        self.thisWeekCount = items.filter { $0.urgency == .thisWeek }.count
        self.expiringSoonCount = items.filter { $0.urgency == .expiringSoon }.count
        self.maintenanceCount = items.filter { $0.source == .maintenance }.count
        self.warrantyCount = items.filter { $0.source == .warranty }.count
        self.documentCount = items.filter { $0.source == .document }.count
    }

    /// 【业务意图】：按时间窗和来源过滤待办列表。
    /// 【边界条件】：`source == nil` 表示全来源。
    /// 【副作用说明】：纯过滤计算。
    public func filtered(
        horizon: OverviewTodoHorizonFilter,
        source: OverviewTodoSource?
    ) -> [OverviewTodoItem] {
        items.filter { item in
            if let source, item.source != source {
                return false
            }
            switch horizon {
            case .all:
                return true
            case .todayAndOverdue:
                return item.urgency == .overdue || item.urgency == .today
            case .thisWeek:
                return item.urgency == .overdue || item.urgency == .today || item.urgency == .thisWeek
            case .upcoming30Days:
                return item.urgency == .thisWeek || item.urgency == .expiringSoon
            }
        }
    }
}

/// 【职责说明】：全屋健康度三环指标聚合模型（维保完成按期率、保修覆盖率、文档齐备率与综合评分）。
/// 【设计模式】：只读聚合投影 (Read-Model Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct HouseholdHealthMetrics: Hashable, Sendable {
    /// 综合健康分（`0...100`）。
    public let overallScore: Int
    /// 综合健康率（`0.0...1.0`）。
    public let overallRatio: Double
    /// 维保按期率（`0.0...1.0`）。
    public let maintenanceComplianceRatio: Double
    /// 保修覆盖率（`0.0...1.0`）。
    public let warrantyCoverageRatio: Double
    /// 文档齐备率（`0.0...1.0`）。
    public let documentCompletenessRatio: Double
    /// 活跃维保计划总数。
    public let activeMaintenanceCount: Int
    /// 按期（非逾期）维保计划数。
    public let onTrackMaintenanceCount: Int
    /// 在册资产总数。
    public let totalAssetCount: Int
    /// 处于有效保修期内的资产数。
    public let insuredAssetCount: Int
    /// 至少归档 1 份凭证的资产数。
    public let documentedAssetCount: Int
    /// 家庭文档库档案总数（含公共档案）。
    public let totalDocumentCount: Int
    /// 无保修覆盖资产数。
    public let uninsuredAssetCount: Int
    /// 存在逾期维保的资产数。
    public let overdueAssetCount: Int
    /// 临期/已过期文档数。
    public let attentionDocumentCount: Int

    /// 【业务意图】：构造家庭健康度指标汇总。
    /// 【边界条件】：所有比率钳位在 `0.0...1.0`，计数非负。
    /// 【副作用说明】：无副作用。
    public init(
        overallScore: Int,
        overallRatio: Double,
        maintenanceComplianceRatio: Double,
        warrantyCoverageRatio: Double,
        documentCompletenessRatio: Double,
        activeMaintenanceCount: Int,
        onTrackMaintenanceCount: Int,
        totalAssetCount: Int,
        insuredAssetCount: Int,
        documentedAssetCount: Int,
        totalDocumentCount: Int,
        uninsuredAssetCount: Int,
        overdueAssetCount: Int,
        attentionDocumentCount: Int
    ) {
        self.overallScore = min(max(0, overallScore), 100)
        self.overallRatio = min(max(0.0, overallRatio), 1.0)
        self.maintenanceComplianceRatio = min(max(0.0, maintenanceComplianceRatio), 1.0)
        self.warrantyCoverageRatio = min(max(0.0, warrantyCoverageRatio), 1.0)
        self.documentCompletenessRatio = min(max(0.0, documentCompletenessRatio), 1.0)
        self.activeMaintenanceCount = max(0, activeMaintenanceCount)
        self.onTrackMaintenanceCount = max(0, onTrackMaintenanceCount)
        self.totalAssetCount = max(0, totalAssetCount)
        self.insuredAssetCount = max(0, insuredAssetCount)
        self.documentedAssetCount = max(0, documentedAssetCount)
        self.totalDocumentCount = max(0, totalDocumentCount)
        self.uninsuredAssetCount = max(0, uninsuredAssetCount)
        self.overdueAssetCount = max(0, overdueAssetCount)
        self.attentionDocumentCount = max(0, attentionDocumentCount)
    }
}

/// 【职责说明】：支出分析统计时间范围枚举。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum OverviewExpenseTimeRange: String, CaseIterable, Sendable, Identifiable {
    /// 近 6 个自然月。
    case last6Months
    /// 近 12 个自然月。
    case last12Months
    /// 全周期累计。
    case allTime

    /// 唯一标识。
    public var id: String { rawValue }

    /// 中文标题。
    public var title: String {
        switch self {
        case .last6Months: return "近 6 月"
        case .last12Months: return "近 12 月"
        case .allTime: return "全周期"
        }
    }

    /// 工程短码。
    public var shortCode: String {
        switch self {
        case .last6Months: return "6M"
        case .last12Months: return "12M"
        case .allTime: return "ALL"
        }
    }
}

/// 【职责说明】：支出分析聚合维度枚举（按时间 / 按品类 / 按房间）。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum OverviewExpenseGrouping: String, CaseIterable, Sendable, Identifiable {
    /// 按时间桶聚合。
    case byTime
    /// 按资产品类聚合。
    case byCategory
    /// 按家庭空间聚合。
    case byRoom

    /// 唯一标识。
    public var id: String { rawValue }

    /// 中文标题。
    public var title: String {
        switch self {
        case .byTime: return "按时间"
        case .byCategory: return "按品类"
        case .byRoom: return "按房间"
        }
    }

    /// 工程短码。
    public var shortCode: String {
        switch self {
        case .byTime: return "TIME"
        case .byCategory: return "CAT"
        case .byRoom: return "ROOM"
        }
    }
}

/// 【职责说明】：单维度支出桶明细（同时记录购入支出、维保耗材支出与保修维修支出）。
/// 【设计模式】：值对象模式 (Value Object DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct ExpenseBucketItem: Identifiable, Hashable, Sendable {
    /// 桶唯一标识。
    public let id: String
    /// 工程短码或轴刻度标签。
    public let code: String
    /// 展示标题。
    public let label: String
    /// 购置支出金额。
    public let purchaseSpend: MonetaryAmount
    /// 维保耗材支出金额。
    public let maintenanceSpend: MonetaryAmount
    /// 售后维修费用金额。
    public let repairSpend: MonetaryAmount
    /// 三项合计支出金额。
    public let totalSpend: MonetaryAmount

    /// 【业务意图】：构造单维度支出聚合桶。
    /// 【边界条件】：金额保证与 `totalSpend` 币种一致。
    /// 【副作用说明】：无副作用。
    public init(
        id: String,
        code: String,
        label: String,
        purchaseSpend: MonetaryAmount,
        maintenanceSpend: MonetaryAmount,
        repairSpend: MonetaryAmount
    ) {
        self.id = id
        self.code = code
        self.label = label
        self.purchaseSpend = purchaseSpend
        self.maintenanceSpend = maintenanceSpend
        self.repairSpend = repairSpend
        self.totalSpend = MonetaryAmount(
            minorUnits: purchaseSpend.minorUnits + maintenanceSpend.minorUnits + repairSpend.minorUnits,
            currencyCode: purchaseSpend.currencyCode
        )
    }
}

/// 【职责说明】：全屋支出分析多维聚合结果（支持按时间、品类与房间切换，精度严格到分）。
/// 【设计模式】：聚合读模型投影 (Aggregate Read Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct OverviewExpenseAnalysis: Hashable, Sendable {
    /// 查询时间窗。
    public let range: OverviewExpenseTimeRange
    /// 统一结算币种。
    public let baseCurrencyCode: String
    /// 区间内购置支出总计。
    public let totalPurchaseSpend: MonetaryAmount
    /// 区间内维保耗材总计。
    public let totalMaintenanceSpend: MonetaryAmount
    /// 区间内维修费用总计。
    public let totalRepairSpend: MonetaryAmount
    /// 区间内全部支出总计。
    public let grandTotalSpend: MonetaryAmount
    /// 按时间序列聚合桶。
    public let timeBuckets: [ExpenseBucketItem]
    /// 按资产品类聚合桶（按总支出降序）。
    public let categoryBuckets: [ExpenseBucketItem]
    /// 按房间空间聚合桶（按总支出降序）。
    public let roomBuckets: [ExpenseBucketItem]

    /// 【业务意图】：构造支出分析多维聚合结果。
    /// 【边界条件】：总计应等于各分项之和。
    /// 【副作用说明】：无副作用。
    public init(
        range: OverviewExpenseTimeRange,
        baseCurrencyCode: String,
        totalPurchaseSpend: MonetaryAmount,
        totalMaintenanceSpend: MonetaryAmount,
        totalRepairSpend: MonetaryAmount,
        timeBuckets: [ExpenseBucketItem],
        categoryBuckets: [ExpenseBucketItem],
        roomBuckets: [ExpenseBucketItem]
    ) {
        self.range = range
        self.baseCurrencyCode = baseCurrencyCode
        self.totalPurchaseSpend = totalPurchaseSpend
        self.totalMaintenanceSpend = totalMaintenanceSpend
        self.totalRepairSpend = totalRepairSpend
        self.grandTotalSpend = MonetaryAmount(
            minorUnits: totalPurchaseSpend.minorUnits + totalMaintenanceSpend.minorUnits + totalRepairSpend.minorUnits,
            currencyCode: baseCurrencyCode
        )
        self.timeBuckets = timeBuckets
        self.categoryBuckets = categoryBuckets
        self.roomBuckets = roomBuckets
    }

    /// 【业务意图】：根据当前选择的分组维返回对应桶列表。
    /// 【边界条件】：覆盖全部分支。
    /// 【副作用说明】：无副作用。
    public func buckets(for grouping: OverviewExpenseGrouping) -> [ExpenseBucketItem] {
        switch grouping {
        case .byTime: return timeBuckets
        case .byCategory: return categoryBuckets
        case .byRoom: return roomBuckets
        }
    }
}

/// 【职责说明】：结构分布图切换维度枚举（按品类 / 按房间）。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum OverviewDistributionDimension: String, CaseIterable, Sendable, Identifiable {
    /// 按资产品类分布。
    case category
    /// 按家庭空间房间分布。
    case room

    /// 唯一标识。
    public var id: String { rawValue }

    /// 中文标题。
    public var title: String {
        switch self {
        case .category: return "品类分布"
        case .room: return "房间分布"
        }
    }

    /// 工程短码。
    public var shortCode: String {
        switch self {
        case .category: return "CAT"
        case .room: return "ROOM"
        }
    }
}

/// 【职责说明】：品类或房间分布单项可视化投影。
/// 【设计模式】：只读投影 DTO (Read Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct OverviewDistributionItem: Identifiable, Hashable, Sendable {
    /// 唯一键。
    public let id: String
    /// 工程短码。
    public let code: String
    /// 展示名称。
    public let label: String
    /// 资产件数。
    public let assetCount: Int
    /// 选定估值口径金额。
    public let amount: MonetaryAmount
    /// 占全屋比例（`0.0...1.0`）。
    public let shareRatio: Double
    /// 建议色调。
    public let tone: BlueprintChartTone

    /// 【业务意图】：构造结构分布条目。
    /// 【边界条件】：`shareRatio` 钳位至 `0.0...1.0`，`assetCount` 非负。
    /// 【副作用说明】：无副作用。
    public init(
        id: String,
        code: String,
        label: String,
        assetCount: Int,
        amount: MonetaryAmount,
        shareRatio: Double,
        tone: BlueprintChartTone
    ) {
        self.id = id
        self.code = code
        self.label = label
        self.assetCount = max(0, assetCount)
        self.amount = amount
        self.shareRatio = shareRatio.isFinite ? min(max(0.0, shareRatio), 1.0) : 0.0
        self.tone = tone
    }
}

/// 【职责说明】：估值趋势图快照缺失/单点回退模式标识，显式传达当前趋势线的数据来源状态。
/// 【设计模式】：状态值对象枚举 (State Value Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum OverviewSnapshotFallbackMode: Hashable, Sendable {
    /// 存在至少 2 个历史快照，可完整绘制时间序列折线。
    case historicalSnapshots(count: Int)
    /// 仅有 1 个历史快照，绘制单点并叠加实时估值对比。
    case singleSnapshotWithLiveBaseline
    /// 尚无历史快照，回退渲染当前实时估值基准线并引导定格首份快照。
    case liveBaselineFallback
}

/// 【职责说明】：面向第 8 步「01 总览驾驶舱」的一站式跨五模块聚合投影根模型。
/// 【设计模式】：聚合读模型投影 (Aggregate Read-Model Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)，视图层严禁直接跨仓储重算。
public struct OverviewDashboardProjection: Hashable, Sendable {
    /// 计算基准时间。
    public let generatedAt: Date
    /// 本地库是否为空（无房间且无资产、维保、保修、文档）。
    public let isEmptyHousehold: Bool
    /// 当前是否装载有示例演示数据。
    public let hasSampleDataLoaded: Bool
    /// 第 7 步标准估值与走势摘要。
    public let valuationDigest: HouseholdValuationOverviewDigest
    /// 估值趋势快照回退状态。
    public let snapshotFallbackMode: OverviewSnapshotFallbackMode
    /// 跨三模块统一待办聚合结果。
    public let todoSummary: OverviewTodoSummary
    /// 全屋健康度三环指标。
    public let healthMetrics: HouseholdHealthMetrics
    /// 支出分析聚合结果。
    public let expenseAnalysis: OverviewExpenseAnalysis
    /// 品类分布明细（按当前选中估值口径）。
    public let categoryDistribution: [OverviewDistributionItem]
    /// 房间分布明细（按当前选中估值口径）。
    public let roomDistribution: [OverviewDistributionItem]
    /// 房间总数。
    public let roomCount: Int
    /// 资产总数（含未归档在册资产）。
    public let activeAssetCount: Int

    /// 【业务意图】：构造总览驾驶舱综合投影。
    /// 【边界条件】：所有数字与金额皆通过领域引擎严格聚合生成。
    /// 【副作用说明】：无副作用。
    public init(
        generatedAt: Date,
        isEmptyHousehold: Bool,
        hasSampleDataLoaded: Bool,
        valuationDigest: HouseholdValuationOverviewDigest,
        snapshotFallbackMode: OverviewSnapshotFallbackMode,
        todoSummary: OverviewTodoSummary,
        healthMetrics: HouseholdHealthMetrics,
        expenseAnalysis: OverviewExpenseAnalysis,
        categoryDistribution: [OverviewDistributionItem],
        roomDistribution: [OverviewDistributionItem],
        roomCount: Int,
        activeAssetCount: Int
    ) {
        self.generatedAt = generatedAt
        self.isEmptyHousehold = isEmptyHousehold
        self.hasSampleDataLoaded = hasSampleDataLoaded
        self.valuationDigest = valuationDigest
        self.snapshotFallbackMode = snapshotFallbackMode
        self.todoSummary = todoSummary
        self.healthMetrics = healthMetrics
        self.expenseAnalysis = expenseAnalysis
        self.categoryDistribution = categoryDistribution
        self.roomDistribution = roomDistribution
        self.roomCount = max(0, roomCount)
        self.activeAssetCount = max(0, activeAssetCount)
    }
}

/// 【职责说明】：专为第 9 步快捷指令（App Intents）与第 10 步桌面 WidgetKit 预留的轻量待办快照 DTO（支持跨进程 App Group JSON 序列化）。
/// 【设计模式】：数据传输对象 (Codable DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)与接口隔离原则(ISP)。
public struct OverviewWidgetTodoEntry: Identifiable, Codable, Hashable, Sendable {
    /// 唯一键。
    public let id: String
    /// 来源模块短码（`MNT` / `WRT` / `DOC`）。
    public let sourceCode: String
    /// 紧急度短码（`OVR` / `TOD` / `7D` / `WARN`）。
    public let urgencyCode: String
    /// 待办标题。
    public let title: String
    /// 简明状态或剩余天数提示。
    public let badgeText: String
    /// 关联资产名称（可选）。
    public let assetName: String?
    /// 到期日（可选）。
    public let dueDate: Date?
    /// 标准化点击跳转深链 URL 字符串（如 `hearth://maintenance/task/<uuid>`）。
    public let deepLinkURLString: String

    /// 【业务意图】：构造轻量待办 Widget/Intent DTO。
    /// 【边界条件】：全部字段皆为 `Codable` 基础类型，零 SwiftData 耦合。
    /// 【副作用说明】：无副作用。
    public init(
        id: String,
        sourceCode: String,
        urgencyCode: String,
        title: String,
        badgeText: String,
        assetName: String?,
        dueDate: Date?,
        deepLinkURLString: String
    ) {
        self.id = id
        self.sourceCode = sourceCode
        self.urgencyCode = urgencyCode
        self.title = title
        self.badgeText = badgeText
        self.assetName = assetName
        self.dueDate = dueDate
        self.deepLinkURLString = deepLinkURLString
    }
}

/// 【职责说明】：专为第 9 步快捷指令与第 10 步桌面小组件（WidgetKit / Live Activity）预留的全屋总览轻量 JSON 载荷契约。
/// 【设计模式】：契约快照数据传输对象 (Snapshot Payload DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct OverviewWidgetSnapshotDTO: Codable, Hashable, Sendable {
    /// 载荷生成时间戳。
    public let generatedAt: Date
    /// 结算基准币种。
    public let baseCurrencyCode: String
    /// 家庭资产当前总残值展示字符串。
    public let totalResidualDisplay: String
    /// 家庭资产当前总残值最小单位分值。
    public let totalResidualMinorUnits: Int64
    /// 家庭资产建议投保总额展示字符串。
    public let recommendedInsuredDisplay: String
    /// 全屋综合健康分（`0...100`）。
    public let healthScore: Int
    /// 今日与逾期高优待办总数。
    public let urgentTodoCount: Int
    /// 全部活跃待办总数。
    public let totalTodoCount: Int
    /// 顶部前 N 条待办条目（含深链 URL）。
    public let topTodos: [OverviewWidgetTodoEntry]
    /// 一键打开总览深链 URL。
    public let overviewDeepLinkURLString: String
    /// 一键打开导出工作室深链 URL。
    public let exportDeepLinkURLString: String

    /// 【业务意图】：构造供第 9/10 步消费的总览轻量 JSON 载荷。
    /// 【边界条件】：无外部依赖，可直接编码写入 App Group 容器。
    /// 【副作用说明】：无副作用。
    public init(
        generatedAt: Date,
        baseCurrencyCode: String,
        totalResidualDisplay: String,
        totalResidualMinorUnits: Int64,
        recommendedInsuredDisplay: String,
        healthScore: Int,
        urgentTodoCount: Int,
        totalTodoCount: Int,
        topTodos: [OverviewWidgetTodoEntry],
        overviewDeepLinkURLString: String = HearthDeepLink.overview.urlString,
        exportDeepLinkURLString: String = HearthDeepLink.valuationExportStudio(kind: .insuranceValuationReport).urlString
    ) {
        self.generatedAt = generatedAt
        self.baseCurrencyCode = baseCurrencyCode
        self.totalResidualDisplay = totalResidualDisplay
        self.totalResidualMinorUnits = totalResidualMinorUnits
        self.recommendedInsuredDisplay = recommendedInsuredDisplay
        self.healthScore = min(max(0, healthScore), 100)
        self.urgentTodoCount = max(0, urgentTodoCount)
        self.totalTodoCount = max(0, totalTodoCount)
        self.topTodos = topTodos
        self.overviewDeepLinkURLString = overviewDeepLinkURLString
        self.exportDeepLinkURLString = exportDeepLinkURLString
    }
}
