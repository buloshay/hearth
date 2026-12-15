import Foundation

/// 【职责说明】：第 8 步「01 总览仪表盘」与趋势组件专用的只读估值快照查询契约协议。
/// 【设计模式】：接口隔离原则 (ISP) + 只读查询外观 (Read-Only Query Facade)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与迪米特法则(LoD)，总览仪表盘仅依赖此轻量协议，禁止直接访问 SwiftData 或写接口。
public protocol IValuationSnapshotQueryService: Sendable {
    /// 【业务意图】：读取最近一次已落库的家庭估值快照。
    /// 【边界条件】：尚无快照时返回 `nil`。
    /// 【副作用说明】：只读查询。
    func fetchLatestSnapshot() async throws -> ValuationSnapshotEntity?

    /// 【业务意图】：按预设时间窗拉取历史估值快照集合（按 `capturedAt` 倒序）。
    /// 【边界条件】：区间内无快照返回空数组。
    /// 【副作用说明】：只读查询。
    func fetchHistory(
        range: ValuationTrendRange,
        referenceDate: Date
    ) async throws -> [ValuationSnapshotEntity]

    /// 【业务意图】：构建用于趋势折线图渲染与净值涨跌统计的标准化趋势投影。
    /// 【边界条件】：采样点按时间升序排列；0 或 1 条快照时变化量为 0。
    /// 【副作用说明】：只读查询与纯内存聚合。
    func buildTrendSeries(
        range: ValuationTrendRange,
        referenceDate: Date
    ) async throws -> ValuationTrendSummary

    /// 【业务意图】：为第 8 步「01 总览仪表盘」一次性构建含实时报告、最近快照、历史走势及风险计数的综合估值摘要。
    /// 【边界条件】：支持指定结算币种与投保档位；无快照时 `latestSnapshot` 与 `residualChangeSinceLastSnapshot` 为 `nil`。
    /// 【副作用说明】：只读仓储查询与纯计算聚合，无持久化写入副作用。
    func buildOverviewDigest(
        includeArchived: Bool,
        baseCurrencyCode: String,
        insuranceTier: InsuranceCoverageTier,
        trendRange: ValuationTrendRange
    ) async throws -> HouseholdValuationOverviewDigest
}

/// 【职责说明】：家庭资产估值快照全功能领域服务协议，继承只读查询接口并补充定格落库、删除与还原能力。
/// 【设计模式】：领域服务契约 (Domain Service Interface)。
/// 【设计原则】：遵循接口隔离原则(ISP)与依赖倒置原则(DIP)。
public protocol IValuationSnapshotService: IValuationSnapshotQueryService {
    /// 【业务意图】：依据当前实时台账、维保、保修与文档数据生成一份完整估值报告并定格快照落盘，发布领域事件。
    /// 【边界条件】：空台账亦允许保存基线快照。
    /// 【副作用说明】：写入 `IValuationSnapshotRepository` 并广播 `ValuationSnapshotCapturedEvent`。
    func captureSnapshot(
        includeArchived: Bool,
        baseCurrencyCode: String,
        insuranceTier: InsuranceCoverageTier,
        note: String
    ) async throws -> ValuationSnapshotEntity

    /// 【业务意图】：将既有计算完毕的 `HouseholdInsuranceValuationReport` 定格保存为时间戳快照并发布事件。
    /// 【边界条件】：确保报表内四维汇总与总额精确一致落库。
    /// 【副作用说明】：写入 `IValuationSnapshotRepository` 并广播 `ValuationSnapshotCapturedEvent`。
    func captureSnapshot(
        from report: HouseholdInsuranceValuationReport,
        includeArchived: Bool,
        note: String
    ) async throws -> ValuationSnapshotEntity

    /// 【业务意图】：按 ID 删除指定估值快照并返回被删实体快照（供撤销恢复）。
    /// 【边界条件】：记录不存在抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：从仓储移除记录并广播 `ValuationSnapshotDeletedEvent`。
    @discardableResult
    func deleteSnapshot(id: UUID) async throws -> ValuationSnapshotEntity

    /// 【业务意图】：无损还原一条历史估值快照记录（用于撤销删除）。
    /// 【边界条件】：保持原 `id` 与原 `capturedAt`。
    /// 【副作用说明】：写入 `IValuationSnapshotRepository` 并广播 `ValuationSnapshotCapturedEvent`。
    func restoreSnapshot(_ snapshot: ValuationSnapshotEntity) async throws
}

/// 【职责说明】：估值快照与历史趋势领域服务实现，串联 6 大基础仓储与快照仓储完成定格、走势分析及第 8 步总览摘要供给。
/// 【设计模式】：领域服务模式 (Domain Service) + 外观模式 (Facade)。
/// 【设计原则】：遵循单一职责原则(SRP)、依赖倒置原则(DIP)与迪米特法则(LoD)。
public struct ValuationSnapshotService: IValuationSnapshotService {
    private let roomRepository: any IRoomRepository
    private let assetRepository: any IAssetRepository
    private let maintenanceRepository: any IMaintenanceRepository
    private let warrantyRepository: any IWarrantyRepository
    private let documentRepository: any IDocumentRepository
    private let snapshotRepository: any IValuationSnapshotRepository
    private let valuationEngine: any IHouseholdValuationEngine
    private let eventBus: any IDomainEventBus
    private let clock: any IClock
    private let idGenerator: any IIDGenerator

    /// 【业务意图】：注入全量领域仓储与估值引擎构造快照服务。
    /// 【边界条件】：全部依赖均为抽象协议，严禁直连持久化框架实体。
    /// 【副作用说明】：无立即 I/O 副作用。
    public init(
        roomRepository: any IRoomRepository,
        assetRepository: any IAssetRepository,
        maintenanceRepository: any IMaintenanceRepository,
        warrantyRepository: any IWarrantyRepository,
        documentRepository: any IDocumentRepository,
        snapshotRepository: any IValuationSnapshotRepository,
        valuationEngine: any IHouseholdValuationEngine,
        eventBus: any IDomainEventBus,
        clock: any IClock,
        idGenerator: any IIDGenerator
    ) {
        self.roomRepository = roomRepository
        self.assetRepository = assetRepository
        self.maintenanceRepository = maintenanceRepository
        self.warrantyRepository = warrantyRepository
        self.documentRepository = documentRepository
        self.snapshotRepository = snapshotRepository
        self.valuationEngine = valuationEngine
        self.eventBus = eventBus
        self.clock = clock
        self.idGenerator = idGenerator
    }

    /// 【业务意图】：获取最新定格的估值快照。
    /// 【边界条件】：无快照返回 `nil`。
    /// 【副作用说明】：只读查询。
    public func fetchLatestSnapshot() async throws -> ValuationSnapshotEntity? {
        try await snapshotRepository.fetchLatest()
    }

    /// 【业务意图】：按时间范围查询估值快照（按定格时间降序）。
    /// 【边界条件】：`range == .all` 返回全部历史。
    /// 【副作用说明】：只读查询。
    public func fetchHistory(
        range: ValuationTrendRange,
        referenceDate: Date
    ) async throws -> [ValuationSnapshotEntity] {
        let startDate = range.startDate(relativeTo: referenceDate)
        return try await snapshotRepository.fetch(from: startDate, to: referenceDate, limit: nil)
    }

    /// 【业务意图】：构建估值历史趋势折线点集与区间变化量汇总。
    /// 【边界条件】：将查询结果反转为时间升序点集；少于 2 个节点时变化量为 0。
    /// 【副作用说明】：只读查询与纯内存聚合。
    public func buildTrendSeries(
        range: ValuationTrendRange,
        referenceDate: Date
    ) async throws -> ValuationTrendSummary {
        let descending = try await fetchHistory(range: range, referenceDate: referenceDate)
        let ascending = descending.reversed()
        let points = ascending.map { snap in
            ValuationTrendPoint(
                snapshotID: snap.id,
                capturedAt: snap.capturedAt,
                totalOriginal: snap.totalOriginalValue,
                totalResidual: snap.totalResidualValue,
                totalReplacement: snap.totalReplacementCost,
                recommendedInsured: snap.recommendedInsuredTotal,
                assetCount: snap.includedAssetCount
            )
        }
        let earliest = ascending.first
        let latest = ascending.last

        let residualDelta: Int64
        let residualDeltaRatio: Double?
        let replacementDelta: Int64
        let insuredDelta: Int64

        if let earliest, let latest, points.count >= 2 {
            residualDelta = latest.totalResidualValue.minorUnits - earliest.totalResidualValue.minorUnits
            if earliest.totalResidualValue.minorUnits > 0 {
                residualDeltaRatio = Double(residualDelta) / Double(earliest.totalResidualValue.minorUnits)
            } else {
                residualDeltaRatio = nil
            }
            replacementDelta = latest.totalReplacementCost.minorUnits - earliest.totalReplacementCost.minorUnits
            insuredDelta = latest.recommendedInsuredTotal.minorUnits - earliest.recommendedInsuredTotal.minorUnits
        } else {
            residualDelta = 0
            residualDeltaRatio = nil
            replacementDelta = 0
            insuredDelta = 0
        }

        return ValuationTrendSummary(
            range: range,
            points: points,
            latestSnapshot: latest,
            earliestSnapshot: earliest,
            residualDeltaMinorUnits: residualDelta,
            residualDeltaRatio: residualDeltaRatio,
            replacementDeltaMinorUnits: replacementDelta,
            recommendedInsuredDeltaMinorUnits: insuredDelta
        )
    }

    /// 【业务意图】：为第 8 步「01 总览仪表盘」组装实时全屋估值与快照走势一体化消费摘要。
    /// 【边界条件】：并行拉取 6 份基础数据，保证计算口径与导出工作台 100% 一致。
    /// 【副作用说明】：只读查询。
    public func buildOverviewDigest(
        includeArchived: Bool = false,
        baseCurrencyCode: String = "CNY",
        insuranceTier: InsuranceCoverageTier = .recommendedReplacement,
        trendRange: ValuationTrendRange = .last90Days
    ) async throws -> HouseholdValuationOverviewDigest {
        let now = clock.now()
        async let roomsTask = roomRepository.fetchAll()
        async let assetsTask = assetRepository.fetchAll()
        async let tasksTask = maintenanceRepository.fetchAllTasks()
        async let logsTask = maintenanceRepository.fetchAllLogs()
        async let warrantiesTask = warrantyRepository.fetchAll()
        async let docsTask = documentRepository.fetchAll()
        async let trendTask = buildTrendSeries(range: trendRange, referenceDate: now)
        async let latestTask = snapshotRepository.fetchLatest()

        let (rooms, assets, tasks, logs, warranties, docs, trend, latest) = try await (
            roomsTask, assetsTask, tasksTask, logsTask, warrantiesTask, docsTask, trendTask, latestTask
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
        if let latest, latest.baseCurrencyCode == report.baseCurrencyCode {
            deltaSinceLast = MonetaryAmount(
                minorUnits: report.totalResidualValue.minorUnits - latest.totalResidualValue.minorUnits,
                currencyCode: report.baseCurrencyCode
            )
        } else {
            deltaSinceLast = nil
        }

        let uninsuredCount = report.assetItems.filter { !$0.isUnderActiveWarranty }.count
        let overdueCount = report.assetItems.filter { $0.maintenanceHealthTier == .overdue }.count

        return HouseholdValuationOverviewDigest(
            liveReport: report,
            latestSnapshot: latest,
            trendSummary: trend,
            residualChangeSinceLastSnapshot: deltaSinceLast,
            unpricedAssetCount: report.zeroPricedAssetCount,
            uninsuredAssetCount: uninsuredCount,
            overdueMaintenanceAssetCount: overdueCount
        )
    }

    /// 【业务意图】：拉取当前全屋最新数据，核算多口径估值报告并定格保存带时间戳快照。
    /// 【边界条件】：自动使用注入时钟与 ID 生成器保证可测试性。
    /// 【副作用说明】：写入持久化仓储并发布 `ValuationSnapshotCapturedEvent`。
    public func captureSnapshot(
        includeArchived: Bool = false,
        baseCurrencyCode: String = "CNY",
        insuranceTier: InsuranceCoverageTier = .recommendedReplacement,
        note: String = ""
    ) async throws -> ValuationSnapshotEntity {
        let now = clock.now()
        async let roomsTask = roomRepository.fetchAll()
        async let assetsTask = assetRepository.fetchAll()
        async let tasksTask = maintenanceRepository.fetchAllTasks()
        async let logsTask = maintenanceRepository.fetchAllLogs()
        async let warrantiesTask = warrantyRepository.fetchAll()
        async let docsTask = documentRepository.fetchAll()

        let (rooms, assets, tasks, logs, warranties, docs) = try await (
            roomsTask, assetsTask, tasksTask, logsTask, warrantiesTask, docsTask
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

        return try await captureSnapshot(from: report, includeArchived: includeArchived, note: note)
    }

    /// 【业务意图】：将指定报告投影转为不可变 `ValuationSnapshotEntity` 落盘并发布领域事件。
    /// 【边界条件】：自动裁剪超长备注至 140 字符。
    /// 【副作用说明】：写入 `IValuationSnapshotRepository` 并发布 `ValuationSnapshotCapturedEvent`。
    public func captureSnapshot(
        from report: HouseholdInsuranceValuationReport,
        includeArchived: Bool,
        note: String = ""
    ) async throws -> ValuationSnapshotEntity {
        let now = clock.now()
        let trimmedNote = String(note.trimmingCharacters(in: .whitespacesAndNewlines).prefix(140))

        let roomSummaries = report.roomBreakdowns.map { room in
            ValuationSnapshotDimensionSummary(
                key: room.id,
                title: room.roomName,
                assetCount: room.assetCount,
                originalMinorUnits: room.originalTotal.minorUnits,
                residualMinorUnits: room.residualTotal.minorUnits,
                replacementMinorUnits: room.replacementTotal.minorUnits,
                recommendedInsuredMinorUnits: room.recommendedInsuredTotal.minorUnits
            )
        }
        let categorySummaries = report.categoryBreakdowns.map { cat in
            ValuationSnapshotDimensionSummary(
                key: cat.id,
                title: HearthSymbolCatalog.label(for: cat.category),
                assetCount: cat.assetCount,
                originalMinorUnits: cat.originalTotal.minorUnits,
                residualMinorUnits: cat.residualTotal.minorUnits,
                replacementMinorUnits: cat.replacementTotal.minorUnits,
                recommendedInsuredMinorUnits: cat.recommendedInsuredTotal.minorUnits
            )
        }
        let warrantySummaries = report.warrantyStatusBreakdowns.map { w in
            ValuationSnapshotDimensionSummary(
                key: w.id,
                title: Self.warrantyLabel(for: w.state),
                assetCount: w.assetCount,
                originalMinorUnits: w.originalTotal.minorUnits,
                residualMinorUnits: w.residualTotal.minorUnits,
                replacementMinorUnits: w.replacementTotal.minorUnits,
                recommendedInsuredMinorUnits: w.recommendedInsuredTotal.minorUnits
            )
        }
        let maintenanceSummaries = report.maintenanceHealthBreakdowns.map { m in
            ValuationSnapshotDimensionSummary(
                key: m.id,
                title: m.tier.displayName,
                assetCount: m.assetCount,
                originalMinorUnits: m.originalTotal.minorUnits,
                residualMinorUnits: m.residualTotal.minorUnits,
                replacementMinorUnits: m.replacementTotal.minorUnits,
                recommendedInsuredMinorUnits: m.recommendedInsuredTotal.minorUnits
            )
        }

        let snapshot = ValuationSnapshotEntity(
            id: idGenerator.nextID(),
            capturedAt: report.valuationDate,
            reportCode: report.reportCode,
            baseCurrencyCode: report.baseCurrencyCode,
            insuranceTier: report.insuranceTier,
            includeArchived: includeArchived,
            includedAssetCount: report.includedAssetCount,
            roomCount: report.roomCount,
            zeroPricedAssetCount: report.zeroPricedAssetCount,
            totalOriginalValue: report.totalOriginalValue,
            totalResidualValue: report.totalResidualValue,
            totalReplacementCost: report.totalReplacementCost,
            recommendedInsuredTotal: report.recommendedInsuredTotal,
            totalAccumulatedDepreciation: report.totalAccumulatedDepreciation,
            totalMaintenanceSpend: report.totalMaintenanceSpend,
            totalRepairSpend: report.totalRepairSpend,
            totalTCO: report.totalTCO,
            insuredCoveredValue: report.insuredCoveredValue,
            retentionRatio: report.retentionRatio,
            roomSummaries: roomSummaries,
            categorySummaries: categorySummaries,
            warrantyStatusSummaries: warrantySummaries,
            maintenanceHealthSummaries: maintenanceSummaries,
            note: trimmedNote,
            createdAt: now
        )

        try await snapshotRepository.save(snapshot)
        await publishCapturedEvent(for: snapshot)
        return snapshot
    }

    /// 【业务意图】：删除指定历史估值快照并广播删除事件。
    /// 【边界条件】：先查后删，不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：从本地数据库删除并发布 `ValuationSnapshotDeletedEvent`。
    @discardableResult
    public func deleteSnapshot(id: UUID) async throws -> ValuationSnapshotEntity {
        guard let target = try await snapshotRepository.fetch(byID: id) else {
            throw HearthError.recordNotFound(entityName: "ValuationSnapshot", id: id)
        }
        try await snapshotRepository.delete(id: id)
        await eventBus.publish(
            ValuationSnapshotDeletedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: clock.now(),
                snapshotID: target.id,
                reportCode: target.reportCode
            )
        )
        return target
    }

    /// 【业务意图】：将先前删除的估值快照原样还原入库。
    /// 【边界条件】：保留原始时间戳与 ID。
    /// 【副作用说明】：写入数据库并广播 `ValuationSnapshotCapturedEvent`。
    public func restoreSnapshot(_ snapshot: ValuationSnapshotEntity) async throws {
        try await snapshotRepository.save(snapshot)
        await publishCapturedEvent(for: snapshot)
    }

    private func publishCapturedEvent(for snapshot: ValuationSnapshotEntity) async {
        await eventBus.publish(
            ValuationSnapshotCapturedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: clock.now(),
                snapshotID: snapshot.id,
                reportCode: snapshot.reportCode,
                assetCount: snapshot.includedAssetCount,
                totalOriginal: snapshot.totalOriginalValue,
                totalResidual: snapshot.totalResidualValue,
                totalReplacement: snapshot.totalReplacementCost,
                recommendedInsuredTotal: snapshot.recommendedInsuredTotal,
                note: snapshot.note
            )
        )
    }

    private static func warrantyLabel(for state: WarrantyCoverageState) -> String {
        switch state {
        case .active: return "在保中"
        case .expiringSoon: return "临期预警"
        case .expired: return "已过期"
        case .extended: return "延保中"
        case .noWarranty: return "无保修"
        }
    }
}

/// 【职责说明】：可撤销的「定格家庭估值快照」命令，将快照写入纳入全局撤销/重做历史栈。
/// 【设计模式】：命令模式 (Command)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class CaptureValuationSnapshotCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "定格家庭估值快照"
    public let completionHapticCue: HapticCue? = .blueprintSnap

    private let includeArchived: Bool
    private let baseCurrencyCode: String
    private let insuranceTier: InsuranceCoverageTier
    private let note: String
    private let service: any IValuationSnapshotService
    private var capturedSnapshot: ValuationSnapshotEntity?

    /// 【业务意图】：构造可撤销的估值快照定格命令。
    /// 【边界条件】：重做时复用初次定格的快照实体以保持 ID 与时间戳一致。
    /// 【副作用说明】：无立即执行副作用。
    public init(
        includeArchived: Bool,
        baseCurrencyCode: String = "CNY",
        insuranceTier: InsuranceCoverageTier = .recommendedReplacement,
        note: String = "",
        service: any IValuationSnapshotService
    ) {
        self.includeArchived = includeArchived
        self.baseCurrencyCode = baseCurrencyCode
        self.insuranceTier = insuranceTier
        self.note = note
        self.service = service
    }

    /// 获取已定格的快照实体（执行成功后可用）。
    public var resultSnapshot: ValuationSnapshotEntity? {
        capturedSnapshot
    }

    /// 【业务意图】：执行快照定格入库（如为重做则还原原快照）。
    /// 【边界条件】：首次执行创建新快照，后续重做恢复同一快照。
    /// 【副作用说明】：写入数据库并广播事件。
    public func execute() async throws {
        if let existing = capturedSnapshot {
            try await service.restoreSnapshot(existing)
        } else {
            capturedSnapshot = try await service.captureSnapshot(
                includeArchived: includeArchived,
                baseCurrencyCode: baseCurrencyCode,
                insuranceTier: insuranceTier,
                note: note
            )
        }
    }

    /// 【业务意图】：撤销本次定格快照并从数据库移除。
    /// 【边界条件】：若尚未执行成功则安全跳过。
    /// 【副作用说明】：删除数据库记录并广播删除事件。
    public func undo() async throws {
        guard let snapshot = capturedSnapshot else { return }
        _ = try? await service.deleteSnapshot(id: snapshot.id)
    }
}

/// 【职责说明】：可撤销的「删除历史估值快照」命令，删除前保留完整实体支持一键恢复。
/// 【设计模式】：命令模式 (Command)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public final class DeleteValuationSnapshotCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "删除估值快照"
    public let completionHapticCue: HapticCue? = .warningImpact

    private let snapshotID: UUID
    private let service: any IValuationSnapshotService
    private var deletedBackup: ValuationSnapshotEntity?

    /// 【业务意图】：构造可撤销的估值快照删除命令。
    /// 【边界条件】：无。
    /// 【副作用说明】：无立即执行副作用。
    public init(snapshotID: UUID, service: any IValuationSnapshotService) {
        self.snapshotID = snapshotID
        self.service = service
    }

    /// 【业务意图】：删除快照并留存备份。
    /// 【边界条件】：记录不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除数据库记录。
    public func execute() async throws {
        deletedBackup = try await service.deleteSnapshot(id: snapshotID)
    }

    /// 【业务意图】：撤销删除操作并无损恢复原快照。
    /// 【边界条件】：无备份时安全忽略。
    /// 【副作用说明】：写入数据库并广播恢复事件。
    public func undo() async throws {
        guard let backup = deletedBackup else { return }
        try await service.restoreSnapshot(backup)
    }
}
