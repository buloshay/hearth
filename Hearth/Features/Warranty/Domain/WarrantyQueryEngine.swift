import Foundation

/// 【职责说明】：保修总览分组方式枚举，支持按五态状态、资产品类或到期日时间序浏览。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum WarrantyBrowseGrouping: String, CaseIterable, Sendable {
    /// 按保障状态分桶（临期/延保/在保/已过期/无保修）。
    case byStatus
    /// 按资产主品类分组浏览。
    case byCategory
    /// 按到期日统一清单排序浏览。
    case byExpiration

    /// 分组标题。
    public var title: String {
        switch self {
        case .byStatus: return "按状态"
        case .byCategory: return "按品类"
        case .byExpiration: return "到期清单"
        }
    }
}

/// 【职责说明】：保修列表排序方式枚举。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum WarrantySortOption: String, CaseIterable, Sendable {
    /// 按到期日由近到远（最快到期优先）。
    case expirationAscending
    /// 按到期日由远到近（保障余量充裕优先）。
    case expirationDescending
    /// 按关联资产保障价值从高到低。
    case coveredValueDescending

    /// 排序显示标签。
    public var title: String {
        switch self {
        case .expirationAscending: return "到期日由近到远"
        case .expirationDescending: return "到期日由远到近"
        case .coveredValueDescending: return "保障价值最高"
        }
    }

    /// 简短技术码。
    public var shortCode: String {
        switch self {
        case .expirationAscending: return "DUE↑"
        case .expirationDescending: return "DUE↓"
        case .coveredValueDescending: return "VAL↓"
        }
    }
}

/// 【职责说明】：保修总览筛选条件值对象，支持关键字、五态状态、保障类型、资产品类与关联资产多维组合过滤。
/// 【设计模式】：规格/筛选条件对象 (Filter Specification)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyFilterCriteria: Equatable, Sendable {
    /// 搜索关键字（匹配资产名、承保方、保单号、订单号、渠道、序列号、条款与报修/维修商/零件记录）。
    public var searchText: String
    /// 保障状态筛选（`nil` 表示全部状态）。
    public var state: WarrantyCoverageState?
    /// 保障类型筛选（`nil` 表示全部类型）。
    public var coverageType: WarrantyCoverageType?
    /// 资产品类筛选（`nil` 表示全部品类）。
    public var assetCategory: AssetCategory?
    /// 指定资产过滤（`nil` 表示全屋资产）。
    public var assetID: UUID?

    /// 【业务意图】：构造保修筛选条件。
    /// 【边界条件】：默认无任何过滤限制。
    /// 【副作用说明】：无副作用。
    public init(
        searchText: String = "",
        state: WarrantyCoverageState? = nil,
        coverageType: WarrantyCoverageType? = nil,
        assetCategory: AssetCategory? = nil,
        assetID: UUID? = nil
    ) {
        self.searchText = searchText
        self.state = state
        self.coverageType = coverageType
        self.assetCategory = assetCategory
        self.assetID = assetID
    }

    /// 是否存在激活中的筛选条件。
    public var hasActiveFilters: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || state != nil
            || coverageType != nil
            || assetCategory != nil
            || assetID != nil
    }
}

/// 【职责说明】：带实时评估快照的保修列表投影条目，聚合资产名称、品类、购置价值与空间位置供总览与详情展示。
/// 【设计模式】：只读视图投影 (Read-Model Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyEvaluatedItem: Identifiable, Hashable, Sendable {
    /// 保修记录领域实体。
    public let record: WarrantyRecordEntity
    /// 实时保修评估结果（含到期日、剩余天数与五态状态）。
    public let evaluation: WarrantyEvaluationResult
    /// 关联资产名称。
    public let assetName: String
    /// 关联房间名称（可选）。
    public let roomName: String?
    /// 关联资产主品类。
    public let assetCategory: AssetCategory
    /// 关联资产购入价值（用于保障总额汇总与排序）。
    public let assetValue: MonetaryAmount

    /// 唯一标识。
    public var id: UUID { record.id }

    /// 【业务意图】：构造已评估保修展示条目（新增字段带默认值保持兼容）。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        record: WarrantyRecordEntity,
        evaluation: WarrantyEvaluationResult,
        assetName: String,
        roomName: String?,
        assetCategory: AssetCategory = .other,
        assetValue: MonetaryAmount = MonetaryAmount(minorUnits: 0)
    ) {
        self.record = record
        self.evaluation = evaluation
        self.assetName = assetName
        self.roomName = roomName
        self.assetCategory = assetCategory
        self.assetValue = assetValue
    }
}

/// 【职责说明】：尚未登记保修单或无保修保障的在役资产条目，供「无保修」状态视图展示并支持一键补登。
/// 【设计模式】：只读投影 DTO (Read-Model Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct UninsuredAssetItem: Identifiable, Hashable, Sendable {
    /// 资产实体。
    public let asset: AssetEntity
    /// 所属房间名称（可选）。
    public let roomName: String?
    /// 资产购入价值（缺省 0 元）。
    public let assetValue: MonetaryAmount

    public var id: UUID { asset.id }

    /// 【业务意图】：构造无保修资产条目。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(asset: AssetEntity, roomName: String?, assetValue: MonetaryAmount) {
        self.asset = asset
        self.roomName = roomName
        self.assetValue = assetValue
    }
}

/// 【职责说明】：按资产品类聚合的保修组，展示组内保修条目、临期数量与保障资产总价值。
/// 【设计模式】：分组投影 DTO (Grouped Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyCategoryGroup: Identifiable, Equatable, Sendable {
    /// 资产主品类。
    public let category: AssetCategory
    /// 组内已评估保修列表。
    public let items: [WarrantyEvaluatedItem]
    /// 组内临期预警件数。
    public let expiringSoonCount: Int
    /// 组内有效保障资产总价值（按资产去重）。
    public let coveredValue: MonetaryAmount

    public var id: String { category.rawValue }

    /// 【业务意图】：构造按品类分组投影。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        category: AssetCategory,
        items: [WarrantyEvaluatedItem],
        expiringSoonCount: Int,
        coveredValue: MonetaryAmount
    ) {
        self.category = category
        self.items = items
        self.expiringSoonCount = expiringSoonCount
        self.coveredValue = coveredValue
    }
}

/// 【职责说明】：保修总览五态分组分桶结果（临期 / 延保中 / 在保中 / 已过期 / 无保修）。
/// 【设计模式】：分组投影 DTO (Grouped Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyStatusBuckets: Equatable, Sendable {
    /// 临期预警分组（按剩余天数升序）。
    public let expiringSoon: [WarrantyEvaluatedItem]
    /// 延保生效中分组。
    public let extended: [WarrantyEvaluatedItem]
    /// 常规原厂/核心部件在保分组。
    public let active: [WarrantyEvaluatedItem]
    /// 已过期归档分组（按刚过保优先排序）。
    public let expired: [WarrantyEvaluatedItem]
    /// 明确登记为 0 个月（无保修）的保修单列表。
    public let noWarranty: [WarrantyEvaluatedItem]

    /// 【业务意图】：构造五态保修状态分桶集合。
    /// 【边界条件】：各分组集合互不相交。
    /// 【副作用说明】：无副作用。
    public init(
        expiringSoon: [WarrantyEvaluatedItem],
        extended: [WarrantyEvaluatedItem],
        active: [WarrantyEvaluatedItem],
        expired: [WarrantyEvaluatedItem],
        noWarranty: [WarrantyEvaluatedItem] = []
    ) {
        self.expiringSoon = expiringSoon
        self.extended = extended
        self.active = active
        self.expired = expired
        self.noWarranty = noWarranty
    }

    /// 仍在有效保障期内的保修记录总数（含在保、延保与临期）。
    public var totalCoveredCount: Int {
        expiringSoon.count + extended.count + active.count
    }
}

/// 【职责说明】：全家庭保修健康度与总保障价值汇总指标，驱动保修总览、资产 Tab 入口与总览仪表盘。
/// 【设计模式】：指标汇总值对象 (Summary Metrics DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyMetricsSummary: Equatable, Sendable {
    /// 全屋登记保修单总数。
    public let totalCount: Int
    /// 当前仍在有效保障内的保修单数（在保 + 延保 + 临期）。
    public let coveredCount: Int
    /// 常规在保数量。
    public let activeCount: Int
    /// 30 天内临期预警数量。
    public let expiringSoonCount: Int
    /// 延保保障数量。
    public let extendedCount: Int
    /// 已过期数量。
    public let expiredCount: Int
    /// 无保修物品及 0 月档案总数。
    public let noWarrantyCount: Int
    /// 处于有效保障期内的家庭资产总保障价值（按资产去重，人民币分精度）。
    public let totalCoveredValue: MonetaryAmount
    /// 处于临期状态待续保/检修的资产总价值。
    public let expiringSoonValue: MonetaryAmount
    /// 累计历史售后报修工单总次数。
    public let totalClaimsCount: Int
    /// 存在进行中工单的保修档案数量。
    public let activeClaimCount: Int
    /// 累计售后自付维修费用总额（计入资产持有成本）。
    public let totalClaimSpend: MonetaryAmount
    /// 有效在保率（`0.0...1.0`）。
    public let coverageRatio: Double
    /// 全家庭保修健康度综合评分（`0.0...1.0`，综合在保覆盖率、临期占比与无保修缺失）。
    public let healthScore: Double

    /// 【业务意图】：构造保修汇总指标值对象（新增字段带默认值以兼容已有断言）。
    /// 【边界条件】：比例字段钳位在 `0.0...1.0`。
    /// 【副作用说明】：无副作用。
    public init(
        totalCount: Int,
        coveredCount: Int,
        activeCount: Int = 0,
        expiringSoonCount: Int,
        extendedCount: Int,
        expiredCount: Int,
        noWarrantyCount: Int = 0,
        totalCoveredValue: MonetaryAmount = MonetaryAmount(minorUnits: 0),
        expiringSoonValue: MonetaryAmount = MonetaryAmount(minorUnits: 0),
        activeClaimCount: Int = 0,
        totalClaimsCount: Int,
        totalClaimSpend: MonetaryAmount,
        coverageRatio: Double,
        healthScore: Double = 1.0
    ) {
        self.totalCount = totalCount
        self.coveredCount = coveredCount
        self.activeCount = activeCount
        self.expiringSoonCount = expiringSoonCount
        self.extendedCount = extendedCount
        self.expiredCount = expiredCount
        self.noWarrantyCount = noWarrantyCount
        self.totalCoveredValue = totalCoveredValue
        self.expiringSoonValue = expiringSoonValue
        self.activeClaimCount = activeClaimCount
        self.totalClaimsCount = totalClaimsCount
        self.totalClaimSpend = totalClaimSpend
        self.coverageRatio = min(max(0.0, coverageRatio), 1.0)
        self.healthScore = min(max(0.0, healthScore), 1.0)
    }
}

/// 【职责说明】：纯内存保修筛选、排序、按品类/五态分组与健康度总览投影引擎，消费 `IWarrantyEvaluationStrategy` 实现跨视图一致展示。
/// 【设计模式】：无状态查询投影引擎 (Stateless Query Engine)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct WarrantyQueryEngine: Sendable {
    private let evaluationStrategy: any IWarrantyEvaluationStrategy

    /// 【业务意图】：注入保修评估策略构造查询引擎。
    /// 【边界条件】：默认使用标准 30 天临期评估策略。
    /// 【副作用说明】：无副作用。
    public init(evaluationStrategy: any IWarrantyEvaluationStrategy = StandardWarrantyEvaluationStrategy()) {
        self.evaluationStrategy = evaluationStrategy
    }

    /// 【业务意图】：将原始保修列表投影为带实时评估与资产/空间/品类/价值上下文的已评估条目列表。
    /// 【边界条件】：默认按紧急度与到期日升序排序。
    /// 【副作用说明】：纯内存计算。
    public func evaluateItems(
        from warranties: [WarrantyRecordEntity],
        assets: [AssetEntity],
        rooms: [RoomEntity],
        asOf referenceDate: Date
    ) -> [WarrantyEvaluatedItem] {
        let assetMap = Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0) })
        let roomMap = Dictionary(uniqueKeysWithValues: rooms.map { ($0.id, $0) })

        return warranties.map { record in
            let asset = assetMap[record.assetID]
            let roomName = asset?.roomID.flatMap { roomMap[$0]?.name }
            let eval = evaluationStrategy.evaluate(record: record, asOf: referenceDate)
            let value = asset?.purchasePrice ?? MonetaryAmount(minorUnits: 0)
            return WarrantyEvaluatedItem(
                record: record,
                evaluation: eval,
                assetName: asset?.name ?? "未关联设备",
                roomName: roomName,
                assetCategory: asset?.category ?? .other,
                assetValue: value
            )
        }
        .sorted { lhs, rhs in
            let p1 = statePriority(lhs.evaluation.coverageState)
            let p2 = statePriority(rhs.evaluation.coverageState)
            if p1 != p2 { return p1 < p2 }
            return lhs.evaluation.remainingDays < rhs.evaluation.remainingDays
        }
    }

    /// 【业务意图】：按组合筛选条件过滤已评估保修条目。
    /// 【边界条件】：关键字对承保方、保单号、订单号、资产名、渠道、序列号、条款与报修/维修商/零件执行大小写不敏感匹配。
    /// 【副作用说明】：纯计算过滤。
    public func filterItems(
        _ items: [WarrantyEvaluatedItem],
        criteria: WarrantyFilterCriteria
    ) -> [WarrantyEvaluatedItem] {
        let q = criteria.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return items.filter { item in
            if let targetState = criteria.state, item.evaluation.coverageState != targetState {
                return false
            }
            if let targetType = criteria.coverageType, item.record.coverageType != targetType {
                return false
            }
            if let targetCategory = criteria.assetCategory, item.assetCategory != targetCategory {
                return false
            }
            if let targetAssetID = criteria.assetID, item.record.assetID != targetAssetID {
                return false
            }
            if !q.isEmpty {
                let claimStrings = item.record.claims.flatMap {
                    [$0.issueDescription, $0.resolution, $0.serviceOrderNumber, $0.repairVendor] + $0.replacedParts
                }
                let candidates = [
                    item.assetName,
                    item.roomName ?? "",
                    item.record.providerName,
                    item.record.policyNumber,
                    item.record.orderNumber,
                    item.record.purchaseChannel,
                    item.record.serialNumber,
                    item.record.coverageScopeAndTerms,
                    item.record.serviceClaimNotes
                ] + claimStrings
                return candidates.contains { $0.localizedCaseInsensitiveContains(q) }
            }
            return true
        }
    }

    /// 【业务意图】：依据指定排序策略对保修条目进行排序。
    /// 【边界条件】：`.noWarranty` 无截止日期时排在到期日升序末尾。
    /// 【副作用说明】：纯内存排序。
    public func sortItems(
        _ items: [WarrantyEvaluatedItem],
        by sortOption: WarrantySortOption
    ) -> [WarrantyEvaluatedItem] {
        switch sortOption {
        case .expirationAscending:
            return items.sorted { lhs, rhs in
                let lhsNoWarranty = lhs.evaluation.coverageState == .noWarranty
                let rhsNoWarranty = rhs.evaluation.coverageState == .noWarranty
                if lhsNoWarranty != rhsNoWarranty {
                    return !lhsNoWarranty
                }
                if lhs.evaluation.expirationDate != rhs.evaluation.expirationDate {
                    return lhs.evaluation.expirationDate < rhs.evaluation.expirationDate
                }
                return lhs.assetName < rhs.assetName
            }
        case .expirationDescending:
            return items.sorted { lhs, rhs in
                let lhsNoWarranty = lhs.evaluation.coverageState == .noWarranty
                let rhsNoWarranty = rhs.evaluation.coverageState == .noWarranty
                if lhsNoWarranty != rhsNoWarranty {
                    return !lhsNoWarranty
                }
                if lhs.evaluation.expirationDate != rhs.evaluation.expirationDate {
                    return lhs.evaluation.expirationDate > rhs.evaluation.expirationDate
                }
                return lhs.assetName < rhs.assetName
            }
        case .coveredValueDescending:
            return items.sorted { lhs, rhs in
                if lhs.assetValue.minorUnits != rhs.assetValue.minorUnits {
                    return lhs.assetValue.minorUnits > rhs.assetValue.minorUnits
                }
                return lhs.evaluation.expirationDate < rhs.evaluation.expirationDate
            }
        }
    }

    /// 【业务意图】：将已评估保修条目按「临期/延保/在保/已过期/无保修」五态分桶。
    /// 【边界条件】：已过期按刚过保优先排列（`remainingDays` 降序）。
    /// 【副作用说明】：纯计算投影。
    public func buildStatusBuckets(from items: [WarrantyEvaluatedItem]) -> WarrantyStatusBuckets {
        var expiringSoon: [WarrantyEvaluatedItem] = []
        var extended: [WarrantyEvaluatedItem] = []
        var active: [WarrantyEvaluatedItem] = []
        var expired: [WarrantyEvaluatedItem] = []
        var noWarranty: [WarrantyEvaluatedItem] = []

        for item in items {
            switch item.evaluation.coverageState {
            case .expiringSoon: expiringSoon.append(item)
            case .extended: extended.append(item)
            case .active: active.append(item)
            case .expired: expired.append(item)
            case .noWarranty: noWarranty.append(item)
            }
        }

        expiringSoon.sort { $0.evaluation.remainingDays < $1.evaluation.remainingDays }
        extended.sort { $0.evaluation.remainingDays < $1.evaluation.remainingDays }
        active.sort { $0.evaluation.remainingDays < $1.evaluation.remainingDays }
        expired.sort { $0.evaluation.remainingDays > $1.evaluation.remainingDays }
        noWarranty.sort { $0.assetName < $1.assetName }

        return WarrantyStatusBuckets(
            expiringSoon: expiringSoon,
            extended: extended,
            active: active,
            expired: expired,
            noWarranty: noWarranty
        )
    }

    /// 【业务意图】：将保修列表按资产品类聚合，组内保留指定排序并在组头汇总保障资产价值与临期数。
    /// 【边界条件】：仅输出存在至少一条保修记录的品类，按总保障价值降序排组。
    /// 【副作用说明】：纯计算投影。
    public func groupByCategory(
        from items: [WarrantyEvaluatedItem],
        sortOption: WarrantySortOption = .expirationAscending
    ) -> [WarrantyCategoryGroup] {
        let grouped = Dictionary(grouping: items, by: \.assetCategory)
        return grouped.map { category, rawItems in
            let sortedItems = sortItems(rawItems, by: sortOption)
            let expiringCount = rawItems.filter { $0.evaluation.coverageState == .expiringSoon }.count
            let coveredValueMinor = computeDeduplicatedAssetValueMinor(
                items: rawItems.filter {
                    let st = $0.evaluation.coverageState
                    return st == .active || st == .expiringSoon || st == .extended
                }
            )
            return WarrantyCategoryGroup(
                category: category,
                items: sortedItems,
                expiringSoonCount: expiringCount,
                coveredValue: MonetaryAmount(minorUnits: coveredValueMinor)
            )
        }
        .sorted { lhs, rhs in
            if lhs.coveredValue.minorUnits != rhs.coveredValue.minorUnits {
                return lhs.coveredValue.minorUnits > rhs.coveredValue.minorUnits
            }
            return lhs.items.count > rhs.items.count
        }
    }

    /// 【业务意图】：筛出当前未建立任何有效保修单的在役资产（排除已归档与已退役物品），供「无保修」状态面板补登。
    /// 【边界条件】：支持传入搜索词/品类过滤。
    /// 【副作用说明】：纯内存投影。
    public func findUninsuredAssets(
        assets: [AssetEntity],
        warranties: [WarrantyRecordEntity],
        rooms: [RoomEntity],
        criteria: WarrantyFilterCriteria = WarrantyFilterCriteria()
    ) -> [UninsuredAssetItem] {
        let coveredAssetIDs = Set(warranties.map(\.assetID))
        let roomMap = Dictionary(uniqueKeysWithValues: rooms.map { ($0.id, $0.name) })
        let q = criteria.searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        return assets.filter { asset in
            guard !asset.isArchived,
                  asset.lifecycleState != .retired,
                  !coveredAssetIDs.contains(asset.id) else {
                return false
            }
            if let cat = criteria.assetCategory, asset.category != cat {
                return false
            }
            if let aid = criteria.assetID, asset.id != aid {
                return false
            }
            if !q.isEmpty {
                let candidates = [asset.name, asset.brand, asset.modelNumber, asset.serialNumber, roomMap[asset.roomID ?? UUID()] ?? ""]
                return candidates.contains { $0.localizedCaseInsensitiveContains(q) }
            }
            return true
        }
        .map { asset in
            UninsuredAssetItem(
                asset: asset,
                roomName: asset.roomID.flatMap { roomMap[$0] },
                assetValue: asset.purchasePrice ?? MonetaryAmount(minorUnits: 0)
            )
        }
        .sorted { $0.assetValue.minorUnits > $1.assetValue.minorUnits }
    }

    /// 【业务意图】：计算全屋保修健康度总览、总保障价值（按资产去重）、各状态计数与累计售后自付维修支出。
    /// 【边界条件】：`uninsuredAssetCount` 来自在役且未登记保修的资产数，与 0 月档案合并计入 `noWarrantyCount`。
    /// 【副作用说明】：纯计算投影。
    public func summarizeMetrics(
        from items: [WarrantyEvaluatedItem],
        uninsuredAssetCount: Int = 0
    ) -> WarrantyMetricsSummary {
        let total = items.count
        let expiringSoonItems = items.filter { $0.evaluation.coverageState == .expiringSoon }
        let extendedItems = items.filter { $0.evaluation.coverageState == .extended }
        let activeItems = items.filter { $0.evaluation.coverageState == .active }
        let expiredItems = items.filter { $0.evaluation.coverageState == .expired }
        let zeroMonthItems = items.filter { $0.evaluation.coverageState == .noWarranty }

        let coveredItems = activeItems + expiringSoonItems + extendedItems
        let coveredCount = coveredItems.count
        let noWarrantyCount = zeroMonthItems.count + max(0, uninsuredAssetCount)

        let totalCoveredMinor = computeDeduplicatedAssetValueMinor(items: coveredItems)
        let expiringSoonMinor = computeDeduplicatedAssetValueMinor(items: expiringSoonItems)

        let totalClaims = items.reduce(into: 0) { $0 += $1.record.claims.count }
        let activeClaimCount = items.filter { $0.record.hasActiveClaim }.count
        let totalSpendMinor = items.reduce(into: Int64(0)) { $0 += $1.record.totalClaimCost.minorUnits }

        let ratio = total > 0 ? Double(coveredCount) / Double(total) : (uninsuredAssetCount == 0 ? 1.0 : 0.0)

        let denominator = max(1, total + max(0, uninsuredAssetCount))
        let expiringPenalty = (Double(expiringSoonItems.count) / Double(denominator)) * 0.25
        let expiredPenalty = (Double(expiredItems.count) / Double(denominator)) * 0.35
        let uninsuredPenalty = (Double(noWarrantyCount) / Double(denominator)) * 0.30
        let healthScore: Double = (total == 0 && uninsuredAssetCount == 0)
            ? 1.0
            : min(max(0.15, 1.0 - expiringPenalty - expiredPenalty - uninsuredPenalty), 1.0)

        return WarrantyMetricsSummary(
            totalCount: total,
            coveredCount: coveredCount,
            activeCount: activeItems.count,
            expiringSoonCount: expiringSoonItems.count,
            extendedCount: extendedItems.count,
            expiredCount: expiredItems.count,
            noWarrantyCount: noWarrantyCount,
            totalCoveredValue: MonetaryAmount(minorUnits: totalCoveredMinor),
            expiringSoonValue: MonetaryAmount(minorUnits: expiringSoonMinor),
            activeClaimCount: activeClaimCount,
            totalClaimsCount: totalClaims,
            totalClaimSpend: MonetaryAmount(minorUnits: totalSpendMinor),
            coverageRatio: ratio,
            healthScore: healthScore
        )
    }

    private func computeDeduplicatedAssetValueMinor(items: [WarrantyEvaluatedItem]) -> Int64 {
        var seenAssets: [UUID: Int64] = [:]
        for item in items {
            let existing = seenAssets[item.record.assetID] ?? 0
            seenAssets[item.record.assetID] = max(existing, item.assetValue.minorUnits)
        }
        return seenAssets.values.reduce(0, +)
    }

    private func statePriority(_ state: WarrantyCoverageState) -> Int {
        switch state {
        case .expiringSoon: return 0
        case .extended: return 1
        case .active: return 2
        case .expired: return 3
        case .noWarranty: return 4
        }
    }
}
