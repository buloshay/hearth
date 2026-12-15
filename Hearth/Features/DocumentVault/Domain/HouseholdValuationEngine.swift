import Foundation

/// 【职责说明】：单件资产维保健康度等级枚举，用于按维保状况聚合资产风险与第 8 步总览统计。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum AssetMaintenanceHealthTier: String, CaseIterable, Codable, Sendable, Identifiable {
    /// 维保正常按期，无临期或逾期计划。
    case healthy
    /// 存在临期维保任务，建议近期排期保养。
    case attention
    /// 存在已逾期未执行的维保任务。
    case overdue
    /// 尚未配置周期性维保计划。
    case unscheduled

    /// 唯一标识。
    public var id: String { rawValue }

    /// 【业务意图】：返回中文维保健康度展示标签。
    /// 【边界条件】：覆盖全部分支。
    /// 【副作用说明】：无副作用。
    public var displayName: String {
        switch self {
        case .healthy: return "维保健康"
        case .attention: return "临期待检"
        case .overdue: return "维保逾期"
        case .unscheduled: return "未设维保"
        }
    }

    /// 【业务意图】：返回图纸工程短码。
    /// 【边界条件】：覆盖全部分支。
    /// 【副作用说明】：无副作用。
    public var shortCode: String {
        switch self {
        case .healthy: return "HLTH"
        case .attention: return "ATTN"
        case .overdue: return "OVRD"
        case .unscheduled: return "NONE"
        }
    }

    /// 【业务意图】：排序权重（逾期优先展示，其次临期、健康、未设）。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public var sortPriority: Int {
        switch self {
        case .overdue: return 0
        case .attention: return 1
        case .healthy: return 2
        case .unscheduled: return 3
        }
    }
}

/// 【职责说明】：多币种资产原值汇总及折算口径披露明细。
/// 【设计模式】：只读投影值对象 (Read Projection DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct CurrencyValuationBreakdown: Identifiable, Hashable, Sendable {
    /// 唯一标识。
    public var id: String { currencyCode }
    /// 原始购置币种代码。
    public let currencyCode: String
    /// 该币种下的资产件数。
    public let assetCount: Int
    /// 原币种购置金额合计。
    public let originalTotalInSourceCurrency: MonetaryAmount
    /// 折算至结算基准币种后的取得成本合计。
    public let normalizedOriginalTotal: MonetaryAmount
    /// 采用的折算汇率。
    public let appliedRate: Double
    /// 是否属于内置已识别币种。
    public let isRecognizedCurrency: Bool

    /// 【业务意图】：构造多币种折算口径明细行。
    /// 【边界条件】：`assetCount` 钳位非负。
    /// 【副作用说明】：无副作用。
    public init(
        currencyCode: String,
        assetCount: Int,
        originalTotalInSourceCurrency: MonetaryAmount,
        normalizedOriginalTotal: MonetaryAmount,
        appliedRate: Double,
        isRecognizedCurrency: Bool
    ) {
        self.currencyCode = currencyCode
        self.assetCount = max(0, assetCount)
        self.originalTotalInSourceCurrency = originalTotalInSourceCurrency
        self.normalizedOriginalTotal = normalizedOriginalTotal
        self.appliedRate = appliedRate
        self.isRecognizedCurrency = isRecognizedCurrency
    }
}

/// 【职责说明】：按资产品类维度聚合的估值、重置成本与建议投保额汇总。
/// 【设计模式】：只读聚合投影 (Aggregate Summary DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct CategoryValuationBreakdownItem: Identifiable, Hashable, Sendable {
    /// 唯一标识。
    public var id: String { category.rawValue }
    /// 资产分类。
    public let category: AssetCategory
    /// 资产件数。
    public let assetCount: Int
    /// 取得成本合计。
    public let originalTotal: MonetaryAmount
    /// 当前残值合计。
    public let residualTotal: MonetaryAmount
    /// 重置成本合计。
    public let replacementTotal: MonetaryAmount
    /// 建议投保总额合计。
    public let recommendedInsuredTotal: MonetaryAmount
    /// 累计折旧合计。
    public let depreciatedTotal: MonetaryAmount
    /// 全生命周期 TCO 合计。
    public let totalTCO: MonetaryAmount
    /// 净值保留率（`0.0...1.0`）。
    public let retentionRatio: Double

    /// 【业务意图】：构造按品类维度聚合的估值汇总行。
    /// 【边界条件】：`retentionRatio` 钳位在 `0.0...1.0`。
    /// 【副作用说明】：无副作用。
    public init(
        category: AssetCategory,
        assetCount: Int,
        originalTotal: MonetaryAmount,
        residualTotal: MonetaryAmount,
        replacementTotal: MonetaryAmount,
        recommendedInsuredTotal: MonetaryAmount,
        depreciatedTotal: MonetaryAmount,
        totalTCO: MonetaryAmount,
        retentionRatio: Double
    ) {
        self.category = category
        self.assetCount = max(0, assetCount)
        self.originalTotal = originalTotal
        self.residualTotal = residualTotal
        self.replacementTotal = replacementTotal
        self.recommendedInsuredTotal = recommendedInsuredTotal
        self.depreciatedTotal = depreciatedTotal
        self.totalTCO = totalTCO
        self.retentionRatio = min(max(0.0, retentionRatio), 1.0)
    }
}

/// 【职责说明】：按保修五态聚合的资产估值汇总，用于保险评估与保障缺口识别。
/// 【设计模式】：只读聚合投影 (Aggregate Summary DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyStatusValuationBreakdown: Identifiable, Hashable, Sendable {
    /// 唯一标识。
    public var id: String { state.rawValue }
    /// 保修保障状态（去重后按单件资产最高保障状态归档）。
    public let state: WarrantyCoverageState
    /// 该状态下的资产件数。
    public let assetCount: Int
    /// 取得成本合计。
    public let originalTotal: MonetaryAmount
    /// 当前残值合计。
    public let residualTotal: MonetaryAmount
    /// 重置成本合计。
    public let replacementTotal: MonetaryAmount
    /// 建议投保总额合计。
    public let recommendedInsuredTotal: MonetaryAmount

    /// 【业务意图】：构造按保修状态聚合的估值行。
    /// 【边界条件】：`assetCount` 非负。
    /// 【副作用说明】：无副作用。
    public init(
        state: WarrantyCoverageState,
        assetCount: Int,
        originalTotal: MonetaryAmount,
        residualTotal: MonetaryAmount,
        replacementTotal: MonetaryAmount,
        recommendedInsuredTotal: MonetaryAmount
    ) {
        self.state = state
        self.assetCount = max(0, assetCount)
        self.originalTotal = originalTotal
        self.residualTotal = residualTotal
        self.replacementTotal = replacementTotal
        self.recommendedInsuredTotal = recommendedInsuredTotal
    }
}

/// 【职责说明】：按维保健康度聚合的资产估值汇总，反映高价值资产的维保风险分布。
/// 【设计模式】：只读聚合投影 (Aggregate Summary DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenanceHealthValuationBreakdown: Identifiable, Hashable, Sendable {
    /// 唯一标识。
    public var id: String { tier.rawValue }
    /// 维保健康度等级。
    public let tier: AssetMaintenanceHealthTier
    /// 该等级下的资产件数。
    public let assetCount: Int
    /// 取得成本合计。
    public let originalTotal: MonetaryAmount
    /// 当前残值合计。
    public let residualTotal: MonetaryAmount
    /// 重置成本合计。
    public let replacementTotal: MonetaryAmount
    /// 建议投保总额合计。
    public let recommendedInsuredTotal: MonetaryAmount

    /// 【业务意图】：构造按维保健康度聚合的估值行。
    /// 【边界条件】：`assetCount` 非负。
    /// 【副作用说明】：无副作用。
    public init(
        tier: AssetMaintenanceHealthTier,
        assetCount: Int,
        originalTotal: MonetaryAmount,
        residualTotal: MonetaryAmount,
        replacementTotal: MonetaryAmount,
        recommendedInsuredTotal: MonetaryAmount
    ) {
        self.tier = tier
        self.assetCount = max(0, assetCount)
        self.originalTotal = originalTotal
        self.residualTotal = residualTotal
        self.replacementTotal = replacementTotal
        self.recommendedInsuredTotal = recommendedInsuredTotal
    }
}

/// 【职责说明】：导出报告与 CSV 清单中使用的标准化凭证附件引用条目（含编号如 `DOC-01` 与摘要指纹）。
/// 【设计模式】：只读视图投影值对象 (Read-Model Projection DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct ValuationDocumentReference: Identifiable, Hashable, Sendable {
    /// 文档唯一标识。
    public var id: UUID { documentID }
    /// 源文档 ID。
    public let documentID: UUID
    /// 报告内序号引用编号（如 `"DOC-01"`）。
    public let referenceCode: String
    /// 文档标题。
    public let title: String
    /// 文档类型。
    public let documentType: DocumentKind
    /// 生效分类名称。
    public let effectiveCategoryName: String
    /// 归档日期。
    public let archivedDate: Date
    /// 关联资产 ID（可选）。
    public let linkedAssetID: UUID?
    /// 关联资产名称（公共档案为 `"全屋公共档案"`）。
    public let linkedAssetName: String
    /// 影像或文件页数。
    public let pageCount: Int
    /// 文件体积字节数。
    public let fileSizeBytes: Int64
    /// SHA-256 摘要前 12 位（未计算时为 `""`）。
    public let checksumPrefix: String

    /// 【业务意图】：构造报告中的凭证附件引用项。
    /// 【边界条件】：`pageCount` 与 `fileSizeBytes` 钳位非负。
    /// 【副作用说明】：无副作用。
    public init(
        documentID: UUID,
        referenceCode: String,
        title: String,
        documentType: DocumentKind,
        effectiveCategoryName: String,
        archivedDate: Date,
        linkedAssetID: UUID?,
        linkedAssetName: String,
        pageCount: Int,
        fileSizeBytes: Int64,
        checksumPrefix: String
    ) {
        self.documentID = documentID
        self.referenceCode = referenceCode
        self.title = title
        self.documentType = documentType
        self.effectiveCategoryName = effectiveCategoryName
        self.archivedDate = archivedDate
        self.linkedAssetID = linkedAssetID
        self.linkedAssetName = linkedAssetName
        self.pageCount = max(0, pageCount)
        self.fileSizeBytes = max(0, fileSizeBytes)
        self.checksumPrefix = checksumPrefix
    }
}

/// 【职责说明】：单件资产全生命周期多口径估值与持有成本明细投影（支持多币种折算至基准结算币种，严密精确到最小整数单位）。
/// 【设计模式】：只读视图投影值对象 (Read-Model Projection DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct AssetTCOValuationItem: Identifiable, Hashable, Sendable {
    /// 资产唯一标识。
    public var id: UUID { asset.id }
    /// 源资产领域实体。
    public let asset: AssetEntity
    /// 所属房间名称。
    public let roomName: String
    /// 所属房间 ID（`nil` 表示待分配空间）。
    public let roomID: UUID?
    /// 折算至结算基准币种后的取得成本（未录入或零价记为 0 元）。
    public let purchasePrice: MonetaryAmount
    /// 折算至结算基准币种后的当前动态折旧估算残值。
    public let residualValue: MonetaryAmount
    /// 累计折旧摊销额（`purchasePrice - residualValue`）。
    public let accumulatedDepreciation: MonetaryAmount
    /// 累计周期维保费用（消费 `MaintenanceLogEntity.cost` 并按需折算）。
    public let maintenanceSpend: MonetaryAmount
    /// 累计保修售后报修自付费用（消费 `WarrantyRecordEntity.totalClaimCost` 并按需折算）。
    public let repairSpend: MonetaryAmount
    /// 全生命周期总持有成本 `TCO = (取得成本 - 折旧残值) + 累计维保费用 + 累计报修费`。
    public let totalTCO: MonetaryAmount
    /// 现金总投入 `purchasePrice + maintenanceSpend + repairSpend`。
    public let totalCashOutlay: MonetaryAmount
    /// 关联已归档凭证数量。
    public let attachedDocumentCount: Int
    /// 当前是否处于有效保修期。
    public let isUnderActiveWarranty: Bool
    /// 当前重购重置成本（基准币种）。
    public let replacementCost: MonetaryAmount
    /// 建议投保金额（基准币种）。
    public let recommendedInsuredValue: MonetaryAmount
    /// 去重后的最高有效保修状态。
    public let warrantyCoverageState: WarrantyCoverageState
    /// 资产当前维保健康度等级。
    public let maintenanceHealthTier: AssetMaintenanceHealthTier
    /// 关联凭证展示标题列表（含编号，如 `"[DOC-01] 西门子发票"`）。
    public let linkedDocumentTitles: [String]
    /// 关联凭证唯一标识列表。
    public let linkedDocumentIDs: [UUID]
    /// 原始录入币种代码。
    public let originalCurrencyCode: String
    /// 原始币种购置价格（无原价时为 `nil`）。
    public let originalPurchaseAmount: MonetaryAmount?
    /// 是否属于零价或未填购入价的赠品/参考资产。
    public let isZeroPricedOrGift: Bool

    /// 【业务意图】：构造单资产多口径估值明细行（扩展参数均带默认值以兼容第 6 步调用）。
    /// 【边界条件】：金额字段统一为非负整数精度。
    /// 【副作用说明】：无副作用。
    public init(
        asset: AssetEntity,
        roomName: String,
        roomID: UUID?,
        purchasePrice: MonetaryAmount,
        residualValue: MonetaryAmount,
        accumulatedDepreciation: MonetaryAmount,
        maintenanceSpend: MonetaryAmount,
        repairSpend: MonetaryAmount,
        totalTCO: MonetaryAmount,
        totalCashOutlay: MonetaryAmount,
        attachedDocumentCount: Int,
        isUnderActiveWarranty: Bool,
        replacementCost: MonetaryAmount = .zero(),
        recommendedInsuredValue: MonetaryAmount = .zero(),
        warrantyCoverageState: WarrantyCoverageState = .noWarranty,
        maintenanceHealthTier: AssetMaintenanceHealthTier = .unscheduled,
        linkedDocumentTitles: [String] = [],
        linkedDocumentIDs: [UUID] = [],
        originalCurrencyCode: String? = nil,
        originalPurchaseAmount: MonetaryAmount? = nil,
        isZeroPricedOrGift: Bool? = nil
    ) {
        self.asset = asset
        self.roomName = roomName
        self.roomID = roomID
        self.purchasePrice = purchasePrice
        self.residualValue = residualValue
        self.accumulatedDepreciation = accumulatedDepreciation
        self.maintenanceSpend = maintenanceSpend
        self.repairSpend = repairSpend
        self.totalTCO = totalTCO
        self.totalCashOutlay = totalCashOutlay
        self.attachedDocumentCount = max(0, attachedDocumentCount)
        self.isUnderActiveWarranty = isUnderActiveWarranty
        self.replacementCost = replacementCost
        self.recommendedInsuredValue = recommendedInsuredValue
        self.warrantyCoverageState = warrantyCoverageState
        self.maintenanceHealthTier = maintenanceHealthTier
        self.linkedDocumentTitles = linkedDocumentTitles
        self.linkedDocumentIDs = linkedDocumentIDs
        self.originalCurrencyCode = originalCurrencyCode ?? asset.purchasePrice?.currencyCode ?? purchasePrice.currencyCode
        self.originalPurchaseAmount = originalPurchaseAmount ?? asset.purchasePrice
        self.isZeroPricedOrGift = isZeroPricedOrGift ?? ((asset.purchasePrice?.minorUnits ?? 0) <= 0)
    }
}

/// 【职责说明】：按房间维度聚合的资产估值与 TCO 费用分摊汇总。
/// 【设计模式】：只读聚合投影 (Aggregate Summary DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct RoomTCOValuationBreakdown: Identifiable, Hashable, Sendable {
    /// 唯一键（未分配空间为 `"unassigned"`）。
    public var id: String { roomID?.uuidString ?? "unassigned" }
    /// 房间 ID。
    public let roomID: UUID?
    /// 房间展示名称（如 `1F · 客厅`）。
    public let roomName: String
    /// 房间内在役资产件数。
    public let assetCount: Int
    /// 房间资产购置原值合计。
    public let originalTotal: MonetaryAmount
    /// 房间资产当前估算残值合计。
    public let residualTotal: MonetaryAmount
    /// 房间资产累计折旧合计。
    public let depreciatedTotal: MonetaryAmount
    /// 房间资产累计维保费用合计。
    public let maintenanceSpendTotal: MonetaryAmount
    /// 房间资产累计报修费用合计。
    public let repairSpendTotal: MonetaryAmount
    /// 房间全生命周期 TCO 合计。
    public let totalTCO: MonetaryAmount
    /// 残值保留率（`0.0...1.0`）。
    public let retentionRatio: Double
    /// 房间资产重置成本合计。
    public let replacementTotal: MonetaryAmount
    /// 房间资产建议投保总额合计。
    public let recommendedInsuredTotal: MonetaryAmount

    /// 【业务意图】：构造房间维度估值与 TCO 分摊汇总行（扩展参数带默认值以保持向后兼容）。
    /// 【边界条件】：`retentionRatio` 钳位在 `0.0...1.0`。
    /// 【副作用说明】：无副作用。
    public init(
        roomID: UUID?,
        roomName: String,
        assetCount: Int,
        originalTotal: MonetaryAmount,
        residualTotal: MonetaryAmount,
        depreciatedTotal: MonetaryAmount,
        maintenanceSpendTotal: MonetaryAmount,
        repairSpendTotal: MonetaryAmount,
        totalTCO: MonetaryAmount,
        retentionRatio: Double,
        replacementTotal: MonetaryAmount = .zero(),
        recommendedInsuredTotal: MonetaryAmount = .zero()
    ) {
        self.roomID = roomID
        self.roomName = roomName
        self.assetCount = max(0, assetCount)
        self.originalTotal = originalTotal
        self.residualTotal = residualTotal
        self.depreciatedTotal = depreciatedTotal
        self.maintenanceSpendTotal = maintenanceSpendTotal
        self.repairSpendTotal = repairSpendTotal
        self.totalTCO = totalTCO
        self.retentionRatio = min(max(0.0, retentionRatio), 1.0)
        self.replacementTotal = replacementTotal
        self.recommendedInsuredTotal = recommendedInsuredTotal
    }
}

/// 【职责说明】：全屋家庭多口径资产估值、保险投保测算与全生命周期总持有成本（TCO）报告聚合模型。
/// 【设计模式】：聚合报告根投影 (Report Aggregate DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct HouseholdInsuranceValuationReport: Hashable, Sendable {
    /// 报告工程流水号（如 `VAL-20261208`）。
    public let reportCode: String
    /// 估值基准日。
    public let valuationDate: Date
    /// 纳入核算的在役/在册资产数量。
    public let includedAssetCount: Int
    /// 已归档排除在当前现值外的历史资产数量。
    public let excludedArchivedCount: Int
    /// 关联房间数量。
    public let roomCount: Int
    /// 全屋资产取得成本（购置原值）总计。
    public let totalOriginalValue: MonetaryAmount
    /// 全屋当前折旧残值总计。
    public let totalResidualValue: MonetaryAmount
    /// 全屋累计折旧总计。
    public let totalAccumulatedDepreciation: MonetaryAmount
    /// 全屋维保耗材累计费用。
    public let totalMaintenanceSpend: MonetaryAmount
    /// 全屋保修售后报修自付费用。
    public let totalRepairSpend: MonetaryAmount
    /// 全屋全生命周期总持有成本 `TCO = (购入价 - 折旧残值) + 累计维保费用 + 累计报修费`。
    public let totalTCO: MonetaryAmount
    /// 全屋累计现金总支出（购置原值 + 维保 + 报修）。
    public let totalCashOutlay: MonetaryAmount
    /// 有效保修覆盖资产原值总计（去重口径）。
    public let insuredCoveredValue: MonetaryAmount
    /// 全屋净值保留率（`0.0...1.0`）。
    public let retentionRatio: Double
    /// 按房间分摊明细（默认按残值降序）。
    public let roomBreakdowns: [RoomTCOValuationBreakdown]
    /// 逐项资产估值与 TCO 明细。
    public let assetItems: [AssetTCOValuationItem]

    /// 统一核算基准结算币种（如 `"CNY"`）。
    public let baseCurrencyCode: String
    /// 本次核算选用的保险投保档位。
    public let insuranceTier: InsuranceCoverageTier
    /// 全屋当前重置成本总计。
    public let totalReplacementCost: MonetaryAmount
    /// 全屋建议投保总额。
    public let recommendedInsuredTotal: MonetaryAmount
    /// 零价或未填写购入价的资产件数（如赠品/参考设备）。
    public let zeroPricedAssetCount: Int
    /// 遇到未在本地汇率表识别的外币代码列表（按1:1回退并在报告披露）。
    public let unsupportedCurrencyCodes: [String]
    /// 涉及的多币种折算口径明细。
    public let currencyBreakdowns: [CurrencyValuationBreakdown]
    /// 按资产品类聚合分摊明细。
    public let categoryBreakdowns: [CategoryValuationBreakdownItem]
    /// 按去重后保修 5 态聚合明细。
    public let warrantyStatusBreakdowns: [WarrantyStatusValuationBreakdown]
    /// 按维保健康度 4 档聚合明细。
    public let maintenanceHealthBreakdowns: [MaintenanceHealthValuationBreakdown]
    /// 纳入本次报告引用的凭证附件索引目录。
    public let documentReferences: [ValuationDocumentReference]

    /// 【业务意图】：构造全屋保险估值与 TCO 报告（扩展属性置末带默认值以完全向后兼容第 6 步契约）。
    /// 【边界条件】：金额精确到基准币种最小整数单位。
    /// 【副作用说明】：无副作用。
    public init(
        reportCode: String,
        valuationDate: Date,
        includedAssetCount: Int,
        excludedArchivedCount: Int,
        roomCount: Int,
        totalOriginalValue: MonetaryAmount,
        totalResidualValue: MonetaryAmount,
        totalAccumulatedDepreciation: MonetaryAmount,
        totalMaintenanceSpend: MonetaryAmount,
        totalRepairSpend: MonetaryAmount,
        totalTCO: MonetaryAmount,
        totalCashOutlay: MonetaryAmount,
        insuredCoveredValue: MonetaryAmount,
        retentionRatio: Double,
        roomBreakdowns: [RoomTCOValuationBreakdown],
        assetItems: [AssetTCOValuationItem],
        baseCurrencyCode: String = "CNY",
        insuranceTier: InsuranceCoverageTier = .recommendedReplacement,
        totalReplacementCost: MonetaryAmount = .zero(),
        recommendedInsuredTotal: MonetaryAmount = .zero(),
        zeroPricedAssetCount: Int = 0,
        unsupportedCurrencyCodes: [String] = [],
        currencyBreakdowns: [CurrencyValuationBreakdown] = [],
        categoryBreakdowns: [CategoryValuationBreakdownItem] = [],
        warrantyStatusBreakdowns: [WarrantyStatusValuationBreakdown] = [],
        maintenanceHealthBreakdowns: [MaintenanceHealthValuationBreakdown] = [],
        documentReferences: [ValuationDocumentReference] = []
    ) {
        self.reportCode = reportCode
        self.valuationDate = valuationDate
        self.includedAssetCount = max(0, includedAssetCount)
        self.excludedArchivedCount = max(0, excludedArchivedCount)
        self.roomCount = max(0, roomCount)
        self.totalOriginalValue = totalOriginalValue
        self.totalResidualValue = totalResidualValue
        self.totalAccumulatedDepreciation = totalAccumulatedDepreciation
        self.totalMaintenanceSpend = totalMaintenanceSpend
        self.totalRepairSpend = totalRepairSpend
        self.totalTCO = totalTCO
        self.totalCashOutlay = totalCashOutlay
        self.insuredCoveredValue = insuredCoveredValue
        self.retentionRatio = min(max(0.0, retentionRatio), 1.0)
        self.roomBreakdowns = roomBreakdowns
        self.assetItems = assetItems
        self.baseCurrencyCode = baseCurrencyCode
        self.insuranceTier = insuranceTier
        self.totalReplacementCost = totalReplacementCost
        self.recommendedInsuredTotal = recommendedInsuredTotal
        self.zeroPricedAssetCount = max(0, zeroPricedAssetCount)
        self.unsupportedCurrencyCodes = unsupportedCurrencyCodes
        self.currencyBreakdowns = currencyBreakdowns
        self.categoryBreakdowns = categoryBreakdowns
        self.warrantyStatusBreakdowns = warrantyStatusBreakdowns
        self.maintenanceHealthBreakdowns = maintenanceHealthBreakdowns
        self.documentReferences = documentReferences
    }
}

/// 【职责说明】：全屋家庭保险估值与 TCO 汇总引擎抽象协议，支持多口径估值（取得成本/当前残值/重置成本/建议投保额）、多币种折算与四维聚合。
/// 【设计模式】：领域服务契约 (Domain Service Interface)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与接口隔离原则(ISP)。
public protocol IHouseholdValuationEngine: Sendable {
    /// 【业务意图】：使用默认结算币种（CNY）与推荐重置投保档位计算全屋估值报告（兼容第 6 步签名）。
    /// 【边界条件】：默认排除已归档资产（`includeArchived == false`）。
    /// 【副作用说明】：纯计算聚合，无任何持久化副作用。
    func buildReport(
        rooms: [RoomEntity],
        assets: [AssetEntity],
        maintenanceTasks: [MaintenanceTaskEntity],
        maintenanceLogs: [MaintenanceLogEntity],
        warranties: [WarrantyRecordEntity],
        documents: [DocumentRecordEntity],
        includeArchived: Bool,
        asOf valuationDate: Date
    ) -> HouseholdInsuranceValuationReport

    /// 【业务意图】：指定基准结算币种与投保保障档位计算全屋多口径估值与四维聚合报告。
    /// 【边界条件】：支持多币种混合折算、零价/赠品识别及保修/维保健康度多维归类。
    /// 【副作用说明】：纯计算聚合，无任何持久化副作用。
    func buildReport(
        rooms: [RoomEntity],
        assets: [AssetEntity],
        maintenanceTasks: [MaintenanceTaskEntity],
        maintenanceLogs: [MaintenanceLogEntity],
        warranties: [WarrantyRecordEntity],
        documents: [DocumentRecordEntity],
        includeArchived: Bool,
        baseCurrencyCode: String,
        insuranceTier: InsuranceCoverageTier,
        asOf valuationDate: Date
    ) -> HouseholdInsuranceValuationReport
}

public extension IHouseholdValuationEngine {
    /// 默认转发至完整签名（CNY + 推荐重置档）。
    func buildReport(
        rooms: [RoomEntity],
        assets: [AssetEntity],
        maintenanceTasks: [MaintenanceTaskEntity],
        maintenanceLogs: [MaintenanceLogEntity],
        warranties: [WarrantyRecordEntity],
        documents: [DocumentRecordEntity],
        includeArchived: Bool,
        asOf valuationDate: Date
    ) -> HouseholdInsuranceValuationReport {
        buildReport(
            rooms: rooms,
            assets: assets,
            maintenanceTasks: maintenanceTasks,
            maintenanceLogs: maintenanceLogs,
            warranties: warranties,
            documents: documents,
            includeArchived: includeArchived,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            asOf: valuationDate
        )
    }
}

/// 【职责说明】：资产估值与保险 TCO 汇总领域引擎，消费 `AssetValuationSummaryService`、多币种折算策略、重置成本策略与保险估值策略，输出完整的多口径报告与四维分析。
/// 【设计模式】：领域服务模式 (Domain Service) + 策略组合 (Strategy Composition) + 聚合器 (Aggregator)。
/// 【设计原则】：遵循单一职责原则(SRP)、开闭原则(OCP)、依赖倒置原则(DIP)与迪米特法则(LoD)，严禁直连 SwiftData `@Model`。
public struct HouseholdValuationEngine: IHouseholdValuationEngine {
    private let valuationSummaryService: AssetValuationSummaryService
    private let warrantyEvaluationStrategy: any IWarrantyEvaluationStrategy
    private let currencyStrategy: any ICurrencyNormalizationStrategy
    private let replacementCostStrategy: any IReplacementCostStrategy
    private let insuranceStrategy: any IInsuranceValuationStrategy

    /// 【业务意图】：注入折旧估值服务、保修评估策略与多口径估值策略构造完整估值报告引擎。
    /// 【边界条件】：新策略参数均提供默认工业实现，兼容既有两参构造调用。
    /// 【副作用说明】：无副作用。
    public init(
        valuationSummaryService: AssetValuationSummaryService,
        warrantyEvaluationStrategy: any IWarrantyEvaluationStrategy,
        currencyStrategy: any ICurrencyNormalizationStrategy = StaticCurrencyNormalizationStrategy(),
        replacementCostStrategy: any IReplacementCostStrategy = CategoryInflationReplacementStrategy(),
        insuranceStrategy: any IInsuranceValuationStrategy = StandardInsuranceValuationStrategy()
    ) {
        self.valuationSummaryService = valuationSummaryService
        self.warrantyEvaluationStrategy = warrantyEvaluationStrategy
        self.currencyStrategy = currencyStrategy
        self.replacementCostStrategy = replacementCostStrategy
        self.insuranceStrategy = insuranceStrategy
    }

    /// 【业务意图】：使用默认人民币（CNY）与推荐重置投保档位构建全屋估值报告。
    /// 【边界条件】：见完整签名说明。
    /// 【副作用说明】：纯计算无副作用。
    public func buildReport(
        rooms: [RoomEntity],
        assets: [AssetEntity],
        maintenanceTasks: [MaintenanceTaskEntity],
        maintenanceLogs: [MaintenanceLogEntity],
        warranties: [WarrantyRecordEntity],
        documents: [DocumentRecordEntity],
        includeArchived: Bool = false,
        asOf valuationDate: Date
    ) -> HouseholdInsuranceValuationReport {
        buildReport(
            rooms: rooms,
            assets: assets,
            maintenanceTasks: maintenanceTasks,
            maintenanceLogs: maintenanceLogs,
            warranties: warranties,
            documents: documents,
            includeArchived: includeArchived,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            asOf: valuationDate
        )
    }

    /// 【业务意图】：计算全屋多口径估值（取得成本 / 当前残值 / 重置成本 / 建议投保额 / 全生命周期 TCO）与四维聚合分布。
    /// 【边界条件】：
    /// 1. 零价（`minorUnits == 0`）或未填购入价的赠品资产计入件数与 `zeroPricedAssetCount`，不产生负残值；
    /// 2. 跨币种资产统一折算至 `baseCurrencyCode`，未识别币种按 `1:1` 回退并登记至 `unsupportedCurrencyCodes`；
    /// 3. 保修状态按资产去重取最高有效保障等级，维保健康度按非暂停关联任务判定。
    /// 【副作用说明】：纯计算聚合，无任何持久化副作用。
    public func buildReport(
        rooms: [RoomEntity],
        assets: [AssetEntity],
        maintenanceTasks: [MaintenanceTaskEntity],
        maintenanceLogs: [MaintenanceLogEntity],
        warranties: [WarrantyRecordEntity],
        documents: [DocumentRecordEntity],
        includeArchived: Bool = false,
        baseCurrencyCode: String = "CNY",
        insuranceTier: InsuranceCoverageTier = .recommendedReplacement,
        asOf valuationDate: Date
    ) -> HouseholdInsuranceValuationReport {
        let normalizedBaseCurrency = baseCurrencyCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let baseCurrency = normalizedBaseCurrency.isEmpty ? "CNY" : normalizedBaseCurrency

        let roomMap = Dictionary(uniqueKeysWithValues: rooms.map { ($0.id, $0) })
        let assetNameMap = Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0.name) })

        let taskAssetMap: [UUID: UUID] = maintenanceTasks.reduce(into: [:]) { dict, task in
            if let assetID = task.assetID {
                dict[task.id] = assetID
            }
        }

        // 1. 聚合维保花费（折算为基准币种）与按资产分组维保任务
        var maintenanceSpendByAsset: [UUID: Int64] = [:]
        var unsupportedCurrencies = Set<String>()
        for log in maintenanceLogs {
            guard let assetID = taskAssetMap[log.taskID],
                  let cost = log.cost, cost.minorUnits > 0 else { continue }
            let conversion = currencyStrategy.convert(cost, to: baseCurrency)
            if !conversion.isRecognized {
                unsupportedCurrencies.insert(cost.currencyCode.uppercased())
            }
            maintenanceSpendByAsset[assetID, default: 0] += conversion.converted.minorUnits
        }

        let tasksByAsset = Dictionary(grouping: maintenanceTasks.filter { $0.assetID != nil }) { $0.assetID! }

        // 2. 聚合保修售后自付费用与每件资产的最高保障状态
        var repairSpendByAsset: [UUID: Int64] = [:]
        var highestWarrantyStateByAsset: [UUID: WarrantyCoverageState] = [:]
        for warranty in warranties {
            for claim in warranty.claims {
                guard let claimCost = claim.cost, claimCost.minorUnits > 0 else { continue }
                let conversion = currencyStrategy.convert(claimCost, to: baseCurrency)
                if !conversion.isRecognized {
                    unsupportedCurrencies.insert(claimCost.currencyCode.uppercased())
                }
                repairSpendByAsset[warranty.assetID, default: 0] += conversion.converted.minorUnits
            }

            let eval = warrantyEvaluationStrategy.evaluate(record: warranty, asOf: valuationDate)
            let existing = highestWarrantyStateByAsset[warranty.assetID]
            if existing == nil || Self.warrantyPriority(eval.coverageState) > Self.warrantyPriority(existing!) {
                highestWarrantyStateByAsset[warranty.assetID] = eval.coverageState
            }
        }

        // 3. 构建标准化凭证引用目录与每件资产关联文档索引
        let sortedDocs = documents.sorted { lhs, rhs in
            if lhs.archivedDate != rhs.archivedDate {
                return lhs.archivedDate > rhs.archivedDate
            }
            return lhs.id.uuidString < rhs.id.uuidString
        }
        var docRefs: [ValuationDocumentReference] = []
        var docRefsByAsset: [UUID: [ValuationDocumentReference]] = [:]

        for (index, doc) in sortedDocs.enumerated() {
            let code = String(format: "DOC-%02d", index + 1)
            let assetName = doc.linkedAssetID.flatMap { assetNameMap[$0] } ?? "全屋公共档案"
            let checksumPrefix = doc.checksumSHA256.map { String($0.prefix(12)) } ?? ""
            let ref = ValuationDocumentReference(
                documentID: doc.id,
                referenceCode: code,
                title: doc.title,
                documentType: doc.documentType,
                effectiveCategoryName: doc.effectiveCategoryName,
                archivedDate: doc.archivedDate,
                linkedAssetID: doc.linkedAssetID,
                linkedAssetName: assetName,
                pageCount: doc.pageCount,
                fileSizeBytes: doc.fileSizeBytes,
                checksumPrefix: checksumPrefix
            )
            docRefs.append(ref)
            if let linkedAssetID = doc.linkedAssetID {
                docRefsByAsset[linkedAssetID, default: []].append(ref)
            }
        }

        // 4. 遍历目标资产集合计算多口径与四维桶
        let archivedCount = assets.filter(\.isArchived).count
        let scopedAssets = includeArchived ? assets : assets.filter { !$0.isArchived }

        var totalOrigMinor: Int64 = 0
        var totalResMinor: Int64 = 0
        var totalDepMinor: Int64 = 0
        var totalMaintMinor: Int64 = 0
        var totalRepairMinor: Int64 = 0
        var totalTCOMinor: Int64 = 0
        var totalOutlayMinor: Int64 = 0
        var totalReplacementMinor: Int64 = 0
        var totalRecommendedInsuredMinor: Int64 = 0
        var insuredCoveredMinor: Int64 = 0
        var zeroPricedCount = 0

        struct RoomBucket {
            var name: String
            var count: Int = 0
            var orig: Int64 = 0
            var res: Int64 = 0
            var dep: Int64 = 0
            var maint: Int64 = 0
            var repair: Int64 = 0
            var tco: Int64 = 0
            var replacement: Int64 = 0
            var insured: Int64 = 0
        }

        struct CategoryBucket {
            var count: Int = 0
            var orig: Int64 = 0
            var res: Int64 = 0
            var replacement: Int64 = 0
            var insured: Int64 = 0
            var dep: Int64 = 0
            var tco: Int64 = 0
        }

        struct RiskBucket {
            var count: Int = 0
            var orig: Int64 = 0
            var res: Int64 = 0
            var replacement: Int64 = 0
            var insured: Int64 = 0
        }

        struct CurrencyBucket {
            var count: Int = 0
            var sourceMinor: Int64 = 0
            var normalizedMinor: Int64 = 0
            var rate: Double
            var isRecognized: Bool
        }

        var roomBuckets: [UUID?: RoomBucket] = [:]
        var categoryBuckets: [AssetCategory: CategoryBucket] = [:]
        var warrantyBuckets: [WarrantyCoverageState: RiskBucket] = [:]
        var maintenanceBuckets: [AssetMaintenanceHealthTier: RiskBucket] = [:]
        var currencyBuckets: [String: CurrencyBucket] = [:]

        var assetItems: [AssetTCOValuationItem] = []

        for asset in scopedAssets {
            let sourcePrice = asset.purchasePrice
            let sourceCurrency = (sourcePrice?.currencyCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()).flatMap {
                $0.isEmpty ? nil : $0
            } ?? baseCurrency
            let isZeroOrGift = (sourcePrice?.minorUnits ?? 0) <= 0
            if isZeroOrGift {
                zeroPricedCount += 1
            }

            let normalizedOriginal: MonetaryAmount
            let normalizedResidual: MonetaryAmount
            let appliedRate: Double
            let isRecognizedCurrency: Bool

            if let sourcePrice, sourcePrice.minorUnits > 0 {
                let rawResidual = valuationSummaryService.estimateResidualValue(for: asset, asOf: valuationDate) ?? sourcePrice
                let origConv = currencyStrategy.convert(sourcePrice, to: baseCurrency)
                let resConv = currencyStrategy.convert(rawResidual, to: baseCurrency)
                normalizedOriginal = MonetaryAmount(minorUnits: max(0, origConv.converted.minorUnits), currencyCode: baseCurrency)
                // 折算后保护残值不超过折算原值
                let clampedResidualMinor = min(normalizedOriginal.minorUnits, max(0, resConv.converted.minorUnits))
                normalizedResidual = MonetaryAmount(minorUnits: clampedResidualMinor, currencyCode: baseCurrency)
                appliedRate = origConv.appliedRate
                isRecognizedCurrency = origConv.isRecognized
                if !origConv.isRecognized {
                    unsupportedCurrencies.insert(sourceCurrency)
                }
            } else {
                normalizedOriginal = MonetaryAmount(minorUnits: 0, currencyCode: baseCurrency)
                normalizedResidual = MonetaryAmount(minorUnits: 0, currencyCode: baseCurrency)
                let rateTuple = currencyStrategy.rate(from: sourceCurrency, to: baseCurrency)
                appliedRate = rateTuple.rate
                isRecognizedCurrency = rateTuple.isRecognized
            }

            let depMinor = max(0, normalizedOriginal.minorUnits - normalizedResidual.minorUnits)
            let maintMinor = maintenanceSpendByAsset[asset.id] ?? 0
            let repairMinor = repairSpendByAsset[asset.id] ?? 0
            let tcoMinor = depMinor + maintMinor + repairMinor
            let outlayMinor = normalizedOriginal.minorUnits + maintMinor + repairMinor

            let replacement = replacementCostStrategy.estimateReplacementCost(
                for: asset,
                normalizedOriginal: normalizedOriginal,
                asOf: valuationDate
            )
            let recommendedInsured = insuranceStrategy.recommendInsuredValue(
                for: asset,
                residual: normalizedResidual,
                replacement: replacement,
                tier: insuranceTier
            )

            let roomName: String = {
                guard let roomID = asset.roomID, let room = roomMap[roomID] else { return "待分配空间" }
                return room.floorLabel.isEmpty ? room.name : "\(room.floorLabel) · \(room.name)"
            }()

            let warrantyState = highestWarrantyStateByAsset[asset.id] ?? .noWarranty
            let isCovered = warrantyState == .active || warrantyState == .extended || warrantyState == .expiringSoon
            if isCovered {
                insuredCoveredMinor += normalizedOriginal.minorUnits
            }

            let maintenanceHealth = Self.evaluateMaintenanceHealth(
                tasks: tasksByAsset[asset.id] ?? [],
                asOf: valuationDate
            )

            let linkedRefs = docRefsByAsset[asset.id] ?? []
            let linkedTitles = linkedRefs.map { "[\($0.referenceCode)] \($0.title)" }
            let linkedIDs = linkedRefs.map(\.documentID)

            totalOrigMinor += normalizedOriginal.minorUnits
            totalResMinor += normalizedResidual.minorUnits
            totalDepMinor += depMinor
            totalMaintMinor += maintMinor
            totalRepairMinor += repairMinor
            totalTCOMinor += tcoMinor
            totalOutlayMinor += outlayMinor
            totalReplacementMinor += replacement.minorUnits
            totalRecommendedInsuredMinor += recommendedInsured.minorUnits

            var rb = roomBuckets[asset.roomID] ?? RoomBucket(name: roomName)
            rb.count += 1
            rb.orig += normalizedOriginal.minorUnits
            rb.res += normalizedResidual.minorUnits
            rb.dep += depMinor
            rb.maint += maintMinor
            rb.repair += repairMinor
            rb.tco += tcoMinor
            rb.replacement += replacement.minorUnits
            rb.insured += recommendedInsured.minorUnits
            roomBuckets[asset.roomID] = rb

            var cb = categoryBuckets[asset.category] ?? CategoryBucket()
            cb.count += 1
            cb.orig += normalizedOriginal.minorUnits
            cb.res += normalizedResidual.minorUnits
            cb.replacement += replacement.minorUnits
            cb.insured += recommendedInsured.minorUnits
            cb.dep += depMinor
            cb.tco += tcoMinor
            categoryBuckets[asset.category] = cb

            var wb = warrantyBuckets[warrantyState] ?? RiskBucket()
            wb.count += 1
            wb.orig += normalizedOriginal.minorUnits
            wb.res += normalizedResidual.minorUnits
            wb.replacement += replacement.minorUnits
            wb.insured += recommendedInsured.minorUnits
            warrantyBuckets[warrantyState] = wb

            var mb = maintenanceBuckets[maintenanceHealth] ?? RiskBucket()
            mb.count += 1
            mb.orig += normalizedOriginal.minorUnits
            mb.res += normalizedResidual.minorUnits
            mb.replacement += replacement.minorUnits
            mb.insured += recommendedInsured.minorUnits
            maintenanceBuckets[maintenanceHealth] = mb

            if let sourcePrice, sourcePrice.minorUnits > 0 {
                var curB = currencyBuckets[sourceCurrency] ?? CurrencyBucket(
                    rate: appliedRate,
                    isRecognized: isRecognizedCurrency
                )
                curB.count += 1
                curB.sourceMinor += sourcePrice.minorUnits
                curB.normalizedMinor += normalizedOriginal.minorUnits
                currencyBuckets[sourceCurrency] = curB
            }

            assetItems.append(
                AssetTCOValuationItem(
                    asset: asset,
                    roomName: roomName,
                    roomID: asset.roomID,
                    purchasePrice: normalizedOriginal,
                    residualValue: normalizedResidual,
                    accumulatedDepreciation: MonetaryAmount(minorUnits: depMinor, currencyCode: baseCurrency),
                    maintenanceSpend: MonetaryAmount(minorUnits: maintMinor, currencyCode: baseCurrency),
                    repairSpend: MonetaryAmount(minorUnits: repairMinor, currencyCode: baseCurrency),
                    totalTCO: MonetaryAmount(minorUnits: tcoMinor, currencyCode: baseCurrency),
                    totalCashOutlay: MonetaryAmount(minorUnits: outlayMinor, currencyCode: baseCurrency),
                    attachedDocumentCount: linkedRefs.count,
                    isUnderActiveWarranty: isCovered,
                    replacementCost: replacement,
                    recommendedInsuredValue: recommendedInsured,
                    warrantyCoverageState: warrantyState,
                    maintenanceHealthTier: maintenanceHealth,
                    linkedDocumentTitles: linkedTitles,
                    linkedDocumentIDs: linkedIDs,
                    originalCurrencyCode: sourceCurrency,
                    originalPurchaseAmount: sourcePrice,
                    isZeroPricedOrGift: isZeroOrGift
                )
            )
        }

        let sortedAssets = assetItems.sorted { lhs, rhs in
            if lhs.residualValue.minorUnits != rhs.residualValue.minorUnits {
                return lhs.residualValue.minorUnits > rhs.residualValue.minorUnits
            }
            return lhs.asset.name < rhs.asset.name
        }

        let roomBreakdowns = roomBuckets.map { roomID, b in
            let ratio = b.orig > 0 ? Double(b.res) / Double(b.orig) : 0.0
            return RoomTCOValuationBreakdown(
                roomID: roomID,
                roomName: b.name,
                assetCount: b.count,
                originalTotal: MonetaryAmount(minorUnits: b.orig, currencyCode: baseCurrency),
                residualTotal: MonetaryAmount(minorUnits: b.res, currencyCode: baseCurrency),
                depreciatedTotal: MonetaryAmount(minorUnits: b.dep, currencyCode: baseCurrency),
                maintenanceSpendTotal: MonetaryAmount(minorUnits: b.maint, currencyCode: baseCurrency),
                repairSpendTotal: MonetaryAmount(minorUnits: b.repair, currencyCode: baseCurrency),
                totalTCO: MonetaryAmount(minorUnits: b.tco, currencyCode: baseCurrency),
                retentionRatio: ratio,
                replacementTotal: MonetaryAmount(minorUnits: b.replacement, currencyCode: baseCurrency),
                recommendedInsuredTotal: MonetaryAmount(minorUnits: b.insured, currencyCode: baseCurrency)
            )
        }
        .sorted { $0.residualTotal.minorUnits > $1.residualTotal.minorUnits }

        let categoryBreakdowns = categoryBuckets.map { category, b in
            let ratio = b.orig > 0 ? Double(b.res) / Double(b.orig) : 0.0
            return CategoryValuationBreakdownItem(
                category: category,
                assetCount: b.count,
                originalTotal: MonetaryAmount(minorUnits: b.orig, currencyCode: baseCurrency),
                residualTotal: MonetaryAmount(minorUnits: b.res, currencyCode: baseCurrency),
                replacementTotal: MonetaryAmount(minorUnits: b.replacement, currencyCode: baseCurrency),
                recommendedInsuredTotal: MonetaryAmount(minorUnits: b.insured, currencyCode: baseCurrency),
                depreciatedTotal: MonetaryAmount(minorUnits: b.dep, currencyCode: baseCurrency),
                totalTCO: MonetaryAmount(minorUnits: b.tco, currencyCode: baseCurrency),
                retentionRatio: ratio
            )
        }
        .sorted { $0.recommendedInsuredTotal.minorUnits > $1.recommendedInsuredTotal.minorUnits }

        let warrantyBreakdowns = warrantyBuckets.map { state, b in
            WarrantyStatusValuationBreakdown(
                state: state,
                assetCount: b.count,
                originalTotal: MonetaryAmount(minorUnits: b.orig, currencyCode: baseCurrency),
                residualTotal: MonetaryAmount(minorUnits: b.res, currencyCode: baseCurrency),
                replacementTotal: MonetaryAmount(minorUnits: b.replacement, currencyCode: baseCurrency),
                recommendedInsuredTotal: MonetaryAmount(minorUnits: b.insured, currencyCode: baseCurrency)
            )
        }
        .sorted { Self.warrantyPriority($0.state) > Self.warrantyPriority($1.state) }

        let maintenanceBreakdowns = maintenanceBuckets.map { tier, b in
            MaintenanceHealthValuationBreakdown(
                tier: tier,
                assetCount: b.count,
                originalTotal: MonetaryAmount(minorUnits: b.orig, currencyCode: baseCurrency),
                residualTotal: MonetaryAmount(minorUnits: b.res, currencyCode: baseCurrency),
                replacementTotal: MonetaryAmount(minorUnits: b.replacement, currencyCode: baseCurrency),
                recommendedInsuredTotal: MonetaryAmount(minorUnits: b.insured, currencyCode: baseCurrency)
            )
        }
        .sorted { $0.tier.sortPriority < $1.tier.sortPriority }

        let currencyBreakdowns = currencyBuckets.map { code, b in
            CurrencyValuationBreakdown(
                currencyCode: code,
                assetCount: b.count,
                originalTotalInSourceCurrency: MonetaryAmount(minorUnits: b.sourceMinor, currencyCode: code),
                normalizedOriginalTotal: MonetaryAmount(minorUnits: b.normalizedMinor, currencyCode: baseCurrency),
                appliedRate: b.rate,
                isRecognizedCurrency: b.isRecognized
            )
        }
        .sorted { $0.normalizedOriginalTotal.minorUnits > $1.normalizedOriginalTotal.minorUnits }

        let overallRetention = totalOrigMinor > 0 ? Double(totalResMinor) / Double(totalOrigMinor) : 0.0

        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyyMMdd"
        let reportCode = "VAL-\(formatter.string(from: valuationDate))"

        return HouseholdInsuranceValuationReport(
            reportCode: reportCode,
            valuationDate: valuationDate,
            includedAssetCount: scopedAssets.count,
            excludedArchivedCount: includeArchived ? 0 : archivedCount,
            roomCount: roomBreakdowns.count,
            totalOriginalValue: MonetaryAmount(minorUnits: totalOrigMinor, currencyCode: baseCurrency),
            totalResidualValue: MonetaryAmount(minorUnits: totalResMinor, currencyCode: baseCurrency),
            totalAccumulatedDepreciation: MonetaryAmount(minorUnits: totalDepMinor, currencyCode: baseCurrency),
            totalMaintenanceSpend: MonetaryAmount(minorUnits: totalMaintMinor, currencyCode: baseCurrency),
            totalRepairSpend: MonetaryAmount(minorUnits: totalRepairMinor, currencyCode: baseCurrency),
            totalTCO: MonetaryAmount(minorUnits: totalTCOMinor, currencyCode: baseCurrency),
            totalCashOutlay: MonetaryAmount(minorUnits: totalOutlayMinor, currencyCode: baseCurrency),
            insuredCoveredValue: MonetaryAmount(minorUnits: insuredCoveredMinor, currencyCode: baseCurrency),
            retentionRatio: overallRetention,
            roomBreakdowns: roomBreakdowns,
            assetItems: sortedAssets,
            baseCurrencyCode: baseCurrency,
            insuranceTier: insuranceTier,
            totalReplacementCost: MonetaryAmount(minorUnits: totalReplacementMinor, currencyCode: baseCurrency),
            recommendedInsuredTotal: MonetaryAmount(minorUnits: totalRecommendedInsuredMinor, currencyCode: baseCurrency),
            zeroPricedAssetCount: zeroPricedCount,
            unsupportedCurrencyCodes: unsupportedCurrencies.sorted(),
            currencyBreakdowns: currencyBreakdowns,
            categoryBreakdowns: categoryBreakdowns,
            warrantyStatusBreakdowns: warrantyBreakdowns,
            maintenanceHealthBreakdowns: maintenanceBreakdowns,
            documentReferences: docRefs
        )
    }

    // MARK: - 状态优先级与维保健康度判定辅助

    private static func warrantyPriority(_ state: WarrantyCoverageState) -> Int {
        switch state {
        case .extended: return 5
        case .active: return 4
        case .expiringSoon: return 3
        case .expired: return 2
        case .noWarranty: return 1
        }
    }

    private static func evaluateMaintenanceHealth(
        tasks: [MaintenanceTaskEntity],
        asOf referenceDate: Date,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> AssetMaintenanceHealthTier {
        let activeTasks = tasks.filter { $0.state != .paused }
        guard !activeTasks.isEmpty else {
            return .unscheduled
        }
        let refDay = calendar.startOfDay(for: referenceDate)

        for task in activeTasks {
            if task.state == .overdue {
                return .overdue
            }
            if let dueDate = task.nextDueDate, task.state != .completed {
                let dueDay = calendar.startOfDay(for: dueDate)
                if dueDay < refDay {
                    return .overdue
                }
            }
        }

        for task in activeTasks {
            if task.state == .dueSoon {
                return .attention
            }
            if let dueDate = task.nextDueDate, task.state != .completed {
                let dueDay = calendar.startOfDay(for: dueDate)
                let diffDays = calendar.dateComponents([.day], from: refDay, to: dueDay).day ?? 0
                if diffDays <= max(0, task.reminderLeadDays) {
                    return .attention
                }
            }
        }

        return .healthy
    }
}
