import Foundation
import SwiftData

/// 【职责说明】：基于 SwiftData `@ModelActor` 的保修档案仓储实现。
/// 【设计模式】：仓储模式 (Repository) + 数据映射器模式 (Data Mapper)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
@ModelActor
public actor SwiftDataWarrantyRepository: IWarrantyRepository {
    /// 【业务意图】：按起保日期倒序拉取全部保修记录。
    /// 【边界条件】：空库返回空数组。
    /// 【副作用说明】：只读查询。
    public func fetchAll() async throws -> [WarrantyRecordEntity] {
        do {
            let descriptor = FetchDescriptor<WarrantyPersistenceRecord>(
                sortBy: [SortDescriptor(\.startDate, order: .reverse)]
            )
            return try modelContext.fetch(descriptor).map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "查询保修档案失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按资产标识拉取其名下所有保修记录。
    /// 【边界条件】：无匹配记录返回空数组。
    /// 【副作用说明】：只读查询。
    public func fetch(forAssetID assetID: UUID) async throws -> [WarrantyRecordEntity] {
        do {
            let targetAssetID = assetID
            let descriptor = FetchDescriptor<WarrantyPersistenceRecord>(
                predicate: #Predicate { $0.assetID == targetAssetID },
                sortBy: [SortDescriptor(\.startDate, order: .reverse)]
            )
            return try modelContext.fetch(descriptor).map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "按资产查询保修档案失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按唯一标识检索单条保修档案。
    /// 【边界条件】：找不到返回 `nil`。
    /// 【副作用说明】：只读查询。
    public func fetch(byID id: UUID) async throws -> WarrantyRecordEntity? {
        do {
            let targetID = id
            var descriptor = FetchDescriptor<WarrantyPersistenceRecord>(
                predicate: #Predicate { $0.id == targetID }
            )
            descriptor.fetchLimit = 1
            return try modelContext.fetch(descriptor).first.map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "按主键查询保修档案失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：新增或更新一条保修档案，并自动绑定关联资产实体引用。
    /// 【边界条件】：以 `warranty.id` 作为幂等键。
    /// 【副作用说明】：持久化写入本地存储。
    public func save(_ warranty: WarrantyRecordEntity) async throws {
        do {
            let targetID = warranty.id
            var descriptor = FetchDescriptor<WarrantyPersistenceRecord>(
                predicate: #Predicate { $0.id == targetID }
            )
            descriptor.fetchLimit = 1
            let record: WarrantyPersistenceRecord
            if let existing = try modelContext.fetch(descriptor).first {
                record = existing
            } else {
                record = WarrantyPersistenceRecord(id: warranty.id)
                modelContext.insert(record)
            }
            let assetRecord = try fetchAssetRecord(id: warranty.assetID)
            PersistenceRecordMappers.apply(warranty, to: record, asset: assetRecord)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "保存保修档案失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：删除指定 ID 的保修档案。
    /// 【边界条件】：目标不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除本地持久化记录。
    public func delete(id: UUID) async throws {
        let targetID = id
        var descriptor = FetchDescriptor<WarrantyPersistenceRecord>(
            predicate: #Predicate { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        let target: WarrantyPersistenceRecord?
        do {
            target = try modelContext.fetch(descriptor).first
        } catch {
            throw HearthError.persistenceFailure(reason: "检索待删除保修档案失败：\(error.localizedDescription)")
        }

        guard let target else {
            throw HearthError.recordNotFound(entityName: "Warranty", id: id)
        }

        do {
            modelContext.delete(target)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "删除保修档案失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：内部查找关联的资产记录。
    /// 【边界条件】：未找到时返回 `nil`。
    /// 【副作用说明】：只读上下文查询。
    private func fetchAssetRecord(id: UUID) throws -> AssetRecord? {
        let targetID = id
        var descriptor = FetchDescriptor<AssetRecord>(
            predicate: #Predicate { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }
}
