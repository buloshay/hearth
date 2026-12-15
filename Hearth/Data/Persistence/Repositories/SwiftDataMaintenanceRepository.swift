import Foundation
import SwiftData

/// 【职责说明】：基于 SwiftData `@ModelActor` 的维保任务与打卡日志仓储实现。
/// 【设计模式】：仓储模式 (Repository) + 数据映射器模式 (Data Mapper)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
@ModelActor
public actor SwiftDataMaintenanceRepository: IMaintenanceRepository {
    /// 【业务意图】：查询全部维保计划任务列表。
    /// 【边界条件】：按创建时间正序返回，空库返回空数组。
    /// 【副作用说明】：只读数据库查询。
    public func fetchAllTasks() async throws -> [MaintenanceTaskEntity] {
        do {
            let descriptor = FetchDescriptor<MaintenanceTaskRecord>(
                sortBy: [SortDescriptor(\.createdAt, order: .forward)]
            )
            return try modelContext.fetch(descriptor).map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "查询维保任务失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按任务 ID 查询单条维保计划。
    /// 【边界条件】：不存在返回 `nil`。
    /// 【副作用说明】：只读查询。
    public func fetchTask(byID id: UUID) async throws -> MaintenanceTaskEntity? {
        do {
            let targetID = id
            var descriptor = FetchDescriptor<MaintenanceTaskRecord>(
                predicate: #Predicate { $0.id == targetID }
            )
            descriptor.fetchLimit = 1
            return try modelContext.fetch(descriptor).first.map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "查询单条维保任务失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按所属资产筛选维保任务。
    /// 【边界条件】：无匹配任务时返回空数组。
    /// 【副作用说明】：只读查询。
    public func fetchTasks(forAssetID assetID: UUID) async throws -> [MaintenanceTaskEntity] {
        do {
            let targetAssetID: UUID? = assetID
            let descriptor = FetchDescriptor<MaintenanceTaskRecord>(
                predicate: #Predicate { $0.assetID == targetAssetID },
                sortBy: [SortDescriptor(\.createdAt, order: .forward)]
            )
            return try modelContext.fetch(descriptor).map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "按资产查询维保任务失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：新增或更新维保计划任务。
    /// 【边界条件】：自动匹配同一上下文中关联的 `AssetRecord`。
    /// 【副作用说明】：写入本地 SQLite 数据库。
    public func saveTask(_ task: MaintenanceTaskEntity) async throws {
        do {
            let targetID = task.id
            var descriptor = FetchDescriptor<MaintenanceTaskRecord>(
                predicate: #Predicate { $0.id == targetID }
            )
            descriptor.fetchLimit = 1
            let record: MaintenanceTaskRecord
            if let existing = try modelContext.fetch(descriptor).first {
                record = existing
            } else {
                record = MaintenanceTaskRecord(id: task.id)
                modelContext.insert(record)
            }
            let assetRecord = try fetchAssetRecord(id: task.assetID)
            PersistenceRecordMappers.apply(task, to: record, asset: assetRecord)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "保存维保任务失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：删除指定维保任务并级联移除其下属打卡日志。
    /// 【边界条件】：任务不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除本地持久化记录。
    public func deleteTask(id: UUID) async throws {
        let targetID = id
        var descriptor = FetchDescriptor<MaintenanceTaskRecord>(
            predicate: #Predicate { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        let target: MaintenanceTaskRecord?
        do {
            target = try modelContext.fetch(descriptor).first
        } catch {
            throw HearthError.persistenceFailure(reason: "检索待删除维保任务失败：\(error.localizedDescription)")
        }

        guard let target else {
            throw HearthError.recordNotFound(entityName: "MaintenanceTask", id: id)
        }

        do {
            modelContext.delete(target)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "删除维保任务失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：为指定维保任务追加一条完成打卡日志。
    /// 【边界条件】：必须能检索到对应 `MaintenanceTaskRecord`，否则抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：插入新日志记录并保存上下文。
    public func appendLog(_ log: MaintenanceLogEntity) async throws {
        let taskID = log.taskID
        var taskDescriptor = FetchDescriptor<MaintenanceTaskRecord>(
            predicate: #Predicate { $0.id == taskID }
        )
        taskDescriptor.fetchLimit = 1
        let taskRecord: MaintenanceTaskRecord?
        do {
            taskRecord = try modelContext.fetch(taskDescriptor).first
        } catch {
            throw HearthError.persistenceFailure(reason: "查询日志所属任务失败：\(error.localizedDescription)")
        }

        guard let taskRecord else {
            throw HearthError.recordNotFound(entityName: "MaintenanceTask", id: log.taskID)
        }

        do {
            let logRecord = MaintenanceLogRecord(id: log.id)
            modelContext.insert(logRecord)
            PersistenceRecordMappers.apply(log, to: logRecord, task: taskRecord)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "写入维保日志失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：幂等保存（新增或更新）一条维保历史日志。
    /// 【边界条件】：对应 `log.taskID` 的任务必须存在，否则抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：写入本地持久化记录。
    public func saveLog(_ log: MaintenanceLogEntity) async throws {
        let taskID = log.taskID
        var taskDescriptor = FetchDescriptor<MaintenanceTaskRecord>(
            predicate: #Predicate { $0.id == taskID }
        )
        taskDescriptor.fetchLimit = 1
        let taskRecord: MaintenanceTaskRecord?
        do {
            taskRecord = try modelContext.fetch(taskDescriptor).first
        } catch {
            throw HearthError.persistenceFailure(reason: "查询日志所属任务失败：\(error.localizedDescription)")
        }

        guard let taskRecord else {
            throw HearthError.recordNotFound(entityName: "MaintenanceTask", id: log.taskID)
        }

        do {
            let logID = log.id
            var logDescriptor = FetchDescriptor<MaintenanceLogRecord>(
                predicate: #Predicate { $0.id == logID }
            )
            logDescriptor.fetchLimit = 1
            let logRecord: MaintenanceLogRecord
            if let existing = try modelContext.fetch(logDescriptor).first {
                logRecord = existing
            } else {
                logRecord = MaintenanceLogRecord(id: log.id)
                modelContext.insert(logRecord)
            }
            PersistenceRecordMappers.apply(log, to: logRecord, task: taskRecord)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "保存维保日志失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：删除指定维保历史记录（常用于打卡/补录命令撤销）。
    /// 【边界条件】：日志不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：从本地数据库删除日志行。
    public func deleteLog(id: UUID) async throws {
        let targetID = id
        var descriptor = FetchDescriptor<MaintenanceLogRecord>(
            predicate: #Predicate { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        let target: MaintenanceLogRecord?
        do {
            target = try modelContext.fetch(descriptor).first
        } catch {
            throw HearthError.persistenceFailure(reason: "检索待删除维保日志失败：\(error.localizedDescription)")
        }

        guard let target else {
            throw HearthError.recordNotFound(entityName: "MaintenanceLog", id: id)
        }

        do {
            modelContext.delete(target)
            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "删除维保日志失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按完成时间倒序拉取全屋所有维保历史日志。
    /// 【边界条件】：空库返回空数组。
    /// 【副作用说明】：只读数据库查询。
    public func fetchAllLogs() async throws -> [MaintenanceLogEntity] {
        do {
            let descriptor = FetchDescriptor<MaintenanceLogRecord>(
                sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
            )
            return try modelContext.fetch(descriptor).map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "查询全部维保历史日志失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按完成时间倒序拉取指定任务的历史打卡日志。
    /// 【边界条件】：无日志时返回空数组。
    /// 【副作用说明】：只读数据库查询。
    public func fetchLogs(forTaskID taskID: UUID) async throws -> [MaintenanceLogEntity] {
        do {
            let targetTaskID = taskID
            let descriptor = FetchDescriptor<MaintenanceLogRecord>(
                predicate: #Predicate { $0.taskID == targetTaskID },
                sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
            )
            return try modelContext.fetch(descriptor).map(PersistenceRecordMappers.toDomain)
        } catch {
            throw HearthError.persistenceFailure(reason: "查询维保历史日志失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：批量查询多条维保任务关联的全部打卡日志。
    /// 【边界条件】：`taskIDs` 为空直接返回空数组。
    /// 【副作用说明】：只读查询。
    public func fetchLogs(forTaskIDs taskIDs: [UUID]) async throws -> [MaintenanceLogEntity] {
        guard !taskIDs.isEmpty else { return [] }
        let idSet = Set(taskIDs)
        let all = try await fetchAllLogs()
        return all.filter { idSet.contains($0.taskID) }
    }

    /// 【业务意图】：在单一持久化动作内原子恢复任务及其历史打卡日志集合（支撑删除任务命令撤销）。
    /// 【边界条件】：按主键幂等覆盖恢复。
    /// 【副作用说明】：写入本地 SQLite 数据库。
    public func restoreTaskWithLogs(_ task: MaintenanceTaskEntity, logs: [MaintenanceLogEntity]) async throws {
        do {
            let targetTaskID = task.id
            var taskDescriptor = FetchDescriptor<MaintenanceTaskRecord>(
                predicate: #Predicate { $0.id == targetTaskID }
            )
            taskDescriptor.fetchLimit = 1
            let taskRecord: MaintenanceTaskRecord
            if let existing = try modelContext.fetch(taskDescriptor).first {
                taskRecord = existing
            } else {
                taskRecord = MaintenanceTaskRecord(id: task.id)
                modelContext.insert(taskRecord)
            }
            let assetRecord = try fetchAssetRecord(id: task.assetID)
            PersistenceRecordMappers.apply(task, to: taskRecord, asset: assetRecord)

            for log in logs {
                let targetLogID = log.id
                var logDescriptor = FetchDescriptor<MaintenanceLogRecord>(
                    predicate: #Predicate { $0.id == targetLogID }
                )
                logDescriptor.fetchLimit = 1
                let logRecord: MaintenanceLogRecord
                if let existingLog = try modelContext.fetch(logDescriptor).first {
                    logRecord = existingLog
                } else {
                    logRecord = MaintenanceLogRecord(id: log.id)
                    modelContext.insert(logRecord)
                }
                PersistenceRecordMappers.apply(log, to: logRecord, task: taskRecord)
            }

            try modelContext.save()
        } catch {
            throw HearthError.persistenceFailure(reason: "恢复维保任务与历史日志失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：按标识查找关联资产记录。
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
