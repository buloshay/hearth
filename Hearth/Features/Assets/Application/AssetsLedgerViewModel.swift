import Foundation
import Observation

/// 【职责说明】：资产台账模块主协调视图模型，承接房间与资产 CRUD 命令调度、检索排序分组、折旧分析投影、照片缓存加载与撤销/重做闭环。
/// 【设计模式】：MVVM 视图模型 + 命令调度消费端 + 外观消费端 (Facade Consumer)。
/// 【设计原则】：遵循单一职责原则(SRP)、依赖倒置原则(DIP)与迪米特法则(LoD)，不直接触碰 SwiftData 或底层文件 API。
@MainActor
@Observable
public final class AssetsLedgerViewModel {
    /// 依赖组装容器。
    public let container: AppDependencyContainer
    /// 当前全屋持久化领域快照。
    public private(set) var snapshot: SampleHouseholdSnapshot = SampleHouseholdSnapshot(
        rooms: [],
        assets: [],
        tasks: [],
        warranties: [],
        documents: []
    )
    /// 全屋维保打卡历史日志（供资产详情页聚合显示关联维保历史与累计维保支出）。
    public private(set) var maintenanceLogs: [MaintenanceLogEntity] = []
    /// 是否处于首次数据装载中。
    public private(set) var isLoading: Bool = true
    /// 当前搜索、空间、分类、状态与排序组合条件。
    public var criteria: AssetLedgerFilterCriteria = AssetLedgerFilterCriteria()
    /// 当前台账分组浏览模式。
    public var browseMode: AssetBrowseMode = .byRoom
    /// 是否存在可撤销的最近操作命令。
    public private(set) var canUndo: Bool = false
    /// 是否存在可重做的操作命令。
    public private(set) var canRedo: Bool = false

    /// 内存级缩略图字节缓存（按照片 ID 索引，减少详情页与列表重绘闪烁）。
    private var thumbnailMemoryCache: [UUID: Data] = [:]

    private let queryEngine: AssetLedgerQueryEngine
    private let hierarchyPolicy: RoomHierarchyPolicy

    /// 【业务意图】：注入全局依赖容器构造资产台账视图模型。
    /// 【边界条件】：默认使用标准查询引擎与 3 级房间层级策略。
    /// 【副作用说明】：无立即磁盘 I/O，需在视图 `.task` 中调用 `reload(showToast:)` 加载数据。
    public init(
        container: AppDependencyContainer,
        queryEngine: AssetLedgerQueryEngine = AssetLedgerQueryEngine(),
        hierarchyPolicy: RoomHierarchyPolicy = RoomHierarchyPolicy(maxDepth: 3)
    ) {
        self.container = container
        self.queryEngine = queryEngine
        self.hierarchyPolicy = hierarchyPolicy
    }

    // MARK: - 只读投影与派生指标

    /// 【业务意图】：应用当前 `criteria` 过滤并排序后的资产列表。
    /// 【边界条件】：复用 `GlobalSearchEngine` 与 `AssetValuationSummaryService`。
    /// 【副作用说明】：纯计算属性，无持久化副作用。
    public var filteredAssets: [AssetEntity] {
        queryEngine.filterAndSort(
            in: snapshot,
            criteria: criteria,
            valuationService: container.valuationSummaryService,
            referenceDate: container.clock.now()
        )
    }

    /// 【业务意图】：针对当前筛选结果集计算原值、残值、折旧额与净值保留率汇总口径。
    /// 【边界条件】：传入 `includeArchived: true` 以便在筛选开启显示归档资产时如实计入统计。
    /// 【副作用说明】：纯计算属性，无副作用。
    public var valuationSummary: HouseholdAssetValuationSummary {
        container.valuationSummaryService.summarize(
            assets: filteredAssets,
            includeArchived: true,
            asOf: container.clock.now()
        )
    }

    /// 【业务意图】：将当前筛选资产按房间层级树分组展示。
    /// 【边界条件】：未激活内容收窄筛选时保留空房间以方便直接向新房间添加物品。
    /// 【副作用说明】：纯计算属性，无副作用。
    public var roomSections: [AssetRoomSection] {
        queryEngine.groupByRoom(
            assets: filteredAssets,
            rooms: snapshot.rooms,
            criteria: criteria,
            valuationService: container.valuationSummaryService,
            referenceDate: container.clock.now()
        )
    }

    /// 【业务意图】：将当前筛选资产按分类维度分组。
    /// 【边界条件】：仅包含至少存在 1 件资产的分类。
    /// 【副作用说明】：纯计算属性，无副作用。
    public var categorySections: [AssetCategorySection] {
        queryEngine.groupByCategory(
            assets: filteredAssets,
            valuationService: container.valuationSummaryService,
            referenceDate: container.clock.now()
        )
    }

    /// 【业务意图】：返回深度优先排好序的房间层级树节点列表，用于房间管理面板与选择器。
    /// 【边界条件】：自动处理并容错异常父级引用。
    /// 【副作用说明】：纯计算属性，无副作用。
    public var hierarchyNodes: [RoomHierarchyNode] {
        hierarchyPolicy.orderedHierarchyNodes(from: snapshot.rooms)
    }

    /// 【业务意图】：判断当前空间与资产是否全为空（用于驱动首启空状态引导页）。
    /// 【边界条件】：仅检查 `rooms` 与 `assets`。
    /// 【副作用说明】：无副作用。
    public var isLedgerEmpty: Bool {
        snapshot.rooms.isEmpty && snapshot.assets.isEmpty
    }

    /// 【业务意图】：获取指定编辑中的房间可供安全选择的父级房间列表（防循环与防超深）。
    /// 【边界条件】：新建时 `editingRoomID` 传 `nil`。
    /// 【副作用说明】：纯计算查询，无副作用。
    public func availableParentRooms(for editingRoomID: UUID?) -> [RoomEntity] {
        hierarchyPolicy.availableParents(for: editingRoomID, in: snapshot.rooms)
    }

    /// 【业务意图】：按 ID 查找最新资产实体。
    /// 【边界条件】：不存在返回 `nil`。
    /// 【副作用说明】：无副作用。
    public func asset(byID id: UUID) -> AssetEntity? {
        snapshot.assets.first { $0.id == id }
    }

    /// 【业务意图】：按 ID 查找最新房间实体。
    /// 【边界条件】：不存在返回 `nil`。
    /// 【副作用说明】：无副作用。
    public func room(byID id: UUID?) -> RoomEntity? {
        guard let id else { return nil }
        return snapshot.rooms.first { $0.id == id }
    }

    /// 【业务意图】：获取指定资产关联的保修档案列表。
    /// 【边界条件】：无记录时返回空数组。
    /// 【副作用说明】：无副作用。
    public func warranties(forAssetID assetID: UUID) -> [WarrantyRecordEntity] {
        snapshot.warranties.filter { $0.assetID == assetID }
    }

    /// 【业务意图】：获取指定资产关联的周期性维保任务列表（按紧急程度与到期日排序，供详情页维保接入点展示）。
    /// 【边界条件】：无记录时返回空数组。
    /// 【副作用说明】：无副作用。
    public func tasks(forAssetID assetID: UUID) -> [MaintenanceTaskEntity] {
        snapshot.tasks
            .filter { $0.assetID == assetID }
            .sorted { lhs, rhs in
                let d1 = lhs.nextDueDate ?? .distantFuture
                let d2 = rhs.nextDueDate ?? .distantFuture
                return d1 < d2
            }
    }

    /// 【业务意图】：获取指定资产关联的维保执行历史日志（跨其挂载的所有维保计划聚合，按时间倒序）。
    /// 【边界条件】：无记录时返回空数组。
    /// 【副作用说明】：无副作用。
    public func maintenanceLogs(forAssetID assetID: UUID) -> [MaintenanceLogEntity] {
        let taskIDs = Set(tasks(forAssetID: assetID).map(\.id))
        guard !taskIDs.isEmpty else { return [] }
        return maintenanceLogs
            .filter { taskIDs.contains($0.taskID) }
            .sorted { $0.completedAt > $1.completedAt }
    }

    /// 【业务意图】：统计指定资产的历史维保累计费用（以人民币分精确累加）。
    /// 【边界条件】：无费用记录返回 0 元。
    /// 【副作用说明】：纯计算方法。
    public func totalMaintenanceSpend(forAssetID assetID: UUID) -> MonetaryAmount {
        let minorUnits = maintenanceLogs(forAssetID: assetID).reduce(into: Int64(0)) { partial, log in
            partial += (log.cost?.minorUnits ?? 0)
        }
        return MonetaryAmount(minorUnits: minorUnits)
    }

    /// 【业务意图】：汇总指定资产关联全部保修单下售后报修维修费用（人民币分精度）。
    /// 【边界条件】：无保修或无费用记录返回 0 元。
    /// 【副作用说明】：纯计算方法。
    public func totalRepairSpend(forAssetID assetID: UUID) -> MonetaryAmount {
        let minorUnits = warranties(forAssetID: assetID).reduce(into: Int64(0)) { partial, warranty in
            partial += warranty.totalClaimCost.minorUnits
        }
        return MonetaryAmount(minorUnits: minorUnits)
    }

    /// 【业务意图】：计算指定资产含维保费用与报修维修费用的全生命周期持有成本摘要。
    /// 【边界条件】：按资产实际记录聚合。
    /// 【副作用说明】：纯计算方法。
    public func holdingCostSummary(forAssetID assetID: UUID) -> AssetHoldingCostSummary? {
        guard let asset = asset(byID: assetID) else { return nil }
        return container.valuationSummaryService.computeHoldingCost(
            for: asset,
            maintenanceSpend: totalMaintenanceSpend(forAssetID: assetID),
            repairSpend: totalRepairSpend(forAssetID: assetID),
            asOf: container.clock.now()
        )
    }

    /// 【业务意图】：实时投影全屋保修健康度与总保障价值指标（供资产台账保修总览入口卡展示）。
    /// 【边界条件】：纯内存投影。
    /// 【副作用说明】：无副作用。
    public var warrantyMetricsSummary: WarrantyMetricsSummary {
        let engine = WarrantyQueryEngine(evaluationStrategy: container.warrantyEvaluationStrategy)
        let evaluated = engine.evaluateItems(
            from: snapshot.warranties,
            assets: snapshot.assets,
            rooms: snapshot.rooms,
            asOf: container.clock.now()
        )
        let uninsuredCount = engine.findUninsuredAssets(
            assets: snapshot.assets,
            warranties: snapshot.warranties,
            rooms: snapshot.rooms
        ).count
        return engine.summarizeMetrics(from: evaluated, uninsuredAssetCount: uninsuredCount)
    }

    /// 【业务意图】：获取指定资产关联的电子文档索引列表（供详情页文档库接入点展示）。
    /// 【边界条件】：无记录时返回空数组。
    /// 【副作用说明】：无副作用。
    public func documents(forAssetID assetID: UUID) -> [DocumentRecordEntity] {
        snapshot.documents.filter { $0.linkedAssetID == assetID }
    }

    /// 【业务意图】：计算单件资产当前折旧残值。
    /// 【边界条件】：缺少购入价返回 `nil`。
    /// 【副作用说明】：纯计算方法。
    public func residualValue(for asset: AssetEntity) -> MonetaryAmount? {
        container.valuationSummaryService.estimateResidualValue(
            for: asset,
            asOf: container.clock.now()
        )
    }

    /// 【业务意图】：生成单件资产的完整折旧分析报告（含曲线采样点）。
    /// 【边界条件】：支持传入 `overrideMethod` 进行曲线模型实时对比。
    /// 【副作用说明】：纯计算方法。
    public func depreciationReport(
        for asset: AssetEntity,
        overrideMethod: DepreciationMethodKind? = nil
    ) -> AssetDepreciationReport? {
        container.valuationSummaryService.buildReport(
            for: asset,
            overrideMethod: overrideMethod,
            asOf: container.clock.now()
        )
    }

    /// 【业务意图】：计算资产已服役寿命百分比（`0.0...1.0`）。
    /// 【边界条件】：透传给领域投影器。
    /// 【副作用说明】：纯计算方法。
    public func lifespanProgress(for asset: AssetEntity) -> Double {
        makeProjector().lifespanProgress(for: asset)
    }

    /// 【业务意图】：评估单条保修记录当前保障状态与剩余天数。
    /// 【边界条件】：透传给 `IWarrantyEvaluationStrategy`。
    /// 【副作用说明】：纯计算方法。
    public func evaluateWarranty(_ record: WarrantyRecordEntity) -> WarrantyEvaluationResult {
        makeProjector().evaluateWarranty(record)
    }

    /// 【业务意图】：一键重置所有搜索、房间、分类、状态与归档过滤条件（保留排序设置）。
    /// 【边界条件】：无。
    /// 【副作用说明】：更新 `criteria`。
    public func resetFilters() {
        let keepSort = criteria.sortOption
        criteria = AssetLedgerFilterCriteria(sortOption: keepSort)
    }

    // MARK: - 数据装载与刷新

    /// 【业务意图】：从持久化仓储重新拉取全屋快照并同步命令撤销/重做可用状态。
    /// 【边界条件】：失败时展示错误 Toast 并结束骨架加载态。
    /// 【副作用说明】：只读数据库查询。
    public func reload(showToast: Bool = false) async {
        do {
            async let fetchedSnapshot = container.sampleDataSeeder.fetchCurrentSnapshot()
            async let fetchedLogs = container.maintenanceRepository.fetchAllLogs()
            snapshot = try await fetchedSnapshot
            maintenanceLogs = try await fetchedLogs
            await syncCommandHistoryFlags()
            isLoading = false
            if showToast {
                container.toastCenter.show(code: "SYNC", message: "资产台账已刷新", tone: .info)
            }
        } catch {
            isLoading = false
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
        }
    }

    /// 【业务意图】：一键装载内置家庭示范档案，触发完成感官反馈并通知全局刷新。
    /// 【边界条件】：幂等写入，不覆盖用户自建条目。
    /// 【副作用说明】：写入 SwiftData 仓储并递增 `dataRevision`。
    public func loadSampleData() async {
        do {
            let report = try await container.sampleDataSeeder.loadSampleData()
            container.experienceState.isDemoBannerDismissed = false
            container.experienceState.markDataChanged()
            await reload(showToast: false)
            container.sensoryCoordinator.emit(.taskComplete)
            container.toastCenter.show(
                code: "SEED",
                message: "已装载 \(report.roomsCount) 间空间与 \(report.assetsCount) 件示例资产",
                tone: .success
            )
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
        }
    }

    // MARK: - 房间 CRUD 命令调度

    /// 【业务意图】：通过命令调度器新建家庭房间并返回持久化实体。
    /// 【边界条件】：名称空白、层级超深或面积非法时弹出警示 Toast 并返回 `nil`。
    /// 【副作用说明】：通过 `CommandDispatcher` 写入数据库、发事件、触发触觉/声学并递增 `dataRevision`。
    @discardableResult
    public func createRoom(
        name: String,
        floorLabel: String,
        areaSquareMeters: Double?,
        category: RoomCategory,
        parentRoomID: UUID?,
        iconSystemName: String,
        accentTone: RoomAccentTone,
        notes: String
    ) async -> RoomEntity? {
        let now = container.clock.now()
        let nextOrder = (snapshot.rooms.map(\.sortOrder).max() ?? 0) + 1
        let draft = RoomEntity(
            id: container.idGenerator.nextID(),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            floorLabel: floorLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "1F" : floorLabel,
            areaSquareMeters: areaSquareMeters,
            category: category,
            sortOrder: nextOrder,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: now,
            updatedAt: now,
            parentRoomID: parentRoomID,
            iconSystemName: iconSystemName,
            accentTone: accentTone
        )
        let command = CreateRoomCommand(room: draft, ledgerService: container.assetLedgerService)
        do {
            try await container.commandDispatcher.dispatch(command)
            await afterMutation(toastCode: "RM-ADD", message: "已登记空间「\(draft.name)」", tone: .success)
            return snapshot.rooms.first(where: { $0.id == draft.id }) ?? draft
        } catch {
            showCommandError(error)
            return nil
        }
    }

    /// 【业务意图】：通过命令调度器更新现有房间信息与层级。
    /// 【边界条件】：若触发循环引用或名称为空将拦截并报错。
    /// 【副作用说明】：写入房间仓储并支持撤销。
    @discardableResult
    public func updateRoom(_ updated: RoomEntity) async -> Bool {
        guard let before = room(byID: updated.id) else {
            container.toastCenter.show(code: "ERR", message: "未找到待修改的空间记录", tone: .error)
            return false
        }
        let command = UpdateRoomCommand(
            before: before,
            after: updated,
            ledgerService: container.assetLedgerService
        )
        do {
            try await container.commandDispatcher.dispatch(command)
            await afterMutation(toastCode: "RM-UPD", message: "已更新空间「\(updated.name)」", tone: .success)
            return true
        } catch {
            showCommandError(error)
            return false
        }
    }

    /// 【业务意图】：通过命令调度器删除指定房间，平滑提升直接子空间并保留旗下资产（转为未分配）。
    /// 【边界条件】：删除时若当前筛选正好选中该房间，自动切回 `.all` 防止界面滞留空筛选。
    /// 【副作用说明】：持久化删除房间，支持通过撤销完整恢复。
    @discardableResult
    public func deleteRoom(_ target: RoomEntity) async -> Bool {
        let directChildren = snapshot.rooms.filter { $0.parentRoomID == target.id }
        let affectedAssetIDs = snapshot.assets.filter { $0.roomID == target.id }.map(\.id)

        let command = DeleteRoomCommand(
            room: target,
            directChildrenBeforeDelete: directChildren,
            affectedAssetIDs: affectedAssetIDs,
            ledgerService: container.assetLedgerService,
            roomRepository: container.roomRepository,
            assetRepository: container.assetRepository,
            eventBus: container.eventBus,
            clock: container.clock,
            idGenerator: container.idGenerator
        )
        do {
            try await container.commandDispatcher.dispatch(command)
            if case .room(let filteredID) = criteria.roomFilter, filteredID == target.id {
                criteria.roomFilter = .all
            }
            let suffix = affectedAssetIDs.isEmpty ? "" : "，\(affectedAssetIDs.count) 件资产已转为未分配"
            await afterMutation(toastCode: "RM-DEL", message: "已删除「\(target.name)」\(suffix)", tone: .warning)
            return true
        } catch {
            showCommandError(error)
            return false
        }
    }

    /// 【业务意图】：通过命令调度器保存重新排列后的房间展示顺序，并支持撤销还原。
    /// 【边界条件】：空数组或顺序未变化时安全跳过。
    /// 【副作用说明】：通过 `CommandDispatcher` 更新房间排序权重、触发感官反馈并通知刷新。
    public func reorderRooms(orderedIDs: [UUID]) async {
        let previousIDs = hierarchyNodes.map(\.room.id)
        guard !orderedIDs.isEmpty, previousIDs != orderedIDs else { return }
        let command = ReorderRoomsCommand(
            previousOrderedIDs: previousIDs,
            newOrderedIDs: orderedIDs,
            ledgerService: container.assetLedgerService
        )
        do {
            try await container.commandDispatcher.dispatch(command)
            await afterMutation(toastCode: "SORT", message: "空间展示顺序已更新", tone: .info)
        } catch {
            showCommandError(error)
        }
    }

    // MARK: - 资产 CRUD 命令调度

    /// 【业务意图】：通过命令调度器创建新资产档案并发布 `AssetRegisteredEvent`。
    /// 【边界条件】：自动使用系统时钟与 ID 生成器填充创建与更新时间戳。
    /// 【副作用说明】：写入资产仓储并支持撤销。
    @discardableResult
    public func createAsset(_ draft: AssetEntity) async -> AssetEntity? {
        let command = CreateAssetCommand(
            asset: draft,
            ledgerService: container.assetLedgerService,
            assetRepository: container.assetRepository,
            eventBus: container.eventBus,
            clock: container.clock,
            idGenerator: container.idGenerator
        )
        do {
            try await container.commandDispatcher.dispatch(command)
            await afterMutation(toastCode: "AST-ADD", message: "已入库「\(draft.name)」", tone: .success)
            return snapshot.assets.first(where: { $0.id == draft.id }) ?? draft
        } catch {
            showCommandError(error)
            return nil
        }
    }

    /// 【业务意图】：通过命令调度器更新单件资产档案。
    /// 【边界条件】：目标不存在或状态流转非法时展示错误 Toast 并返回 `false`。
    /// 【副作用说明】：持久化修改并支持撤销。
    @discardableResult
    public func updateAsset(_ updated: AssetEntity) async -> Bool {
        guard let before = asset(byID: updated.id) else {
            container.toastCenter.show(code: "ERR", message: "未找到待更新的资产档案", tone: .error)
            return false
        }
        let command = UpdateAssetCommand(
            before: before,
            after: updated,
            ledgerService: container.assetLedgerService,
            assetRepository: container.assetRepository,
            eventBus: container.eventBus,
            clock: container.clock,
            idGenerator: container.idGenerator
        )
        do {
            try await container.commandDispatcher.dispatch(command)
            await afterMutation(toastCode: "AST-UPD", message: "已保存「\(updated.name)」档案", tone: .success)
            return true
        } catch {
            showCommandError(error)
            return false
        }
    }

    /// 【业务意图】：通过命令调度器安全流转资产生命周期状态。
    /// 【边界条件】：校验 `IFiniteState` 状态转移矩阵（如 `retired` 为终态不可逆）。
    /// 【副作用说明】：更新资产状态并触发感官反馈。
    @discardableResult
    public func transitionAssetState(_ target: AssetEntity, to nextState: AssetLifecycleState) async -> Bool {
        guard target.lifecycleState != nextState else { return true }
        var updated = target
        updated.lifecycleState = nextState
        return await updateAsset(updated)
    }

    /// 【业务意图】：切换资产的归档状态（归档后默认收起但保留估值与凭证）。
    /// 【边界条件】：通过 `UpdateAssetCommand` 调度以支持撤销。
    /// 【副作用说明】：写入资产归档状态并刷新快照。
    @discardableResult
    public func toggleArchive(_ target: AssetEntity) async -> Bool {
        var updated = target
        updated.isArchived.toggle()
        updated.archivedAt = updated.isArchived ? container.clock.now() : nil
        return await updateAsset(updated)
    }

    /// 【业务意图】：通过命令调度器删除资产，自动捕获其关联保修档案以便撤销还原。
    /// 【边界条件】：删除前先拉取该资产的保修单列表。
    /// 【副作用说明】：移除数据库记录并支持一键撤销还原。
    @discardableResult
    public func deleteAsset(_ target: AssetEntity) async -> Bool {
        do {
            let linkedWarranties = try await container.warrantyRepository.fetch(forAssetID: target.id)
            let command = DeleteAssetCommand(
                asset: target,
                linkedWarranties: linkedWarranties,
                assetRepository: container.assetRepository,
                warrantyRepository: container.warrantyRepository,
                eventBus: container.eventBus,
                clock: container.clock,
                idGenerator: container.idGenerator
            )
            try await container.commandDispatcher.dispatch(command)
            await afterMutation(toastCode: "AST-DEL", message: "已移除「\(target.name)」，可点击撤销恢复", tone: .warning)
            return true
        } catch {
            showCommandError(error)
            return false
        }
    }

    // MARK: - 撤销与重做

    /// 【业务意图】：撤销最近一次成功的房间或资产操作命令并刷新台账。
    /// 【边界条件】：撤销栈为空时安全返回 `false`。
    /// 【副作用说明】：回滚持久化数据、发布领域事件并更新全局数据版本。
    @discardableResult
    public func undoLastCommand() async -> Bool {
        do {
            let didUndo = try await container.commandDispatcher.undo()
            if didUndo {
                await afterMutation(toastCode: "UNDO", message: "已撤销上一项台账操作", tone: .info)
            }
            return didUndo
        } catch {
            showCommandError(error)
            return false
        }
    }

    /// 【业务意图】：重做最近一次被撤销的命令并刷新台账。
    /// 【边界条件】：重做栈为空时安全返回 `false`。
    /// 【副作用说明】：重新执行命令持久化并更新全局数据版本。
    @discardableResult
    public func redoLastCommand() async -> Bool {
        do {
            let didRedo = try await container.commandDispatcher.redo()
            if didRedo {
                await afterMutation(toastCode: "REDO", message: "已重做台账操作", tone: .info)
            }
            return didRedo
        } catch {
            showCommandError(error)
            return false
        }
    }

    // MARK: - 实物照片沙盒存储与缓存

    /// 【业务意图】：将相册选入的图像二进制数据写入照片沙盒并缓存缩略图。
    /// 【边界条件】：空数据将抛出异常。
    /// 【副作用说明】：写盘原图与缩略图文件。
    public func savePhotoData(
        _ data: Data,
        preferredExtension: String = "jpg",
        caption: String = "",
        sortOrder: Int
    ) async throws -> AssetPhotoReference {
        let ref = try await container.assetPhotoStore.savePhoto(
            imageData: data,
            preferredExtension: preferredExtension,
            caption: caption,
            sortOrder: sortOrder
        )
        if let thumbData = try? await container.assetPhotoStore.loadThumbnailData(for: ref) {
            thumbnailMemoryCache[ref.id] = thumbData
        }
        return ref
    }

    /// 【业务意图】：利用内置纯矢量测绘样图生成器创建一张工程蓝图实物照，便于无相册素材或模拟器快速建档。
    /// 【边界条件】：当 `title` 为空时使用默认标题。
    /// 【副作用说明】：生成 JPEG 并落盘至 `IAssetPhotoStore`。
    public func generateDemoBlueprintPhoto(
        title: String,
        subtitle: String,
        sortOrder: Int
    ) async throws -> AssetPhotoReference {
        let safeTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "家庭资产档案" : title
        let safeSubtitle = subtitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "BLUEPRINT SPEC" : subtitle
        let data = BlueprintDemoPhotoGenerator.generateBlueprintPhotoData(
            title: safeTitle,
            subtitle: safeSubtitle,
            figureCode: String(format: "FIG.%02d", sortOrder + 1)
        )
        return try await savePhotoData(
            data,
            preferredExtension: "jpg",
            caption: "工程测绘样图",
            sortOrder: sortOrder
        )
    }

    /// 【业务意图】：优先命中内存缓存，未命中时从 `IAssetPhotoStore` 加载缩略图二进制数据。
    /// 【边界条件】：读取失败安全返回 `nil`。
    /// 【副作用说明】：回填内存缩略图缓存。
    public func loadThumbnailData(for photo: AssetPhotoReference) async -> Data? {
        if let cached = thumbnailMemoryCache[photo.id] {
            return cached
        }
        guard let data = try? await container.assetPhotoStore.loadThumbnailData(for: photo) else {
            return nil
        }
        thumbnailMemoryCache[photo.id] = data
        return data
    }

    /// 【业务意图】：读取指定照片的高清原图数据（用于全屏灯箱预览）。
    /// 【边界条件】：读取失败安全返回 `nil`。
    /// 【副作用说明】：只读文件 I/O。
    public func loadFullImageData(for photo: AssetPhotoReference) async -> Data? {
        try? await container.assetPhotoStore.loadFullImageData(for: photo)
    }

    // MARK: - 内部辅助

    private func afterMutation(
        toastCode: String,
        message: String,
        tone: BlueprintToastItem.Tone
    ) async {
        container.experienceState.markDataChanged()
        await reload(showToast: false)
        container.toastCenter.show(code: toastCode, message: message, tone: tone)
    }

    private func syncCommandHistoryFlags() async {
        canUndo = await container.commandDispatcher.canUndo
        canRedo = await container.commandDispatcher.canRedo
    }

    private func showCommandError(_ error: Error) {
        container.sensoryCoordinator.emit(.warning)
        container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
    }

    private func makeProjector() -> HouseholdSnapshotProjector {
        HouseholdSnapshotProjector(
            depreciationStrategies: container.depreciationStrategies,
            warrantyEvaluationStrategy: container.warrantyEvaluationStrategy,
            referenceDate: container.clock.now()
        )
    }
}
