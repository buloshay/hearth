import Foundation

/// 【职责说明】：资产台账主浏览分组模式枚举。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum AssetBrowseMode: String, CaseIterable, Sendable, Identifiable {
    /// 按所属房间空间分组浏览。
    case byRoom
    /// 按资产品类分组浏览。
    case byCategory
    /// 全量台账扁平清单浏览。
    case flatList

    /// 唯一标识。
    public var id: String { rawValue }

    /// 分段标题。
    public var title: String {
        switch self {
        case .byRoom: return "按空间"
        case .byCategory: return "按分类"
        case .flatList: return "全量清单"
        }
    }

    /// 工程短码。
    public var code: String {
        switch self {
        case .byRoom: return "RM"
        case .byCategory: return "CAT"
        case .flatList: return "ALL"
        }
    }
}

/// 【职责说明】：资产台账排序策略键枚举。
/// 【设计模式】：策略选择键枚举 (Strategy Key Enum)。
/// 【设计原则】：遵循开闭原则(OCP)。
public enum AssetSortOption: String, CaseIterable, Sendable, Identifiable {
    /// 最近编辑优先。
    case updatedAtDesc
    /// 购入日期最新优先（无日期排后）。
    case purchaseDateDesc
    /// 当前估算残值从高到低。
    case residualValueDesc
    /// 购入原价从高到低。
    case purchasePriceDesc
    /// 按物品名称拼音/字符升序。
    case nameAsc

    /// 唯一标识。
    public var id: String { rawValue }

    /// 中文展示名称。
    public var title: String {
        switch self {
        case .updatedAtDesc: return "最近更新"
        case .purchaseDateDesc: return "购入最新"
        case .residualValueDesc: return "残值最高"
        case .purchasePriceDesc: return "原价最高"
        case .nameAsc: return "名称 A→Z"
        }
    }

    /// 工程短码。
    public var shortCode: String {
        switch self {
        case .updatedAtDesc: return "UPD"
        case .purchaseDateDesc: return "NEW"
        case .residualValueDesc: return "VAL"
        case .purchasePriceDesc: return "ORG"
        case .nameAsc: return "A-Z"
        }
    }
}

/// 【职责说明】：房间维度过滤条件枚举，支持全部空间、指定房间及“未分配空间”。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum AssetRoomFilter: Hashable, Sendable {
    /// 不限空间，显示全屋资产。
    case all
    /// 限定属于某指定房间的资产。
    case room(UUID)
    /// 仅查看尚未分配房间的资产。
    case unassigned
}

/// 【职责说明】：资产台账组合筛选与排序查询规格值对象。
/// 【设计模式】：查询规格模式 (Specification DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct AssetLedgerFilterCriteria: Hashable, Sendable {
    /// 搜索关键字（接入 `GlobalSearchEngine`）。
    public var searchQuery: String
    /// 空间过滤条件。
    public var roomFilter: AssetRoomFilter
    /// 可选资产分类过滤。
    public var category: AssetCategory?
    /// 可选生命周期状态过滤。
    public var lifecycleState: AssetLifecycleState?
    /// 是否包含已归档资产。
    public var includeArchived: Bool
    /// 排序规则。
    public var sortOption: AssetSortOption

    /// 【业务意图】：构造默认或自定义台账检索条件。
    /// 【边界条件】：默认不限条件、排除已归档、按最近更新排序。
    /// 【副作用说明】：无副作用。
    public init(
        searchQuery: String = "",
        roomFilter: AssetRoomFilter = .all,
        category: AssetCategory? = nil,
        lifecycleState: AssetLifecycleState? = nil,
        includeArchived: Bool = false,
        sortOption: AssetSortOption = .updatedAtDesc
    ) {
        self.searchQuery = searchQuery
        self.roomFilter = roomFilter
        self.category = category
        self.lifecycleState = lifecycleState
        self.includeArchived = includeArchived
        self.sortOption = sortOption
    }

    /// 判断当前是否激活了除排序外的任何收窄筛选条件。
    public var hasNarrowingFilters: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        roomFilter != .all ||
        category != nil ||
        lifecycleState != nil ||
        includeArchived
    }
}

/// 【职责说明】：按房间聚合的台账分组展示投影模型（支持空间层级与未分配桶）。
/// 【设计模式】：只读视图投影 DTO (Read Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct AssetRoomSection: Identifiable, Hashable, Sendable {
    /// 分组键（未分配空间使用 `"unassigned"`）。
    public var id: String { hierarchyNode?.id.uuidString ?? "unassigned" }
    /// 对应空间层级节点（`nil` 代表未分配空间）。
    public let hierarchyNode: RoomHierarchyNode?
    /// 该空间下的资产清单（已应用筛选与排序）。
    public let assets: [AssetEntity]
    /// 空间内资产购置原值小计。
    public let originalTotal: MonetaryAmount
    /// 空间内资产当前估算残值小计。
    public let residualTotal: MonetaryAmount

    /// 便捷读取所属房间实体。
    public var room: RoomEntity? { hierarchyNode?.room }

    /// 【业务意图】：构造房间维度分组投影模型。
    /// 【边界条件】：`assets` 可为空数组（用于展示刚创建的空房间）。
    /// 【副作用说明】：无副作用。
    public init(
        hierarchyNode: RoomHierarchyNode?,
        assets: [AssetEntity],
        originalTotal: MonetaryAmount,
        residualTotal: MonetaryAmount
    ) {
        self.hierarchyNode = hierarchyNode
        self.assets = assets
        self.originalTotal = originalTotal
        self.residualTotal = residualTotal
    }
}

/// 【职责说明】：按资产主分类聚合的台账分组展示投影模型。
/// 【设计模式】：只读视图投影 DTO (Read Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct AssetCategorySection: Identifiable, Hashable, Sendable {
    /// 分组唯一标识。
    public var id: String { category.rawValue }
    /// 资产分类。
    public let category: AssetCategory
    /// 属于该分类的已筛选资产清单。
    public let assets: [AssetEntity]
    /// 该分类购置原值小计。
    public let originalTotal: MonetaryAmount
    /// 该分类当前残值小计。
    public let residualTotal: MonetaryAmount

    /// 【业务意图】：构造分类维度分组投影模型。
    /// 【边界条件】：无特殊约束。
    /// 【副作用说明】：无副作用。
    public init(
        category: AssetCategory,
        assets: [AssetEntity],
        originalTotal: MonetaryAmount,
        residualTotal: MonetaryAmount
    ) {
        self.category = category
        self.assets = assets
        self.originalTotal = originalTotal
        self.residualTotal = residualTotal
    }
}

/// 【职责说明】：纯 Swift 资产台账检索、多维过滤、排序与分组引擎，深度复用 `GlobalSearchEngine`、`RoomHierarchyPolicy` 与 `AssetValuationSummaryService`。
/// 【设计模式】：无状态领域查询服务 (Stateless Query Service) + 策略消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，可脱离 UI 与数据库独立单元测试。
public struct AssetLedgerQueryEngine: Sendable {
    private let searchEngine: GlobalSearchEngine
    private let hierarchyPolicy: RoomHierarchyPolicy

    /// 【业务意图】：构造资产台账查询引擎。
    /// 【边界条件】：可注入自定义 `GlobalSearchEngine` 与 `RoomHierarchyPolicy`。
    /// 【副作用说明】：无副作用。
    public init(
        searchEngine: GlobalSearchEngine = GlobalSearchEngine(),
        hierarchyPolicy: RoomHierarchyPolicy = RoomHierarchyPolicy(maxDepth: 3)
    ) {
        self.searchEngine = searchEngine
        self.hierarchyPolicy = hierarchyPolicy
    }

    /// 【业务意图】：对全屋快照执行关键字检索（委托 `GlobalSearchEngine`）、空间/分类/状态/归档过滤与选定排序。
    /// 【边界条件】：
    /// - 关键字非空时，除 `GlobalSearchEngine` 命中的资产与房间下属资产外，同时补充匹配 `asset.notes` 与分类中文名以防遗漏；
    /// - 同键值下按 `id.uuidString` 保持稳定顺序。
    /// 【副作用说明】：纯计算查询，无副作用。
    public func filterAndSort(
        in snapshot: SampleHouseholdSnapshot,
        criteria: AssetLedgerFilterCriteria,
        valuationService: AssetValuationSummaryService,
        referenceDate: Date
    ) -> [AssetEntity] {
        let trimmedQuery = criteria.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)

        let matchedAssetIDsBySearch: Set<UUID>?
        let matchedRoomIDsBySearch: Set<UUID>
        if trimmedQuery.isEmpty {
            matchedAssetIDsBySearch = nil
            matchedRoomIDsBySearch = []
        } else {
            let hits = searchEngine.search(query: trimmedQuery, scope: .assets, in: snapshot)
            let roomMap = Dictionary(uniqueKeysWithValues: snapshot.rooms.map { ($0.id, $0) })
            var assetIDs = Set<UUID>()
            var roomIDs = Set<UUID>()
            for item in hits {
                switch item.kind {
                case .asset:
                    assetIDs.insert(item.entityID)
                case .room:
                    if let room = roomMap[item.entityID],
                       room.name.localizedCaseInsensitiveContains(trimmedQuery) ||
                       room.floorLabel.localizedCaseInsensitiveContains(trimmedQuery) {
                        roomIDs.insert(item.entityID)
                    }
                case .maintenance, .warranty, .document:
                    break
                }
            }
            for asset in snapshot.assets {
                let categoryLabel = HearthSymbolCatalog.label(for: asset.category)
                if asset.notes.localizedCaseInsensitiveContains(trimmedQuery) ||
                    categoryLabel.localizedCaseInsensitiveContains(trimmedQuery) {
                    assetIDs.insert(asset.id)
                }
            }
            matchedAssetIDsBySearch = assetIDs
            matchedRoomIDsBySearch = roomIDs
        }

        let filtered = snapshot.assets.filter { asset in
            if !criteria.includeArchived && asset.isArchived {
                return false
            }

            if let matchedAssetIDsBySearch {
                let directHit = matchedAssetIDsBySearch.contains(asset.id)
                let roomHit = asset.roomID.map { matchedRoomIDsBySearch.contains($0) } ?? false
                guard directHit || roomHit else { return false }
            }

            switch criteria.roomFilter {
            case .all:
                break
            case .room(let targetRoomID):
                guard asset.roomID == targetRoomID else { return false }
            case .unassigned:
                guard asset.roomID == nil else { return false }
            }

            if let category = criteria.category, asset.category != category {
                return false
            }

            if let lifecycleState = criteria.lifecycleState, asset.lifecycleState != lifecycleState {
                return false
            }

            return true
        }

        return sort(
            assets: filtered,
            by: criteria.sortOption,
            valuationService: valuationService,
            referenceDate: referenceDate
        )
    }

    /// 【业务意图】：将已过滤资产按房间层级树分组；当未触发内容收窄筛选时保留空房间卡片以便直观管理空间。
    /// 【边界条件】：存在未分配房间资产时在末尾附加「未分配空间」分组。
    /// 【副作用说明】：纯计算投影，无副作用。
    public func groupByRoom(
        assets: [AssetEntity],
        rooms: [RoomEntity],
        criteria: AssetLedgerFilterCriteria,
        valuationService: AssetValuationSummaryService,
        referenceDate: Date
    ) -> [AssetRoomSection] {
        let hierarchyNodes = hierarchyPolicy.orderedHierarchyNodes(from: rooms)
        let groupedByRoomID = Dictionary(grouping: assets) { $0.roomID }
        let roomIDSet = Set(rooms.map(\.id))

        let hasContentFilter = !criteria.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            criteria.category != nil ||
            criteria.lifecycleState != nil

        var sections: [AssetRoomSection] = []

        for node in hierarchyNodes {
            switch criteria.roomFilter {
            case .all:
                break
            case .room(let targetID):
                guard node.room.id == targetID else { continue }
            case .unassigned:
                continue
            }

            let roomAssets = groupedByRoomID[node.room.id] ?? []
            if hasContentFilter && roomAssets.isEmpty {
                continue
            }
            let totals = summarizeTotals(
                for: roomAssets,
                valuationService: valuationService,
                referenceDate: referenceDate
            )
            sections.append(
                AssetRoomSection(
                    hierarchyNode: node,
                    assets: roomAssets,
                    originalTotal: totals.original,
                    residualTotal: totals.residual
                )
            )
        }

        // 收纳无房间归属或外键指向已不存在房间的孤立资产
        let unassignedAssets = assets.filter { asset in
            guard let rid = asset.roomID else { return true }
            return !roomIDSet.contains(rid)
        }
        let shouldShowUnassigned: Bool = {
            switch criteria.roomFilter {
            case .all, .unassigned:
                return !unassignedAssets.isEmpty
            case .room:
                return false
            }
        }()

        if shouldShowUnassigned {
            let totals = summarizeTotals(
                for: unassignedAssets,
                valuationService: valuationService,
                referenceDate: referenceDate
            )
            sections.append(
                AssetRoomSection(
                    hierarchyNode: nil,
                    assets: unassignedAssets,
                    originalTotal: totals.original,
                    residualTotal: totals.residual
                )
            )
        }

        return sections
    }

    /// 【业务意图】：将已过滤资产按 `AssetCategory.allCases` 顺序聚合为非空分类分组并汇总残值。
    /// 【边界条件】：空分类不生成卡片。
    /// 【副作用说明】：纯计算投影，无副作用。
    public func groupByCategory(
        assets: [AssetEntity],
        valuationService: AssetValuationSummaryService,
        referenceDate: Date
    ) -> [AssetCategorySection] {
        let grouped = Dictionary(grouping: assets) { $0.category }
        return AssetCategory.allCases.compactMap { category in
            guard let items = grouped[category], !items.isEmpty else { return nil }
            let totals = summarizeTotals(
                for: items,
                valuationService: valuationService,
                referenceDate: referenceDate
            )
            return AssetCategorySection(
                category: category,
                assets: items,
                originalTotal: totals.original,
                residualTotal: totals.residual
            )
        }
    }

    /// 按选定排序规则对资产列表稳定排序。
    private func sort(
        assets: [AssetEntity],
        by option: AssetSortOption,
        valuationService: AssetValuationSummaryService,
        referenceDate: Date
    ) -> [AssetEntity] {
        let residualCache: [UUID: Int64]
        if option == .residualValueDesc {
            residualCache = Dictionary(
                uniqueKeysWithValues: assets.map { asset in
                    let minor = valuationService.estimateResidualValue(for: asset, asOf: referenceDate)?.minorUnits ?? -1
                    return (asset.id, minor)
                }
            )
        } else {
            residualCache = [:]
        }

        return assets.sorted { lhs, rhs in
            switch option {
            case .updatedAtDesc:
                if lhs.updatedAt != rhs.updatedAt {
                    return lhs.updatedAt > rhs.updatedAt
                }
            case .purchaseDateDesc:
                switch (lhs.purchaseDate, rhs.purchaseDate) {
                case let (lDate?, rDate?) where lDate != rDate:
                    return lDate > rDate
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                default:
                    break
                }
            case .residualValueDesc:
                let lVal = residualCache[lhs.id] ?? -1
                let rVal = residualCache[rhs.id] ?? -1
                if lVal != rVal {
                    return lVal > rVal
                }
            case .purchasePriceDesc:
                let lVal = lhs.purchasePrice?.minorUnits ?? -1
                let rVal = rhs.purchasePrice?.minorUnits ?? -1
                if lVal != rVal {
                    return lVal > rVal
                }
            case .nameAsc:
                let cmp = lhs.name.localizedCompare(rhs.name)
                if cmp != .orderedSame {
                    return cmp == .orderedAscending
                }
            }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    /// 汇总给定资产切片的原值与残值小计。
    private func summarizeTotals(
        for assets: [AssetEntity],
        valuationService: AssetValuationSummaryService,
        referenceDate: Date
    ) -> (original: MonetaryAmount, residual: MonetaryAmount) {
        var origMinor: Int64 = 0
        var resMinor: Int64 = 0
        for asset in assets {
            guard let price = asset.purchasePrice else { continue }
            origMinor += price.minorUnits
            resMinor += valuationService.estimateResidualValue(for: asset, asOf: referenceDate)?.minorUnits ?? price.minorUnits
        }
        return (
            MonetaryAmount(minorUnits: origMinor),
            MonetaryAmount(minorUnits: resMinor)
        )
    }
}
