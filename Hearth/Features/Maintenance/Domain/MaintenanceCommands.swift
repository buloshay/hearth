import Foundation

/// 【职责说明】：新建或下发维保计划命令，执行入库及提醒排程，支持一键撤销安全移除。
/// 【设计模式】：命令模式 (Command)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class CreateMaintenanceTaskCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "CreateMaintenanceTask"
    public let completionHapticCue: HapticCue? = .blueprintSnap

    private let task: MaintenanceTaskEntity
    private let service: any IMaintenancePlanService
    private var createdTask: MaintenanceTaskEntity?

    /// 【业务意图】：构造新建维保计划命令。
    /// 【边界条件】：校验与状态评估由 `service` 统一完成。
    /// 【副作用说明】：无立即副作用。
    public init(task: MaintenanceTaskEntity, service: any IMaintenancePlanService) {
        self.task = task
        self.service = service
    }

    /// 【业务意图】：创建计划并调度通知提醒。
    /// 【边界条件】：参数不合法抛出 `HearthError.invalidInput`。
    /// 【副作用说明】：写入任务仓储并广播 `MaintenancePlanCreatedEvent`。
    public func execute() async throws {
        createdTask = try await service.createTask(createdTask ?? task)
    }

    /// 【业务意图】：撤销新建计划并注销本地通知。
    /// 【边界条件】：若任务已不存在抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除刚创建的任务记录。
    public func undo() async throws {
        let targetID = createdTask?.id ?? task.id
        _ = try await service.deleteTask(id: targetID, purgePhotos: false)
    }
}

/// 【职责说明】：编辑维保计划属性（标题/周期/绑定资产/提前量/清单）的可撤销命令。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct UpdateMaintenanceTaskCommand: IHearthCommand {
    public let commandName: String = "UpdateMaintenanceTask"
    public let completionHapticCue: HapticCue? = .blueprintSnap

    private let before: MaintenanceTaskEntity
    private let after: MaintenanceTaskEntity
    private let service: any IMaintenancePlanService

    /// 【业务意图】：注入修改前后任务快照构造更新命令。
    /// 【边界条件】：`before.id == after.id`。
    /// 【副作用说明】：无立即副作用。
    public init(before: MaintenanceTaskEntity, after: MaintenanceTaskEntity, service: any IMaintenancePlanService) {
        self.before = before
        self.after = after
        self.service = service
    }

    /// 【业务意图】：写入编辑后计划并重建通知提醒。
    /// 【边界条件】：校验失败抛出错误。
    /// 【副作用说明】：更新仓储与通知中心。
    public func execute() async throws {
        _ = try await service.updateTask(after)
    }

    /// 【业务意图】：撤销编辑，精确恢复变更前计划参数与通知。
    /// 【边界条件】：目标任务需仍存在。
    /// 【副作用说明】：恢复任务仓储记录与通知。
    public func undo() async throws {
        _ = try await service.updateTask(before)
    }
}

/// 【职责说明】：删除维保计划命令，执行时缓存任务与全部关联历史日志，撤销时完整复原任务、日志与提醒。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class DeleteMaintenanceTaskCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "DeleteMaintenanceTask"
    public let completionHapticCue: HapticCue? = .destructiveAlert

    private let taskID: UUID
    private let service: any IMaintenancePlanService
    private var capturedTask: MaintenanceTaskEntity?
    private var capturedLogs: [MaintenanceLogEntity] = []

    /// 【业务意图】：构造删除维保计划命令（留存可撤销快照，不立即清理现场照片文件以免破坏 Undo）。
    /// 【边界条件】：执行时才会从数据库抓取完整日志快照。
    /// 【副作用说明】：无立即副作用。
    public init(taskID: UUID, service: any IMaintenancePlanService) {
        self.taskID = taskID
        self.service = service
    }

    /// 【业务意图】：执行删除并捕获删除前完整任务与历史日志。
    /// 【边界条件】：任务不存在抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除任务及其日志并清空关联本地通知。
    public func execute() async throws {
        let removed = try await service.deleteTask(id: taskID, purgePhotos: false)
        capturedTask = removed.task
        capturedLogs = removed.logs
    }

    /// 【业务意图】：无损撤销删除，完整恢复任务、所有打卡历史日志及通知队列。
    /// 【边界条件】：需先成功执行过 `execute()`。
    /// 【副作用说明】：写回本地数据库并重建通知。
    public func undo() async throws {
        guard let capturedTask else {
            throw HearthError.commandExecutionFailure(commandName: commandName, reason: "缺少待恢复的维保任务快照。")
        }
        try await service.restoreTask(capturedTask, logs: capturedLogs)
    }
}

/// 【职责说明】：执行周期维保完成打卡的可撤销命令。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class CompleteMaintenanceTaskCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "CompleteMaintenanceTask"
    public let completionHapticCue: HapticCue? = .taskComplete

    private let taskID: UUID
    private let input: MaintenanceCheckInInput
    private let service: any IMaintenancePlanService
    private var memento: MaintenanceMutationMemento?

    /// 【业务意图】：构造完成打卡命令。
    /// 【边界条件】：需在操作时点提供打卡输入载荷。
    /// 【副作用说明】：无立即副作用。
    public init(taskID: UUID, input: MaintenanceCheckInInput, service: any IMaintenancePlanService) {
        self.taskID = taskID
        self.input = input
        self.service = service
    }

    /// 【业务意图】：写入打卡日志并推进下一周期截止日期与状态。
    /// 【边界条件】：若此命令经由 `redo()` 再次执行，将通过全新日志或还原状态保证一致。
    /// 【副作用说明】：写入日志与任务、重置通知并广播 `MaintenanceTaskCompletedEvent`。
    public func execute() async throws {
        memento = try await service.completeTask(taskID: taskID, input: input)
    }

    /// 【业务意图】：撤销本次打卡，移除生成日志并恢复原截止日期、状态及本地通知。
    /// 【边界条件】：需已执行过 `execute()`。
    /// 【副作用说明】：删除日志并还原任务快照。
    public func undo() async throws {
        guard let memento else {
            throw HearthError.commandExecutionFailure(commandName: commandName, reason: "缺少打卡前状态快照。")
        }
        try await service.revertTaskChange(
            restoringTask: memento.previousTask,
            removingLogID: memento.createdLog?.id
        )
    }
}

/// 【职责说明】：补录过往历史维保记录的可撤销命令。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class BackfillMaintenanceLogCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "BackfillMaintenanceLog"
    public let completionHapticCue: HapticCue? = .blueprintSnap

    private let taskID: UUID
    private let input: MaintenanceCheckInInput
    private let service: any IMaintenancePlanService
    private var memento: MaintenanceMutationMemento?

    /// 【业务意图】：构造历史记录补录命令。
    /// 【边界条件】：支持录入任意历史时间点的耗材与费用。
    /// 【副作用说明】：无立即副作用。
    public init(taskID: UUID, input: MaintenanceCheckInInput, service: any IMaintenancePlanService) {
        self.taskID = taskID
        self.input = input
        self.service = service
    }

    /// 【业务意图】：写入历史补录日志。
    /// 【边界条件】：任务不存在抛出错误。
    /// 【副作用说明】：追加历史日志并按需更新最近完成时间。
    public func execute() async throws {
        memento = try await service.backfillLog(taskID: taskID, input: input)
    }

    /// 【业务意图】：撤销历史补录。
    /// 【边界条件】：需先成功执行 `execute()`。
    /// 【副作用说明】：移除补录日志并恢复原任务时间锚点。
    public func undo() async throws {
        guard let memento else {
            throw HearthError.commandExecutionFailure(commandName: commandName, reason: "缺少补录前状态快照。")
        }
        try await service.revertTaskChange(
            restoringTask: memento.previousTask,
            removingLogID: memento.createdLog?.id
        )
    }
}

/// 【职责说明】：跳过一次维保周期并顺延下轮日期的可撤销命令。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class SkipMaintenanceOccurrenceCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "SkipMaintenanceOccurrence"
    public let completionHapticCue: HapticCue? = .tactileTap

    private let taskID: UUID
    private let reason: String
    private let service: any IMaintenancePlanService
    private var memento: MaintenanceMutationMemento?

    /// 【业务意图】：构造跳过顺延命令。
    /// 【边界条件】：理由可选。
    /// 【副作用说明】：无立即副作用。
    public init(taskID: UUID, reason: String, service: any IMaintenancePlanService) {
        self.taskID = taskID
        self.reason = reason
        self.service = service
    }

    /// 【业务意图】：顺延一个周期并写入 `.skipped` 审计日志。
    /// 【边界条件】：任务不存在抛出错误。
    /// 【副作用说明】：更新任务排期与通知。
    public func execute() async throws {
        memento = try await service.skipOccurrence(taskID: taskID, reason: reason)
    }

    /// 【业务意图】：撤销跳过，恢复原到期日与状态并清理跳过日志。
    /// 【边界条件】：需先执行过 `execute()`。
    /// 【副作用说明】：还原任务与通知。
    public func undo() async throws {
        guard let memento else {
            throw HearthError.commandExecutionFailure(commandName: commandName, reason: "缺少跳过前状态快照。")
        }
        try await service.revertTaskChange(
            restoringTask: memento.previousTask,
            removingLogID: memento.createdLog?.id
        )
    }
}

/// 【职责说明】：手动改期维保计划日期的可撤销命令。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class RescheduleMaintenanceTaskCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "RescheduleMaintenanceTask"
    public let completionHapticCue: HapticCue? = .dialDetent

    private let taskID: UUID
    private let newDueDate: Date
    private let updateAnchor: Bool
    private let note: String
    private let service: any IMaintenancePlanService
    private var memento: MaintenanceMutationMemento?

    /// 【业务意图】：构造改期命令。
    /// 【边界条件】：支持同步更新月锚定日与改期备注。
    /// 【副作用说明】：无立即副作用。
    public init(
        taskID: UUID,
        newDueDate: Date,
        updateAnchor: Bool,
        note: String,
        service: any IMaintenancePlanService
    ) {
        self.taskID = taskID
        self.newDueDate = newDueDate
        self.updateAnchor = updateAnchor
        self.note = note
        self.service = service
    }

    /// 【业务意图】：应用新截止日期并刷新 FSM 与通知。
    /// 【边界条件】：任务不存在抛出错误。
    /// 【副作用说明】：写入任务更新与改期日志。
    public func execute() async throws {
        memento = try await service.rescheduleTask(
            taskID: taskID,
            newDueDate: newDueDate,
            updateAnchor: updateAnchor,
            note: note
        )
    }

    /// 【业务意图】：撤销改期并清理改期日志。
    /// 【边界条件】：需先执行过 `execute()`。
    /// 【副作用说明】：恢复原计划日期与状态。
    public func undo() async throws {
        guard let memento else {
            throw HearthError.commandExecutionFailure(commandName: commandName, reason: "缺少改期前状态快照。")
        }
        try await service.revertTaskChange(
            restoringTask: memento.previousTask,
            removingLogID: memento.createdLog?.id
        )
    }
}

/// 【职责说明】：暂停或恢复维保计划的可撤销命令。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class TogglePauseMaintenanceTaskCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "TogglePauseMaintenanceTask"
    public let completionHapticCue: HapticCue? = .toggleFlip

    private let taskID: UUID
    private let service: any IMaintenancePlanService
    private var memento: MaintenanceMutationMemento?

    /// 【业务意图】：构造暂停/恢复命令。
    /// 【边界条件】：无。
    /// 【副作用说明】：无立即副作用。
    public init(taskID: UUID, service: any IMaintenancePlanService) {
        self.taskID = taskID
        self.service = service
    }

    /// 【业务意图】：切换暂停状态并同步通知队列。
    /// 【边界条件】：任务不存在抛出错误。
    /// 【副作用说明】：更新持久化记录并清理/重建通知。
    public func execute() async throws {
        memento = try await service.togglePauseTask(taskID: taskID)
    }

    /// 【业务意图】：撤销暂停/恢复切换。
    /// 【边界条件】：需先执行过 `execute()`。
    /// 【副作用说明】：恢复原状态及通知。
    public func undo() async throws {
        guard let memento else {
            throw HearthError.commandExecutionFailure(commandName: commandName, reason: "缺少状态切换前快照。")
        }
        try await service.revertTaskChange(
            restoringTask: memento.previousTask,
            removingLogID: nil
        )
    }
}

/// 【职责说明】：新增或更新维保模板的可撤销命令。
/// 【设计模式】：命令模式 (Command)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct SaveMaintenanceTemplateCommand: IHearthCommand {
    public let commandName: String = "SaveMaintenanceTemplate"
    public let completionHapticCue: HapticCue? = .blueprintSnap

    private let previous: MaintenanceTemplateEntity?
    private let target: MaintenanceTemplateEntity
    private let service: any IMaintenancePlanService

    /// 【业务意图】：构造保存模板命令；新建时 `previous` 为 `nil`，编辑时传入旧快照。
    /// 【边界条件】：无。
    /// 【副作用说明】：无立即副作用。
    public init(
        previous: MaintenanceTemplateEntity?,
        target: MaintenanceTemplateEntity,
        service: any IMaintenancePlanService
    ) {
        self.previous = previous
        self.target = target
        self.service = service
    }

    /// 【业务意图】：写入新增或更新后的模板。
    /// 【边界条件】：字段须通过模板校验。
    /// 【副作用说明】：写入模板仓储。
    public func execute() async throws {
        _ = try await service.saveTemplate(target, isNew: previous == nil)
    }

    /// 【业务意图】：撤销模板创建（删除）或编辑（还原旧版本）。
    /// 【边界条件】：无。
    /// 【副作用说明】：恢复模板库状态。
    public func undo() async throws {
        if let previous {
            _ = try await service.saveTemplate(previous, isNew: false)
        } else {
            try await service.deleteTemplate(id: target.id)
        }
    }
}

/// 【职责说明】：启用或停用维保模板的可撤销命令。
/// 【设计模式】：命令模式 (Command)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct ToggleMaintenanceTemplateCommand: IHearthCommand {
    public let commandName: String = "ToggleMaintenanceTemplate"
    public let completionHapticCue: HapticCue? = .toggleFlip

    private let templateID: UUID
    private let targetEnabled: Bool
    private let service: any IMaintenancePlanService

    /// 【业务意图】：构造模板启停命令。
    /// 【边界条件】：无。
    /// 【副作用说明】：无立即副作用。
    public init(templateID: UUID, targetEnabled: Bool, service: any IMaintenancePlanService) {
        self.templateID = templateID
        self.targetEnabled = targetEnabled
        self.service = service
    }

    /// 【业务意图】：应用目标启用状态。
    /// 【边界条件】：模板不存在抛出错误。
    /// 【副作用说明】：更新模板仓储。
    public func execute() async throws {
        _ = try await service.setTemplateEnabled(id: templateID, isEnabled: targetEnabled)
    }

    /// 【业务意图】：撤销模板启停状态变更。
    /// 【边界条件】：恢复相反布尔状态。
    /// 【副作用说明】：更新模板仓储。
    public func undo() async throws {
        _ = try await service.setTemplateEnabled(id: templateID, isEnabled: !targetEnabled)
    }
}

/// 【职责说明】：删除维保模板的可撤销命令，保存完整模板快照以便误删后一键复原。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct DeleteMaintenanceTemplateCommand: IHearthCommand {
    public let commandName: String = "DeleteMaintenanceTemplate"
    public let completionHapticCue: HapticCue? = .destructiveAlert

    private let snapshot: MaintenanceTemplateEntity
    private let service: any IMaintenancePlanService

    /// 【业务意图】：注入待删除模板完整快照构造删除命令。
    /// 【边界条件】：无。
    /// 【副作用说明】：无立即副作用。
    public init(snapshot: MaintenanceTemplateEntity, service: any IMaintenancePlanService) {
        self.snapshot = snapshot
        self.service = service
    }

    /// 【业务意图】：从仓储删除指定模板。
    /// 【边界条件】：目标不存在抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：移除持久化记录。
    public func execute() async throws {
        try await service.deleteTemplate(id: snapshot.id)
    }

    /// 【业务意图】：撤销删除，按原快照写回模板库。
    /// 【边界条件】：无。
    /// 【副作用说明】：恢复模板持久化记录。
    public func undo() async throws {
        _ = try await service.saveTemplate(snapshot, isNew: true)
    }
}
