import Foundation
import XCTest
@testable import Hearth

/// 【职责说明】：验证「Hearth · 家档」第 3 步资产台账完整业务逻辑，涵盖房间层级 CRUD、资产 CRUD 与状态机、检索排序分组、精度折旧、照片沙盒、多感官观察者与视图模型端到端流程。
/// 【设计模式】：契约与行为验证测试套件 (Integration & Unit Verification Suite)。
/// 【设计原则】：遵循单一职责原则(SRP)与隔离可重复测试原则，全部运行于纯内存 SwiftData 与临时目录沙盒。
final class AssetsLedgerTests: XCTestCase {
    private var tempDirectories: [URL] = []

    override func tearDown() {
        for dir in tempDirectories {
            try? FileManager.default.removeItem(at: dir)
        }
        tempDirectories.removeAll()
        super.tearDown()
    }

    private func makeTempDirectory(prefix: String) -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)-\(UUID().uuidString)", isDirectory: true)
        tempDirectories.append(dir)
        return dir
    }

    /// 【业务意图】：验证房间增删改、自定义图标与 6 套色标持久化、3 级最大深度与防环校验、重排命令及删除父房间后子房间提升、资产 `roomID` 置空与 Undo/Redo 无损恢复。
    /// 【边界条件】：基于内存 SwiftData 容器与真实 `CommandDispatcher`。
    /// 【副作用说明】：写入内存数据库并清理临时目录。
    @MainActor
    func testRoomCRUDCommandsHierarchyAndUndoRedo() async throws {
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: makeTempDirectory(prefix: "HearthRoomDocs"),
            photoDirectoryURL: makeTempDirectory(prefix: "HearthRoomPhotos")
        )
        let policy = RoomHierarchyPolicy(maxDepth: 3)

        let createdEvents = EventRecorderBox<RoomCreatedEvent>()
        let deletedEvents = EventRecorderBox<RoomDeletedEvent>()
        let tok1 = await container.eventBus.subscribe(RoomCreatedEvent.self) { event in
            await createdEvents.append(event)
        }
        let tok2 = await container.eventBus.subscribe(RoomDeletedEvent.self) { event in
            await deletedEvents.append(event)
        }
        defer {
            Task {
                await container.eventBus.unsubscribe(tok1)
                await container.eventBus.unsubscribe(tok2)
            }
        }

        let parentRoom = RoomEntity(
            id: container.idGenerator.nextID(),
            name: "起居大厅",
            floorLabel: "1F",
            areaSquareMeters: 36.5,
            category: .livingRoom,
            sortOrder: 1,
            notes: "配电箱在入口右侧",
            createdAt: now,
            updatedAt: now,
            iconSystemName: "tv",
            accentTone: .blueprint
        )
        try await container.commandDispatcher.dispatch(
            CreateRoomCommand(room: parentRoom, ledgerService: container.assetLedgerService)
        )

        let childRoom = RoomEntity(
            id: container.idGenerator.nextID(),
            name: "西厨水吧区",
            floorLabel: "1F",
            areaSquareMeters: 8.0,
            category: .kitchen,
            sortOrder: 2,
            notes: "预留净水三通",
            createdAt: now,
            updatedAt: now,
            parentRoomID: parentRoom.id,
            iconSystemName: "sink",
            accentTone: .patina
        )
        try await container.commandDispatcher.dispatch(
            CreateRoomCommand(room: childRoom, ledgerService: container.assetLedgerService)
        )

        let level3Zone = RoomEntity(
            id: container.idGenerator.nextID(),
            name: "净水底柜",
            floorLabel: "1F-CAB",
            category: .utility,
            sortOrder: 3,
            createdAt: now,
            updatedAt: now,
            parentRoomID: childRoom.id
        )
        try await container.commandDispatcher.dispatch(
            CreateRoomCommand(room: level3Zone, ledgerService: container.assetLedgerService)
        )

        // 超出 3 级最大深度的第 4 级空间应被策略拦截
        let tooDeepRoom = RoomEntity(
            id: container.idGenerator.nextID(),
            name: "超深子格",
            createdAt: now,
            updatedAt: now,
            parentRoomID: level3Zone.id
        )
        do {
            _ = try await container.assetLedgerService.createRoom(tooDeepRoom)
            XCTFail("预期拒绝超过 3 级深度的房间创建")
        } catch HearthError.invalidInput {
            // 符合预期
        }

        let allRooms = try await container.roomRepository.fetchAll()
        XCTAssertTrue(policy.availableParents(for: parentRoom.id, in: allRooms).isEmpty)

        // 验证 ReorderRoomsCommand 排序与撤销/重做
        let initialOrder = allRooms.map(\.id)
        let reversedOrder = Array(initialOrder.reversed())
        try await container.commandDispatcher.dispatch(
            ReorderRoomsCommand(
                previousOrderedIDs: initialOrder,
                newOrderedIDs: reversedOrder,
                ledgerService: container.assetLedgerService
            )
        )
        let afterReorder = try await container.roomRepository.fetchAll().map(\.id)
        XCTAssertEqual(afterReorder, reversedOrder)

        let didUndoReorder = try await container.commandDispatcher.undo()
        XCTAssertTrue(didUndoReorder)
        let afterUndoReorder = try await container.roomRepository.fetchAll().map(\.id)
        XCTAssertEqual(afterUndoReorder, initialOrder)

        let fetchedParent = try await container.roomRepository.fetch(byID: parentRoom.id)
        XCTAssertEqual(fetchedParent?.resolvedIconSystemName, "tv")
        XCTAssertEqual(fetchedParent?.accentTone, .blueprint)

        // 更新房间名称与色标
        var updatedParent = parentRoom
        updatedParent.name = "客厅主厅"
        updatedParent.accentTone = .slate
        try await container.commandDispatcher.dispatch(
            UpdateRoomCommand(before: parentRoom, after: updatedParent, ledgerService: container.assetLedgerService)
        )
        let afterUpdate = try await container.roomRepository.fetch(byID: parentRoom.id)
        XCTAssertEqual(afterUpdate?.name, "客厅主厅")
        XCTAssertEqual(afterUpdate?.accentTone, .slate)

        // 校验防环：父房间试图挂到自己的子房间下应抛出 invalidInput
        var illegalCycle = updatedParent
        illegalCycle.parentRoomID = childRoom.id
        do {
            _ = try await container.assetLedgerService.updateRoom(illegalCycle)
            XCTFail("预期检测出父子空间循环引用并拦截")
        } catch let error as HearthError {
            guard case .invalidInput = error else {
                return XCTFail("非预期的错误分支：\(error)")
            }
        }

        // 在父房间下创建资产
        let tvAsset = AssetEntity(
            id: container.idGenerator.nextID(),
            roomID: parentRoom.id,
            name: "OLED 激光电视",
            brand: "Sony",
            modelNumber: "XR-77A80L",
            serialNumber: "SN-TV-001",
            category: .electronics,
            purchaseDate: now,
            purchasePrice: .major(16_999),
            createdAt: now,
            updatedAt: now
        )
        _ = try await container.assetLedgerService.createAsset(tvAsset)

        // 删除父房间：旗下资产 roomID 必须彻底置空，子房间 parentRoomID 应被平滑提升为 nil
        let deleteRoomCmd = DeleteRoomCommand(
            room: updatedParent,
            directChildrenBeforeDelete: [childRoom],
            affectedAssetIDs: [tvAsset.id],
            ledgerService: container.assetLedgerService,
            roomRepository: container.roomRepository,
            assetRepository: container.assetRepository,
            eventBus: container.eventBus,
            clock: container.clock,
            idGenerator: container.idGenerator
        )
        try await container.commandDispatcher.dispatch(deleteRoomCmd)

        let deletedParentCheck = try await container.roomRepository.fetch(byID: parentRoom.id)
        XCTAssertNil(deletedParentCheck)
        let promotedChild = try await container.roomRepository.fetch(byID: childRoom.id)
        XCTAssertNil(promotedChild?.parentRoomID)
        let detachedAsset = try await container.assetRepository.fetch(byID: tvAsset.id)
        XCTAssertNotNil(detachedAsset)
        XCTAssertNil(detachedAsset?.roomID, "删房后资产必须保留且 roomID 置空")

        let deletedEventList = await deletedEvents.items
        XCTAssertEqual(deletedEventList.last?.unassignedAssetIDs, [tvAsset.id])
        XCTAssertEqual(deletedEventList.last?.reparentedChildRoomIDs, [childRoom.id])

        // Undo 撤销删除：父房间、子空间父级与资产归属应全部复原
        let didUndo = try await container.commandDispatcher.undo()
        XCTAssertTrue(didUndo)
        let restoredParent = try await container.roomRepository.fetch(byID: parentRoom.id)
        let restoredChild = try await container.roomRepository.fetch(byID: childRoom.id)
        let restoredAsset = try await container.assetRepository.fetch(byID: tvAsset.id)
        XCTAssertEqual(restoredParent?.name, "客厅主厅")
        XCTAssertEqual(restoredChild?.parentRoomID, parentRoom.id)
        XCTAssertEqual(restoredAsset?.roomID, parentRoom.id)

        // Redo 再次删除
        let didRedo = try await container.commandDispatcher.redo()
        XCTAssertTrue(didRedo)
        let deletedAgain = try await container.roomRepository.fetch(byID: parentRoom.id)
        XCTAssertNil(deletedAgain)
        let createdEventList = await createdEvents.items
        XCTAssertGreaterThanOrEqual(createdEventList.count, 4)
    }

    /// 【业务意图】：验证资产 CRUD、照片引用落库、状态机合法与非法流转拦截，以及删除含保修记录的资产后 Undo 完整还原资产与保修单。
    /// 【边界条件】：验证 `.retired -> .inService` 不可逆拦截与 Undo 恢复能力。
    /// 【副作用说明】：写入内存数据库并销毁临时照片目录。
    @MainActor
    func testAssetCRUDCommandsStateMachineAndWarrantyUndo() async throws {
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: makeTempDirectory(prefix: "HearthAssetDocs"),
            photoDirectoryURL: makeTempDirectory(prefix: "HearthAssetPhotos")
        )

        let photoData = BlueprintDemoPhotoGenerator.generateBlueprintPhotoData(
            title: "咖啡机铭牌",
            subtitle: "Lelit Bianca",
            figureCode: "FIG.01"
        )
        let photoRef = try await container.assetPhotoStore.savePhoto(
            imageData: photoData,
            preferredExtension: "jpg",
            caption: "机身铭牌",
            sortOrder: 0
        )

        let asset = AssetEntity(
            id: container.idGenerator.nextID(),
            roomID: nil,
            name: "意式双锅炉咖啡机",
            brand: "Lelit",
            modelNumber: "Bianca V3",
            serialNumber: "SN-LELIT-2026",
            category: .appliance,
            lifecycleState: .inService,
            purchaseDate: now,
            purchasePrice: .major(14_800),
            expectedLifespanMonths: 60,
            depreciationMethod: .decliningBalance,
            notes: "需使用软水",
            createdAt: now,
            updatedAt: now,
            subcategory: "意式咖啡机",
            purchaseChannel: "官方旗舰店",
            storageLocation: "餐边柜台面",
            salvageRate: 0.1,
            tags: ["高频使用", "咖啡角"],
            photos: [photoRef]
        )

        try await container.commandDispatcher.dispatch(
            CreateAssetCommand(
                asset: asset,
                ledgerService: container.assetLedgerService,
                assetRepository: container.assetRepository,
                eventBus: container.eventBus,
                clock: container.clock,
                idGenerator: container.idGenerator
            )
        )

        let fetched = try await container.assetRepository.fetch(byID: asset.id)
        XCTAssertEqual(fetched?.photos.count, 1)
        XCTAssertEqual(fetched?.photos.first?.caption, "机身铭牌")
        XCTAssertEqual(fetched?.tags, ["高频使用", "咖啡角"])

        // 挂接一条关联保修单
        let warranty = WarrantyRecordEntity(
            id: container.idGenerator.nextID(),
            assetID: asset.id,
            providerName: "品牌官方联保",
            policyNumber: "WRT-LELIT-88",
            coverageType: .manufacturerStandard,
            startDate: now,
            durationMonths: 24,
            createdAt: now,
            updatedAt: now
        )
        try await container.warrantyRepository.save(warranty)

        // 合法状态迁移：inService -> retired
        var retiredAsset = try XCTUnwrap(fetched)
        retiredAsset.lifecycleState = .retired
        try await container.commandDispatcher.dispatch(
            UpdateAssetCommand(
                before: fetched!,
                after: retiredAsset,
                ledgerService: container.assetLedgerService,
                assetRepository: container.assetRepository,
                eventBus: container.eventBus,
                clock: container.clock,
                idGenerator: container.idGenerator
            )
        )

        // 非法状态迁移：retired -> inService 应抛出 invalidStateTransition
        var illegalReopen = retiredAsset
        illegalReopen.lifecycleState = .inService
        do {
            try await container.commandDispatcher.dispatch(
                UpdateAssetCommand(
                    before: retiredAsset,
                    after: illegalReopen,
                    ledgerService: container.assetLedgerService,
                    assetRepository: container.assetRepository,
                    eventBus: container.eventBus,
                    clock: container.clock,
                    idGenerator: container.idGenerator
                )
            )
            XCTFail("预期阻止终态 retired 恢复为 inService")
        } catch let error as HearthError {
            guard case .invalidStateTransition = error else {
                return XCTFail("非预期的错误分支：\(error)")
            }
        }

        // 删除资产（关联保修单将被 SwiftData 级联删除），随后 Undo 必须一并恢复资产和保修单
        let linkedWarranties = try await container.warrantyRepository.fetch(forAssetID: asset.id)
        try await container.commandDispatcher.dispatch(
            DeleteAssetCommand(
                asset: retiredAsset,
                linkedWarranties: linkedWarranties,
                assetRepository: container.assetRepository,
                warrantyRepository: container.warrantyRepository,
                eventBus: container.eventBus,
                clock: container.clock,
                idGenerator: container.idGenerator
            )
        )

        let deletedAsset = try await container.assetRepository.fetch(byID: asset.id)
        XCTAssertNil(deletedAsset)
        let deletedWarranties = try await container.warrantyRepository.fetch(forAssetID: asset.id)
        XCTAssertTrue(deletedWarranties.isEmpty)

        let undone = try await container.commandDispatcher.undo()
        XCTAssertTrue(undone)
        let restoredAsset = try await container.assetRepository.fetch(byID: asset.id)
        let restoredWarranties = try await container.warrantyRepository.fetch(forAssetID: asset.id)
        XCTAssertEqual(restoredAsset?.name, "意式双锅炉咖啡机")
        XCTAssertEqual(restoredWarranties.count, 1)
        XCTAssertEqual(restoredWarranties.first?.policyNumber, "WRT-LELIT-88")
    }

    /// 【业务意图】：验证 `AssetLedgerQueryEngine` 接入 `GlobalSearchEngine` 检索、房间/分类/状态/归档筛选、5 种排序策略以及按房间（含空房间/未分配）与按分类分组。
    /// 【边界条件】：纯内存测试快照，不依赖 UI。
    /// 【副作用说明】：无副作用。
    func testQueryEngineWithGlobalSearchEngineFiltersSortAndGrouping() {
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let kitchenID = UUID()
        let emptyStudyID = UUID()

        let kitchen = RoomEntity(
            id: kitchenID,
            name: "主厨房",
            floorLabel: "1F",
            category: .kitchen,
            sortOrder: 1,
            createdAt: now,
            updatedAt: now
        )
        let emptyStudy = RoomEntity(
            id: emptyStudyID,
            name: "北书房",
            floorLabel: "2F",
            category: .study,
            sortOrder: 2,
            createdAt: now,
            updatedAt: now
        )

        let oldDate = Date(timeIntervalSince1970: 1_700_000_000)
        let purifier = AssetEntity(
            id: UUID(),
            roomID: kitchenID,
            name: "净水器",
            brand: "沁园",
            modelNumber: "RO-800",
            serialNumber: "SN-RO",
            category: .homeSystem,
            lifecycleState: .inService,
            purchaseDate: oldDate,
            purchasePrice: .major(3000),
            expectedLifespanMonths: 60,
            depreciationMethod: .straightLine,
            notes: "需每半年换芯",
            createdAt: oldDate,
            updatedAt: now.addingTimeInterval(-100)
        )
        let camera = AssetEntity(
            id: UUID(),
            roomID: nil,
            name: "微单相机",
            brand: "Sony",
            modelNumber: "A7M4",
            serialNumber: "SN-CAM",
            category: .electronics,
            lifecycleState: .underMaintenance,
            purchaseDate: now.addingTimeInterval(-86_400 * 30),
            purchasePrice: .major(15_000),
            expectedLifespanMonths: 48,
            depreciationMethod: .doubleDeclining,
            createdAt: now,
            updatedAt: now,
            tags: ["摄影"]
        )
        let archivedOld = AssetEntity(
            id: UUID(),
            roomID: kitchenID,
            name: "旧豆浆机",
            brand: "九阳",
            category: .appliance,
            lifecycleState: .retired,
            purchasePrice: .major(500),
            createdAt: oldDate,
            updatedAt: oldDate,
            isArchived: true,
            archivedAt: now
        )

        let snapshot = SampleHouseholdSnapshot(
            rooms: [kitchen, emptyStudy],
            assets: [purifier, camera, archivedOld],
            tasks: [],
            warranties: [],
            documents: []
        )

        let valuationService = AssetValuationSummaryService(strategies: [
            .straightLine: StraightLineDepreciationStrategy(),
            .decliningBalance: FixedRateDecliningDepreciationStrategy(),
            .doubleDeclining: DoubleDecliningDepreciationStrategy(),
            .none: NoDepreciationStrategy()
        ])
        let queryEngine = AssetLedgerQueryEngine()

        // 1. 默认条件：隐藏归档 -> 仅 2 件活跃资产
        let defaultHits = queryEngine.filterAndSort(
            in: snapshot,
            criteria: AssetLedgerFilterCriteria(),
            valuationService: valuationService,
            referenceDate: now
        )
        XCTAssertEqual(defaultHits.map(\.id), [camera.id, purifier.id])

        // 2. 开启归档 + 名称升序
        let withArchived = queryEngine.filterAndSort(
            in: snapshot,
            criteria: AssetLedgerFilterCriteria(includeArchived: true, sortOption: .nameAsc),
            valuationService: valuationService,
            referenceDate: now
        )
        XCTAssertEqual(withArchived.count, 3)

        // 3. 接入 GlobalSearchEngine 按房间名检索
        let roomSearchHits = queryEngine.filterAndSort(
            in: snapshot,
            criteria: AssetLedgerFilterCriteria(searchQuery: "主厨房"),
            valuationService: valuationService,
            referenceDate: now
        )
        XCTAssertEqual(roomSearchHits.map(\.id), [purifier.id])

        // 4. 按残值降序（微单原价高但仍远高于净水器）
        let byResidual = queryEngine.filterAndSort(
            in: snapshot,
            criteria: AssetLedgerFilterCriteria(sortOption: .residualValueDesc),
            valuationService: valuationService,
            referenceDate: now
        )
        XCTAssertEqual(byResidual.first?.id, camera.id)

        // 5. 按房间分组（无收窄过滤时保留空书房，末尾展示未分配空间）
        let roomSections = queryEngine.groupByRoom(
            assets: defaultHits,
            rooms: snapshot.rooms,
            criteria: AssetLedgerFilterCriteria(),
            valuationService: valuationService,
            referenceDate: now
        )
        XCTAssertEqual(roomSections.count, 3)
        XCTAssertEqual(roomSections[0].room?.id, kitchenID)
        XCTAssertEqual(roomSections[0].assets.count, 1)
        XCTAssertEqual(roomSections[1].room?.id, emptyStudyID)
        XCTAssertEqual(roomSections[1].assets.count, 0)
        XCTAssertNil(roomSections[2].room)
        XCTAssertEqual(roomSections[2].assets.map(\.id), [camera.id])

        // 6. 按分类分组
        let categorySections = queryEngine.groupByCategory(
            assets: defaultHits,
            valuationService: valuationService,
            referenceDate: now
        )
        XCTAssertEqual(categorySections.count, 2)
    }

    /// 【业务意图】：验证 `AssetLedgerValidator` 金额分单位高精度解析边界与 4 种折旧策略 / 曲线报告口径。
    /// 【边界条件】：验证 `¥`、千分位逗号、空输入、负数拦截及极限大数拦截。
    /// 【副作用说明】：纯计算校验，无外部副作用。
    func testValidatorMonetaryPrecisionAndDepreciationStrategies() throws {
        XCTAssertNil(try AssetLedgerValidator.parseMonetaryAmount(from: "   "))

        let parsed1 = try AssetLedgerValidator.parseMonetaryAmount(from: "¥12,345.67")
        XCTAssertEqual(parsed1?.minorUnits, 1_234_567)
        XCTAssertEqual(AssetLedgerValidator.editablePriceString(from: parsed1), "12345.67")

        let parsed2 = try AssetLedgerValidator.parseMonetaryAmount(from: "8000")
        XCTAssertEqual(parsed2?.minorUnits, 800_000)
        XCTAssertEqual(AssetLedgerValidator.editablePriceString(from: parsed2), "8000")

        XCTAssertThrowsError(try AssetLedgerValidator.parseMonetaryAmount(from: "-100"))
        XCTAssertThrowsError(try AssetLedgerValidator.parseMonetaryAmount(from: "abc"))
        XCTAssertThrowsError(try AssetLedgerValidator.parseMonetaryAmount(from: "9999999999999"))

        XCTAssertNil(try AssetLedgerValidator.parseOptionalArea(from: ""))
        XCTAssertEqual(try AssetLedgerValidator.parseOptionalArea(from: "24.5㎡"), 24.5)
        XCTAssertThrowsError(try AssetLedgerValidator.parseOptionalArea(from: "-5"))

        XCTAssertEqual(AssetLedgerValidator.parseTags(from: "#涉水, 滤芯， #涉水, 高频"), ["涉水", "滤芯", "高频"])

        // 验证 FixedRateDecliningDepreciationStrategy 与分析报告
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let purchase = calendar.date(from: DateComponents(year: 2024, month: 1, day: 1))!
        let valuation = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1))!

        let asset = AssetEntity(
            id: UUID(),
            name: "测试洗烘机",
            purchaseDate: purchase,
            purchasePrice: .major(10_000),
            expectedLifespanMonths: 60,
            depreciationMethod: .decliningBalance,
            createdAt: purchase,
            updatedAt: purchase,
            salvageRate: 0.10
        )
        let service = AssetValuationSummaryService(strategies: [
            .straightLine: StraightLineDepreciationStrategy(),
            .decliningBalance: FixedRateDecliningDepreciationStrategy(),
            .doubleDeclining: DoubleDecliningDepreciationStrategy(),
            .none: NoDepreciationStrategy()
        ])
        let report = try XCTUnwrap(service.buildReport(for: asset, asOf: valuation))
        XCTAssertEqual(report.elapsedMonths, 24)
        XCTAssertEqual(report.remainingMonths, 36)
        XCTAssertGreaterThan(report.currentResidualValue.minorUnits, 100_000)
        XCTAssertLessThan(report.currentResidualValue.minorUnits, 1_000_000)
        XCTAssertGreaterThanOrEqual(report.curvePoints.count, 2)
    }

    /// 【业务意图】：验证通过 `CommandDispatcher` 执行资产与房间命令时，同步触发触觉适配反馈与 `AssetLedgerSensoryObserver` 领域事件声学反馈。
    /// 【边界条件】：使用测试 Spy 替代真实硬件，保证在 CI/模拟器稳定断言。
    /// 【副作用说明】：写入内存数据库并立即停止观察者订阅。
    @MainActor
    func testSensoryObserverAndCommandDispatcherIntegration() async throws {
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let spyCoordinator = SensoryCoordinatorSpy()
        let eventBus = DomainEventBus()
        let observer = AssetLedgerSensoryObserver(eventBus: eventBus, sensoryCoordinator: spyCoordinator)
        await observer.start()

        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: makeTempDirectory(prefix: "HearthSensoryDocs"),
            photoDirectoryURL: makeTempDirectory(prefix: "HearthSensoryPhotos")
        )
        let ledgerService = AssetLedgerService(
            assetRepository: container.assetRepository,
            roomRepository: container.roomRepository,
            photoStore: container.assetPhotoStore,
            eventBus: eventBus,
            clock: container.clock,
            idGenerator: container.idGenerator
        )
        let dispatcher = CommandDispatcher(
            maxHistoryDepth: 10,
            hapticStrategy: SensoryCoordinatorHapticAdapter(coordinator: spyCoordinator)
        )

        let room = RoomEntity(
            id: UUID(),
            name: "感官测试室",
            createdAt: now,
            updatedAt: now
        )
        try await dispatcher.dispatch(CreateRoomCommand(room: room, ledgerService: ledgerService))

        let asset = AssetEntity(
            id: UUID(),
            roomID: room.id,
            name: "测试空调",
            createdAt: now,
            updatedAt: now
        )
        try await dispatcher.dispatch(
            CreateAssetCommand(
                asset: asset,
                ledgerService: ledgerService,
                assetRepository: container.assetRepository,
                eventBus: eventBus,
                clock: container.clock,
                idGenerator: container.idGenerator
            )
        )

        XCTAssertEqual(spyCoordinator.triggeredHaptics, [.blueprintSnap, .blueprintSnap])
        XCTAssertEqual(spyCoordinator.playedSounds.map(\.0), [.taskChime, .taskChime])

        await observer.stop()
    }

    /// 【业务意图】：验证 `BlueprintDemoPhotoGenerator` 生成的测绘样图经 `FileSystemAssetPhotoStore` 原图+缩略图写入、缓存读取及安全移除。
    /// 【边界条件】：隔离临时目录，测试结束自动清理。
    /// 【副作用说明】：读写临时测试沙盒目录。
    func testFileSystemAssetPhotoStoreAndDemoGenerator() async throws {
        let photoDir = makeTempDirectory(prefix: "HearthPhotoStoreTest")
        let store = FileSystemAssetPhotoStore(baseDirectoryURL: photoDir)
        let rawData = BlueprintDemoPhotoGenerator.generateBlueprintPhotoData(
            title: "中央空调外机",
            subtitle: "大金 VRV",
            figureCode: "FIG.01"
        )
        XCTAssertFalse(rawData.isEmpty)

        let ref = try await store.savePhoto(
            imageData: rawData,
            preferredExtension: "jpg",
            caption: "外机铭牌",
            sortOrder: 0
        )
        let loadedThumb = try await store.loadThumbnailData(for: ref)
        let loadedFull = try await store.loadFullImageData(for: ref)
        XCTAssertFalse(loadedThumb.isEmpty)
        XCTAssertEqual(loadedFull, rawData)

        try await store.deletePhoto(ref)
        do {
            _ = try await store.loadFullImageData(for: ref)
            XCTFail("预期照片删除后不可再读取")
        } catch is HearthError {
            // 符合预期
        }
    }

    /// 【业务意图】：端到端验证 `AssetsLedgerViewModel` 空态装载示例数据、新建空间、新建资产、编辑、删除与撤销的完整台账业务流。
    /// 【边界条件】：在内存容器上顺序执行全部操作，校验 `dataRevision` 与视图投影同步更新。
    /// 【副作用说明】：操作内存仓储与临时目录。
    @MainActor
    func testAssetsLedgerViewModelEndToEndWorkflow() async throws {
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: makeTempDirectory(prefix: "HearthVMDocs"),
            photoDirectoryURL: makeTempDirectory(prefix: "HearthVMPhotos")
        )
        let viewModel = AssetsLedgerViewModel(container: container)
        await viewModel.reload(showToast: false)
        XCTAssertTrue(viewModel.isLedgerEmpty)

        // 一键装载示例数据
        await viewModel.loadSampleData()
        XCTAssertFalse(viewModel.isLedgerEmpty)
        XCTAssertEqual(viewModel.snapshot.rooms.count, 5)
        XCTAssertEqual(viewModel.snapshot.assets.count, 8)
        let revAfterSeed = container.experienceState.dataRevision

        // 新建自定义空间
        let newRoom = await viewModel.createRoom(
            name: "屋顶露台",
            floorLabel: "RF",
            areaSquareMeters: 22.0,
            category: .utility,
            parentRoomID: nil,
            iconSystemName: "sun.max",
            accentTone: .brass,
            notes: "自动滴灌主机位"
        )
        let createdRoom = try XCTUnwrap(newRoom)
        XCTAssertEqual(viewModel.snapshot.rooms.count, 6)
        XCTAssertGreaterThan(container.experienceState.dataRevision, revAfterSeed)

        // 在新空间内新建资产并生成蓝图样图
        let photoRef = try await viewModel.generateDemoBlueprintPhoto(
            title: "太阳能补光灯",
            subtitle: "户外防水",
            sortOrder: 0
        )
        let draftAsset = AssetEntity(
            id: container.idGenerator.nextID(),
            roomID: createdRoom.id,
            name: "露台滴灌控制器",
            brand: "嘉丁拿",
            modelNumber: "Smart-19032",
            serialNumber: "SN-GD-09",
            category: .botanical,
            purchaseDate: now,
            purchasePrice: .major(1299),
            expectedLifespanMonths: 48,
            depreciationMethod: .straightLine,
            notes: "入冬前放空余水",
            createdAt: now,
            updatedAt: now,
            photos: [photoRef]
        )
        let createdAsset = await viewModel.createAsset(draftAsset)
        let savedAsset = try XCTUnwrap(createdAsset)
        XCTAssertEqual(viewModel.snapshot.assets.count, 9)
        XCTAssertTrue(viewModel.canUndo)

        // 验证搜索定位与按价格排序及归档过滤
        viewModel.criteria.searchQuery = "水槽下柜"
        XCTAssertEqual(viewModel.filteredAssets.count, 1)
        XCTAssertEqual(viewModel.filteredAssets.first?.name, "厨下反渗透净水器 1000G")

        viewModel.resetFilters()
        viewModel.criteria.sortOption = .purchasePriceDesc
        XCTAssertEqual(viewModel.filteredAssets.first?.name, "客厅中央风管空调")

        viewModel.criteria.lifecycleState = .underMaintenance
        XCTAssertEqual(viewModel.filteredAssets.count, 1)
        XCTAssertTrue(viewModel.criteria.hasNarrowingFilters)
        viewModel.resetFilters()

        // 归档筛选验证
        let archivedOk = await viewModel.toggleArchive(savedAsset)
        XCTAssertTrue(archivedOk)
        XCTAssertEqual(viewModel.filteredAssets.count, 8)
        viewModel.criteria.includeArchived = true
        XCTAssertEqual(viewModel.filteredAssets.count, 9)
        viewModel.resetFilters()

        // 删除后通过视图模型一键撤销还原
        let deleted = await viewModel.deleteAsset(savedAsset)
        XCTAssertTrue(deleted)
        XCTAssertNil(viewModel.asset(byID: savedAsset.id))

        let undone = await viewModel.undoLastCommand()
        XCTAssertTrue(undone)
        XCTAssertNotNil(viewModel.asset(byID: savedAsset.id))
    }

    /// 【业务意图】：验证全字段 SwiftData 仓储无损往返、批量移动/打标签/删除级联照片清理、内存 LRU 缩略图缓存及路径穿越防御。
    /// 【边界条件】：使用独立临时沙盒目录与纯内存数据库。
    /// 【副作用说明】：读写临时文件并随测试结束清理。
    @MainActor
    func testExpandedRepositoryRoundTripBatchOperationsAndPhotoCacheSecurity() async throws {
        let now = Date(timeIntervalSince1970: 1_765_500_000)
        let photoDir = makeTempDirectory(prefix: "HearthBatchAndCachePhotos")
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: makeTempDirectory(prefix: "HearthBatchDocs"),
            photoDirectoryURL: photoDir
        )

        let recorder = EventRecorderBox<AssetsBatchModifiedEvent>()
        _ = await container.eventBus.subscribe(AssetsBatchModifiedEvent.self) { event in
            await recorder.append(event)
        }

        let roomA = try await container.assetLedgerService.createRoom(
            RoomEntity(id: UUID(), name: "书房", floorLabel: "1F", category: .study, sortOrder: 1, createdAt: now, updatedAt: now, iconSystemName: "server.rack", accentTone: .patina)
        )
        let roomB = try await container.assetLedgerService.createRoom(
            RoomEntity(id: UUID(), name: "储藏室", floorLabel: "B1", category: .utility, sortOrder: 2, createdAt: now, updatedAt: now)
        )

        let store = FileSystemAssetPhotoStore(baseDirectoryURL: photoDir, thumbnailMaxPixelSize: 240, maxCachedThumbnailCount: 16)
        let imgData = BlueprintDemoPhotoGenerator.generateBlueprintPhotoData(title: "四盘位 NAS", subtitle: "S/N SYN-991")
        let photoRef = try await store.savePhoto(
            imageData: imgData,
            preferredExtension: "../PNG",
            caption: "机柜正面照",
            sortOrder: 0
        )
        XCTAssertTrue(photoRef.relativeStoragePath.hasPrefix("originals/"))
        XCTAssertTrue(photoRef.thumbnailRelativePath.hasPrefix("thumbnails/"))
        XCTAssertFalse(photoRef.relativeStoragePath.contains(".."))
        let cachedCount1 = await store.cachedThumbnailCount()
        XCTAssertEqual(cachedCount1, 1)

        await store.clearMemoryThumbnailCache()
        let cachedCountAfterClear = await store.cachedThumbnailCount()
        XCTAssertEqual(cachedCountAfterClear, 0)
        let reloadedThumb = try await store.loadThumbnailData(for: photoRef)
        XCTAssertFalse(reloadedThumb.isEmpty)
        let cachedCountAfterReload = await store.cachedThumbnailCount()
        XCTAssertEqual(cachedCountAfterReload, 1)

        // 越权路径拦截
        let maliciousRef = AssetPhotoReference(
            relativeStoragePath: "../../etc/passwd",
            thumbnailRelativePath: "../../etc/passwd"
        )
        do {
            _ = try await store.loadFullImageData(for: maliciousRef)
            XCTFail("预期拒绝非法越权路径")
        } catch HearthError.documentStorageFailure {
            // 符合预期
        }

        // 全扩展字段往返验证
        let fullAsset = AssetEntity(
            id: container.idGenerator.nextID(),
            roomID: roomA.id,
            name: "四盘位私有云 NAS",
            brand: "群晖",
            modelNumber: "DS923+",
            serialNumber: "SYN-2026-991",
            category: .electronics,
            lifecycleState: .inService,
            purchaseDate: now,
            purchasePrice: .major(4_299.50),
            expectedLifespanMonths: 60,
            depreciationMethod: .decliningBalance,
            notes: "挂载双氦气盘",
            createdAt: now,
            updatedAt: now,
            subcategory: "家庭私有云",
            purchaseChannel: "京东自营",
            orderNumber: "JD-2026-0091",
            storageLocation: "弱电柜托盘",
            salvageRate: 0.12,
            tags: ["7x24运行"],
            photos: [photoRef],
            warrantyDurationMonths: 36,
            warrantyProviderHint: "群晖中国售后",
            isArchived: true,
            archivedAt: now
        )
        let secondAsset = AssetEntity(
            id: container.idGenerator.nextID(),
            roomID: roomA.id,
            name: "双屏支架",
            createdAt: now,
            updatedAt: now,
            tags: ["桌面"]
        )
        try await container.assetRepository.saveBatch([fullAsset, secondAsset])

        let fetchedFull = try await container.assetRepository.fetch(byID: fullAsset.id)
        XCTAssertEqual(fetchedFull?.subcategory, "家庭私有云")
        XCTAssertEqual(fetchedFull?.purchaseChannel, "京东自营")
        XCTAssertEqual(fetchedFull?.orderNumber, "JD-2026-0091")
        XCTAssertEqual(fetchedFull?.storageLocation, "弱电柜托盘")
        XCTAssertEqual(fetchedFull?.salvageRate ?? 0, 0.12, accuracy: 0.0001)
        XCTAssertEqual(fetchedFull?.isArchived, true)

        // 批量移动房间与批量打标签
        let moved = try await container.assetLedgerService.batchMoveAssets(ids: [fullAsset.id, secondAsset.id], toRoomID: roomB.id)
        XCTAssertEqual(moved.count, 2)
        XCTAssertTrue(moved.allSatisfy { $0.roomID == roomB.id })

        let tagged = try await container.assetLedgerService.batchAddTags([" 7x24运行 ", "待清点", ""], toAssetIDs: [fullAsset.id, secondAsset.id])
        XCTAssertEqual(tagged.first(where: { $0.id == fullAsset.id })?.tags, ["7x24运行", "待清点"])

        // 批量删除并验证照片沙盒文件级联清理
        let deletedCount = try await container.assetLedgerService.batchDeleteAssets(ids: [fullAsset.id, secondAsset.id])
        XCTAssertEqual(deletedCount, 2)
        do {
            _ = try await store.loadFullImageData(for: photoRef)
            XCTFail("批量删除资产后沙盒照片应同步清除")
        } catch is HearthError {
            // 符合预期
        }

        let batchEvents = await recorder.items
        XCTAssertEqual(batchEvents.map(\.operationKind), [.movedRoom, .tagged, .deleted])
    }

    /// 【业务意图】：验证 4 种折旧策略边界（购入日前原价、定率递减、超期残值底线、曲线单调非递增）与 `AssetValuationSummaryService` 全屋汇总口径。
    /// 【边界条件】：使用固定 UTC 公历基准日期消除时区偏差。
    /// 【副作用说明】：纯计算校验，无外部副作用。
    func testDepreciationCurveMonotonicityAndValuationSummaryAggregation() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current

        let purchaseDate = calendar.date(from: DateComponents(year: 2024, month: 1, day: 1))!
        let valuationDate = calendar.date(from: DateComponents(year: 2025, month: 1, day: 1))!
        let beforePurchase = calendar.date(from: DateComponents(year: 2023, month: 6, day: 1))!
        let farFuture = calendar.date(from: DateComponents(year: 2040, month: 1, day: 1))!

        let fixedRate = FixedRateDecliningDepreciationStrategy(salvageRatio: 0.10)
        XCTAssertEqual(
            fixedRate.estimateResidualValue(
                purchasePrice: .major(10_000),
                purchaseDate: purchaseDate,
                expectedLifespanMonths: 24,
                asOf: beforePurchase
            )?.minorUnits,
            1_000_000
        )

        let floored = fixedRate.estimateResidualValue(
            purchasePrice: .major(10_000),
            purchaseDate: purchaseDate,
            expectedLifespanMonths: 24,
            salvageRatioOverride: 0.20,
            asOf: farFuture
        )
        XCTAssertEqual(floored?.minorUnits, 200_000)

        let curve = fixedRate.generateCurvePoints(
            purchasePrice: .major(10_000),
            purchaseDate: purchaseDate,
            expectedLifespanMonths: 24,
            salvageRatioOverride: 0.10,
            sampleCount: 13
        )
        XCTAssertEqual(curve.first?.monthOffset, 0)
        XCTAssertEqual(curve.last?.monthOffset, 24)
        for idx in 1..<curve.count {
            XCTAssertLessThanOrEqual(curve[idx].residualValue.minorUnits, curve[idx - 1].residualValue.minorUnits)
        }

        let summaryService = AssetValuationSummaryService(strategies: [
            .straightLine: StraightLineDepreciationStrategy(),
            .decliningBalance: FixedRateDecliningDepreciationStrategy(),
            .doubleDeclining: DoubleDecliningDepreciationStrategy(),
            .none: NoDepreciationStrategy()
        ])
        let ac = AssetEntity(
            id: UUID(),
            roomID: UUID(),
            name: "风管机",
            category: .homeSystem,
            purchaseDate: purchaseDate,
            purchasePrice: .major(10_000),
            expectedLifespanMonths: 24,
            depreciationMethod: .straightLine,
            createdAt: purchaseDate,
            updatedAt: valuationDate,
            salvageRate: 0.10
        )
        let archivedOven = AssetEntity(
            id: UUID(),
            roomID: UUID(),
            name: "已归档旧烤箱",
            category: .appliance,
            purchaseDate: purchaseDate,
            purchasePrice: .major(2_000),
            expectedLifespanMonths: 24,
            depreciationMethod: .none,
            createdAt: purchaseDate,
            updatedAt: valuationDate,
            isArchived: true,
            archivedAt: valuationDate
        )

        let summary = summaryService.summarize(assets: [ac, archivedOven], includeArchived: false, asOf: valuationDate)
        XCTAssertEqual(summary.activeAssetCount, 1)
        XCTAssertEqual(summary.archivedAssetCount, 1)
        XCTAssertEqual(summary.totalOriginal.minorUnits, 1_000_000)
        XCTAssertEqual(summary.totalResidual.minorUnits, 550_000)
        XCTAssertEqual(summary.totalDepreciated.minorUnits, 450_000)
    }
}

/// 【职责说明】：线程安全领域事件收集盒，用于在异步单元测试中验证事件总线投递内容。
/// 【设计模式】：测试桩辅助对象 (Test Spy)。
/// 【设计原则】：遵循单一职责原则(SRP)。
private actor EventRecorderBox<Event: IDomainEvent> {
    var items: [Event] = []
    func append(_ event: Event) {
        items.append(event)
    }
}

/// 【职责说明】：多感官协调器测试间谍，记录触发过的 `HapticCue` 与 `SoundCue` 序列。
/// 【设计模式】：测试间谍 (Test Spy)。
/// 【设计原则】：遵循单一职责原则(SRP)。
@MainActor
private final class SensoryCoordinatorSpy: ISensoryFeedbackCoordinator, @unchecked Sendable {
    var isHapticsEnabled: Bool = true
    var isSoundEnabled: Bool = true
    var hapticProfile: HapticProfileKind = .mechanicalCrisp
    var masterVolume: Float = 0.8

    var triggeredHaptics: [HapticCue] = []
    var playedSounds: [(SoundCue, Float)] = []

    func emit(_ event: SensoryInteractionEvent) {
        if let haptic = event.haptic {
            triggeredHaptics.append(haptic)
        }
        if let sound = event.sound {
            playedSounds.append((sound, event.volumeScale))
        }
    }

    func triggerHaptic(_ cue: HapticCue) {
        triggeredHaptics.append(cue)
    }

    func playSound(_ cue: SoundCue, volumeScale: Float) {
        playedSounds.append((cue, volumeScale))
    }
}
