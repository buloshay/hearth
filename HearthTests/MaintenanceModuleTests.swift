import Foundation
import XCTest
@testable import Hearth

/// 【职责说明】：第 4 步「维保计划与提醒」模块全量单元测试套件，验证周期推算边界（跨月/跨年/闰日）、状态机流转、模板库生命周期、全命令撤销重做、本地通知调度与深链、感官观察者及查询日历投影引擎。
/// 【设计模式】：契约与行为验证测试套件 (Unit & Integration Verification Suite)。
/// 【设计原则】：遵循单一职责原则(SRP)与隔离可重复测试原则（全内存 SwiftData 与临时目录隔离）。
final class MaintenanceModuleTests: XCTestCase {
    private var tempDirectories: [URL] = []

    override func tearDown() {
        for url in tempDirectories {
            try? FileManager.default.removeItem(at: url)
        }
        tempDirectories.removeAll()
        super.tearDown()
    }

    private func makeTempDirectory(prefix: String) -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)-\(UUID().uuidString)", isDirectory: true)
        tempDirectories.append(url)
        return url
    }

    private func makeUTCCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        calendar.firstWeekday = 2
        return calendar
    }

    private func makeUTCDate(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9, minute: Int = 0) -> Date {
        let calendar = makeUTCCalendar()
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    // MARK: - 1. 调度推算引擎边界测试（跨月 / 跨年 / 闰日 / 锚定日）

    /// 【业务意图】：验证固定周期推算引擎在天/周/月/季度/年及跨月、跨年、闰年 2 月 29 日与月末锚定日恢复时的精确性。
    /// 【边界条件】：使用固定 UTC 公历消除时区偏移干扰。
    /// 【副作用说明】：纯计算测试，无外部副作用。
    func testRecurrenceEngineMonthEndYearEndAndLeapDayBoundaries() {
        let calendar = makeUTCCalendar()
        let strategy = FixedIntervalRecurrenceStrategy(calendar: calendar)

        // 1) 平年 1 月 31 日 + 1 个月 -> 2 月 28 日
        let jan31_2025 = makeUTCDate(2025, 1, 31, hour: 10, minute: 15)
        let feb_2025 = strategy.nextDueDate(
            from: jan31_2025,
            rule: MaintenanceRecurrenceRule(unit: .months, interval: 1),
            anchorDayOfMonth: 31
        )
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day, .hour, .minute], from: feb_2025),
                       DateComponents(year: 2025, month: 2, day: 28, hour: 10, minute: 15))

        // 2) 凭借 anchorDayOfMonth = 31，从 2025-02-28 再 + 1 个月恢复到 3 月 31 日
        let mar_2025 = strategy.nextDueDate(
            from: feb_2025,
            rule: MaintenanceRecurrenceRule(unit: .months, interval: 1),
            anchorDayOfMonth: 31
        )
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day], from: mar_2025),
                       DateComponents(year: 2025, month: 3, day: 31))

        // 3) 闰年 2024-01-31 + 1 个月 -> 2024-02-29
        let jan31_2024 = makeUTCDate(2024, 1, 31)
        let feb_2024 = strategy.nextDueDate(
            from: jan31_2024,
            rule: MaintenanceRecurrenceRule(unit: .months, interval: 1),
            anchorDayOfMonth: 31
        )
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day], from: feb_2024),
                       DateComponents(year: 2024, month: 2, day: 29))

        // 4) 闰日 2024-02-29 + 1 年 -> 2025-02-28；+ 4 年 -> 2028-02-29
        let leapDay2024 = makeUTCDate(2024, 2, 29)
        let plus1Year = strategy.nextDueDate(
            from: leapDay2024,
            rule: MaintenanceRecurrenceRule(unit: .years, interval: 1),
            anchorDayOfMonth: 29
        )
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day], from: plus1Year),
                       DateComponents(year: 2025, month: 2, day: 28))

        let plus4Years = strategy.nextDueDate(
            from: leapDay2024,
            rule: MaintenanceRecurrenceRule(unit: .years, interval: 4),
            anchorDayOfMonth: 29
        )
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day], from: plus4Years),
                       DateComponents(year: 2028, month: 2, day: 29))

        // 5) 跨年季度：2025-11-30 + 1 季度（3 个月）-> 2026-02-28
        let nov30_2025 = makeUTCDate(2025, 11, 30)
        let nextQuarter = strategy.nextDueDate(
            from: nov30_2025,
            rule: MaintenanceRecurrenceRule(unit: .quarters, interval: 1),
            anchorDayOfMonth: 30
        )
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day], from: nextQuarter),
                       DateComponents(year: 2026, month: 2, day: 28))

        // 6) 跨年按天与按周：2025-12-31 + 1 天 -> 2026-01-01；+ 2 周 -> 2026-01-14
        let dec31_2025 = makeUTCDate(2025, 12, 31)
        let jan1_2026 = strategy.nextDueDate(from: dec31_2025, rule: MaintenanceRecurrenceRule(unit: .days, interval: 1))
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day], from: jan1_2026),
                       DateComponents(year: 2026, month: 1, day: 1))

        let jan14_2026 = strategy.nextDueDate(from: dec31_2025, rule: MaintenanceRecurrenceRule(unit: .weeks, interval: 2))
        XCTAssertEqual(calendar.dateComponents([.year, .month, .day], from: jan14_2026),
                       DateComponents(year: 2026, month: 1, day: 14))
    }

    // MARK: - 2. 状态机约束与逾期巡检事件广播测试

    /// 【业务意图】：验证 `MaintenanceTaskState` 有限状态机合法/非法跃迁、临界天数评估与逾期检测事件广播。
    /// 【边界条件】：验证 `.completed -> .overdue` 与 `.paused -> .overdue` 被状态机拒绝；验证仅在状态新进入逾期时发布事件。
    /// 【副作用说明】：操作内存仓储与事件总线。
    @MainActor
    func testMaintenanceTaskStateMachineAndOverdueDetection() async throws {
        // 状态机合法与非法流转验证
        XCTAssertThrowsError(try MaintenanceTaskState.completed.transition(to: .overdue)) { error in
            guard case HearthError.invalidStateTransition = error else {
                return XCTFail("预期抛出 invalidStateTransition")
            }
        }
        XCTAssertThrowsError(try MaintenanceTaskState.paused.transition(to: .overdue)) { error in
            guard case HearthError.invalidStateTransition = error else {
                return XCTFail("预期抛出 invalidStateTransition")
            }
        }
        let resumed = try MaintenanceTaskState.paused.transition(to: .scheduled)
        XCTAssertEqual(try resumed.transition(to: .overdue), .overdue)

        let calendar = makeUTCCalendar()
        let baseDate = makeUTCDate(2026, 5, 10)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: baseDate),
            documentDirectoryURL: makeTempDirectory(prefix: "MntFSMDocs"),
            photoDirectoryURL: makeTempDirectory(prefix: "MntFSMPhotos")
        )

        let overdueEvents = LocalEventRecorder<MaintenancePlanOverdueDetectedEvent>()
        let token = await container.eventBus.subscribe(MaintenancePlanOverdueDetectedEvent.self) { event in
            await overdueEvents.append(event)
        }
        defer { Task { await container.eventBus.unsubscribe(token) } }

        let engine = MaintenanceScheduleEngine(
            recurrenceStrategy: FixedIntervalRecurrenceStrategy(calendar: calendar),
            calendar: calendar
        )

        // 1) 提前 7 天窗口边界验证
        let taskDueIn7Days = MaintenanceTaskEntity(
            id: UUID(),
            title: "边界临期任务",
            state: .scheduled,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 1),
            nextDueDate: makeUTCDate(2026, 5, 17),
            reminderLeadDays: 7,
            createdAt: baseDate,
            updatedAt: baseDate
        )
        XCTAssertEqual(engine.evaluateState(for: taskDueIn7Days, asOf: baseDate), .dueSoon)

        let taskDueIn8Days = MaintenanceTaskEntity(
            id: UUID(),
            title: "尚未临期任务",
            state: .scheduled,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 1),
            nextDueDate: makeUTCDate(2026, 5, 18),
            reminderLeadDays: 7,
            createdAt: baseDate,
            updatedAt: baseDate
        )
        XCTAssertEqual(engine.evaluateState(for: taskDueIn8Days, asOf: baseDate), .scheduled)

        // 2) 将昨日到期仍为 .dueSoon 的任务入库并触发巡检，应自动流转 .overdue 并广播一次事件
        let overdueCandidate = MaintenanceTaskEntity(
            id: UUID(),
            title: "净水滤芯逾期巡检",
            state: .dueSoon,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 6),
            nextDueDate: makeUTCDate(2026, 5, 8),
            reminderLeadDays: 7,
            createdAt: baseDate,
            updatedAt: baseDate
        )
        let pausedPastTask = MaintenanceTaskEntity(
            id: UUID(),
            title: "季节性暂停任务",
            state: .paused,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 3),
            nextDueDate: makeUTCDate(2026, 5, 1),
            reminderLeadDays: 7,
            createdAt: baseDate,
            updatedAt: baseDate
        )
        try await container.maintenanceRepository.saveTask(overdueCandidate)
        try await container.maintenanceRepository.saveTask(pausedPastTask)

        let refreshed = try await container.maintenancePlanService.refreshStatusesAndDetectOverdue(asOf: baseDate)
        XCTAssertEqual(refreshed.first(where: { $0.id == overdueCandidate.id })?.state, .overdue)
        XCTAssertEqual(refreshed.first(where: { $0.id == pausedPastTask.id })?.state, .paused)

        let captured = await overdueEvents.events()
        XCTAssertEqual(captured.count, 1)
        XCTAssertEqual(captured.first?.taskID, overdueCandidate.id)
        XCTAssertEqual(captured.first?.overdueDays, 2)
    }

    // MARK: - 3. 内置模板库规模、自定义增删改启停与撤销测试

    /// 【业务意图】：验证内置模板数量 ≥ 20 且涵盖全维度说明，验证自定义模板 CRUD、停用/恢复内置与命令撤销闭环。
    /// 【边界条件】：内存容器隔离测试。
    /// 【副作用说明】：写入内存模板仓储。
    @MainActor
    func testTemplateLibraryBuiltInCountAndCustomLifecycle() async throws {
        let now = makeUTCDate(2026, 6, 1)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: makeTempDirectory(prefix: "MntTplDocs"),
            photoDirectoryURL: makeTempDirectory(prefix: "MntTplPhotos")
        )

        // 验证内置目录直接规范
        let builtIns = BuiltInMaintenanceTemplateCatalog.makeTemplates(referenceDate: now)
        XCTAssertGreaterThanOrEqual(builtIns.count, 20)
        for tpl in builtIns {
            XCTAssertFalse(tpl.code.isEmpty)
            XCTAssertFalse(tpl.title.isEmpty)
            XCTAssertFalse(tpl.guidanceNote.isEmpty)
            XCTAssertFalse(tpl.requiredToolsAndConsumables.isEmpty)
            XCTAssertFalse(tpl.checklistSteps.isEmpty)
            XCTAssertGreaterThan(tpl.estimatedDurationMinutes, 0)
        }

        // 幂等初始化入库
        try await container.maintenancePlanService.ensureBuiltInTemplatesSeeded()
        try await container.maintenancePlanService.ensureBuiltInTemplatesSeeded()
        let seeded = try await container.maintenanceTemplateRepository.fetchAll()
        XCTAssertEqual(seeded.count, builtIns.count)

        // 停用第一条内置模板并撤销恢复
        let firstBuiltIn = seeded[0]
        try await container.commandDispatcher.dispatch(
            ToggleMaintenanceTemplateCommand(
                templateID: firstBuiltIn.id,
                targetEnabled: false,
                service: container.maintenancePlanService
            )
        )
        let disabledFetch = try await container.maintenanceTemplateRepository.fetch(byID: firstBuiltIn.id)
        XCTAssertEqual(disabledFetch?.isEnabled, false)

        // 新建自定义模板 -> 删除 -> 撤销删除恢复
        let custom = MaintenanceTemplateEntity(
            id: container.idGenerator.nextID(),
            code: "TPL-CST-FISH",
            title: "淡水生态缸滤棉清洗",
            category: .custom,
            defaultRecurrenceRule: MaintenanceRecurrenceRule(unit: .weeks, interval: 2),
            estimatedDurationMinutes: 25,
            reminderLeadDays: 2,
            guidanceNote: "只用原缸水揉洗生化棉避免杀灭硝化菌。",
            requiredToolsAndConsumables: ["替换白棉", "除氯水质稳定剂"],
            checklistSteps: ["关闭过滤泵", "取出滤盒冲洗白棉", "换水 1/4 后开机"],
            isBuiltIn: false,
            isEnabled: true,
            createdAt: now,
            updatedAt: now
        )
        try await container.commandDispatcher.dispatch(
            SaveMaintenanceTemplateCommand(previous: nil, target: custom, service: container.maintenancePlanService)
        )
        let savedCustom = try await container.maintenanceTemplateRepository.fetch(byID: custom.id)
        XCTAssertNotNil(savedCustom)

        try await container.commandDispatcher.dispatch(
            DeleteMaintenanceTemplateCommand(snapshot: custom, service: container.maintenancePlanService)
        )
        let deletedCustom = try await container.maintenanceTemplateRepository.fetch(byID: custom.id)
        XCTAssertNil(deletedCustom)

        let didUndoDeleteCustom = try await container.commandDispatcher.undo()
        XCTAssertTrue(didUndoDeleteCustom)
        let restoredCustom = try await container.maintenanceTemplateRepository.fetch(byID: custom.id)
        XCTAssertNotNil(restoredCustom)

        // 删除内置后通过 restoreBuiltInTemplates 找回
        try await container.maintenancePlanService.deleteTemplate(id: firstBuiltIn.id)
        try await container.maintenancePlanService.restoreBuiltInTemplates()
        let restoredFirst = try await container.maintenanceTemplateRepository.fetch(byID: firstBuiltIn.id)
        XCTAssertEqual(restoredFirst?.isEnabled, true)
    }

    // MARK: - 4. 打卡 / 补录 / 跳过 / 改期 / 暂停 / 删除与全链路 Command 撤销测试

    /// 【业务意图】：验证从模板一键下发计划、完成打卡、补录历史、跳过顺延、改期、暂停恢复及每一步的 Undo/Redo 精确还原。
    /// 【边界条件】：校验费用精确分单位保存与撤销后日志清理。
    /// 【副作用说明】：写入内存数据库与临时照片沙盒。
    @MainActor
    func testMaintenanceCheckInBackfillSkipReschedulePauseAndUndoRedo() async throws {
        let now = makeUTCDate(2026, 3, 15, hour: 9, minute: 0)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: makeTempDirectory(prefix: "MntCmdDocs"),
            photoDirectoryURL: makeTempDirectory(prefix: "MntCmdPhotos")
        )

        try await container.maintenancePlanService.ensureBuiltInTemplatesSeeded()
        let templates = try await container.maintenanceTemplateRepository.fetchAll()
        let roTemplate = try XCTUnwrap(templates.first(where: { $0.code == "TPL-RO-PPC" }))

        let draft = container.maintenancePlanService.makeTaskDraft(
            from: roTemplate,
            asset: nil,
            room: nil,
            referenceDate: now
        )

        // 1) Create command + Undo + Redo
        try await container.commandDispatcher.dispatch(
            CreateMaintenanceTaskCommand(task: draft, service: container.maintenancePlanService)
        )
        let createdFetched = try await container.maintenanceRepository.fetchTask(byID: draft.id)
        XCTAssertNotNil(createdFetched)

        let didUndoCreate = try await container.commandDispatcher.undo()
        XCTAssertTrue(didUndoCreate)
        let afterUndoCreate = try await container.maintenanceRepository.fetchTask(byID: draft.id)
        XCTAssertNil(afterUndoCreate)

        let didRedoCreate = try await container.commandDispatcher.redo()
        XCTAssertTrue(didRedoCreate)
        let createdRaw = try await container.maintenanceRepository.fetchTask(byID: draft.id)
        let created = try XCTUnwrap(createdRaw)
        let originalDue = try XCTUnwrap(created.nextDueDate)

        // 2) Complete check-in with consumables, cost, photo -> Undo -> Redo
        let sampleJPEG = BlueprintDemoPhotoGenerator.generateBlueprintPhotoData(
            title: "RO-PPC",
            subtitle: "2026-03-15",
            figureCode: "MNT"
        )
        let photoRef = try await container.assetPhotoStore.savePhoto(
            imageData: sampleJPEG,
            preferredExtension: "jpg",
            caption: "新滤芯安装完成",
            sortOrder: 0
        )
        let cost = try MaintenanceValidator.parseCostAmount(from: "149.50")
        let checkInInput = MaintenanceCheckInInput(
            completedAt: now,
            cost: cost,
            consumablesUsed: "安吉尔 PPC 复合滤芯 × 1",
            performerNote: "TDS 降至 16",
            photos: [photoRef],
            durationMinutes: 22
        )

        try await container.commandDispatcher.dispatch(
            CompleteMaintenanceTaskCommand(
                taskID: created.id,
                input: checkInInput,
                service: container.maintenancePlanService
            )
        )

        let afterCheckInRaw = try await container.maintenanceRepository.fetchTask(byID: created.id)
        let afterCheckIn = try XCTUnwrap(afterCheckInRaw)
        XCTAssertEqual(afterCheckIn.lastCompletedAt, now)
        let logsAfterCheckIn = try await container.maintenanceRepository.fetchLogs(forTaskID: created.id)
        XCTAssertEqual(logsAfterCheckIn.count, 1)
        XCTAssertEqual(logsAfterCheckIn.first?.cost?.minorUnits, 14_950)
        XCTAssertEqual(logsAfterCheckIn.first?.photos.count, 1)

        // 撤销打卡应移除日志并恢复原截止日期
        let didUndoCheckIn = try await container.commandDispatcher.undo()
        XCTAssertTrue(didUndoCheckIn)
        let afterUndoCheckInRaw = try await container.maintenanceRepository.fetchTask(byID: created.id)
        let afterUndoCheckIn = try XCTUnwrap(afterUndoCheckInRaw)
        XCTAssertEqual(afterUndoCheckIn.nextDueDate, originalDue)
        XCTAssertNil(afterUndoCheckIn.lastCompletedAt)
        let logsAfterUndoCheckIn = try await container.maintenanceRepository.fetchLogs(forTaskID: created.id)
        XCTAssertEqual(logsAfterUndoCheckIn.count, 0)

        // 3) Backfill historical log + Undo
        let pastDate = makeUTCDate(2025, 9, 15)
        try await container.commandDispatcher.dispatch(
            BackfillMaintenanceLogCommand(
                taskID: created.id,
                input: MaintenanceCheckInInput(
                    completedAt: pastDate,
                    cost: .major(120),
                    consumablesUsed: "旧款滤芯",
                    performerNote: "历史补录"
                ),
                service: container.maintenancePlanService
            )
        )
        let backfillLogs = try await container.maintenanceRepository.fetchLogs(forTaskID: created.id)
        XCTAssertEqual(backfillLogs.first?.logKind, .backfilled)
        let didUndoBackfill = try await container.commandDispatcher.undo()
        XCTAssertTrue(didUndoBackfill)
        let logsAfterUndoBackfill = try await container.maintenanceRepository.fetchLogs(forTaskID: created.id)
        XCTAssertEqual(logsAfterUndoBackfill.count, 0)

        // 4) Skip occurrence + Undo
        try await container.commandDispatcher.dispatch(
            SkipMaintenanceOccurrenceCommand(
                taskID: created.id,
                reason: "出差顺延",
                service: container.maintenancePlanService
            )
        )
        let afterSkipRaw = try await container.maintenanceRepository.fetchTask(byID: created.id)
        let afterSkip = try XCTUnwrap(afterSkipRaw)
        XCTAssertNotEqual(afterSkip.nextDueDate, originalDue)
        let skipLogs = try await container.maintenanceRepository.fetchLogs(forTaskID: created.id)
        XCTAssertEqual(skipLogs.first?.logKind, .skipped)
        let didUndoSkip = try await container.commandDispatcher.undo()
        XCTAssertTrue(didUndoSkip)
        let afterUndoSkip = try await container.maintenanceRepository.fetchTask(byID: created.id)
        XCTAssertEqual(afterUndoSkip?.nextDueDate, originalDue)

        // 5) Reschedule + Undo
        let rescheduledDate = makeUTCDate(2026, 4, 20)
        try await container.commandDispatcher.dispatch(
            RescheduleMaintenanceTaskCommand(
                taskID: created.id,
                newDueDate: rescheduledDate,
                updateAnchor: true,
                note: "周末处理",
                service: container.maintenancePlanService
            )
        )
        let afterRescheduleRaw = try await container.maintenanceRepository.fetchTask(byID: created.id)
        let afterReschedule = try XCTUnwrap(afterRescheduleRaw)
        XCTAssertEqual(afterReschedule.nextDueDate, rescheduledDate)
        XCTAssertEqual(afterReschedule.anchorDayOfMonth, 20)
        let didUndoReschedule = try await container.commandDispatcher.undo()
        XCTAssertTrue(didUndoReschedule)
        let afterUndoReschedule = try await container.maintenanceRepository.fetchTask(byID: created.id)
        XCTAssertEqual(afterUndoReschedule?.nextDueDate, originalDue)

        // 6) Toggle pause + Undo
        try await container.commandDispatcher.dispatch(
            TogglePauseMaintenanceTaskCommand(taskID: created.id, service: container.maintenancePlanService)
        )
        let afterPause = try await container.maintenanceRepository.fetchTask(byID: created.id)
        XCTAssertEqual(afterPause?.state, .paused)
        let didUndoPause = try await container.commandDispatcher.undo()
        XCTAssertTrue(didUndoPause)
        let afterUndoPause = try await container.maintenanceRepository.fetchTask(byID: created.id)
        XCTAssertNotEqual(afterUndoPause?.state, .paused)
    }

    // MARK: - 5. 删除任务及历史日志撤销完整性测试

    /// 【业务意图】：验证删除带历史打卡日志的维保计划后，通过 `CommandDispatcher.undo()` 可完整复原任务与所有日志记录。
    /// 【边界条件】：验证关联通知也会同步取消和重建。
    /// 【副作用说明】：操作内存仓储与内存通知替身。
    @MainActor
    func testDeleteMaintenanceTaskAndUndoRestoresLogs() async throws {
        let now = makeUTCDate(2026, 6, 10)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: makeTempDirectory(prefix: "MntDelDocs"),
            photoDirectoryURL: makeTempDirectory(prefix: "MntDelPhotos")
        )
        _ = await container.maintenanceNotificationScheduler.requestAuthorization()

        let task = MaintenanceTaskEntity(
            id: container.idGenerator.nextID(),
            title: "全热交换新风滤网",
            state: .scheduled,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 6),
            nextDueDate: makeUTCDate(2026, 7, 10),
            reminderLeadDays: 7,
            createdAt: now,
            updatedAt: now
        )
        try await container.commandDispatcher.dispatch(
            CreateMaintenanceTaskCommand(task: task, service: container.maintenancePlanService)
        )
        try await container.commandDispatcher.dispatch(
            CompleteMaintenanceTaskCommand(
                taskID: task.id,
                input: MaintenanceCheckInInput(completedAt: now, cost: .major(280), performerNote: "首次更换"),
                service: container.maintenancePlanService
            )
        )

        let initialLogs = try await container.maintenanceRepository.fetchLogs(forTaskID: task.id)
        XCTAssertEqual(initialLogs.count, 1)

        // 删除任务
        try await container.commandDispatcher.dispatch(
            DeleteMaintenanceTaskCommand(taskID: task.id, service: container.maintenancePlanService)
        )
        let deletedTask = try await container.maintenanceRepository.fetchTask(byID: task.id)
        XCTAssertNil(deletedTask)
        let logsAfterDelete = try await container.maintenanceRepository.fetchLogs(forTaskID: task.id)
        XCTAssertEqual(logsAfterDelete.count, 0)
        let pendingAfterDelete = await container.maintenanceNotificationScheduler.pendingReminders()
        XCTAssertFalse(pendingAfterDelete.contains(where: { $0.taskID == task.id }))

        // 撤销删除 -> 任务、日志与通知一并恢复
        let didUndoDelete = try await container.commandDispatcher.undo()
        XCTAssertTrue(didUndoDelete)
        let restoredTask = try await container.maintenanceRepository.fetchTask(byID: task.id)
        XCTAssertNotNil(restoredTask)
        let restoredLogs = try await container.maintenanceRepository.fetchLogs(forTaskID: task.id)
        XCTAssertEqual(restoredLogs.count, 1)
        XCTAssertEqual(restoredLogs.first?.cost?.minorUnits, 28_000)
        let pendingAfterUndo = await container.maintenanceNotificationScheduler.pendingReminders()
        XCTAssertTrue(pendingAfterUndo.contains(where: { $0.taskID == task.id }))
    }

    // MARK: - 6. 本地通知 1/3/7 天提前量、暂停注销与深链路由测试

    /// 【业务意图】：验证 1/3/7 天提前提醒窗口计算、通知授权与取消、以及通知点击深链路由到目标维保任务详情。
    /// 【边界条件】：纯内存通知替身测试，不触发真实系统弹窗。
    /// 【副作用说明】：写入内存通知字典并更新 `AppExperienceState`。
    @MainActor
    func testNotificationSchedulerLeadWindowAndDeepLinkRouting() async throws {
        var localCalendar = Calendar(identifier: .gregorian)
        localCalendar.firstWeekday = 2
        let now = localCalendar.date(from: DateComponents(year: 2026, month: 8, day: 1, hour: 8, minute: 0))!
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: makeTempDirectory(prefix: "MntNtfDocs"),
            photoDirectoryURL: makeTempDirectory(prefix: "MntNtfPhotos")
        )

        let scheduler = container.maintenanceNotificationScheduler
        let initialStatus = await scheduler.authorizationStatus()
        XCTAssertEqual(initialStatus, .notDetermined)
        let granted = await scheduler.requestAuthorization()
        XCTAssertEqual(granted, .authorized)

        let dueDate = localCalendar.date(from: DateComponents(year: 2026, month: 8, day: 20, hour: 9, minute: 0))!
        var task = MaintenanceTaskEntity(
            id: UUID(),
            title: "燃气热水器烟道巡检",
            state: .scheduled,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .years, interval: 1),
            nextDueDate: dueDate,
            reminderLeadDays: 7,
            createdAt: now,
            updatedAt: now,
            isReminderEnabled: true,
            reminderHour: 9,
            reminderMinute: 0
        )

        try await container.commandDispatcher.dispatch(
            CreateMaintenanceTaskCommand(task: task, service: container.maintenancePlanService)
        )

        var reminders = await scheduler.pendingReminders()
        XCTAssertEqual(reminders.count, 2)
        XCTAssertEqual(localCalendar.dateComponents([.year, .month, .day, .hour], from: reminders[0].fireDate),
                       DateComponents(year: 2026, month: 8, day: 13, hour: 9))
        XCTAssertEqual(localCalendar.dateComponents([.year, .month, .day, .hour], from: reminders[1].fireDate),
                       DateComponents(year: 2026, month: 8, day: 20, hour: 9))

        // 将提前量修改为 3 天，通知触发时刻应同步移至 8 月 17 日
        var updated3Days = task
        updated3Days.reminderLeadDays = 3
        try await container.commandDispatcher.dispatch(
            UpdateMaintenanceTaskCommand(before: task, after: updated3Days, service: container.maintenancePlanService)
        )
        reminders = await scheduler.pendingReminders()
        XCTAssertEqual(localCalendar.dateComponents([.year, .month, .day], from: reminders[0].fireDate),
                       DateComponents(year: 2026, month: 8, day: 17))
        task = updated3Days

        // 深链 URL 校验与跳转路由
        let deepLinkURL = try XCTUnwrap(URL(string: reminders[0].deepLinkURLString))
        XCTAssertTrue(container.experienceState.handleDeepLink(deepLinkURL))
        XCTAssertEqual(container.experienceState.selectedTab, .maintenance)
        XCTAssertEqual(container.experienceState.pendingMaintenanceTaskID, task.id)

        // 暂停任务后，待触发通知必须清空
        try await container.commandDispatcher.dispatch(
            TogglePauseMaintenanceTaskCommand(taskID: task.id, service: container.maintenancePlanService)
        )
        let afterPause = await scheduler.pendingReminders()
        XCTAssertTrue(afterPause.isEmpty)
    }

    // MARK: - 7. 领域事件与多感官观察者联动测试

    /// 【业务意图】：验证维保计划下发、完成打卡与逾期检测广播事件后，`MaintenanceSensoryObserver` 触发对应多感官反馈。
    /// 【边界条件】：使用可观测 `LocalSensorySpy` 捕获触觉与声学调用。
    /// 【副作用说明】：在内存中执行事件订阅与释放。
    @MainActor
    func testMaintenanceEventsAndSensoryObserverIntegration() async throws {
        let now = makeUTCDate(2026, 9, 1)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: makeTempDirectory(prefix: "MntSensoryDocs"),
            photoDirectoryURL: makeTempDirectory(prefix: "MntSensoryPhotos")
        )
        let spy = LocalSensorySpy()
        let observer = MaintenanceSensoryObserver(eventBus: container.eventBus, sensoryCoordinator: spy)
        await observer.start()
        defer { Task { await observer.stop() } }

        let task = MaintenanceTaskEntity(
            id: UUID(),
            title: "烟雾报警器电池点检",
            state: .dueSoon,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 6),
            nextDueDate: makeUTCDate(2026, 8, 29),
            reminderLeadDays: 7,
            createdAt: now,
            updatedAt: now
        )
        try await container.maintenanceRepository.saveTask(task)
        _ = try await container.maintenancePlanService.refreshStatusesAndDetectOverdue(asOf: now)
        try await Task.sleep(nanoseconds: 60_000_000)
        XCTAssertTrue(spy.recordedEvents.contains(.warning))

        _ = try await container.maintenancePlanService.completeTask(
            taskID: task.id,
            input: MaintenanceCheckInInput(completedAt: now, performerNote: "测试长鸣正常")
        )
        try await Task.sleep(nanoseconds: 60_000_000)
        XCTAssertTrue(spy.recordedEvents.contains(.taskComplete))
    }

    // MARK: - 8. 查询引擎待办分桶、月历网格与组合筛选测试

    /// 【业务意图】：验证 `MaintenanceQueryEngine` 的今日/本周分桶、月历 7 列对齐与多条件组合过滤能力。
    /// 【边界条件】：验证跨资产/房间/品类/关键字筛选互不干扰。
    /// 【副作用说明】：纯内存计算，无副作用。
    func testMaintenanceQueryEngineBucketsCalendarAndFilters() {
        let calendar = makeUTCCalendar()
        let engine = MaintenanceQueryEngine(calendar: calendar)
        let now = makeUTCDate(2026, 12, 8) // 周二

        let roomKitchen = UUID()
        let roomBalcony = UUID()
        let assetPurifier = UUID()
        let assetCar = UUID()

        let rooms = [
            RoomEntity(id: roomKitchen, name: "厨房", createdAt: now, updatedAt: now),
            RoomEntity(id: roomBalcony, name: "阳台", createdAt: now, updatedAt: now)
        ]
        let assets = [
            AssetEntity(id: assetPurifier, roomID: roomKitchen, name: "净水器", category: .homeSystem, createdAt: now, updatedAt: now),
            AssetEntity(id: assetCar, roomID: nil, name: "家庭SUV", category: .vehicle, createdAt: now, updatedAt: now)
        ]

        let tOverdue = MaintenanceTaskEntity(
            id: UUID(), assetID: assetPurifier, roomID: roomKitchen, title: "更换PPC滤芯",
            state: .overdue, recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 6),
            nextDueDate: makeUTCDate(2026, 12, 6), createdAt: now, updatedAt: now, category: .kitchenBath
        )
        let tToday = MaintenanceTaskEntity(
            id: UUID(), assetID: nil, roomID: roomBalcony, title: "阳台绿植浇水",
            state: .dueSoon, recurrenceRule: MaintenanceRecurrenceRule(unit: .days, interval: 5),
            nextDueDate: makeUTCDate(2026, 12, 8), createdAt: now, updatedAt: now, category: .botanical
        )
        let tWeek = MaintenanceTaskEntity(
            id: UUID(), assetID: assetCar, roomID: nil, title: "胎压检测",
            state: .dueSoon, recurrenceRule: MaintenanceRecurrenceRule(unit: .quarters, interval: 1),
            nextDueDate: makeUTCDate(2026, 12, 12), createdAt: now, updatedAt: now, category: .vehicle
        )
        let tPaused = MaintenanceTaskEntity(
            id: UUID(), assetID: assetPurifier, roomID: roomKitchen, title: "季节暂停巡检",
            state: .paused, recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 3),
            nextDueDate: makeUTCDate(2026, 12, 20), createdAt: now, updatedAt: now, category: .kitchenBath
        )
        let allTasks = [tOverdue, tToday, tWeek, tPaused]

        let buckets = engine.buildTodoBuckets(from: allTasks, asOf: now)
        XCTAssertEqual(buckets.overdueTasks.map(\.id), [tOverdue.id])
        XCTAssertEqual(buckets.todayTasks.map(\.id), [tToday.id])
        XCTAssertEqual(buckets.thisWeekTasks.map(\.id), [tWeek.id])
        XCTAssertEqual(buckets.pausedTasks.map(\.id), [tPaused.id])
        XCTAssertEqual(buckets.actionableCount, 3)

        // 月历投影验证：2026 年 12 月网格数量为 7 的整数倍且 12-06 标红、12-08 标橙
        let sampleLog = MaintenanceLogEntity(
            id: UUID(), taskID: tToday.id, completedAt: makeUTCDate(2026, 12, 3), cost: .major(50)
        )
        let projection = engine.buildCalendarMonth(for: now, tasks: allTasks, logs: [sampleLog], asOf: now)
        XCTAssertEqual(projection.cells.count % 7, 0)
        XCTAssertEqual(projection.cells.first(where: { $0.id == "2026-12-06" })?.severity, .overdue)
        XCTAssertEqual(projection.cells.first(where: { $0.id == "2026-12-08" })?.severity, .dueSoon)
        XCTAssertEqual(projection.cells.first(where: { $0.id == "2026-12-03" })?.severity, .completedOnly)

        // 筛选校验
        let vehicleFilter = MaintenanceFilterCriteria(category: .vehicle)
        XCTAssertEqual(engine.filterTasks(allTasks, criteria: vehicleFilter, assets: assets, rooms: rooms).map(\.id), [tWeek.id])

        let excludePausedKitchen = MaintenanceFilterCriteria(roomID: roomKitchen, includePaused: false)
        XCTAssertEqual(engine.filterTasks(allTasks, criteria: excludePausedKitchen, assets: assets, rooms: rooms).map(\.id), [tOverdue.id])

        let keywordHits = engine.filterTasks(allTasks, criteria: MaintenanceFilterCriteria(searchText: "SUV"), assets: assets, rooms: rooms)
        XCTAssertEqual(keywordHits.map(\.id), [tWeek.id])
    }
}

private actor LocalEventRecorder<Event: IDomainEvent> {
    private var storage: [Event] = []

    func append(_ event: Event) {
        storage.append(event)
    }

    func events() -> [Event] {
        storage
    }
}

private final class LocalSensorySpy: ISensoryFeedbackCoordinator, @unchecked Sendable {
    @MainActor var isHapticsEnabled: Bool = true
    @MainActor var isSoundEnabled: Bool = true
    @MainActor var hapticProfile: HapticProfileKind = .mechanicalCrisp
    @MainActor var masterVolume: Float = 0.8

    var recordedEvents: [SensoryInteractionEvent] = []
    var recordedSounds: [SoundCue] = []

    @MainActor func emit(_ event: SensoryInteractionEvent) {
        recordedEvents.append(event)
    }

    @MainActor func triggerHaptic(_ cue: HapticCue) {}

    @MainActor func playSound(_ cue: SoundCue, volumeScale: Float) {
        recordedSounds.append(cue)
    }
}
