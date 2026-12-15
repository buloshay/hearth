import Foundation
import SwiftData

/// 【职责说明】：基于 SwiftData `@ModelActor` 的家庭资产估值快照仓储实现，支持带时间戳落盘与历史趋势区间查询。
/// 【设计模式】：仓储模式 (Repository) + 数据映射器模式 (Data Mapper)。
/// 【设计原则】：遵循单一职责原则(SRP)与接口隔离原则(ISP)。
@ModelActor
public actor SwiftDataValuationSnapshotRepository: IValuationSnapshotRepository {
    /// 【业务意图】：按快照定格时间倒序（同时间戳按创建时间倒序）拉取全部估值快照。
    /// 【边界条件】：空库返回空数组。
    /// 【副作用说明】：只读查询。
    public func fetchAll() async throws -> [ValuationSnapshotEntity] {
        do {
            let descriptor = FetchDescriptor<ValuationSnapshotRecord>(
                sortBy: [
                    SortDescriptor(\.capturedAt, order: .reverse),
                    SortDescriptor(\.createdAt, order: .reverse)
                ]
            )
            return try modelContext.fetch(descriptor).map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "查询估值快照列表失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按 ID 查询单条估值快照。
    /// 【边界条件】：未找到返回 `nil`。
    /// 【副作用说明】：只读查询。
    public func fetch(byID id: UUID) async throws -> ValuationSnapshotEntity? {
        do {
            let targetID = id
            var descriptor = FetchDescriptor<ValuationSnapshotRecord>(
                predicate: #Predicate { $0.id == targetID }
            )
            descriptor.fetchLimit = 1
            return try modelContext.fetch(descriptor).first.map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "按 ID 查询估值快照失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：获取最新定格的一条估值快照。
    /// 【边界条件】：无快照时返回 `nil`。
    /// 【副作用说明】：只读查询。
    public func fetchLatest() async throws -> ValuationSnapshotEntity? {
        do {
            var descriptor = FetchDescriptor<ValuationSnapshotRecord>(
                sortBy: [
                    SortDescriptor(\.capturedAt, order: .reverse),
                    SortDescriptor(\.createdAt, order: .reverse)
                ]
            )
            descriptor.fetchLimit = 1
            return try modelContext.fetch(descriptor).first.map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "查询最新估值快照失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按起止时间闭区间和最大条数查询历史估值快照（按 `capturedAt` 倒序）。
    /// 【边界条件】：`limit <= 0` 直接返回空数组；起止边界为 `nil` 时对应端不设限。
    /// 【副作用说明】：只读查询。
    public func fetch(from startDate: Date?, to endDate: Date?, limit: Int?) async throws -> [ValuationSnapshotEntity] {
        if let limit, limit <= 0 {
            return []
        }
        let all = try await fetchAll()
        let filtered = all.filter { snapshot in
            if let startDate, snapshot.capturedAt < startDate {
                return false
            }
            if let endDate, snapshot.capturedAt > endDate {
                return false
            }
            return true
        }
        if let limit {
            return Array(filtered.prefix(limit))
        }
        return filtered
    }

    /// 【业务意图】：新增或更新估值快照记录至本地数据库。
    /// 【边界条件】：按 `snapshot.id` 幂等覆盖。
    /// 【副作用说明】：写入本地 SQLite 数据库。
    public func save(_ snapshot: ValuationSnapshotEntity) async throws {
        do {
            let targetID = snapshot.id
            var descriptor = FetchDescriptor<ValuationSnapshotRecord>(
                predicate: #Predicate { $0.id == targetID }
            )
            descriptor.fetchLimit = 1
            let record: ValuationSnapshotRecord
            if let existing = try modelContext.fetch(descriptor).first {
                record = existing
            } else {
                record = ValuationSnapshotRecord(id: snapshot.id)
                modelContext.insert(record)
            }
            PersistenceRecordMappers.apply(snapshot, to: record)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "保存估值快照失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：删除指定 ID 的估值快照记录。
    /// 【边界条件】：目标不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：从本地数据库删除记录。
    public func delete(id: UUID) async throws {
        let targetID = id
        var descriptor = FetchDescriptor<ValuationSnapshotRecord>(
            predicate: #Predicate { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        let target: ValuationSnapshotRecord?
        do {
            target = try modelContext.fetch(descriptor).first
        } catch {
            throw HearthError.persistenceFailure(reason: "检索待删除估值快照失败：\(error.localizedDescription)")
        }
        guard let target else {
            throw HearthError.recordNotFound(entityName: "ValuationSnapshot", id: id)
        }
        do {
            modelContext.delete(target)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "删除估值快照失败：\(error.localizedDescription)")
        }
    }
}
