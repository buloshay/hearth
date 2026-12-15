import Foundation

/// 【职责说明】：总览仪表盘跨五模块只读查询服务协议，同时向第 8 步总览驾驶舱及第 9/10 步快捷指令与 WidgetKit 提供标准化投影接口。
/// 【设计模式】：外观模式 (Facade) + 接口隔离原则 (ISP)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与迪米特法则(LoD)，消费方无需同时持有 6 大领域仓储。
public protocol IOverviewQueryService: Sendable {
    /// 【业务意图】：跨资产、房间、维保、保修、文档及估值快照一次构建完整的总览驾驶舱投影模型。
    /// 【边界条件】：空库时返回 `isEmptyHousehold == true` 且全零安全指标，不抛异常。
    /// 【副作用说明】：纯只读并行查询，无持久化副作用。
    func buildDashboardProjection(
        includeArchived: Bool,
        baseCurrencyCode: String,
        insuranceTier: InsuranceCoverageTier,
        trendRange: ValuationTrendRange,
        metricMode: OverviewValuationMetricMode,
        expenseRange: OverviewExpenseTimeRange
    ) async throws -> OverviewDashboardProjection

    /// 【业务意图】：构建供第 9 步快捷指令与第 10 步桌面 WidgetKit 消费的轻量 JSON 载荷（含估值摘要、健康分与前 N 条深链待办）。
    /// 【边界条件】：默认取紧迫度最高的 3 条待办。
    /// 【副作用说明】：只读仓储查询。
    func buildWidgetSnapshotPayload(
        baseCurrencyCode: String,
        insuranceTier: InsuranceCoverageTier,
        maxTodos: Int
    ) async throws -> OverviewWidgetSnapshotDTO
}

/// 【职责说明】：总览仪表盘跨模块只读查询服务实现，并发协调五模块仓储与第 7 步只读估值服务 `IValuationSnapshotQueryService`。
/// 【设计模式】：外观模式 (Facade) + 依赖注入消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct OverviewQueryService: IOverviewQueryService {
    private let roomRepository: any IRoomRepository
    private let assetRepository: any IAssetRepository
    private let maintenanceRepository: any IMaintenanceRepository
    private let warrantyRepository: any IWarrantyRepository
    private let documentRepository: any IDocumentRepository
    private let valuationSnapshotQueryService: any IValuationSnapshotQueryService
    private let valuationEngine: any IHouseholdValuationEngine
    private let queryEngine: OverviewQueryEngine
    private let clock: any IClock

    /// 【业务意图】：注入五模块仓储、第 7 步只读估值服务、估值引擎与查询引擎构造总览服务。
    /// 【边界条件】：所有依赖均为抽象协议，支持内存测试替身无缝注入。
    /// 【副作用说明】：无立即 I/O 副作用。
    public init(
        roomRepository: any IRoomRepository,
        assetRepository: any IAssetRepository,
        maintenanceRepository: any IMaintenanceRepository,
        warrantyRepository: any IWarrantyRepository,
        documentRepository: any IDocumentRepository,
        valuationSnapshotQueryService: any IValuationSnapshotQueryService,
        valuationEngine: any IHouseholdValuationEngine,
        queryEngine: OverviewQueryEngine,
        clock: any IClock
    ) {
        self.roomRepository = roomRepository
        self.assetRepository = assetRepository
        self.maintenanceRepository = maintenanceRepository
        self.warrantyRepository = warrantyRepository
        self.documentRepository = documentRepository
        self.valuationSnapshotQueryService = valuationSnapshotQueryService
        self.valuationEngine = valuationEngine
        self.queryEngine = queryEngine
        self.clock = clock
    }

    /// 【业务意图】：单次并发读取五模块基础数据与估值快照/走势，避免重复拉取 SwiftData 仓储，再交由领域引擎纯内存聚合。
    /// 【边界条件】：任一仓储失败时向上传播错误。
    /// 【副作用说明】：只读并发查询。
    public func buildDashboardProjection(
        includeArchived: Bool = false,
        baseCurrencyCode: String = "CNY",
        insuranceTier: InsuranceCoverageTier = .recommendedReplacement,
        trendRange: ValuationTrendRange = .last90Days,
        metricMode: OverviewValuationMetricMode = .residualValue,
        expenseRange: OverviewExpenseTimeRange = .last6Months
    ) async throws -> OverviewDashboardProjection {
        let now = clock.now()

        async let roomsTask = roomRepository.fetchAll()
        async let assetsTask = assetRepository.fetchAll()
        async let tasksTask = maintenanceRepository.fetchAllTasks()
        async let logsTask = maintenanceRepository.fetchAllLogs()
        async let warrantiesTask = warrantyRepository.fetchAll()
        async let docsTask = documentRepository.fetchAll()
        async let trendTask = valuationSnapshotQueryService.buildTrendSeries(
            range: trendRange,
            referenceDate: now
        )
        async let latestSnapshotTask = valuationSnapshotQueryService.fetchLatestSnapshot()

        let (rooms, assets, tasks, logs, warranties, docs, trend, latestSnapshot) = try await (
            roomsTask,
            assetsTask,
            tasksTask,
            logsTask,
            warrantiesTask,
            docsTask,
            trendTask,
            latestSnapshotTask
        )

        let report = valuationEngine.buildReport(
            rooms: rooms,
            assets: assets,
            maintenanceTasks: tasks,
            maintenanceLogs: logs,
            warranties: warranties,
            documents: docs,
            includeArchived: includeArchived,
            baseCurrencyCode: baseCurrencyCode,
            insuranceTier: insuranceTier,
            asOf: now
        )

        let deltaSinceLast: MonetaryAmount?
        if let latestSnapshot, latestSnapshot.baseCurrencyCode == report.baseCurrencyCode {
            deltaSinceLast = MonetaryAmount(
                minorUnits: report.totalResidualValue.minorUnits - latestSnapshot.totalResidualValue.minorUnits,
                currencyCode: report.baseCurrencyCode
            )
        } else {
            deltaSinceLast = nil
        }

        let digest = HouseholdValuationOverviewDigest(
            liveReport: report,
            latestSnapshot: latestSnapshot,
            trendSummary: trend,
            residualChangeSinceLastSnapshot: deltaSinceLast,
            unpricedAssetCount: report.zeroPricedAssetCount,
            uninsuredAssetCount: report.assetItems.filter { !$0.isUnderActiveWarranty }.count,
            overdueMaintenanceAssetCount: report.assetItems.filter { $0.maintenanceHealthTier == .overdue }.count
        )

        let sampleRoomIDs = Set(SampleHouseholdCatalog.RoomID.all)
        let sampleAssetIDs = Set(SampleHouseholdCatalog.AssetID.all)
        let hasSample = rooms.contains(where: { sampleRoomIDs.contains($0.id) })
            || assets.contains(where: { sampleAssetIDs.contains($0.id) })

        return queryEngine.buildProjection(
            rooms: rooms,
            assets: assets,
            maintenanceTasks: tasks,
            maintenanceLogs: logs,
            warranties: warranties,
            documents: docs,
            valuationDigest: digest,
            hasSampleDataLoaded: hasSample,
            metricMode: metricMode,
            expenseRange: expenseRange,
            asOf: now
        )
    }

    /// 【业务意图】：供第 9 步快捷指令与第 10 步 WidgetKit 消费的总览轻量 JSON 快照查询入口。
    /// 【边界条件】：默认采用近 90 天走势与当前残值口径。
    /// 【副作用说明】：只读查询。
    public func buildWidgetSnapshotPayload(
        baseCurrencyCode: String = "CNY",
        insuranceTier: InsuranceCoverageTier = .recommendedReplacement,
        maxTodos: Int = 3
    ) async throws -> OverviewWidgetSnapshotDTO {
        let projection = try await buildDashboardProjection(
            includeArchived: false,
            baseCurrencyCode: baseCurrencyCode,
            insuranceTier: insuranceTier,
            trendRange: .last90Days,
            metricMode: .residualValue,
            expenseRange: .last6Months
        )
        return queryEngine.buildWidgetPayload(from: projection, maxTodos: maxTodos)
    }
}
