import Foundation
import SwiftData

/// 【职责说明】：基于 SwiftData `@ModelActor` 的家庭房间仓储实现，将所有数据库操作隔离在后台串行执行器中。
/// 【设计模式】：仓储模式 (Repository) + 数据映射器模式 (Data Mapper)。
/// 【设计原则】：遵循单一职责原则(SRP)、里氏替换原则(LSP)与依赖倒置原则(DIP)。
@ModelActor
public actor SwiftDataRoomRepository: IRoomRepository {
    /// 【业务意图】：按排序权重与创建时间升序拉取全部家庭房间。
    /// 【边界条件】：无数据时返回空数组；底层异常转换为 `HearthError.persistenceFailure`。
    /// 【副作用说明】：执行 SwiftData 只读查询。
    public func fetchAll() async throws -> [RoomEntity] {
        do {
            let descriptor = FetchDescriptor<RoomRecord>(
                sortBy: [
                    SortDescriptor(\.sortOrder, order: .forward),
                    SortDescriptor(\.createdAt, order: .forward)
                ]
            )
            let records = try modelContext.fetch(descriptor)
            return records.map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "查询房间列表失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：根据主键 ID 查询单条房间记录。
    /// 【边界条件】：使用局部变量捕获 `targetID` 以规避 SwiftData `#Predicate` 闭包捕获限制。
    /// 【副作用说明】：只读查询。
    public func fetch(byID id: UUID) async throws -> RoomEntity? {
        do {
            return try fetchRoomRecord(id: id).map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "按 ID 查询房间失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：幂等保存（新建或更新）家庭房间实体。
    /// 【边界条件】：若相同 `id` 已存在则更新原记录，否则插入新记录并提交上下文。
    /// 【副作用说明】：写入本地 SQLite 数据库。
    public func save(_ room: RoomEntity) async throws {
        do {
            let record: RoomRecord
            if let existing = try fetchRoomRecord(id: room.id) {
                record = existing
            } else {
                record = RoomRecord(id: room.id)
                modelContext.insert(record)
            }
            PersistenceRecordMappers.apply(room, to: record)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "保存房间失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：在单一持久化事务内批量插入或更新多个房间记录（用于父房间删除后子级提升同步落盘）。
    /// 【边界条件】：空数组时安全跳过。
    /// 【副作用说明】：批量写入本地数据库。
    public func saveBatch(_ rooms: [RoomEntity]) async throws {
        guard !rooms.isEmpty else { return }
        do {
            for room in rooms {
                let record: RoomRecord
                if let existing = try fetchRoomRecord(id: room.id) {
                    record = existing
                } else {
                    record = RoomRecord(id: room.id)
                    modelContext.insert(record)
                }
                PersistenceRecordMappers.apply(room, to: record)
            }
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "批量保存房间失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按传入 ID 顺序重设各房间 `sortOrder` 权重（1, 2, 3...），其余未列房间排在后面保持原顺序。
    /// 【边界条件】：空数组安全跳过。
    /// 【副作用说明】：更新房间排序字段与 `updatedAt`。
    public func updateSortOrders(_ orderedRoomIDs: [UUID], updatedAt: Date) async throws {
        guard !orderedRoomIDs.isEmpty else { return }
        do {
            let descriptor = FetchDescriptor<RoomRecord>(
                sortBy: [
                    SortDescriptor(\.sortOrder, order: .forward),
                    SortDescriptor(\.createdAt, order: .forward)
                ]
            )
            let records = try modelContext.fetch(descriptor)
            let indexMap = Dictionary(
                uniqueKeysWithValues: orderedRoomIDs.enumerated().map { ($0.element, $0.offset + 1) }
            )
            var nextFallback = orderedRoomIDs.count + 1
            for record in records {
                if let assigned = indexMap[record.id] {
                    record.sortOrder = assigned
                } else {
                    record.sortOrder = nextFallback
                    nextFallback += 1
                }
                record.updatedAt = updatedAt
            }
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "更新房间排序失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：删除指定 ID 的家庭房间，并显式同步置空所属资产的标量 `roomID` 与 `room` 关系，确保无孤儿引用。
    /// 【边界条件】：若记录不存在，明确抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：从本地数据库移除房间记录并保护旗下资产转为待分配。
    public func delete(id: UUID) async throws {
        let target: RoomRecord?
        do {
            target = try fetchRoomRecord(id: id)
        } catch {
            throw HearthError.persistenceFailure(reason: "检索待删除房间失败：\(error.localizedDescription)")
        }

        guard let target else {
            throw HearthError.recordNotFound(entityName: "Room", id: id)
        }

        do {
            let assetDescriptor = FetchDescriptor<AssetRecord>()
            let allAssets = try modelContext.fetch(assetDescriptor)
            for asset in allAssets where asset.roomID == id || asset.room?.id == id {
                asset.room = nil
                asset.roomID = nil
            }
            modelContext.delete(target)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "删除房间失败：\(error.localizedDescription)")
        }
    }

    /// 内部辅助：按 ID 查询单条房间记录。
    private func fetchRoomRecord(id: UUID) throws -> RoomRecord? {
        let targetID = id
        var descriptor = FetchDescriptor<RoomRecord>(
            predicate: #Predicate { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }
}
