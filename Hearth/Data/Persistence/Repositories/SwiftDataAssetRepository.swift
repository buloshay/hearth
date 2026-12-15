import Foundation
import SwiftData

/// 【职责说明】：基于 SwiftData `@ModelActor` 的家庭资产仓储实现，提供单条与批量持久化、移动空间、打标签与安全解绑能力。
/// 【设计模式】：仓储模式 (Repository) + 数据映射器模式 (Data Mapper)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，所有查询在隔离执行器完成并转为 `Sendable` 领域实体。
@ModelActor
public actor SwiftDataAssetRepository: IAssetRepository {
    /// 【业务意图】：按更新时间倒序查询全部家庭资产台账。
    /// 【边界条件】：无数据时返回空数组。
    /// 【副作用说明】：只读数据库查询。
    public func fetchAll() async throws -> [AssetEntity] {
        do {
            let descriptor = FetchDescriptor<AssetRecord>(
                sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
            )
            return try modelContext.fetch(descriptor).map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "查询资产列表失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按房间标识筛选归属该房间的全部资产。
    /// 【边界条件】：通过冗余标量 `roomID` 过滤以保证 `#Predicate` 在 iOS 17 下的高兼容性。
    /// 【副作用说明】：只读数据库查询。
    public func fetch(inRoomID roomID: UUID) async throws -> [AssetEntity] {
        do {
            let targetRoomID: UUID? = roomID
            let descriptor = FetchDescriptor<AssetRecord>(
                predicate: #Predicate { $0.roomID == targetRoomID },
                sortBy: [SortDescriptor(\.name, order: .forward)]
            )
            return try modelContext.fetch(descriptor).map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "按房间查询资产失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按唯一标识查询单件资产详情。
    /// 【边界条件】：未命中返回 `nil`。
    /// 【副作用说明】：只读查询。
    public func fetch(byID id: UUID) async throws -> AssetEntity? {
        do {
            return try fetchAssetRecord(id: id).map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "按 ID 查询资产失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：新增或更新资产台账，并同步解析关联的 `RoomRecord`。
    /// 【边界条件】：若 `asset.roomID` 非空，会尝试在同一 `ModelContext` 内绑定所属房间记录。
    /// 【副作用说明】：持久化写入本地存储。
    public func save(_ asset: AssetEntity) async throws {
        do {
            let record: AssetRecord
            if let existing = try fetchAssetRecord(id: asset.id) {
                record = existing
            } else {
                record = AssetRecord(id: asset.id)
                modelContext.insert(record)
            }

            let roomRecord = try fetchRoomRecord(id: asset.roomID)
            PersistenceRecordMappers.apply(asset, to: record, room: roomRecord)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "保存资产失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：在单一持久化上下文提交内批量插入或更新多条资产记录。
    /// 【边界条件】：空数组直接返回；每个条目的 `roomID` 均在同一事务内解析绑定。
    /// 【副作用说明】：批量写入本地存储。
    public func saveBatch(_ assets: [AssetEntity]) async throws {
        guard !assets.isEmpty else { return }
        do {
            for asset in assets {
                let record: AssetRecord
                if let existing = try fetchAssetRecord(id: asset.id) {
                    record = existing
                } else {
                    record = AssetRecord(id: asset.id)
                    modelContext.insert(record)
                }
                let roomRecord = try fetchRoomRecord(id: asset.roomID)
                PersistenceRecordMappers.apply(asset, to: record, room: roomRecord)
            }
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "批量保存资产失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：将一批资产的归属房间批量更改为 `toRoomID`（可为空表示待分配空间）。
    /// 【边界条件】：不存在的资产 ID 自动跳过；目标房间记录一次性解析并复用绑定。
    /// 【副作用说明】：更新资产房间字段与 `updatedAt` 并落盘。
    @discardableResult
    public func moveAssets(ids: [UUID], toRoomID: UUID?, updatedAt: Date) async throws -> [AssetEntity] {
        guard !ids.isEmpty else { return [] }
        do {
            let targetRoomRecord = try fetchRoomRecord(id: toRoomID)
            var updatedEntities: [AssetEntity] = []
            for id in ids {
                guard let record = try fetchAssetRecord(id: id) else { continue }
                record.roomID = toRoomID
                record.room = targetRoomRecord
                record.updatedAt = updatedAt
                updatedEntities.append(PersistenceRecordMappers.toDomain(record))
            }
            if !updatedEntities.isEmpty {
                try modelContext.save()
            }
            return updatedEntities
        } catch {
            throw HearthError.persistenceFailure(reason: "批量移动资产房间失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：为指定一批资产追加标签，自动清洗前后空白并按既有顺序去重。
    /// 【边界条件】：无有效非空标签或未命中资产时安全返回空集。
    /// 【副作用说明】：更新 `tagsJSON` 与 `updatedAt` 并持久化。
    @discardableResult
    public func addTags(_ tags: [String], toAssetIDs ids: [UUID], updatedAt: Date) async throws -> [AssetEntity] {
        let normalizedTags = tags
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !normalizedTags.isEmpty, !ids.isEmpty else { return [] }

        do {
            var updatedEntities: [AssetEntity] = []
            for id in ids {
                guard let record = try fetchAssetRecord(id: id) else { continue }
                var entity = PersistenceRecordMappers.toDomain(record)
                var merged = entity.tags
                for tag in normalizedTags where !merged.contains(tag) {
                    merged.append(tag)
                }
                entity.tags = merged
                entity.updatedAt = updatedAt
                let roomRecord = try fetchRoomRecord(id: entity.roomID)
                PersistenceRecordMappers.apply(entity, to: record, room: roomRecord)
                updatedEntities.append(entity)
            }
            if !updatedEntities.isEmpty {
                try modelContext.save()
            }
            return updatedEntities
        } catch {
            throw HearthError.persistenceFailure(reason: "批量添加标签失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：删除指定资产记录。
    /// 【边界条件】：记录不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：移除资产记录并依据关系规则级联清理专属保修单。
    public func delete(id: UUID) async throws {
        let target: AssetRecord?
        do {
            target = try fetchAssetRecord(id: id)
        } catch {
            throw HearthError.persistenceFailure(reason: "检索待删除资产失败：\(error.localizedDescription)")
        }

        guard let target else {
            throw HearthError.recordNotFound(entityName: "Asset", id: id)
        }

        do {
            modelContext.delete(target)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "删除资产失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：同一事务内批量删除资产，并返回删除前的完整领域实体快照用于清理照片沙盒。
    /// 【边界条件】：跳过不存在的 ID，避免单条缺失阻塞批量操作。
    /// 【副作用说明】：批量移除数据库记录。
    @discardableResult
    public func deleteBatch(ids: [UUID]) async throws -> [AssetEntity] {
        guard !ids.isEmpty else { return [] }
        do {
            var deletedEntities: [AssetEntity] = []
            for id in ids {
                guard let record = try fetchAssetRecord(id: id) else { continue }
                deletedEntities.append(PersistenceRecordMappers.toDomain(record))
                modelContext.delete(record)
            }
            if !deletedEntities.isEmpty {
                try modelContext.save()
            }
            return deletedEntities
        } catch {
            throw HearthError.persistenceFailure(reason: "批量删除资产失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：解除所有关联至指定 `roomID` 的资产房间归属，防止房间被移除后留下孤儿标量外键。
    /// 【边界条件】：同时检查 `roomID == target` 与 `room?.id == target`。
    /// 【副作用说明】：批量更新匹配资产的 `room = nil` 与 `roomID = nil`。
    @discardableResult
    public func clearRoomAssignment(forRoomID roomID: UUID, updatedAt: Date) async throws -> [UUID] {
        do {
            let descriptor = FetchDescriptor<AssetRecord>()
            let allRecords = try modelContext.fetch(descriptor)
            var affectedIDs: [UUID] = []
            for record in allRecords where record.roomID == roomID || record.room?.id == roomID {
                record.roomID = nil
                record.room = nil
                record.updatedAt = updatedAt
                affectedIDs.append(record.id)
            }
            if !affectedIDs.isEmpty {
                try modelContext.save()
            }
            return affectedIDs
        } catch {
            throw HearthError.persistenceFailure(reason: "解除资产房间归属失败：\(error.localizedDescription)")
        }
    }

    /// 内部辅助：按 ID 查询资产持久化记录。
    private func fetchAssetRecord(id: UUID) throws -> AssetRecord? {
        let targetID = id
        var descriptor = FetchDescriptor<AssetRecord>(
            predicate: #Predicate { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }

    /// 内部辅助：按 ID 查询房间持久化记录。
    private func fetchRoomRecord(id: UUID?) throws -> RoomRecord? {
        guard let id else { return nil }
        let targetID = id
        var descriptor = FetchDescriptor<RoomRecord>(
            predicate: #Predicate { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }
}
