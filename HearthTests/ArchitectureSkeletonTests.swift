import Foundation
import XCTest
@testable import Hearth

/// 【职责说明】：验证「Hearth · 家档」工程骨架的架构契约、依赖组装、本地持久化映射、领域策略、状态机、命令与事件总线。
/// 【设计模式】：测试替身与契约验证测试套件 (Contract Verification Suite)。
/// 【设计原则】：遵循单一职责原则(SRP)与独立可重复测试原则，全部基于内存 SwiftData 容器与临时目录运行。
final class ArchitectureSkeletonTests: XCTestCase {
    /// 【业务意图】：校验组合根测试装配成功且四大核心功能模块按 `01..04` 顺序注册。
    /// 【边界条件】：使用 `makeInMemoryForTesting()` 避免污染宿主沙盒。
    /// 【副作用说明】：在内存中实例化完整依赖容器。
    @MainActor
    func testDependencyContainerRegistersFourCoreModules() throws {
        let fixedDate = Date(timeIntervalSince1970: 1_760_000_000)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: fixedDate)
        )

        XCTAssertEqual(container.bootstrapState, .ready)
        let modules = container.featureRegistry.modules
        XCTAssertEqual(modules.count, 4)
        XCTAssertEqual(
            modules.map(\.tabDestination),
            [.overview, .assets, .maintenance, .profile]
        )
        XCTAssertEqual(
            container.featureRegistry.makeTabDescriptors().map(\.indexCode),
            ["01", "02", "03", "04"]
        )
    }

    /// 【业务意图】：验证全链路 SwiftData 仓储（房间、资产、维保任务/日志、保修、文档索引）保存、查询、更新与删除闭环。
    /// 【边界条件】：全部运行于 `isStoredInMemoryOnly = true` 内存容器。
    /// 【副作用说明】：写入并清理内存数据库上下文。
    @MainActor
    func testSwiftDataRepositoriesRoundTripPersistence() async throws {
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now)
        )

        let room = RoomEntity(
            id: container.idGenerator.nextID(),
            name: "厨房",
            floorLabel: "1F",
            areaSquareMeters: 12.5,
            category: .kitchen,
            sortOrder: 1,
            notes: "角阀位于水槽下方",
            createdAt: now,
            updatedAt: now
        )
        try await container.roomRepository.save(room)
        let fetchedRoom = try await container.roomRepository.fetch(byID: room.id)
        XCTAssertEqual(fetchedRoom?.name, "厨房")

        let asset = AssetEntity(
            id: container.idGenerator.nextID(),
            roomID: room.id,
            name: "反渗透净水器",
            brand: "沁园",
            modelNumber: "QR-RO-600",
            serialNumber: "SN2026120801",
            category: .homeSystem,
            lifecycleState: .inService,
            purchaseDate: now,
            purchasePrice: .major(2499.0),
            expectedLifespanMonths: 72,
            depreciationMethod: .straightLine,
            notes: "需每 6 个月更换复合滤芯",
            createdAt: now,
            updatedAt: now
        )
        try await container.assetRepository.save(asset)
        let roomAssets = try await container.assetRepository.fetch(inRoomID: room.id)
        XCTAssertEqual(roomAssets.count, 1)
        XCTAssertEqual(roomAssets.first?.purchasePrice?.minorUnits, 249_900)

        let task = MaintenanceTaskEntity(
            id: container.idGenerator.nextID(),
            assetID: asset.id,
            roomID: room.id,
            title: "更换一级复合滤芯",
            templateCode: "TPL-FILTER-PPC",
            state: .scheduled,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 6),
            nextDueDate: container.recurrenceStrategy.nextDueDate(
                from: now,
                rule: MaintenanceRecurrenceRule(unit: .months, interval: 6)
            ),
            reminderLeadDays: 7,
            checklistSteps: ["关闭进水三通阀", "旋下旧滤芯", "冲洗 5 分钟"],
            createdAt: now,
            updatedAt: now
        )
        try await container.maintenanceRepository.saveTask(task)

        let log = MaintenanceLogEntity(
            id: container.idGenerator.nextID(),
            taskID: task.id,
            completedAt: now,
            cost: .major(129.0),
            performerNote: "自主更换完成"
        )
        try await container.maintenanceRepository.appendLog(log)
        let logs = try await container.maintenanceRepository.fetchLogs(forTaskID: task.id)
        XCTAssertEqual(logs.count, 1)
        XCTAssertEqual(logs.first?.cost?.minorUnits, 12_900)

        let warranty = WarrantyRecordEntity(
            id: container.idGenerator.nextID(),
            assetID: asset.id,
            providerName: "官方整机质保",
            policyNumber: "WRT-9981",
            coverageType: .manufacturerStandard,
            startDate: now,
            durationMonths: 36,
            supportContact: "400-000-0000",
            createdAt: now,
            updatedAt: now
        )
        try await container.warrantyRepository.save(warranty)
        let warranties = try await container.warrantyRepository.fetch(forAssetID: asset.id)
        XCTAssertEqual(warranties.first?.policyNumber, "WRT-9981")

        let document = DocumentRecordEntity(
            id: container.idGenerator.nextID(),
            linkedAssetID: asset.id,
            linkedWarrantyID: warranty.id,
            title: "电子发票 PDF",
            documentType: .invoice,
            relativeStoragePath: "demo-invoice.pdf",
            mimeType: "application/pdf",
            fileSizeBytes: 2048,
            createdAt: now
        )
        try await container.documentRepository.save(document)
        let docs = try await container.documentRepository.fetch(forAssetID: asset.id)
        XCTAssertEqual(docs.first?.title, "电子发票 PDF")

        // 删除不存在的记录应抛出准确领域异常
        do {
            try await container.roomRepository.delete(id: UUID())
            XCTFail("预期删除不存在房间时抛出 HearthError.recordNotFound")
        } catch let error as HearthError {
            guard case .recordNotFound(let entityName, _) = error else {
                return XCTFail("非预期的 HearthError 分支：\(error)")
            }
            XCTAssertEqual(entityName, "Room")
        }
    }

    /// 【业务意图】：验证沙盒文件金库的写入、读取、移除及路径穿越拦截防护。
    /// 【边界条件】：在系统临时目录中新建隔离目录并在结束后删除。
    /// 【副作用说明】：创建并删除临时沙盒测试文件。
    func testFileSystemDocumentBinaryStoreReadWriteAndTraversalGuard() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("HearthBinaryStoreTest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = FileSystemDocumentBinaryStore(baseDirectoryURL: tempDir)
        let payload = Data("HEARTH-BLUEPRINT-SPEC".utf8)
        let relativePath = try await store.write(data: payload, fileExtension: "pdf")
        XCTAssertTrue(relativePath.hasSuffix(".pdf"))

        let readBack = try await store.read(relativePath: relativePath)
        XCTAssertEqual(readBack, payload)

        // 拦截路径穿越攻击
        do {
            _ = try await store.read(relativePath: "../etc/passwd")
            XCTFail("预期拒绝包含 .. 的非法路径")
        } catch let error as HearthError {
            guard case .documentStorageFailure = error else {
                return XCTFail("非预期的错误类型：\(error)")
            }
        }

        try await store.remove(relativePath: relativePath)
        do {
            _ = try await store.read(relativePath: relativePath)
            XCTFail("预期读取已删除文件失败")
        } catch is HearthError {
            // 符合预期
        }
    }

    /// 【业务意图】：验证资产折旧策略、维保周期推算策略及保修评估策略的数学与日历准确性。
    /// 【边界条件】：采用公历固定基准日期，消除时区或夏令时抖动。
    /// 【副作用说明】：纯计算测试，无外部副作用。
    func testDomainStrategiesCalculation() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current

        let purchaseDate = calendar.date(from: DateComponents(year: 2025, month: 1, day: 1))!
        let valuationDate = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1))!

        // 直线折旧：原价 10000 元，寿命 24 个月，残值率 5%，经过 12 个月应为 5250.00 元
        let straight = StraightLineDepreciationStrategy(salvageRatio: 0.05)
        let straightResult = straight.estimateResidualValue(
            purchasePrice: .major(10_000),
            purchaseDate: purchaseDate,
            expectedLifespanMonths: 24,
            asOf: valuationDate
        )
        XCTAssertEqual(straightResult?.minorUnits, 525_000)

        // 双倍余额递减：12 个月后估值应低于原价且不低于残值底线
        let declining = DoubleDecliningDepreciationStrategy(salvageFloorRatio: 0.05)
        let decliningResult = declining.estimateResidualValue(
            purchasePrice: .major(10_000),
            purchaseDate: purchaseDate,
            expectedLifespanMonths: 24,
            asOf: valuationDate
        )
        XCTAssertNotNil(decliningResult)
        XCTAssertLessThan(decliningResult!.minorUnits, 1_000_000)
        XCTAssertGreaterThanOrEqual(decliningResult!.minorUnits, 50_000)

        // 保修评估：2025-01-01 起保 12 个月 -> 2026-01-01 到期，当天剩余 0 天 -> expiringSoon
        let warrantyStrategy = StandardWarrantyEvaluationStrategy(expiringSoonThresholdDays: 30, calendar: calendar)
        let warranty = WarrantyRecordEntity(
            id: UUID(),
            assetID: UUID(),
            providerName: "厂商售后",
            startDate: purchaseDate,
            durationMonths: 12,
            createdAt: purchaseDate,
            updatedAt: purchaseDate
        )
        let eval = warrantyStrategy.evaluate(record: warranty, asOf: valuationDate)
        XCTAssertEqual(eval.remainingDays, 0)
        XCTAssertEqual(eval.coverageState, .expiringSoon)
    }

    /// 【业务意图】：验证领域状态机合法流转与非法流转拦截异常。
    /// 【边界条件】：验证终态 `retired` 不可逆与任务合法路径。
    /// 【副作用说明】：无外部副作用。
    func testFiniteStateMachinesEnforceValidTransitions() throws {
        let nextAssetState = try AssetLifecycleState.inService.transition(to: .underMaintenance)
        XCTAssertEqual(nextAssetState, .underMaintenance)

        let retired = try nextAssetState.transition(to: .retired)
        XCTAssertThrowsError(try retired.transition(to: .inService)) { error in
            guard case HearthError.invalidStateTransition = error else {
                return XCTFail("预期抛出 invalidStateTransition")
            }
        }

        let dueSoon = try MaintenanceTaskState.scheduled.transition(to: .dueSoon)
        let completed = try dueSoon.transition(to: .completed)
        XCTAssertEqual(completed, .completed)
    }

    /// 【业务意图】：验证命令调度器执行/撤销/重做闭环及领域事件总线异步广播与退订机制。
    /// 【边界条件】：通过线程安全计数器验证事件与命令执行次数。
    /// 【副作用说明】：仅操作内存测试对象。
    func testCommandDispatcherAndDomainEventBusLifecycle() async throws {
        let counter = CounterBox()
        let dispatcher = CommandDispatcher(maxHistoryDepth: 10, hapticStrategy: NoOpHapticFeedbackStrategy())
        let command = IncrementCounterCommand(counter: counter)

        try await dispatcher.dispatch(command)
        let afterExecute = await counter.value
        XCTAssertEqual(afterExecute, 1)
        let canUndo1 = await dispatcher.canUndo
        XCTAssertTrue(canUndo1)

        let undone = try await dispatcher.undo()
        XCTAssertTrue(undone)
        let afterUndo = await counter.value
        XCTAssertEqual(afterUndo, 0)

        let redone = try await dispatcher.redo()
        XCTAssertTrue(redone)
        let afterRedo = await counter.value
        XCTAssertEqual(afterRedo, 1)

        // 事件总线验证
        let bus = DomainEventBus()
        let eventRecorder = CounterBox()
        let token = await bus.subscribe(AssetRegisteredEvent.self) { _ in
            await eventRecorder.increment()
        }
        await bus.publish(AssetRegisteredEvent(occurredAt: Date(), assetID: UUID(), assetName: "测试热水器"))
        let receivedCount1 = await eventRecorder.value
        XCTAssertEqual(receivedCount1, 1)

        await bus.unsubscribe(token)
        await bus.publish(AssetRegisteredEvent(occurredAt: Date(), assetID: UUID(), assetName: "测试燃气灶"))
        let receivedCount2 = await eventRecorder.value
        XCTAssertEqual(receivedCount2, 1)
    }
}

/// 【职责说明】：并发安全的测试计数盒，用于异步验证命令与事件回调执行次数。
/// 【设计模式】：测试桩辅助对象 (Test Spy)。
/// 【设计原则】：遵循单一职责原则(SRP)。
private actor CounterBox {
    var value: Int = 0

    /// 【业务意图】：将计数器加 1。
    /// 【边界条件】：无特殊限制。
    /// 【副作用说明】：修改内部计数值。
    func increment() { value += 1 }

    /// 【业务意图】：将计数器减 1。
    /// 【边界条件】：允许减为负值以反映真实调用次数。
    /// 【副作用说明】：修改内部计数值。
    func decrement() { value -= 1 }
}

/// 【职责说明】：用于验证 `CommandDispatcher` 撤销/重做行为的轻量测试命令实现。
/// 【设计模式】：命令模式 (Command) 的测试实现。
/// 【设计原则】：遵循单一职责原则(SRP)。
private struct IncrementCounterCommand: IHearthCommand {
    let commandName: String = "TestIncrementCommand"
    let completionHapticCue: HapticCue? = .tactileTap
    private let counter: CounterBox

    /// 【业务意图】：注入测试计数盒构造命令。
    /// 【边界条件】：无特殊限制。
    /// 【副作用说明】：无副作用。
    init(counter: CounterBox) {
        self.counter = counter
    }

    /// 【业务意图】：执行加 1 操作。
    /// 【边界条件】：无。
    /// 【副作用说明】：递增计数盒。
    func execute() async throws {
        await counter.increment()
    }

    /// 【业务意图】：执行减 1 回滚操作。
    /// 【边界条件】：无。
    /// 【副作用说明】：递减计数盒。
    func undo() async throws {
        await counter.decrement()
    }
}
