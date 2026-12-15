import Foundation
import Observation
import UIKit

/// 【职责说明】：「维保中心」主界面顶部工作台视图模式。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum MaintenanceWorkspaceMode: String, CaseIterable, Sendable {
    /// 今日 / 本周待办总览。
    case todo
    /// 月度工程日历视图。
    case calendar
    /// 全量维保计划与多维筛选。
    case allPlans
    /// 标准与自定义维保模板库。
    case templates
    /// 保修追踪与 30 天临期预警工作台。
    case warranty
}

/// 【职责说明】：维保计划与提醒核心视图模型，协调任务/日志/模板持久化加载、状态机巡检、通知权限、日历投影与可撤销命令调度。
/// 【设计模式】：MVVM 视图模型 + 命令调度消费端 + 外观消费端。
/// 【设计原则】：遵循单一职责原则(SRP)、依赖倒置原则(DIP)与迪米特法则(LoD)。
@MainActor
@Observable
public final class MaintenanceViewModel {
    /// 组合根依赖容器。
    public let container: AppDependencyContainer
    /// 当前全屋空间列表。
    public private(set) var rooms: [RoomEntity] = []
    /// 当前全屋资产列表。
    public private(set) var assets: [AssetEntity] = []
    /// 全部维保任务计划列表。
    public private(set) var tasks: [MaintenanceTaskEntity] = []
    /// 全部维保执行日志列表（按完成时间倒序）。
    public private(set) var logs: [MaintenanceLogEntity] = []
    /// 全部维保模板列表（内置 + 自定义）。
    public private(set) var templates: [MaintenanceTemplateEntity] = []
    /// 当前保修档案（保留在维保 Tab 可选概览或关联参考）。
    public private(set) var warranties: [WarrantyRecordEntity] = []
    /// 全屋已归档文档列表（用于维保历史时间轴直接预览关联发票/工单原件）。
    public private(set) var documents: [DocumentRecordEntity] = []
    /// 首次装载态。
    public private(set) var isLoading: Bool = true
    /// 当前激活的子工作台模式。
    public var workspaceMode: MaintenanceWorkspaceMode = .todo
    /// 全部计划筛选条件。
    public var criteria: MaintenanceFilterCriteria = MaintenanceFilterCriteria()
    /// 模板库品类筛选（`nil` 表示全部品类）。
    public var selectedTemplateCategory: MaintenanceCategory?
    /// 模板库关键字筛选。
    public var templateSearchText: String = ""
    /// 日历视图当前展示月份锚点。
    public var displayedMonth: Date
    /// 日历视图当前选中日期（`startOfDay`）。
    public var selectedCalendarDate: Date
    /// 当前系统通知授权状态。
    public private(set) var notificationAuthStatus: MaintenanceNotificationAuthStatus = .notDetermined
    /// 当前队列中待投递的维保通知数量。
    public private(set) var pendingReminderCount: Int = 0
    /// 是否存在可撤销命令。
    public private(set) var canUndo: Bool = false
    /// 是否存在可重做命令。
    public private(set) var canRedo: Bool = false

    private var thumbnailMemoryCache: [UUID: Data] = [:]
    private let queryEngine: MaintenanceQueryEngine

    /// 【业务意图】：注入全局依赖容器构建维保中心视图模型。
    /// 【边界条件】：日历初始月份与选中日期默认取当前时钟当日。
    /// 【副作用说明】：无立即 I/O 副作用，由视图 `.task` 触发 `reload(showToast:)`。
    public init(
        container: AppDependencyContainer,
        queryEngine: MaintenanceQueryEngine = MaintenanceQueryEngine()
    ) {
        self.container = container
        self.queryEngine = queryEngine
        let now = container.clock.now()
        self.displayedMonth = now
        self.selectedCalendarDate = Calendar(identifier: .gregorian).startOfDay(for: now)
    }

    // MARK: - 派生投影查询

    /// 经当前筛选条件过滤与排序后的维保计划列表。
    public var filteredTasks: [MaintenanceTaskEntity] {
        queryEngine.filterTasks(tasks, criteria: criteria, assets: assets, rooms: rooms)
    }

    /// 今日 / 本周 / 逾期 / 后续分桶。
    public var todoBuckets: MaintenanceTodoBuckets {
        queryEngine.buildTodoBuckets(from: tasks, asOf: container.clock.now())
    }

    /// 当月日历投影模型。
    public var calendarProjection: MaintenanceCalendarMonthProjection {
        queryEngine.buildCalendarMonth(
            for: displayedMonth,
            tasks: tasks,
            logs: logs,
            asOf: container.clock.now()
        )
    }

    /// 选中日期对应的日历单元格模型。
    public var selectedCalendarCell: MaintenanceCalendarDayCell? {
        let targetDay = Calendar(identifier: .gregorian).startOfDay(for: selectedCalendarDate)
        return calendarProjection.cells.first { $0.date == targetDay }
    }

    /// 维保履约与成本统计指标。
    public var metricsSummary: MaintenanceMetricsSummary {
        queryEngine.summarizeMetrics(tasks: tasks, logs: logs, asOf: container.clock.now())
    }

    /// 按关键字与品类筛选后的模板列表。
    public var filteredTemplates: [MaintenanceTemplateEntity] {
        let q = templateSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return templates.filter { tpl in
            if let cat = selectedTemplateCategory, tpl.category != cat {
                return false
            }
            if !q.isEmpty {
                let hay = [tpl.title, tpl.code, tpl.guidanceNote] + tpl.requiredToolsAndConsumables
                return hay.contains { $0.localizedCaseInsensitiveContains(q) }
            }
            return true
        }
    }

    /// 按 ID 获取最新任务实体。
    public func task(byID id: UUID) -> MaintenanceTaskEntity? {
        tasks.first { $0.id == id }
    }

    /// 按任务 ID 获取时间倒序历史日志。
    public func logs(forTaskID taskID: UUID) -> [MaintenanceLogEntity] {
        logs.filter { $0.taskID == taskID }.sorted { $0.completedAt > $1.completedAt }
    }

    /// 【业务意图】：查询绑定到指定维保执行日志的归档文档列表（双向匹配 `attachmentDocumentIDs` 与 `linkedMaintenanceLogID`）。
    /// 【边界条件】：按文档主键去重返回，保持归档日期倒序。
    /// 【副作用说明】：纯内存查询。
    public func attachedDocuments(for log: MaintenanceLogEntity) -> [DocumentRecordEntity] {
        let explicitIDs = Set(log.attachmentDocumentIDs)
        var seen: Set<UUID> = []
        var result: [DocumentRecordEntity] = []
        for doc in documents {
            let matched = explicitIDs.contains(doc.id) || doc.linkedMaintenanceLogID == log.id
            if matched, !seen.contains(doc.id) {
                seen.insert(doc.id)
                result.append(doc)
            }
        }
        return result
    }

    /// 按资产 ID 获取名称（未绑定资产返回“家庭公共设备”）。
    public func assetName(for assetID: UUID?) -> String {
        guard let assetID else { return "家庭公共设备" }
        return assets.first(where: { $0.id == assetID })?.name ?? "家庭公共设备"
    }

    /// 按房间 ID 获取名称。
    public func roomName(for roomID: UUID?) -> String? {
        guard let roomID else { return nil }
        return rooms.first(where: { $0.id == roomID })?.name
    }

    /// 计算距离截止日天数（负数表示已逾期天数）。
    public func daysUntilDue(for task: MaintenanceTaskEntity) -> Int? {
        container.maintenanceScheduleEngine.daysUntilDue(for: task, asOf: container.clock.now())
    }

    /// 预览若现在按给定日期完成打卡，下次截止日将推进至何时。
    public func previewNextDueDate(for task: MaintenanceTaskEntity, completedAt: Date) -> Date {
        let anchor = task.anchorDayOfMonth ?? task.nextDueDate.map {
            Calendar(identifier: .gregorian).component(.day, from: $0)
        }
        return container.recurrenceStrategy.nextDueDate(
            from: completedAt,
            rule: task.recurrenceRule,
            anchorDayOfMonth: anchor
        )
    }

    /// 生成模板草稿用于一键下发。
    public func makeTaskDraft(
        from template: MaintenanceTemplateEntity,
        asset: AssetEntity? = nil,
        room: RoomEntity? = nil
    ) -> MaintenanceTaskEntity {
        container.maintenancePlanService.makeTaskDraft(
            from: template,
            asset: asset,
            room: room,
            referenceDate: container.clock.now()
        )
    }

    // MARK: - 加载与状态巡检

    /// 【业务意图】：幂等初始化内置模板库、刷新任务逾期状态、同步通知队列并拉取全量仓储快照。
    /// 【边界条件】：失败时通过 `toastCenter` 给出友好提示而不崩溃。
    /// 【副作用说明】：可能更新逾期状态并刷新系统通知队列。
    public func reload(showToast: Bool) async {
        do {
            try await container.maintenancePlanService.ensureBuiltInTemplatesSeeded()
            _ = try await container.maintenancePlanService.refreshStatusesAndDetectOverdue(
                asOf: container.clock.now()
            )
            try await refreshInMemoryState()
            isLoading = false
            if showToast {
                container.toastCenter.show(code: "MNT-SYNC", message: "维保排期与提醒队列已校准", tone: .info)
            }
        } catch {
            isLoading = false
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
        }
    }

    private func refreshInMemoryState() async throws {
        async let fetchedRooms = container.roomRepository.fetchAll()
        async let fetchedAssets = container.assetRepository.fetchAll()
        async let fetchedTasks = container.maintenanceRepository.fetchAllTasks()
        async let fetchedLogs = container.maintenanceRepository.fetchAllLogs()
        async let fetchedTemplates = container.maintenanceTemplateRepository.fetchAll()
        async let fetchedWarranties = container.warrantyRepository.fetchAll()
        async let fetchedDocuments = container.documentRepository.fetchAll()

        rooms = try await fetchedRooms
        assets = try await fetchedAssets
        tasks = try await fetchedTasks
        logs = try await fetchedLogs
        templates = try await fetchedTemplates
        warranties = try await fetchedWarranties
        documents = try await fetchedDocuments

        notificationAuthStatus = await container.maintenanceNotificationScheduler.authorizationStatus()
        pendingReminderCount = await container.maintenanceNotificationScheduler.pendingReminders().count
        canUndo = await container.commandDispatcher.canUndo
        canRedo = await container.commandDispatcher.canRedo
    }

    // MARK: - 日历月翻页控制

    public func shiftDisplayedMonth(by delta: Int) {
        let cal = Calendar(identifier: .gregorian)
        if let next = cal.date(byAdding: .month, value: delta, to: displayedMonth) {
            displayedMonth = next
        }
    }

    public func jumpCalendarToToday() {
        let now = container.clock.now()
        displayedMonth = now
        selectedCalendarDate = Calendar(identifier: .gregorian).startOfDay(for: now)
    }

    // MARK: - 通知权限引导

    public func requestNotificationPermission() async {
        let status = await container.maintenanceNotificationScheduler.requestAuthorization()
        notificationAuthStatus = status
        if status.canDeliverNotifications {
            let assetNames = Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0.name) })
            await container.maintenanceNotificationScheduler.syncAllReminders(
                for: tasks,
                assetNamesByID: assetNames
            )
            pendingReminderCount = await container.maintenanceNotificationScheduler.pendingReminders().count
            container.toastCenter.show(
                code: "NTF-ON",
                message: "提醒权限已开启，已排入 \(pendingReminderCount) 条维保通知",
                tone: .success
            )
        } else {
            container.toastCenter.show(
                code: "NTF-OFF",
                message: "未获得通知权限，可随时前往系统设置打开",
                tone: .warning
            )
        }
    }

    public func openSystemNotificationSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    // MARK: - 可撤销业务操作命令

    @discardableResult
    public func createTask(_ task: MaintenanceTaskEntity) async -> Bool {
        await executeCommand(
            CreateMaintenanceTaskCommand(task: task, service: container.maintenancePlanService),
            toastCode: "MNT-ADD",
            toastMessage: "已下发维保计划「\(task.title)」"
        )
    }

    @discardableResult
    public func updateTask(before: MaintenanceTaskEntity, after: MaintenanceTaskEntity) async -> Bool {
        await executeCommand(
            UpdateMaintenanceTaskCommand(before: before, after: after, service: container.maintenancePlanService),
            toastCode: "MNT-UPD",
            toastMessage: "已更新维保计划「\(after.title)」"
        )
    }

    @discardableResult
    public func deleteTask(_ task: MaintenanceTaskEntity) async -> Bool {
        await executeCommand(
            DeleteMaintenanceTaskCommand(taskID: task.id, service: container.maintenancePlanService),
            toastCode: "MNT-DEL",
            toastMessage: "已移除「\(task.title)」，可在顶栏撤销恢复",
            tone: .warning
        )
    }

    @discardableResult
    public func completeTask(_ task: MaintenanceTaskEntity, input: MaintenanceCheckInInput) async -> Bool {
        await executeCommand(
            CompleteMaintenanceTaskCommand(taskID: task.id, input: input, service: container.maintenancePlanService),
            toastCode: "CHK-DONE",
            toastMessage: "「\(task.title)」完成打卡，下轮排期已更新"
        )
    }

    @discardableResult
    public func backfillLog(for task: MaintenanceTaskEntity, input: MaintenanceCheckInInput) async -> Bool {
        await executeCommand(
            BackfillMaintenanceLogCommand(taskID: task.id, input: input, service: container.maintenancePlanService),
            toastCode: "CHK-BACK",
            toastMessage: "已为「\(task.title)」补录历史记录"
        )
    }

    @discardableResult
    public func skipOccurrence(_ task: MaintenanceTaskEntity, reason: String) async -> Bool {
        await executeCommand(
            SkipMaintenanceOccurrenceCommand(taskID: task.id, reason: reason, service: container.maintenancePlanService),
            toastCode: "MNT-SKIP",
            toastMessage: "已跳过本次，「\(task.title)」已顺延下个周期"
        )
    }

    @discardableResult
    public func rescheduleTask(
        _ task: MaintenanceTaskEntity,
        to newDueDate: Date,
        updateAnchor: Bool,
        note: String
    ) async -> Bool {
        await executeCommand(
            RescheduleMaintenanceTaskCommand(
                taskID: task.id,
                newDueDate: newDueDate,
                updateAnchor: updateAnchor,
                note: note,
                service: container.maintenancePlanService
            ),
            toastCode: "MNT-MOVE",
            toastMessage: "已改期至 \(HouseholdSnapshotProjector.formatShortDate(newDueDate))"
        )
    }

    @discardableResult
    public func togglePause(_ task: MaintenanceTaskEntity) async -> Bool {
        let message = task.state == .paused
            ? "已恢复「\(task.title)」的周期提醒"
            : "已暂停「\(task.title)」"
        return await executeCommand(
            TogglePauseMaintenanceTaskCommand(taskID: task.id, service: container.maintenancePlanService),
            toastCode: "MNT-STATE",
            toastMessage: message
        )
    }

    @discardableResult
    public func saveTemplate(_ template: MaintenanceTemplateEntity, previous: MaintenanceTemplateEntity?) async -> Bool {
        let isNew = previous == nil
        return await executeCommand(
            SaveMaintenanceTemplateCommand(
                previous: previous,
                target: template,
                service: container.maintenancePlanService
            ),
            toastCode: isNew ? "TPL-ADD" : "TPL-UPD",
            toastMessage: isNew ? "已新增自定义模板「\(template.title)」" : "已更新模板「\(template.title)」"
        )
    }

    @discardableResult
    public func toggleTemplateEnabled(_ template: MaintenanceTemplateEntity) async -> Bool {
        let targetState = !template.isEnabled
        return await executeCommand(
            ToggleMaintenanceTemplateCommand(
                templateID: template.id,
                targetEnabled: targetState,
                service: container.maintenancePlanService
            ),
            toastCode: "TPL-SW",
            toastMessage: targetState ? "已启用模板「\(template.title)」" : "已停用模板「\(template.title)」"
        )
    }

    @discardableResult
    public func deleteTemplate(_ template: MaintenanceTemplateEntity) async -> Bool {
        await executeCommand(
            DeleteMaintenanceTemplateCommand(snapshot: template, service: container.maintenancePlanService),
            toastCode: "TPL-DEL",
            toastMessage: "已删除模板「\(template.title)」，可在顶栏撤销",
            tone: .warning
        )
    }

    public func restoreBuiltInTemplates() async {
        do {
            try await container.maintenancePlanService.restoreBuiltInTemplates()
            try await refreshInMemoryState()
            container.toastCenter.show(code: "TPL-RST", message: "已恢复全部 26 项内置标准维保模板", tone: .success)
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
        }
    }

    public func undoLastCommand() async {
        do {
            let didUndo = try await container.commandDispatcher.undo()
            guard didUndo else { return }
            container.experienceState.markDataChanged()
            try await refreshInMemoryState()
            container.toastCenter.show(code: "UNDO", message: "已撤销上一步维保操作", tone: .info)
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
        }
    }

    public func redoLastCommand() async {
        do {
            let didRedo = try await container.commandDispatcher.redo()
            guard didRedo else { return }
            container.experienceState.markDataChanged()
            try await refreshInMemoryState()
            container.toastCenter.show(code: "REDO", message: "已重做上一步操作", tone: .info)
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
        }
    }

    public func loadSampleData() async {
        do {
            let report = try await container.sampleDataSeeder.loadSampleData()
            container.experienceState.isDemoBannerDismissed = false
            container.experienceState.markDataChanged()
            await reload(showToast: false)
            container.toastCenter.show(
                code: "SEED",
                message: "已装载 \(report.tasksCount) 项维保与 \(report.assetsCount) 件关联资产",
                tone: .success
            )
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
        }
    }

    // MARK: - 现场打卡照片存取

    public func loadThumbnail(for photo: AssetPhotoReference) async -> Data? {
        if let cached = thumbnailMemoryCache[photo.id] {
            return cached
        }
        guard let data = try? await container.assetPhotoStore.loadThumbnailData(for: photo) else {
            return nil
        }
        thumbnailMemoryCache[photo.id] = data
        return data
    }

    public func loadFullImageData(for photo: AssetPhotoReference) async -> Data? {
        try? await container.assetPhotoStore.loadFullImageData(for: photo)
    }

    public func importPhoto(data: Data, caption: String = "") async -> AssetPhotoReference? {
        do {
            let ref = try await container.assetPhotoStore.savePhoto(
                imageData: data,
                preferredExtension: "jpg",
                caption: caption,
                sortOrder: 0
            )
            return ref
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
            return nil
        }
    }

    public func generateDemoCheckInPhoto(title: String) async -> AssetPhotoReference? {
        let subtitle = "CHECK-IN // \(HouseholdSnapshotProjector.formatShortDate(container.clock.now()))"
        let jpeg = BlueprintDemoPhotoGenerator.generateBlueprintPhotoData(
            title: title.isEmpty ? "MAINTENANCE LOG" : title,
            subtitle: subtitle,
            figureCode: "MNT"
        )
        return await importPhoto(data: jpeg, caption: "蓝图打卡凭证样图")
    }

    private func executeCommand(
        _ command: any IHearthCommand,
        toastCode: String,
        toastMessage: String,
        tone: BlueprintToastItem.Tone = .success
    ) async -> Bool {
        do {
            try await container.commandDispatcher.dispatch(command)
            container.experienceState.markDataChanged()
            try await refreshInMemoryState()
            container.toastCenter.show(code: toastCode, message: toastMessage, tone: tone)
            return true
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
            return false
        }
    }
}
