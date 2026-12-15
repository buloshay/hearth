import Foundation

/// 【职责说明】：维保完成打卡与补录历史记录的输入载荷值对象。
/// 【设计模式】：值对象模式 (Value Object) / 参数对象 (Parameter Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenanceCheckInInput: Sendable, Equatable {
    /// 打卡或补录发生时间。
    public var completedAt: Date
    /// 本次实际费用（可选）。
    public var cost: MonetaryAmount?
    /// 实际使用的耗材或配件描述。
    public var consumablesUsed: String
    /// 操作备注。
    public var performerNote: String
    /// 现场凭证照片引用。
    public var photos: [AssetPhotoReference]
    /// 实际耗费时长（分钟，可选）。
    public var durationMinutes: Int?

    /// 【业务意图】：构造打卡或补录提交载荷。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        completedAt: Date,
        cost: MonetaryAmount? = nil,
        consumablesUsed: String = "",
        performerNote: String = "",
        photos: [AssetPhotoReference] = [],
        durationMinutes: Int? = nil
    ) {
        self.completedAt = completedAt
        self.cost = cost
        self.consumablesUsed = consumablesUsed
        self.performerNote = performerNote
        self.photos = photos
        self.durationMinutes = durationMinutes
    }
}

/// 【职责说明】：完成打卡/补录/跳过/改期操作返回的原子状态快照，供 Command 撤销精准回滚使用。
/// 【设计模式】：备忘录模式 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenanceMutationMemento: Sendable, Equatable {
    /// 变更前任务快照。
    public let previousTask: MaintenanceTaskEntity
    /// 变更后任务快照。
    public let updatedTask: MaintenanceTaskEntity
    /// 伴随产生的历史日志（如有）。
    public let createdLog: MaintenanceLogEntity?

    /// 【业务意图】：构造维保变更备忘录。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        previousTask: MaintenanceTaskEntity,
        updatedTask: MaintenanceTaskEntity,
        createdLog: MaintenanceLogEntity?
    ) {
        self.previousTask = previousTask
        self.updatedTask = updatedTask
        self.createdLog = createdLog
    }
}

/// 【职责说明】：维保计划与模板业务编排服务接口，隔离命令层/视图模型层与底层仓储及通知中心细节。
/// 【设计模式】：外观模式 (Facade) + 领域服务接口。
/// 【设计原则】：遵循依赖倒置原则(DIP)与接口隔离原则(ISP)。
public protocol IMaintenancePlanService: Sendable {
    /// 【业务意图】：幂等确保内置 26 个标准维保模板首次初始化入库。
    /// 【边界条件】：已初始化过（受 `UserDefaults` 标记保护）则跳过重复写入，保留用户停用或微调状态。
    /// 【副作用说明】：首次运行写入内置模板至 `IMaintenanceTemplateRepository`。
    func ensureBuiltInTemplatesSeeded() async throws

    /// 【业务意图】：恢复并补齐所有系统内置模板至默认启用状态（保留用户自建模板）。
    /// 【边界条件】：内置模板以固定 UUID 覆盖还原。
    /// 【副作用说明】：批量写入模板仓储并广播 `MaintenanceTemplateChangedEvent`。
    func restoreBuiltInTemplates() async throws

    /// 【业务意图】：保存新建或编辑后的维保模板。
    /// 【边界条件】：执行 `MaintenanceValidator.validateTemplate` 校验。
    /// 【副作用说明】：写入模板仓储并广播 `MaintenanceTemplateChangedEvent`。
    func saveTemplate(_ template: MaintenanceTemplateEntity, isNew: Bool) async throws -> MaintenanceTemplateEntity

    /// 【业务意图】：切换模板启用或停用状态。
    /// 【边界条件】：模板不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：更新模板仓储并广播 `MaintenanceTemplateChangedEvent`。
    func setTemplateEnabled(id: UUID, isEnabled: Bool) async throws -> MaintenanceTemplateEntity

    /// 【业务意图】：删除指定模板。
    /// 【边界条件】：模板不存在抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：移除持久化记录并广播 `MaintenanceTemplateChangedEvent`。
    func deleteTemplate(id: UUID) async throws

    /// 【业务意图】：根据维保模板与可选绑定资产/房间生成可直接用于编辑或一键下发的任务草稿。
    /// 【边界条件】：下发后 `nextDueDate` 默认按当前时间起算一个默认周期（或即时排期）。
    /// 【副作用说明】：纯内存构造，无副作用。
    func makeTaskDraft(
        from template: MaintenanceTemplateEntity,
        asset: AssetEntity?,
        room: RoomEntity?,
        referenceDate: Date?
    ) -> MaintenanceTaskEntity

    /// 【业务意图】：创建并下发一条维保计划任务，同步状态与本地通知。
    /// 【边界条件】：执行校验并依据当前时钟重算状态机初始态。
    /// 【副作用说明】：写入仓储、排程通知并广播 `MaintenancePlanCreatedEvent`。
    func createTask(_ task: MaintenanceTaskEntity) async throws -> MaintenanceTaskEntity

    /// 【业务意图】：更新已有维保计划任务并重新同步提醒队列。
    /// 【边界条件】：任务不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：写入仓储、刷新通知并广播 `MaintenancePlanUpdatedEvent`。
    func updateTask(_ task: MaintenanceTaskEntity) async throws -> MaintenanceTaskEntity

    /// 【业务意图】：删除维保计划（连带清理关联打卡照片二进制文件与待发通知），并返回删除前日志快照以便撤销。
    /// 【边界条件】：任务不存在抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除持久化任务与日志、清理通知并广播 `MaintenancePlanDeletedEvent`。
    @discardableResult
    func deleteTask(id: UUID, purgePhotos: Bool) async throws -> (task: MaintenanceTaskEntity, logs: [MaintenanceLogEntity])

    /// 【业务意图】：完整恢复此前被删除的任务及其历史日志集合（专供删除命令撤销）。
    /// 【边界条件】：任务记录与日志按原 ID 恢复。
    /// 【副作用说明】：写入仓储、重建通知并广播 `MaintenancePlanCreatedEvent`。
    func restoreTask(_ task: MaintenanceTaskEntity, logs: [MaintenanceLogEntity]) async throws

    /// 【业务意图】：执行一次正式维保完成打卡，写入日志、按周期推算下次到期日、流转状态机、刷新通知并广播事件。
    /// 【边界条件】：任务不存在抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：写入日志与任务、更新通知并广播 `MaintenanceTaskCompletedEvent`。
    func completeTask(taskID: UUID, input: MaintenanceCheckInInput) async throws -> MaintenanceMutationMemento

    /// 【业务意图】：补录一次过往历史维保记录；若补录时间比当前 `lastCompletedAt` 更新，同步更新最近完成锚点。
    /// 【边界条件】：不强行改动未来已排期的 `nextDueDate`（除非尚无下次排期或补录较新导致推进）。
    /// 【副作用说明】：写入日志、按需更新任务并广播 `MaintenanceTaskCompletedEvent`。
    func backfillLog(taskID: UUID, input: MaintenanceCheckInInput) async throws -> MaintenanceMutationMemento

    /// 【业务意图】：跳过本次维保周期并向后顺延一个周期，记录 `.skipped` 追踪日志。
    /// 【边界条件】：任务不存在抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：更新任务截止日、写入跳过日志、重置通知并广播 `MaintenancePlanSkippedEvent`。
    func skipOccurrence(taskID: UUID, reason: String) async throws -> MaintenanceMutationMemento

    /// 【业务意图】：手动将计划改期至指定新日期，重算状态机并可选择同步锚定日。
    /// 【边界条件】：任务不存在抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：更新任务、写入 `.rescheduled` 日志、更新通知并广播 `MaintenancePlanRescheduledEvent`。
    func rescheduleTask(
        taskID: UUID,
        newDueDate: Date,
        updateAnchor: Bool,
        note: String
    ) async throws -> MaintenanceMutationMemento

    /// 【业务意图】：切换维保任务的暂停与恢复状态。
    /// 【边界条件】：恢复时自动按当前时间评估为 `.scheduled` / `.dueSoon` / `.overdue`。
    /// 【副作用说明】：更新任务、增删通知并广播 `MaintenancePlanUpdatedEvent`。
    func togglePauseTask(taskID: UUID) async throws -> MaintenanceMutationMemento

    /// 【业务意图】：通用原子回滚方法，将任务恢复至 `restoringTask` 并按需移除伴随生成的日志（供打卡/跳过/改期撤销）。
    /// 【边界条件】：日志已被删除时安全忽略。
    /// 【副作用说明】：写回任务快照、删除日志并同步本地通知。
    func revertTaskChange(restoringTask: MaintenanceTaskEntity, removingLogID: UUID?) async throws

    /// 【业务意图】：巡检全屋非暂停维保任务状态，对新检测到的逾期任务广播 `MaintenancePlanOverdueDetectedEvent` 并全量同步通知。
    /// 【边界条件】：对已经处于 `.overdue` 的任务不重复刷屏告警。
    /// 【副作用说明】：按需更新任务状态至仓储、广播逾期事件并刷新通知队列。
    func refreshStatusesAndDetectOverdue(asOf now: Date?) async throws -> [MaintenanceTaskEntity]
}

/// 【职责说明】：维保计划核心业务编排服务实现，统筹领域校验、调度引擎、SwiftData 仓储、照片沙盒、本地通知与事件总线。
/// 【设计模式】：外观模式 (Facade) + 领域服务 (Domain Service) + 备忘录制造者。
/// 【设计原则】：遵循单一职责原则(SRP)、依赖倒置原则(DIP)与迪米特法则(LoD)。
public final class MaintenancePlanService: IMaintenancePlanService, @unchecked Sendable {
    private enum PreferenceKey {
        static let hasSeededBuiltInTemplates = "hearth.maintenance.hasSeededBuiltInTemplates"
    }

    private let maintenanceRepository: any IMaintenanceRepository
    private let templateRepository: any IMaintenanceTemplateRepository
    private let assetRepository: any IAssetRepository
    private let photoStore: any IAssetPhotoStore
    private let notificationScheduler: any IMaintenanceNotificationScheduler
    private let scheduleEngine: MaintenanceScheduleEngine
    private let eventBus: any IDomainEventBus
    private let clock: any IClock
    private let idGenerator: any IIDGenerator
    private let userDefaults: UserDefaults

    /// 【业务意图】：注入全套抽象依赖构建维保业务编排服务。
    /// 【边界条件】：测试应传入隔离的 `UserDefaults` 与内存仓储/通知替身。
    /// 【副作用说明】：无立即磁盘或网络副作用。
    public init(
        maintenanceRepository: any IMaintenanceRepository,
        templateRepository: any IMaintenanceTemplateRepository,
        assetRepository: any IAssetRepository,
        photoStore: any IAssetPhotoStore,
        notificationScheduler: any IMaintenanceNotificationScheduler,
        scheduleEngine: MaintenanceScheduleEngine,
        eventBus: any IDomainEventBus,
        clock: any IClock,
        idGenerator: any IIDGenerator,
        userDefaults: UserDefaults = .standard
    ) {
        self.maintenanceRepository = maintenanceRepository
        self.templateRepository = templateRepository
        self.assetRepository = assetRepository
        self.photoStore = photoStore
        self.notificationScheduler = notificationScheduler
        self.scheduleEngine = scheduleEngine
        self.eventBus = eventBus
        self.clock = clock
        self.idGenerator = idGenerator
        self.userDefaults = userDefaults
    }

    public func ensureBuiltInTemplatesSeeded() async throws {
        let alreadySeeded = userDefaults.bool(forKey: PreferenceKey.hasSeededBuiltInTemplates)
        let existing = try await templateRepository.fetchAll()
        if alreadySeeded && !existing.isEmpty {
            return
        }
        let existingIDs = Set(existing.map(\.id))
        let builtIns = BuiltInMaintenanceTemplateCatalog.makeTemplates(referenceDate: clock.now())
        let missing = builtIns.filter { !existingIDs.contains($0.id) }
        if !missing.isEmpty {
            try await templateRepository.saveBatch(missing)
        }
        userDefaults.set(true, forKey: PreferenceKey.hasSeededBuiltInTemplates)
    }

    public func restoreBuiltInTemplates() async throws {
        let now = clock.now()
        let builtIns = BuiltInMaintenanceTemplateCatalog.makeTemplates(referenceDate: now)
        try await templateRepository.saveBatch(builtIns)
        userDefaults.set(true, forKey: PreferenceKey.hasSeededBuiltInTemplates)

        if let first = builtIns.first {
            await eventBus.publish(
                MaintenanceTemplateChangedEvent(
                    eventID: idGenerator.nextID(),
                    occurredAt: now,
                    templateID: first.id,
                    code: "ALL-BUILTIN",
                    title: "已恢复 \(builtIns.count) 项内置标准模板",
                    changeKind: .restored
                )
            )
        }
    }

    public func saveTemplate(_ template: MaintenanceTemplateEntity, isNew: Bool) async throws -> MaintenanceTemplateEntity {
        try MaintenanceValidator.validateTemplate(template)
        let now = clock.now()
        var normalized = template
        normalized.code = template.code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        normalized.title = template.title.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.guidanceNote = template.guidanceNote.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.updatedAt = now

        try await templateRepository.save(normalized)
        await eventBus.publish(
            MaintenanceTemplateChangedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                templateID: normalized.id,
                code: normalized.code,
                title: normalized.title,
                changeKind: isNew ? .created : .updated
            )
        )
        return normalized
    }

    public func setTemplateEnabled(id: UUID, isEnabled: Bool) async throws -> MaintenanceTemplateEntity {
        guard var existing = try await templateRepository.fetch(byID: id) else {
            throw HearthError.recordNotFound(entityName: "MaintenanceTemplate", id: id)
        }
        let now = clock.now()
        existing.isEnabled = isEnabled
        existing.updatedAt = now
        try await templateRepository.save(existing)
        await eventBus.publish(
            MaintenanceTemplateChangedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                templateID: existing.id,
                code: existing.code,
                title: existing.title,
                changeKind: .toggled
            )
        )
        return existing
    }

    public func deleteTemplate(id: UUID) async throws {
        guard let existing = try await templateRepository.fetch(byID: id) else {
            throw HearthError.recordNotFound(entityName: "MaintenanceTemplate", id: id)
        }
        try await templateRepository.delete(id: id)
        await eventBus.publish(
            MaintenanceTemplateChangedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: clock.now(),
                templateID: existing.id,
                code: existing.code,
                title: existing.title,
                changeKind: .deleted
            )
        )
    }

    public func makeTaskDraft(
        from template: MaintenanceTemplateEntity,
        asset: AssetEntity?,
        room: RoomEntity?,
        referenceDate: Date? = nil
    ) -> MaintenanceTaskEntity {
        let now = referenceDate ?? clock.now()
        let firstDueDate = FixedIntervalRecurrenceStrategy().nextDueDate(
            from: now,
            rule: template.defaultRecurrenceRule,
            anchorDayOfMonth: Calendar(identifier: .gregorian).component(.day, from: now)
        )
        let anchorDay = Calendar(identifier: .gregorian).component(.day, from: firstDueDate)
        let resolvedRoomID = room?.id ?? asset?.roomID
        var draft = MaintenanceTaskEntity(
            id: idGenerator.nextID(),
            assetID: asset?.id,
            roomID: resolvedRoomID,
            title: template.title,
            templateCode: template.code,
            state: .scheduled,
            recurrenceRule: template.defaultRecurrenceRule,
            nextDueDate: firstDueDate,
            lastCompletedAt: nil,
            reminderLeadDays: template.reminderLeadDays,
            checklistSteps: template.checklistSteps,
            createdAt: now,
            updatedAt: now,
            category: template.category,
            estimatedDurationMinutes: template.estimatedDurationMinutes,
            guidanceNote: template.guidanceNote,
            requiredToolsAndConsumables: template.requiredToolsAndConsumables,
            isReminderEnabled: true,
            reminderHour: 9,
            reminderMinute: 0,
            anchorDayOfMonth: anchorDay,
            notes: ""
        )
        draft.state = scheduleEngine.evaluateState(for: draft, asOf: now)
        return draft
    }

    public func createTask(_ task: MaintenanceTaskEntity) async throws -> MaintenanceTaskEntity {
        try MaintenanceValidator.validateTask(task)
        let now = clock.now()
        var normalized = task
        normalized.title = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.updatedAt = now
        if normalized.anchorDayOfMonth == nil, let due = normalized.nextDueDate {
            normalized.anchorDayOfMonth = Calendar(identifier: .gregorian).component(.day, from: due)
        }
        if normalized.state != .paused {
            normalized.state = scheduleEngine.evaluateState(for: normalized, asOf: now)
        }

        try await maintenanceRepository.saveTask(normalized)
        await syncNotificationForTask(normalized)

        await eventBus.publish(
            MaintenancePlanCreatedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                taskID: normalized.id,
                title: normalized.title,
                assetID: normalized.assetID,
                roomID: normalized.roomID,
                templateCode: normalized.templateCode,
                category: normalized.category,
                nextDueDate: normalized.nextDueDate,
                recurrenceRule: normalized.recurrenceRule
            )
        )
        return normalized
    }

    public func updateTask(_ task: MaintenanceTaskEntity) async throws -> MaintenanceTaskEntity {
        try MaintenanceValidator.validateTask(task)
        guard let existing = try await maintenanceRepository.fetchTask(byID: task.id) else {
            throw HearthError.recordNotFound(entityName: "MaintenanceTask", id: task.id)
        }
        let now = clock.now()
        var normalized = task
        normalized.title = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.updatedAt = now
        if normalized.state != .paused {
            let evaluated = scheduleEngine.evaluateState(for: normalized, asOf: now)
            normalized.state = try scheduleEngine.applyValidatedTransition(from: existing.state, to: evaluated)
        }

        try await maintenanceRepository.saveTask(normalized)
        await syncNotificationForTask(normalized)

        await eventBus.publish(
            MaintenancePlanUpdatedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                taskID: normalized.id,
                title: normalized.title,
                previousState: existing.state,
                newState: normalized.state,
                nextDueDate: normalized.nextDueDate
            )
        )
        return normalized
    }

    @discardableResult
    public func deleteTask(
        id: UUID,
        purgePhotos: Bool = false
    ) async throws -> (task: MaintenanceTaskEntity, logs: [MaintenanceLogEntity]) {
        guard let existing = try await maintenanceRepository.fetchTask(byID: id) else {
            throw HearthError.recordNotFound(entityName: "MaintenanceTask", id: id)
        }
        let logs = try await maintenanceRepository.fetchLogs(forTaskID: id)
        try await maintenanceRepository.deleteTask(id: id)
        await notificationScheduler.removeReminders(forTaskID: id)

        if purgePhotos {
            let photos = logs.flatMap(\.photos)
            if !photos.isEmpty {
                try? await photoStore.deletePhotos(photos)
            }
        }

        await eventBus.publish(
            MaintenancePlanDeletedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: clock.now(),
                taskID: existing.id,
                title: existing.title,
                assetID: existing.assetID
            )
        )
        return (existing, logs)
    }

    public func restoreTask(_ task: MaintenanceTaskEntity, logs: [MaintenanceLogEntity]) async throws {
        try await maintenanceRepository.restoreTaskWithLogs(task, logs: logs)
        await syncNotificationForTask(task)
        await eventBus.publish(
            MaintenancePlanCreatedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: clock.now(),
                taskID: task.id,
                title: task.title,
                assetID: task.assetID,
                roomID: task.roomID,
                templateCode: task.templateCode,
                category: task.category,
                nextDueDate: task.nextDueDate,
                recurrenceRule: task.recurrenceRule
            )
        )
    }

    public func completeTask(taskID: UUID, input: MaintenanceCheckInInput) async throws -> MaintenanceMutationMemento {
        guard let previousTask = try await maintenanceRepository.fetchTask(byID: taskID) else {
            throw HearthError.recordNotFound(entityName: "MaintenanceTask", id: taskID)
        }
        let now = clock.now()
        let updatedTask = try scheduleEngine.computeNextCycleAfterCompletion(
            task: previousTask,
            completedAt: input.completedAt,
            evaluatedAsOf: now
        )

        let log = MaintenanceLogEntity(
            id: idGenerator.nextID(),
            taskID: taskID,
            completedAt: input.completedAt,
            cost: input.cost,
            performerNote: input.performerNote.trimmingCharacters(in: .whitespacesAndNewlines),
            attachmentDocumentIDs: [],
            consumablesUsed: input.consumablesUsed.trimmingCharacters(in: .whitespacesAndNewlines),
            photos: input.photos,
            logKind: .completed,
            durationMinutes: input.durationMinutes
        )

        try await maintenanceRepository.saveTask(updatedTask)
        try await maintenanceRepository.appendLog(log)
        await syncNotificationForTask(updatedTask)

        await eventBus.publish(
            MaintenanceTaskCompletedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                taskID: updatedTask.id,
                logID: log.id,
                nextDueDate: updatedTask.nextDueDate,
                assetID: updatedTask.assetID,
                taskTitle: updatedTask.title,
                cost: log.cost,
                logKind: .completed
            )
        )

        return MaintenanceMutationMemento(previousTask: previousTask, updatedTask: updatedTask, createdLog: log)
    }

    public func backfillLog(taskID: UUID, input: MaintenanceCheckInInput) async throws -> MaintenanceMutationMemento {
        guard let previousTask = try await maintenanceRepository.fetchTask(byID: taskID) else {
            throw HearthError.recordNotFound(entityName: "MaintenanceTask", id: taskID)
        }
        let now = clock.now()
        var updatedTask = previousTask
        if let currentLast = previousTask.lastCompletedAt {
            if input.completedAt > currentLast {
                updatedTask.lastCompletedAt = input.completedAt
            }
        } else {
            updatedTask.lastCompletedAt = input.completedAt
        }
        updatedTask.updatedAt = now

        let log = MaintenanceLogEntity(
            id: idGenerator.nextID(),
            taskID: taskID,
            completedAt: input.completedAt,
            cost: input.cost,
            performerNote: input.performerNote.trimmingCharacters(in: .whitespacesAndNewlines),
            attachmentDocumentIDs: [],
            consumablesUsed: input.consumablesUsed.trimmingCharacters(in: .whitespacesAndNewlines),
            photos: input.photos,
            logKind: .backfilled,
            durationMinutes: input.durationMinutes
        )

        if updatedTask != previousTask {
            try await maintenanceRepository.saveTask(updatedTask)
        }
        try await maintenanceRepository.appendLog(log)

        await eventBus.publish(
            MaintenanceTaskCompletedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                taskID: updatedTask.id,
                logID: log.id,
                nextDueDate: updatedTask.nextDueDate,
                assetID: updatedTask.assetID,
                taskTitle: updatedTask.title,
                cost: log.cost,
                logKind: .backfilled
            )
        )

        return MaintenanceMutationMemento(previousTask: previousTask, updatedTask: updatedTask, createdLog: log)
    }

    public func skipOccurrence(taskID: UUID, reason: String) async throws -> MaintenanceMutationMemento {
        guard let previousTask = try await maintenanceRepository.fetchTask(byID: taskID) else {
            throw HearthError.recordNotFound(entityName: "MaintenanceTask", id: taskID)
        }
        let now = clock.now()
        let updatedTask = try scheduleEngine.computeNextCycleAfterSkip(task: previousTask, asOf: now)
        let trimmedReason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        let noteText = trimmedReason.isEmpty ? "用户跳过本次维保，计划已自动顺延至下个周期。" : "跳过原因：\(trimmedReason)"

        let log = MaintenanceLogEntity(
            id: idGenerator.nextID(),
            taskID: taskID,
            completedAt: now,
            cost: nil,
            performerNote: noteText,
            attachmentDocumentIDs: [],
            consumablesUsed: "",
            photos: [],
            logKind: .skipped,
            durationMinutes: nil
        )

        try await maintenanceRepository.saveTask(updatedTask)
        try await maintenanceRepository.appendLog(log)
        await syncNotificationForTask(updatedTask)

        await eventBus.publish(
            MaintenancePlanSkippedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                taskID: updatedTask.id,
                title: updatedTask.title,
                previousDueDate: previousTask.nextDueDate,
                nextDueDate: updatedTask.nextDueDate,
                reason: trimmedReason
            )
        )

        return MaintenanceMutationMemento(previousTask: previousTask, updatedTask: updatedTask, createdLog: log)
    }

    public func rescheduleTask(
        taskID: UUID,
        newDueDate: Date,
        updateAnchor: Bool,
        note: String
    ) async throws -> MaintenanceMutationMemento {
        guard let previousTask = try await maintenanceRepository.fetchTask(byID: taskID) else {
            throw HearthError.recordNotFound(entityName: "MaintenanceTask", id: taskID)
        }
        let now = clock.now()
        let updatedTask = try scheduleEngine.computeRescheduledTask(
            task: previousTask,
            newDueDate: newDueDate,
            updateAnchor: updateAnchor,
            asOf: now
        )
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let formattedNew = HouseholdSnapshotProjector.formatShortDate(newDueDate)
        let logNote = trimmedNote.isEmpty
            ? "计划截止日期改期至 \(formattedNew)。"
            : "改期至 \(formattedNew) · \(trimmedNote)"

        let log = MaintenanceLogEntity(
            id: idGenerator.nextID(),
            taskID: taskID,
            completedAt: now,
            cost: nil,
            performerNote: logNote,
            attachmentDocumentIDs: [],
            consumablesUsed: "",
            photos: [],
            logKind: .rescheduled,
            durationMinutes: nil
        )

        try await maintenanceRepository.saveTask(updatedTask)
        try await maintenanceRepository.appendLog(log)
        await syncNotificationForTask(updatedTask)

        await eventBus.publish(
            MaintenancePlanRescheduledEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                taskID: updatedTask.id,
                title: updatedTask.title,
                previousDueDate: previousTask.nextDueDate,
                newDueDate: newDueDate
            )
        )

        return MaintenanceMutationMemento(previousTask: previousTask, updatedTask: updatedTask, createdLog: log)
    }

    public func togglePauseTask(taskID: UUID) async throws -> MaintenanceMutationMemento {
        guard let previousTask = try await maintenanceRepository.fetchTask(byID: taskID) else {
            throw HearthError.recordNotFound(entityName: "MaintenanceTask", id: taskID)
        }
        let now = clock.now()
        var updatedTask = previousTask
        updatedTask.updatedAt = now

        if previousTask.state == .paused {
            let evaluated = scheduleEngine.evaluateState(
                for: {
                    var tmp = previousTask
                    tmp.state = .scheduled
                    return tmp
                }(),
                asOf: now
            )
            updatedTask.state = try scheduleEngine.applyValidatedTransition(from: .paused, to: evaluated)
        } else {
            updatedTask.state = try scheduleEngine.applyValidatedTransition(from: previousTask.state, to: .paused)
        }

        try await maintenanceRepository.saveTask(updatedTask)
        await syncNotificationForTask(updatedTask)

        await eventBus.publish(
            MaintenancePlanUpdatedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                taskID: updatedTask.id,
                title: updatedTask.title,
                previousState: previousTask.state,
                newState: updatedTask.state,
                nextDueDate: updatedTask.nextDueDate
            )
        )

        return MaintenanceMutationMemento(previousTask: previousTask, updatedTask: updatedTask, createdLog: nil)
    }

    public func revertTaskChange(restoringTask: MaintenanceTaskEntity, removingLogID: UUID?) async throws {
        if let removingLogID {
            do {
                try await maintenanceRepository.deleteLog(id: removingLogID)
            } catch HearthError.recordNotFound {
                // 日志可能已被关联清理，安全忽略
            }
        }
        try await maintenanceRepository.saveTask(restoringTask)
        await syncNotificationForTask(restoringTask)

        await eventBus.publish(
            MaintenancePlanUpdatedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: clock.now(),
                taskID: restoringTask.id,
                title: restoringTask.title,
                previousState: restoringTask.state,
                newState: restoringTask.state,
                nextDueDate: restoringTask.nextDueDate
            )
        )
    }

    @discardableResult
    public func refreshStatusesAndDetectOverdue(asOf now: Date? = nil) async throws -> [MaintenanceTaskEntity] {
        let reference = now ?? clock.now()
        let tasks = try await maintenanceRepository.fetchAllTasks()
        let assets = try await assetRepository.fetchAll()
        let assetNamesByID = Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0.name) })

        var updatedList: [MaintenanceTaskEntity] = []
        for task in tasks {
            let synced = try scheduleEngine.synchronizedTask(task, asOf: reference)
            if synced.state != task.state {
                try await maintenanceRepository.saveTask(synced)
                if synced.state == .overdue, let dueDate = synced.nextDueDate {
                    let remaining = scheduleEngine.daysUntilDue(for: synced, asOf: reference) ?? -1
                    await eventBus.publish(
                        MaintenancePlanOverdueDetectedEvent(
                            eventID: idGenerator.nextID(),
                            occurredAt: reference,
                            taskID: synced.id,
                            title: synced.title,
                            assetID: synced.assetID,
                            overdueDays: max(1, abs(remaining)),
                            dueDate: dueDate
                        )
                    )
                }
            }
            updatedList.append(synced)
        }

        await notificationScheduler.syncAllReminders(for: updatedList, assetNamesByID: assetNamesByID)
        return updatedList
    }

    private func syncNotificationForTask(_ task: MaintenanceTaskEntity) async {
        let assetName: String?
        if let assetID = task.assetID {
            assetName = try? await assetRepository.fetch(byID: assetID)?.name
        } else {
            assetName = nil
        }
        await notificationScheduler.syncReminder(for: task, assetName: assetName)
    }
}
