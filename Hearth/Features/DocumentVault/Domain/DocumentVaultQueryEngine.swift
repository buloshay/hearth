import Foundation

/// 【职责说明】：文档金库浏览分组方式枚举（按文档类型、按关联资产、按签发时间线、全量平铺清单）。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum DocumentBrowseGrouping: String, CaseIterable, Sendable {
    /// 按文档分类（说明书/发票/保修凭证/家庭保单/合同/装修图纸/照片/其他）分组。
    case byKind
    /// 按所属家庭资产分组（无关联归入「全屋公共档案」）。
    case byAsset
    /// 按签发年月倒序时间线分组。
    case timeline
    /// 不分组全部清单。
    case all

    /// 中文展示标题。
    public var title: String {
        switch self {
        case .byKind: return "按类型"
        case .byAsset: return "按资产"
        case .timeline: return "时间线"
        case .all: return "全部"
        }
    }
}

/// 【职责说明】：文档列表排序策略枚举。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum DocumentSortOption: String, CaseIterable, Sendable {
    /// 签发/归档日期由新到旧。
    case archivedDateDesc
    /// 文档标题拼音/字典序。
    case titleAsc
    /// 文件体积由大到小。
    case fileSizeDesc

    /// 中文标签。
    public var title: String {
        switch self {
        case .archivedDateDesc: return "最新日期"
        case .titleAsc: return "名称排序"
        case .fileSizeDesc: return "体积最大"
        }
    }

    /// 工程短码。
    public var shortCode: String {
        switch self {
        case .archivedDateDesc: return "DATE↓"
        case .titleAsc: return "NAME↑"
        case .fileSizeDesc: return "SIZE↓"
        }
    }
}

/// 【职责说明】：文档金库多维组合筛选条件值对象。
/// 【设计模式】：筛选规格对象 (Filter Specification)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct DocumentFilterCriteria: Equatable, Sendable {
    /// 搜索关键字（匹配文档标题、备注、类型名称、自定义分类、标签与关联资产名）。
    public var searchText: String
    /// 文档类型筛选（`nil` 表示全部类型）。
    public var kind: DocumentKind?
    /// 指定资产筛选（`nil` 表示全部资产）。
    public var assetID: UUID?
    /// 按自定义标签精确筛选（`nil` 表示不限标签）。
    public var tag: String?
    /// 是否仅查看与维保日志关联的原件。
    public var onlyMaintenanceLinked: Bool
    /// 是否仅查看临期或已过期文档。
    public var onlyExpiring: Bool

    /// 【业务意图】：构造文档筛选条件。
    /// 【边界条件】：默认全部放行。
    /// 【副作用说明】：无副作用。
    public init(
        searchText: String = "",
        kind: DocumentKind? = nil,
        assetID: UUID? = nil,
        tag: String? = nil,
        onlyMaintenanceLinked: Bool = false,
        onlyExpiring: Bool = false
    ) {
        self.searchText = searchText
        self.kind = kind
        self.assetID = assetID
        self.tag = tag
        self.onlyMaintenanceLinked = onlyMaintenanceLinked
        self.onlyExpiring = onlyExpiring
    }

    /// 是否存在任意激活中的筛选。
    public var hasActiveFilters: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || kind != nil
            || assetID != nil
            || tag != nil
            || onlyMaintenanceLinked
            || onlyExpiring
    }
}

/// 【职责说明】：文档金库分组展示区块投影。
/// 【设计模式】：只读视图投影 DTO (Read-Model Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct DocumentGroupSection: Identifiable, Hashable, Sendable {
    /// 组唯一标识。
    public let id: String
    /// 工程图号前缀。
    public let code: String
    /// 分组标题。
    public let title: String
    /// 副标题说明（件数与累计占用）。
    public let subtitle: String
    /// 组内文档条目列表。
    public let documents: [DocumentRecordEntity]

    /// 【业务意图】：构造文档分组区块。
    /// 【边界条件】：`documents` 应非空。
    /// 【副作用说明】：无副作用。
    public init(
        id: String,
        code: String,
        title: String,
        subtitle: String,
        documents: [DocumentRecordEntity]
    ) {
        self.id = id
        self.code = code
        self.title = title
        self.subtitle = subtitle
        self.documents = documents
    }
}

/// 【职责说明】：家庭文档金库实时指标摘要（总件数、PDF/图片占比、总体积、临期过期统计及回写联动计数）。
/// 【设计模式】：只读聚合 DTO (Aggregate Summary DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct DocumentVaultMetricsSummary: Hashable, Sendable {
    /// 归档文档总件数。
    public let totalCount: Int
    /// PDF 原件数。
    public let pdfCount: Int
    /// 图片凭证数（含多页影像文档）。
    public let imageCount: Int
    /// 已关联资产的文档数。
    public let linkedAssetDocCount: Int
    /// 已回写维保日志的凭证数。
    public let linkedMaintenanceDocCount: Int
    /// 沙盒总声明字节数。
    public let totalBytes: Int64
    /// 按类型分布计数。
    public let countsByKind: [DocumentKind: Int]
    /// 处于临期提醒窗口内的文档数。
    public let expiringCount: Int
    /// 已过期的文档数。
    public let expiredCount: Int
    /// 累计分页页数。
    public let totalPageCount: Int

    /// 【业务意图】：构造金库统计摘要（扩展统计字段提供默认值保证调用兼容）。
    /// 【边界条件】：各项计数均非负。
    /// 【副作用说明】：无副作用。
    public init(
        totalCount: Int,
        pdfCount: Int,
        imageCount: Int,
        linkedAssetDocCount: Int,
        linkedMaintenanceDocCount: Int,
        totalBytes: Int64,
        countsByKind: [DocumentKind: Int],
        expiringCount: Int = 0,
        expiredCount: Int = 0,
        totalPageCount: Int = 0
    ) {
        self.totalCount = max(0, totalCount)
        self.pdfCount = max(0, pdfCount)
        self.imageCount = max(0, imageCount)
        self.linkedAssetDocCount = max(0, linkedAssetDocCount)
        self.linkedMaintenanceDocCount = max(0, linkedMaintenanceDocCount)
        self.totalBytes = max(0, totalBytes)
        self.countsByKind = countsByKind
        self.expiringCount = max(0, expiringCount)
        self.expiredCount = max(0, expiredCount)
        self.totalPageCount = max(0, totalPageCount)
    }
}

/// 【职责说明】：纯内存文档金库筛选、排序、时间线分组与指标汇总查询引擎。
/// 【设计模式】：无状态查询策略 (Stateless Query Engine)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct DocumentVaultQueryEngine: Sendable {
    /// 【业务意图】：初始化文档查询引擎。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init() {}

    /// 【业务意图】：对文档集合执行全文检索、多维过滤与排序。
    /// 【边界条件】：关键字匹配标题、备注、类型名、自定义分类、标签、关联资产名及存储路径（大小写不敏感）。
    /// 【副作用说明】：纯计算函数，无外部副作用。
    public func filterAndSort(
        documents: [DocumentRecordEntity],
        criteria: DocumentFilterCriteria,
        sortOption: DocumentSortOption,
        assets: [AssetEntity],
        referenceDate: Date = Date()
    ) -> [DocumentRecordEntity] {
        let assetNameMap = Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0.name) })
        let query = criteria.searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        let filtered = documents.filter { doc in
            if let kind = criteria.kind, doc.documentType != kind {
                return false
            }
            if let assetID = criteria.assetID, doc.linkedAssetID != assetID {
                return false
            }
            if let tag = criteria.tag, !doc.tags.contains(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) {
                return false
            }
            if criteria.onlyMaintenanceLinked && doc.linkedMaintenanceLogID == nil {
                return false
            }
            if criteria.onlyExpiring && !doc.expirationStatus(asOf: referenceDate).needsAttention {
                return false
            }
            if !query.isEmpty {
                let assetName = doc.linkedAssetID.flatMap { assetNameMap[$0] } ?? "全屋公共档案"
                let candidates = [
                    doc.title,
                    doc.notes,
                    doc.documentType.displayName,
                    doc.effectiveCategoryName,
                    doc.customCategory,
                    doc.relativeStoragePath,
                    assetName
                ] + doc.tags
                if !candidates.contains(where: { $0.localizedCaseInsensitiveContains(query) }) {
                    return false
                }
            }
            return true
        }

        return filtered.sorted { lhs, rhs in
            switch sortOption {
            case .archivedDateDesc:
                if lhs.issueDate != rhs.issueDate {
                    return lhs.issueDate > rhs.issueDate
                }
                if lhs.archivedDate != rhs.archivedDate {
                    return lhs.archivedDate > rhs.archivedDate
                }
                return lhs.createdAt > rhs.createdAt
            case .titleAsc:
                let cmp = lhs.title.localizedCompare(rhs.title)
                if cmp != .orderedSame {
                    return cmp == .orderedAscending
                }
                return lhs.issueDate > rhs.issueDate
            case .fileSizeDesc:
                if lhs.fileSizeBytes != rhs.fileSizeBytes {
                    return lhs.fileSizeBytes > rhs.fileSizeBytes
                }
                return lhs.issueDate > rhs.issueDate
            }
        }
    }

    /// 【业务意图】：将筛选排序后的文档列表按 `DocumentBrowseGrouping`（类型 / 资产 / 签发时间线 / 全部）构建分组区块。
    /// 【边界条件】：空结果返回空数组。
    /// 【副作用说明】：纯计算函数。
    public func buildSections(
        from documents: [DocumentRecordEntity],
        grouping: DocumentBrowseGrouping,
        assets: [AssetEntity],
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> [DocumentGroupSection] {
        guard !documents.isEmpty else { return [] }
        let assetMap = Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0) })

        switch grouping {
        case .all:
            let totalBytes = documents.reduce(Int64(0)) { $0 + $1.fileSizeBytes }
            return [
                DocumentGroupSection(
                    id: "all",
                    code: "VAULT-ALL",
                    title: "全部归档原件",
                    subtitle: "\(documents.count) 份 · \(ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file))",
                    documents: documents
                )
            ]

        case .byKind:
            var bucket: [DocumentKind: [DocumentRecordEntity]] = [:]
            for doc in documents {
                bucket[doc.documentType, default: []].append(doc)
            }
            return DocumentKind.allCases.compactMap { kind in
                guard let items = bucket[kind], !items.isEmpty else { return nil }
                let bytes = items.reduce(Int64(0)) { $0 + $1.fileSizeBytes }
                return DocumentGroupSection(
                    id: "kind-\(kind.rawValue)",
                    code: "DOC-\(kind.shortCode)",
                    title: kind.displayName,
                    subtitle: "\(items.count) 份 · \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))",
                    documents: items
                )
            }

        case .byAsset:
            var bucket: [UUID?: [DocumentRecordEntity]] = [:]
            for doc in documents {
                bucket[doc.linkedAssetID, default: []].append(doc)
            }
            return bucket.keys.sorted { lhs, rhs in
                switch (lhs, rhs) {
                case (nil, nil): return false
                case (nil, _): return false
                case (_, nil): return true
                case (let lID?, let rID?):
                    let lName = assetMap[lID]?.name ?? ""
                    let rName = assetMap[rID]?.name ?? ""
                    return lName.localizedCompare(rName) == .orderedAscending
                }
            }.compactMap { assetID in
                guard let items = bucket[assetID], !items.isEmpty else { return nil }
                let bytes = items.reduce(Int64(0)) { $0 + $1.fileSizeBytes }
                let title = assetID.flatMap { assetMap[$0]?.name } ?? "全屋公共与未绑定档案"
                let subtitleSuffix = assetID.flatMap { assetMap[$0]?.brand }.map { $0.isEmpty ? "" : "\($0) · " } ?? ""
                return DocumentGroupSection(
                    id: assetID?.uuidString ?? "unlinked",
                    code: assetID == nil ? "GEN" : "AST",
                    title: title,
                    subtitle: "\(subtitleSuffix)\(items.count) 份 · \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))",
                    documents: items
                )
            }

        case .timeline:
            struct MonthKey: Hashable, Comparable {
                let year: Int
                let month: Int
                static func < (lhs: MonthKey, rhs: MonthKey) -> Bool {
                    if lhs.year != rhs.year { return lhs.year < rhs.year }
                    return lhs.month < rhs.month
                }
            }

            var bucket: [MonthKey: [DocumentRecordEntity]] = [:]
            for doc in documents {
                let comps = calendar.dateComponents([.year, .month], from: doc.issueDate)
                let key = MonthKey(year: comps.year ?? 2026, month: comps.month ?? 1)
                bucket[key, default: []].append(doc)
            }

            return bucket.keys.sorted(by: >).compactMap { key in
                guard let items = bucket[key], !items.isEmpty else { return nil }
                let bytes = items.reduce(Int64(0)) { $0 + $1.fileSizeBytes }
                let code = String(format: "TL-%04d.%02d", key.year, key.month)
                let title = String(format: "%04d 年 %02d 月", key.year, key.month)
                return DocumentGroupSection(
                    id: code,
                    code: code,
                    title: title,
                    subtitle: "\(items.count) 份 · \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))",
                    documents: items.sorted { $0.issueDate > $1.issueDate }
                )
            }
        }
    }

    /// 【业务意图】：统计全量文档金库关键指标（含临期与过期文档计数及总页数）。
    /// 【边界条件】：空集合全部返回 0。
    /// 【副作用说明】：纯计算函数。
    public func summarize(
        documents: [DocumentRecordEntity],
        asOf referenceDate: Date = Date()
    ) -> DocumentVaultMetricsSummary {
        var counts: [DocumentKind: Int] = [:]
        var pdfCount = 0
        var imageCount = 0
        var assetLinked = 0
        var maintenanceLinked = 0
        var totalBytes: Int64 = 0
        var expiringCount = 0
        var expiredCount = 0
        var totalPageCount = 0

        for doc in documents {
            counts[doc.documentType, default: 0] += 1
            if doc.isPDF { pdfCount += 1 }
            if doc.isImage { imageCount += 1 }
            if doc.linkedAssetID != nil { assetLinked += 1 }
            if doc.linkedMaintenanceLogID != nil { maintenanceLinked += 1 }
            totalBytes += doc.fileSizeBytes
            totalPageCount += doc.pageCount

            switch doc.expirationStatus(asOf: referenceDate) {
            case .expiringSoon: expiringCount += 1
            case .expired: expiredCount += 1
            case .none, .valid: break
            }
        }

        return DocumentVaultMetricsSummary(
            totalCount: documents.count,
            pdfCount: pdfCount,
            imageCount: imageCount,
            linkedAssetDocCount: assetLinked,
            linkedMaintenanceDocCount: maintenanceLinked,
            totalBytes: totalBytes,
            countsByKind: counts,
            expiringCount: expiringCount,
            expiredCount: expiredCount,
            totalPageCount: totalPageCount
        )
    }

    /// 【业务意图】：提取全屋文档中使用过的去重排序标签集合，供筛选栏快捷点击。
    /// 【边界条件】：按字典序排列。
    /// 【副作用说明】：纯计算函数。
    public func extractAllTags(from documents: [DocumentRecordEntity]) -> [String] {
        var seen = Set<String>()
        var tags: [String] = []
        for doc in documents {
            for tag in doc.tags {
                let key = tag.lowercased()
                if !seen.contains(key) {
                    seen.insert(key)
                    tags.append(tag)
                }
            }
        }
        return tags.sorted { $0.localizedCompare($1) == .orderedAscending }
    }
}
