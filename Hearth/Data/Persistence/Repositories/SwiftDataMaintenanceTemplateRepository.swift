import Foundation
import SwiftData

/// 【职责说明】：基于 SwiftData `@ModelActor` 的维保方案模板仓储实现。
/// 【设计模式】：仓储模式 (Repository) + 数据映射器模式 (Data Mapper)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
@ModelActor
public actor SwiftDataMaintenanceTemplateRepository: IMaintenanceTemplateRepository {
    /// 【业务意图】：查询全部维保模板（内置优先，其后按创建时间正序）。
    /// 【边界条件】：空库返回空数组。
    /// 【副作用说明】：只读数据库查询。
    public func fetchAll() async throws -> [MaintenanceTemplateEntity] {
        do {
            let descriptor = FetchDescriptor<MaintenanceTemplateRecord>(
                sortBy: [SortDescriptor(\.createdAt, order: .forward)]
            )
            return try modelContext.fetch(descriptor)
                .map(PersistenceRecordMappers.toDomain)
                .sorted { lhs, rhs in
                    if lhs.isBuiltIn != rhs.isBuiltIn {
                        return lhs.isBuiltIn && !rhs.isBuiltIn
                    }
                    return lhs.code.localizedStandardCompare(rhs.code) == .orderedAscending
                }
        } catch {
            throw HearthError.persistenceFailure(reason: "查询维保模板库失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按主键查询单条维保模板。
    /// 【边界条件】：不存在返回 `nil`。
    /// 【副作用说明】：只读查询。
    public func fetch(byID id: UUID) async throws -> MaintenanceTemplateEntity? {
        do {
            let targetID = id
            var descriptor = FetchDescriptor<MaintenanceTemplateRecord>(
                predicate: #Predicate { $0.id == targetID }
            )
            descriptor.fetchLimit = 1
            return try modelContext.fetch(descriptor).first.map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "查询单条维保模板失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：保存（新增或更新）单条维保模板。
    /// 【边界条件】：以 `template.id` 为幂等匹配键。
    /// 【副作用说明】：写入本地 SQLite 数据库。
    public func save(_ template: MaintenanceTemplateEntity) async throws {
        do {
            try upsertRecord(template)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "保存维保模板失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：批量写入或更新多条维保模板（内置模板初始化与恢复专用）。
    /// 【边界条件】：空数组安全返回。
    /// 【副作用说明】：批量写入并提交一次上下文保存。
    public func saveBatch(_ templates: [MaintenanceTemplateEntity]) async throws {
        guard !templates.isEmpty else { return }
        do {
            for template in templates {
                try upsertRecord(template)
            }
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "批量保存维保模板失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：删除指定维保模板记录。
    /// 【边界条件】：不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：从本地数据库移除记录。
    public func delete(id: UUID) async throws {
        let targetID = id
        var descriptor = FetchDescriptor<MaintenanceTemplateRecord>(
            predicate: #Predicate { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        let target: MaintenanceTemplateRecord?
        do {
            target = try modelContext.fetch(descriptor).first
        } catch {
            throw HearthError.persistenceFailure(reason: "检索待删除模板失败：\(error.localizedDescription)")
        }

        guard let target else {
            throw HearthError.recordNotFound(entityName: "MaintenanceTemplate", id: id)
        }

        do {
            modelContext.delete(target)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "删除维保模板失败：\(error.localizedDescription)")
        }
    }

    private func upsertRecord(_ template: MaintenanceTemplateEntity) throws {
        let targetID = template.id
        var descriptor = FetchDescriptor<MaintenanceTemplateRecord>(
            predicate: #Predicate { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        let record: MaintenanceTemplateRecord
        if let existing = try modelContext.fetch(descriptor).first {
            record = existing
        } else {
            record = MaintenanceTemplateRecord(id: template.id)
            modelContext.insert(record)
        }
        PersistenceRecordMappers.apply(template, to: record)
    }
}
