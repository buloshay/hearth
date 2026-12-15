import Foundation

/// 【职责说明】：全局检索范围筛选枚举，用于全局搜索框架页切换检索域。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum GlobalSearchScope: String, CaseIterable, Sendable, Identifiable {
    /// 全部业务域（房间 + 资产 + 维保 + 保修 + 文档）。
    case all
    /// 仅资产与房间。
    case assets
    /// 仅维保计划任务。
    case maintenance
    /// 仅保修记录。
    case warranties
    /// 仅家庭文档库。
    case documents

    /// 唯一标识。
    public var id: String { rawValue }

    /// 短展示标题。
    public var title: String {
        switch self {
        case .all: return "全部"
        case .assets: return "资产"
        case .maintenance: return "维保"
        case .warranties: return "保修"
        case .documents: return "文档"
        }
    }
}

/// 【职责说明】：全局搜索命中结果值对象，统一投影异构领域实体的检索摘要信息。
/// 【设计模式】：投影 DTO (Read Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)与接口隔离原则(ISP)。
public struct GlobalSearchResultItem: Identifiable, Hashable, Sendable {
    /// 目标实体类型分类。
    public enum EntityKind: String, Sendable {
        case room
        case asset
        case maintenance
        case warranty
        case document
    }

    /// 唯一结果键。
    public let id: String
    /// 来源实体 ID。
    public let entityID: UUID
    /// 实体类型。
    public let kind: EntityKind
    /// 工程角标编码（如 `AST`、`MNT`）。
    public let code: String
    /// 图标名。
    public let symbolName: String
    /// 主标题。
    public let title: String
    /// 副说明行。
    public let subtitle: String
    /// 右侧附加信息（如金额或状态码）。
    public let trailingDetail: String

    /// 【业务意图】：构造一条全局检索结果投影条目。
    /// 【边界条件】：无特殊限制。
    /// 【副作用说明】：无副作用。
    public init(
        id: String,
        entityID: UUID,
        kind: EntityKind,
        code: String,
        symbolName: String,
        title: String,
        subtitle: String,
        trailingDetail: String
    ) {
        self.id = id
        self.entityID = entityID
        self.kind = kind
        self.code = code
        self.symbolName = symbolName
        self.title = title
        self.subtitle = subtitle
        self.trailingDetail = trailingDetail
    }
}

/// 【职责说明】：纯内存全局快照即时检索引擎，供全局搜索框架页实时过滤并可独立进行单元测试。
/// 【设计模式】：无状态查询策略 (Stateless Query Engine)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct GlobalSearchEngine: Sendable {
    /// 【业务意图】：构造纯 Swift 检索引擎实例。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init() {}

    /// 【业务意图】：在给定 `SampleHouseholdSnapshot` 中按关键字与作用域执行大小写不敏感匹配过滤。
    /// 【边界条件】：空关键字返回作用域下的全部条目（最多按固定顺序展示）。
    /// 【副作用说明】：纯计算过滤，无持久化或外部副作用。
    public func search(
        query: String,
        scope: GlobalSearchScope,
        in snapshot: SampleHouseholdSnapshot
    ) -> [GlobalSearchResultItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let roomMap = Dictionary(uniqueKeysWithValues: snapshot.rooms.map { ($0.id, $0) })
        let assetMap = Dictionary(uniqueKeysWithValues: snapshot.assets.map { ($0.id, $0) })

        var results: [GlobalSearchResultItem] = []

        if scope == .all || scope == .assets {
            for asset in snapshot.assets {
                let roomName = asset.roomID.flatMap { roomMap[$0]?.name } ?? "未分配空间"
                let searchable = [
                    asset.name,
                    asset.brand,
                    asset.modelNumber,
                    asset.serialNumber,
                    asset.subcategory,
                    asset.storageLocation,
                    asset.purchaseChannel,
                    roomName
                ] + asset.tags
                if matches(trimmed, candidates: searchable) {
                    results.append(
                        GlobalSearchResultItem(
                            id: "asset-\(asset.id.uuidString)",
                            entityID: asset.id,
                            kind: .asset,
                            code: "AST",
                            symbolName: HearthSymbolCatalog.symbol(for: asset.category),
                            title: asset.name,
                            subtitle: "\(asset.brand) · \(asset.modelNumber) · \(roomName)",
                            trailingDetail: asset.purchasePrice?.formattedDisplay ?? "—"
                        )
                    )
                }
            }
            for room in snapshot.rooms {
                let searchable = [room.name, room.floorLabel, room.notes]
                if matches(trimmed, candidates: searchable) {
                    results.append(
                        GlobalSearchResultItem(
                            id: "room-\(room.id.uuidString)",
                            entityID: room.id,
                            kind: .room,
                            code: "RM",
                            symbolName: HearthSymbolCatalog.symbol(for: room.category),
                            title: room.name,
                            subtitle: "\(room.floorLabel) · \(HearthSymbolCatalog.label(for: room.category))",
                            trailingDetail: room.areaSquareMeters.map { String(format: "%.1f㎡", $0) } ?? "空间"
                        )
                    )
                }
            }
        }

        if scope == .all || scope == .maintenance {
            for task in snapshot.tasks {
                let assetName = task.assetID.flatMap { assetMap[$0]?.name } ?? "常规巡检"
                let searchable = [task.title, task.templateCode ?? "", assetName]
                if matches(trimmed, candidates: searchable) {
                    results.append(
                        GlobalSearchResultItem(
                            id: "task-\(task.id.uuidString)",
                            entityID: task.id,
                            kind: .maintenance,
                            code: "MNT",
                            symbolName: HearthSymbolCatalog.Action.refresh,
                            title: task.title,
                            subtitle: "\(assetName) · 每 \(task.recurrenceRule.interval) \(unitLabel(task.recurrenceRule.unit))",
                            trailingDetail: HearthSymbolCatalog.display(for: task.state).label
                        )
                    )
                }
            }
        }

        if scope == .all || scope == .warranties {
            for warranty in snapshot.warranties {
                let assetName = assetMap[warranty.assetID]?.name ?? "关联设备"
                let claimTexts = warranty.claims.flatMap { [$0.issueDescription, $0.resolution, $0.serviceOrderNumber] }
                let searchable = [
                    warranty.providerName,
                    warranty.policyNumber,
                    warranty.purchaseChannel,
                    warranty.serialNumber,
                    warranty.coverageScopeAndTerms,
                    assetName,
                    warranty.serviceClaimNotes
                ] + claimTexts
                if matches(trimmed, candidates: searchable) {
                    results.append(
                        GlobalSearchResultItem(
                            id: "warranty-\(warranty.id.uuidString)",
                            entityID: warranty.id,
                            kind: .warranty,
                            code: "WRT",
                            symbolName: HearthSymbolCatalog.symbol(for: warranty.coverageType),
                            title: "\(assetName) · \(warranty.providerName)",
                            subtitle: "保单 \(warranty.policyNumber.isEmpty ? "—" : warranty.policyNumber) · 质保 \(warranty.totalDurationMonths) 个月",
                            trailingDetail: warranty.supportContact
                        )
                    )
                }
            }
        }

        if scope == .all || scope == .documents {
            for document in snapshot.documents {
                let assetName = document.linkedAssetID.flatMap { assetMap[$0]?.name } ?? "家庭档案"
                let typeLabel = document.effectiveCategoryName
                let searchable = [
                    document.title,
                    document.notes,
                    typeLabel,
                    document.documentType.displayName,
                    document.customCategory,
                    document.relativeStoragePath,
                    assetName
                ] + document.tags
                if matches(trimmed, candidates: searchable) {
                    results.append(
                        GlobalSearchResultItem(
                            id: "doc-\(document.id.uuidString)",
                            entityID: document.id,
                            kind: .document,
                            code: "DOC",
                            symbolName: HearthSymbolCatalog.symbol(for: document.documentType),
                            title: document.title,
                            subtitle: "\(typeLabel) · \(assetName)",
                            trailingDetail: ByteCountFormatter.string(fromByteCount: document.fileSizeBytes, countStyle: .file)
                        )
                    )
                }
            }
        }

        return results
    }

    private func matches(_ query: String, candidates: [String]) -> Bool {
        guard !query.isEmpty else { return true }
        return candidates.contains { $0.localizedCaseInsensitiveContains(query) }
    }

    private func unitLabel(_ unit: RecurrenceUnit) -> String {
        unit.displayUnitLabel
    }
}
