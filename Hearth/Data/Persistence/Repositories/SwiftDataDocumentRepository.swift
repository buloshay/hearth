import Foundation
import SwiftData

/// 【职责说明】：基于 SwiftData `@ModelActor` 的家庭文档索引仓储实现。
/// 【设计模式】：仓储模式 (Repository) + 数据映射器模式 (Data Mapper)。
/// 【设计原则】：遵循单一职责原则(SRP)与接口隔离原则(ISP)。
@ModelActor
public actor SwiftDataDocumentRepository: IDocumentRepository {
    /// 【业务意图】：按归档时间倒序（同日按创建时间倒序）拉取全部文档索引记录。
    /// 【边界条件】：空库返回空数组。
    /// 【副作用说明】：只读查询。
    public func fetchAll() async throws -> [DocumentRecordEntity] {
        do {
            let descriptor = FetchDescriptor<DocumentPersistenceRecord>(
                sortBy: [
                    SortDescriptor(\.archivedDate, order: .reverse),
                    SortDescriptor(\.createdAt, order: .reverse)
                ]
            )
            return try modelContext.fetch(descriptor).map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "查询文档索引失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按文档唯一标识查询单条文档索引记录。
    /// 【边界条件】：未找到返回 `nil`。
    /// 【副作用说明】：只读查询。
    public func fetch(byID id: UUID) async throws -> DocumentRecordEntity? {
        do {
            let targetID = id
            var descriptor = FetchDescriptor<DocumentPersistenceRecord>(
                predicate: #Predicate { $0.id == targetID }
            )
            descriptor.fetchLimit = 1
            return try modelContext.fetch(descriptor).first.map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "按 ID 查询文档索引失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按资产标识拉取关联的文档索引列表。
    /// 【边界条件】：无关联文档时返回空数组。
    /// 【副作用说明】：只读查询。
    public func fetch(forAssetID assetID: UUID) async throws -> [DocumentRecordEntity] {
        do {
            let targetAssetID: UUID? = assetID
            let descriptor = FetchDescriptor<DocumentPersistenceRecord>(
                predicate: #Predicate { $0.linkedAssetID == targetAssetID },
                sortBy: [
                    SortDescriptor(\.archivedDate, order: .reverse),
                    SortDescriptor(\.createdAt, order: .reverse)
                ]
            )
            return try modelContext.fetch(descriptor).map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "按资产查询文档索引失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按维保执行日志标识拉取关联的文档索引列表。
    /// 【边界条件】：无关联文档时返回空数组。
    /// 【副作用说明】：只读查询。
    public func fetch(forMaintenanceLogID logID: UUID) async throws -> [DocumentRecordEntity] {
        do {
            let targetLogID: UUID? = logID
            let descriptor = FetchDescriptor<DocumentPersistenceRecord>(
                predicate: #Predicate { $0.linkedMaintenanceLogID == targetLogID },
                sortBy: [
                    SortDescriptor(\.archivedDate, order: .reverse),
                    SortDescriptor(\.createdAt, order: .reverse)
                ]
            )
            return try modelContext.fetch(descriptor).map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "按维保日志查询文档索引失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按保修档案标识拉取关联的文档索引列表。
    /// 【边界条件】：无关联文档时返回空数组。
    /// 【副作用说明】：只读查询。
    public func fetch(forWarrantyID warrantyID: UUID) async throws -> [DocumentRecordEntity] {
        do {
            let targetWarrantyID: UUID? = warrantyID
            let descriptor = FetchDescriptor<DocumentPersistenceRecord>(
                predicate: #Predicate { $0.linkedWarrantyID == targetWarrantyID },
                sortBy: [
                    SortDescriptor(\.archivedDate, order: .reverse),
                    SortDescriptor(\.createdAt, order: .reverse)
                ]
            )
            return try modelContext.fetch(descriptor).map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "按保修记录查询文档索引失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：新增或更新文档索引元信息。
    /// 【边界条件】：关联的 `linkedAssetID` 存在时会同步建立关系指针。
    /// 【副作用说明】：写入本地 SQLite 数据库。
    public func save(_ document: DocumentRecordEntity) async throws {
        do {
            let targetID = document.id
            var descriptor = FetchDescriptor<DocumentPersistenceRecord>(
                predicate: #Predicate { $0.id == targetID }
            )
            descriptor.fetchLimit = 1
            let record: DocumentPersistenceRecord
            if let existing = try modelContext.fetch(descriptor).first {
                record = existing
            } else {
                record = DocumentPersistenceRecord(id: document.id)
                modelContext.insert(record)
            }
            let assetRecord = try fetchAssetRecord(id: document.linkedAssetID)
            PersistenceRecordMappers.apply(document, to: record, asset: assetRecord)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "保存文档索引失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：删除指定文档索引记录。
    /// 【边界条件】：记录不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除数据库索引记录，不包含物理文件清除。
    public func delete(id: UUID) async throws {
        let targetID = id
        var descriptor = FetchDescriptor<DocumentPersistenceRecord>(
            predicate: #Predicate { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        let target: DocumentPersistenceRecord?
        do {
            target = try modelContext.fetch(descriptor).first
        } catch {
            throw HearthError.persistenceFailure(reason: "检索待删除文档索引失败：\(error.localizedDescription)")
        }

        guard let target else {
            throw HearthError.recordNotFound(entityName: "Document", id: id)
        }

        do {
            modelContext.delete(target)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "删除文档索引失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：内部辅助查询关联资产持久化对象。
    /// 【边界条件】：`id == nil` 时返回 `nil`。
    /// 【副作用说明】：只读上下文查询。
    private func fetchAssetRecord(id: UUID?) throws -> AssetRecord? {
        guard let id else { return nil }
        let targetID = id
        var descriptor = FetchDescriptor<AssetRecord>(
            predicate: #Predicate { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }
}
