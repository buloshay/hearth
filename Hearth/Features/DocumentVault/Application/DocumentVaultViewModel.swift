import Foundation
import Observation

/// 【职责说明】：「04 文档金库与资产估值」主工作台模式切换枚举。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum DocumentVaultWorkspaceMode: String, CaseIterable, Sendable {
    /// 家庭文档金库（说明书/发票/保单/合同集中归档与预览）。
    case vault
    /// 家庭资产清单与保险估值（TCO）导出工作台。
    case valuation
    /// 视觉皮肤、多感官引擎、系统设置与示范档案控制工作台。
    case workbench

    /// 分段标题。
    public var title: String {
        switch self {
        case .vault: return "文档金库"
        case .valuation: return "估值报告"
        case .workbench: return "工作台"
        }
    }

    /// 工程短码。
    public var shortCode: String {
        switch self {
        case .vault: return "VAULT"
        case .valuation: return "TCO"
        case .workbench: return "SYS"
        }
    }
}

/// 【职责说明】：估值报告面板汇总视角枚举（按房间 / 按品类 / 按保修 / 按维保 / 按资产）。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum ValuationBreakdownScope: String, CaseIterable, Sendable {
    /// 按家庭空间聚合估值与 TCO。
    case byRoom
    /// 按资产品类聚合估值与建议投保额。
    case byCategory
    /// 按去重后保修状态聚合估值与保障缺口。
    case byWarranty
    /// 按维保健康度等级聚合风险估值。
    case byMaintenanceHealth
    /// 逐件资产多口径与 TCO 核算明细。
    case byAsset

    /// 分段标题。
    public var title: String {
        switch self {
        case .byRoom: return "房间"
        case .byCategory: return "品类"
        case .byWarranty: return "保修"
        case .byMaintenanceHealth: return "维保"
        case .byAsset: return "明细"
        }
    }
}

/// 【职责说明】：资产估值明细排序策略枚举。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum ValuationAssetSortOption: String, CaseIterable, Sendable {
    /// 按全生命周期 TCO 降序。
    case tcoDescending
    /// 按当前折旧残值降序。
    case residualDescending
    /// 按购置原值降序。
    case originalDescending

    /// 展示标签。
    public var title: String {
        switch self {
        case .tcoDescending: return "TCO 最高"
        case .residualDescending: return "残值最高"
        case .originalDescending: return "原值最高"
        }
    }

    /// 短码。
    public var shortCode: String {
        switch self {
        case .tcoDescending: return "TCO↓"
        case .residualDescending: return "RES↓"
        case .originalDescending: return "ORG↓"
        }
    }
}

/// 【职责说明】：家庭文档库与资产估值模块主视图模型，协调文档沙盒归档/替换/预览/删除、维保保修双向回写、全屋 TCO 估值计算与 PDF 清单报告导出。
/// 【设计模式】：MVVM 视图模型 + 命令调度消费端 + 外观消费端。
/// 【设计原则】：遵循单一职责原则(SRP)、依赖倒置原则(DIP)与迪米特法则(LoD)。
@MainActor
@Observable
public final class DocumentVaultViewModel {
    /// 唯一组合根容器。
    public let container: AppDependencyContainer
    /// 全部空间列表。
    public private(set) var rooms: [RoomEntity] = []
    /// 全部资产列表。
    public private(set) var assets: [AssetEntity] = []
    /// 全部维保任务。
    public private(set) var maintenanceTasks: [MaintenanceTaskEntity] = []
    /// 全部维保历史日志。
    public private(set) var maintenanceLogs: [MaintenanceLogEntity] = []
    /// 全部保修档案。
    public private(set) var warranties: [WarrantyRecordEntity] = []
    /// 全部已归档文档元数据。
    public private(set) var documents: [DocumentRecordEntity] = []
    /// 是否处于首次加载状态。
    public private(set) var isLoading: Bool = true
    /// 当前是否已装载示例数据。
    public private(set) var hasSampleLoaded: Bool = false
    /// 当前激活的子工作台模式。
    public var workspaceMode: DocumentVaultWorkspaceMode = .vault
    /// 文档金库筛选条件。
    public var criteria: DocumentFilterCriteria = DocumentFilterCriteria()
    /// 文档分组方式。
    public var browseGrouping: DocumentBrowseGrouping = .byKind
    /// 文档排序方式。
    public var sortOption: DocumentSortOption = .archivedDateDesc
    /// 估值视图维度（房间 / 品类 / 保修 / 维保 / 明细）。
    public var valuationScope: ValuationBreakdownScope = .byRoom
    /// 估值按资产排序方式。
    public var valuationAssetSort: ValuationAssetSortOption = .tcoDescending
    /// 估值是否包含已归档历史资产。
    public var includeArchivedInValuation: Bool = false
    /// 估值统一结算基准币种（默认 `"CNY"`）。
    public var valuationBaseCurrencyCode: String = "CNY"
    /// 保险估值测算档位（默认 `.recommendedReplacement`）。
    public var valuationInsuranceTier: InsuranceCoverageTier = .recommendedReplacement
    /// 已落库的估值历史快照列表（按定格时间倒序）。
    public private(set) var valuationSnapshots: [ValuationSnapshotEntity] = []
    /// 估值趋势图当前选定时间窗。
    public var valuationTrendRange: ValuationTrendRange = .all {
        didSet {
            Task { @MainActor in
                await refreshValuationTrend()
            }
        }
    }
    /// 当前时间窗的历史估值趋势投影。
    public private(set) var valuationTrendSummary: ValuationTrendSummary?
    /// 快捷导出流水线状态机（提供实时进度反馈）。
    public private(set) var valuationExportPhase: ValuationExportPhase = .idle
    /// 沙盒存储空间分级占用统计。
    public private(set) var storageStats: DocumentStorageStats?
    /// 文档到期通知授权状态。
    public private(set) var notificationAuthStatus: DocumentNotificationAuthStatus = .notDetermined
    /// 当前等待触发的文档到期提醒条数。
    public private(set) var pendingRemindersCount: Int = 0
    /// 是否存在可撤销命令。
    public private(set) var canUndo: Bool = false
    /// 是否存在可重做命令。
    public private(set) var canRedo: Bool = false

    private let queryEngine: DocumentVaultQueryEngine

    /// 【业务意图】：注入组合根容器构建文档金库与资产估值视图模型。
    /// 【边界条件】：构造时不触发同步磁盘 I/O，由视图 `.task` 驱动 `reload(showToast:)`。
    /// 【副作用说明】：无立即 I/O 副作用。
    public init(
        container: AppDependencyContainer,
        queryEngine: DocumentVaultQueryEngine = DocumentVaultQueryEngine()
    ) {
        self.container = container
        self.queryEngine = queryEngine
    }

    // MARK: - 文档库派生投影

    /// 经当前搜索、类型、标签、资产与临期过滤及排序后的文档列表。
    public var filteredDocuments: [DocumentRecordEntity] {
        queryEngine.filterAndSort(
            documents: documents,
            criteria: criteria,
            sortOption: sortOption,
            assets: assets,
            referenceDate: container.clock.now()
        )
    }

    /// 按当前分组模式组织的文档区块列表（含时间线分组）。
    public var groupedSections: [DocumentGroupSection] {
        queryEngine.buildSections(
            from: filteredDocuments,
            grouping: browseGrouping,
            assets: assets
        )
    }

    /// 文档金库实时指标摘要（含临期与过期文档计数）。
    public var vaultMetrics: DocumentVaultMetricsSummary {
        queryEngine.summarize(documents: documents, asOf: container.clock.now())
    }

    /// 全屋文档已使用标签去重集合。
    public var allAvailableTags: [String] {
        queryEngine.extractAllTags(from: documents)
    }

    // MARK: - 资产估值与 TCO 派生投影

    /// 全屋多口径保险估值与全生命周期 TCO 实时报告。
    public var valuationReport: HouseholdInsuranceValuationReport {
        container.householdValuationEngine.buildReport(
            rooms: rooms,
            assets: assets,
            maintenanceTasks: maintenanceTasks,
            maintenanceLogs: maintenanceLogs,
            warranties: warranties,
            documents: documents,
            includeArchived: includeArchivedInValuation,
            baseCurrencyCode: valuationBaseCurrencyCode,
            insuranceTier: valuationInsuranceTier,
            asOf: container.clock.now()
        )
    }

    /// 供估值模块消费的基准币种列表。
    public var availableValuationCurrencies: [CurrencyRateTableEntry] {
        container.currencyNormalizationStrategy.supportedEntries
    }

    /// 按当前选定排序规则排列的逐资产 TCO 列表。
    public var sortedValuationAssets: [AssetTCOValuationItem] {
        let items = valuationReport.assetItems
        switch valuationAssetSort {
        case .tcoDescending:
            return items.sorted { $0.totalTCO.minorUnits > $1.totalTCO.minorUnits }
        case .residualDescending:
            return items.sorted { $0.residualValue.minorUnits > $1.residualValue.minorUnits }
        case .originalDescending:
            return items.sorted { $0.purchasePrice.minorUnits > $1.purchasePrice.minorUnits }
        }
    }

    // MARK: - 关联查询辅助

    /// 【业务意图】：按文档 ID 读取最新文档实体。
    /// 【边界条件】：未找到返回 `nil`。
    /// 【副作用说明】：纯内存查询。
    public func document(byID id: UUID) -> DocumentRecordEntity? {
        documents.first { $0.id == id }
    }

    /// 【业务意图】：按资产 ID 查询资产实体。
    /// 【边界条件】：`id == nil` 或未找到返回 `nil`。
    /// 【副作用说明】：纯内存查询。
    public func asset(byID id: UUID?) -> AssetEntity? {
        guard let id else { return nil }
        return assets.first { $0.id == id }
    }

    /// 【业务意图】：解析资产展示名称，缺失时返回通用全屋标签。
    /// 【边界条件】：无。
    /// 【副作用说明】：纯内存查询。
    public func assetName(for assetID: UUID?) -> String {
        asset(byID: assetID)?.name ?? "全屋公共档案"
    }

    /// 【业务意图】：解析空间展示名称（楼层 + 房间名）。
    /// 【边界条件】：未绑定房间返回 `nil`。
    /// 【副作用说明】：纯内存查询。
    public func roomName(for roomID: UUID?) -> String? {
        guard let roomID, let room = rooms.first(where: { $0.id == roomID }) else {
            return nil
        }
        return room.floorLabel.isEmpty ? room.name : "\(room.floorLabel) · \(room.name)"
    }

    /// 【业务意图】：查询指定资产名下的全部维保执行日志（按时间倒序），供归档表单下拉关联。
    /// 【边界条件】：`assetID == nil` 时返回全部日志。
    /// 【副作用说明】：纯内存查询。
    public func maintenanceLogs(forAssetID assetID: UUID?) -> [MaintenanceLogEntity] {
        guard let assetID else {
            return maintenanceLogs.sorted { $0.completedAt > $1.completedAt }
        }
        let taskIDs = Set(maintenanceTasks.filter { $0.assetID == assetID }.map(\.id))
        return maintenanceLogs
            .filter { taskIDs.contains($0.taskID) }
            .sorted { $0.completedAt > $1.completedAt }
    }

    /// 【业务意图】：格式化维保日志的可读摘要（任务标题 + 打卡日期 + 费用）。
    /// 【边界条件】：日志不存在返回 `nil`。
    /// 【副作用说明】：纯内存投影。
    public func maintenanceLogSummary(for logID: UUID?) -> String? {
        guard let logID, let log = maintenanceLogs.first(where: { $0.id == logID }) else {
            return nil
        }
        let taskTitle = maintenanceTasks.first(where: { $0.id == log.taskID })?.title ?? "维保记录"
        let dateStr = HouseholdSnapshotProjector.formatShortDate(log.completedAt)
        if let cost = log.cost, cost.minorUnits > 0 {
            return "\(taskTitle) · \(dateStr) · \(cost.formattedDisplay)"
        }
        return "\(taskTitle) · \(dateStr)"
    }

    /// 【业务意图】：查询指定资产关联的保修单列表。
    /// 【边界条件】：`assetID == nil` 返回全部保修单。
    /// 【副作用说明】：纯内存查询。
    public func warranties(forAssetID assetID: UUID?) -> [WarrantyRecordEntity] {
        guard let assetID else { return warranties }
        return warranties.filter { $0.assetID == assetID }
    }

    /// 【业务意图】：格式化保修档案可读摘要（承保方 + 保单号）。
    /// 【边界条件】：不存在返回 `nil`。
    /// 【副作用说明】：纯内存投影。
    public func warrantySummary(for warrantyID: UUID?) -> String? {
        guard let warrantyID, let w = warranties.first(where: { $0.id == warrantyID }) else {
            return nil
        }
        return w.policyNumber.isEmpty ? w.providerName : "\(w.providerName) (#\(w.policyNumber))"
    }

    // MARK: - 仓储同步与二进制读写

    /// 【业务意图】：全量拉取空间、资产、维保任务/日志、保修档案与文档索引，同步 Undo/Redo 状态。
    /// 【边界条件】：异常时弹出错误 Toast 不中断界面。
    /// 【副作用说明】：读取本地数据库并刷新 `@Observable` 状态。
    public func reload(showToast: Bool) async {
        do {
            async let fetchedRooms = container.roomRepository.fetchAll()
            async let fetchedAssets = container.assetRepository.fetchAll()
            async let fetchedTasks = container.maintenanceRepository.fetchAllTasks()
            async let fetchedLogs = container.maintenanceRepository.fetchAllLogs()
            async let fetchedWarranties = container.warrantyRepository.fetchAll()
            async let fetchedDocs = container.documentRepository.fetchAll()
            async let fetchedSnapshots = container.valuationSnapshotRepository.fetchAll()
            async let fetchedTrend = container.valuationSnapshotService.buildTrendSeries(
                range: valuationTrendRange,
                referenceDate: container.clock.now()
            )
            async let sampleFlag = container.sampleDataSeeder.hasSampleDataLoaded()
            async let fetchedStats = container.documentVaultService.computeStorageStats()
            async let authStatus = container.documentNotificationScheduler.authorizationStatus()
            async let pending = container.documentNotificationScheduler.pendingReminders()

            let (r, a, t, l, w, d, snaps, trend, s, stats, nStatus, nPending) = try await (
                fetchedRooms,
                fetchedAssets,
                fetchedTasks,
                fetchedLogs,
                fetchedWarranties,
                fetchedDocs,
                fetchedSnapshots,
                fetchedTrend,
                sampleFlag,
                fetchedStats,
                authStatus,
                pending
            )
            rooms = r
            assets = a
            maintenanceTasks = t
            maintenanceLogs = l
            warranties = w
            documents = d
            valuationSnapshots = snaps
            valuationTrendSummary = trend
            hasSampleLoaded = s
            storageStats = stats
            notificationAuthStatus = nStatus
            pendingRemindersCount = nPending.count
            isLoading = false
            await refreshCommandCapabilities()

            if showToast {
                container.toastCenter.show(
                    code: "SYNC",
                    message: "文档金库（\(d.count) 份）与估值数据已同步",
                    tone: .info
                )
            }
        } catch {
            isLoading = false
            container.toastCenter.show(
                code: "ERR",
                message: "读取文档金库失败：\(error.localizedDescription)",
                tone: .error
            )
        }
    }

    /// 【业务意图】：读取指定文档原件的完整二进制数据（自动支持预置示范蓝图文档合成预览）。
    /// 【边界条件】：读取失败返回 `nil` 并由调用方呈现缺省提示。
    /// 【副作用说明】：只读沙盒 I/O。
    public func loadBinaryData(for document: DocumentRecordEntity) async -> Data? {
        try? await container.documentVaultService.loadBinaryData(for: document)
    }

    /// 【业务意图】：加载多页文档中指定页的原图字节。
    /// 【边界条件】：读取失败返回 `nil`。
    /// 【副作用说明】：只读磁盘 I/O。
    public func loadPageOriginalData(for page: DocumentPageReference, in document: DocumentRecordEntity) async -> Data? {
        try? await container.documentVaultService.loadPageOriginalData(for: page, in: document)
    }

    /// 【业务意图】：加载多页文档中指定页的缩略图字节（自动走 LRU 缓存与缺失重建）。
    /// 【边界条件】：读取失败返回 `nil`。
    /// 【副作用说明】：缓存未命中时触发读盘或重建。
    public func loadPageThumbnailData(for page: DocumentPageReference, in document: DocumentRecordEntity) async -> Data? {
        try? await container.documentVaultService.loadPageThumbnailData(for: page, in: document)
    }

    /// 【业务意图】：生成可供系统 `ShareLink` 分享的原件临时文件 URL。
    /// 【边界条件】：失败时返回 `nil` 并弹出提示。
    /// 【副作用说明】：写入临时分享目录。
    public func prepareShareURL(for document: DocumentRecordEntity) async -> URL? {
        do {
            return try await container.documentVaultService.prepareShareableFileURL(for: document)
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
            return nil
        }
    }

    /// 【业务意图】：生成多页影像中指定单页图片的临时分享文件 URL。
    /// 【边界条件】：失败时返回 `nil` 并弹出错误 Toast。
    /// 【副作用说明】：写入系统临时分享目录。
    public func prepareSharePageImageURL(for document: DocumentRecordEntity, pageIndex: Int) async -> URL? {
        do {
            return try await container.documentVaultService.prepareShareablePageImageURL(for: document, pageIndex: pageIndex)
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
            return nil
        }
    }

    /// 【业务意图】：将文档的全部影像页合并导出为标准多页 A4 蓝图 PDF 预览成品。
    /// 【边界条件】：失败时弹出错误 Toast 并返回 `nil`。
    /// 【副作用说明】：写入临时 `.pdf` 文件。
    public func prepareMergedPDFArtifact(for document: DocumentRecordEntity) async -> ExportedBlueprintPDFArtifact? {
        do {
            let (data, fileURL) = try await container.documentVaultService.prepareMergedPDF(for: document)
            container.toastCenter.show(
                code: "PDF",
                message: "已合成「\(document.title)」PDF（\(document.pageCount) 页）",
                tone: .success
            )
            return ExportedBlueprintPDFArtifact(
                kind: .assetInventory,
                title: document.title,
                figureCode: "DOC-\(document.documentType.shortCode)",
                data: data,
                fileURL: fileURL
            )
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
            return nil
        }
    }

    /// 【业务意图】：清理沙盒金库中未被任何数据库索引引用的孤儿文件并刷新空间统计。
    /// 【边界条件】：空清理亦友好提示当前沙盒无孤儿残留。
    /// 【副作用说明】：清理孤儿物理文件。
    @discardableResult
    public func cleanupOrphanFiles() async -> OrphanCleanupReport? {
        do {
            let report = try await container.documentVaultService.cleanupOrphanFiles()
            await reload(showToast: false)
            if report.removedCount > 0 {
                let savedText = ByteCountFormatter.string(fromByteCount: report.reclaimedBytes, countStyle: .file)
                container.toastCenter.show(
                    code: "CLEAN",
                    message: "已清理 \(report.removedCount) 个孤儿文件，释放 \(savedText)",
                    tone: .success
                )
            } else {
                container.toastCenter.show(
                    code: "CLEAN",
                    message: "沙盒文件索引健康，无需清理孤儿文件",
                    tone: .info
                )
            }
            return report
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
            return nil
        }
    }

    /// 【业务意图】：申请文档到期本地通知权限并全量重排到期预警队列。
    /// 【边界条件】：模拟器/测试替身均不阻塞主线程。
    /// 【副作用说明】：更新系统通知队列并刷新本地状态。
    public func requestNotificationPermission() async {
        let status = await container.documentNotificationScheduler.requestAuthorization()
        notificationAuthStatus = status
        _ = try? await container.documentVaultService.inspectExpiringDocumentsAndSyncReminders()
        let pending = await container.documentNotificationScheduler.pendingReminders()
        pendingRemindersCount = pending.count
        if status.canDeliverNotifications {
            container.toastCenter.show(
                code: "NTF",
                message: "文档到期本地提醒已开启（已排程 \(pending.count) 条）",
                tone: .success
            )
        } else {
            container.toastCenter.show(
                code: "NTF",
                message: "通知权限未开启，请前往系统设置允许「Hearth · 家档」通知",
                tone: .warning
            )
        }
    }

    // MARK: - 命令化 CRUD 与撤销/重做闭环

    /// 【业务意图】：通过可撤销命令归档新文档至沙盒金库（支持单文件、多页连续采集影像或手动建档），并同步回写维保日志与保修单。
    /// 【边界条件】：校验或磁盘写入失败弹出错误提示并返回 `false`。
    /// 【副作用说明】：写入沙盒文件、SwiftData、触发感官反馈并通知全局刷新。
    @discardableResult
    public func archiveDocument(
        draft: DocumentRecordEntity,
        binary: DocumentBinaryPayload? = nil,
        pagePayloads: [DocumentBinaryPayload] = []
    ) async -> Bool {
        let command = ArchiveDocumentCommand(
            draft: draft,
            binary: binary,
            pagePayloads: pagePayloads,
            service: container.documentVaultService
        )
        return await dispatchCommand(
            command,
            successCode: "DOC+",
            successMessage: "已安全归档「\(draft.title)」"
        )
    }

    /// 【业务意图】：通过可撤销命令更新文档元信息、页序或追加/替换沙盒原件文件。
    /// 【边界条件】：校验失败返回 `false`。
    /// 【副作用说明】：更新仓储与关联回写，广播更新事件。
    @discardableResult
    public func updateDocument(
        before: DocumentRecordEntity,
        after: DocumentRecordEntity,
        replacementBinary: DocumentBinaryPayload? = nil,
        appendedPagePayloads: [DocumentBinaryPayload] = []
    ) async -> Bool {
        let command = UpdateDocumentCommand(
            before: before,
            after: after,
            replacementBinary: replacementBinary,
            appendedPagePayloads: appendedPagePayloads,
            service: container.documentVaultService
        )
        let message: String = {
            if replacementBinary != nil {
                return "已替换原件并更新「\(after.title)」"
            }
            if !appendedPagePayloads.isEmpty {
                return "已追加 \(appendedPagePayloads.count) 页并保存「\(after.title)」"
            }
            return "已更新文档信息「\(after.title)」"
        }()
        return await dispatchCommand(
            command,
            successCode: "SAVE",
            successMessage: message
        )
    }

    /// 【业务意图】：通过可撤销命令移除文档（保留物理原件供 Undo 无损恢复）。
    /// 【边界条件】：目标不存在返回 `false`。
    /// 【副作用说明】：删除元数据与关联回写。
    @discardableResult
    public func deleteDocument(_ document: DocumentRecordEntity) async -> Bool {
        let command = DeleteDocumentCommand(
            documentID: document.id,
            service: container.documentVaultService
        )
        return await dispatchCommand(
            command,
            successCode: "DEL",
            successMessage: "已移除「\(document.title)」（可撤销）",
            toastTone: .warning
        )
    }

    /// 【业务意图】：撤销最近一次操作命令。
    /// 【边界条件】：撤销栈为空返回 `false`。
    /// 【副作用说明】：回滚本地数据库与关联回写并刷新状态。
    @discardableResult
    public func undoLastCommand() async -> Bool {
        do {
            let didUndo = try await container.commandDispatcher.undo()
            if didUndo {
                container.experienceState.markDataChanged()
                await reload(showToast: false)
                container.toastCenter.show(code: "UNDO", message: "已撤销上一步操作", tone: .info)
            }
            return didUndo
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
            return false
        }
    }

    /// 【业务意图】：重做最近一次被撤销的操作命令。
    /// 【边界条件】：重做栈为空返回 `false`。
    /// 【副作用说明】：重放持久化变更并刷新状态。
    @discardableResult
    public func redoLastCommand() async -> Bool {
        do {
            let didRedo = try await container.commandDispatcher.redo()
            if didRedo {
                container.experienceState.markDataChanged()
                await reload(showToast: false)
                container.toastCenter.show(code: "REDO", message: "已重做操作", tone: .info)
            }
            return didRedo
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
            return false
        }
    }

    // MARK: - 估值快照与多格式清单/保险报告导出

    /// 【业务意图】：通过可撤销命令将当前家庭资产估值状态定格落库为历史快照。
    /// 【边界条件】：支持连续定格多条以形成历史走势曲线，支持 Undo 撤回。
    /// 【副作用说明】：写入 `ValuationSnapshotRecord`、广播 `ValuationSnapshotCapturedEvent` 并刷新历史走势。
    @discardableResult
    public func captureValuationSnapshot(note: String = "") async -> ValuationSnapshotEntity? {
        let cmd = CaptureValuationSnapshotCommand(
            includeArchived: includeArchivedInValuation,
            baseCurrencyCode: valuationBaseCurrencyCode,
            insuranceTier: valuationInsuranceTier,
            note: note,
            service: container.valuationSnapshotService
        )
        let ok = await dispatchCommand(
            cmd,
            successCode: "SNAP",
            successMessage: "已定格估值快照（\(valuationReport.totalResidualValue.formattedDisplay)）"
        )
        return ok ? cmd.resultSnapshot : nil
    }

    /// 【业务意图】：通过可撤销命令删除指定历史估值快照。
    /// 【边界条件】：记录不存在时弹出错误 Toast。
    /// 【副作用说明】：删除数据库快照并支持一键撤销恢复。
    @discardableResult
    public func deleteValuationSnapshot(_ snapshot: ValuationSnapshotEntity) async -> Bool {
        let cmd = DeleteValuationSnapshotCommand(
            snapshotID: snapshot.id,
            service: container.valuationSnapshotService
        )
        return await dispatchCommand(
            cmd,
            successCode: "DEL",
            successMessage: "已移除历史估值快照（可撤销）",
            toastTone: .warning
        )
    }

    /// 【业务意图】：刷新当前选定时间窗下的估值趋势折线图数据。
    /// 【边界条件】：查询失败安全静默保留旧趋势。
    /// 【副作用说明】：只读数据库查询。
    public func refreshValuationTrend() async {
        if let trend = try? await container.valuationSnapshotService.buildTrendSeries(
            range: valuationTrendRange,
            referenceDate: container.clock.now()
        ) {
            valuationTrendSummary = trend
        }
    }

    /// 【业务意图】：程序化生成「家庭资产清册与估值清单」PDF 文件，发布导出事件并返回可预览分享产物。
    /// 【边界条件】：写入临时分享目录失败时弹出错误 Toast 并返回 `nil`。
    /// 【副作用说明】：写入临时 `.pdf` 文件并广播 `ValuationReportExportedEvent`。
    public func exportAssetInventoryPDF() async -> ExportedBlueprintPDFArtifact? {
        valuationExportPhase = .calculatingValuation(progress: 0.45, statusText: "正在核算家庭资产清册...")
        await Task.yield()
        let report = valuationReport
        valuationExportPhase = .renderingDocument(progress: 0.82, statusText: "正在绘制蓝图 A4 清单 PDF...")
        await Task.yield()
        let options = ValuationExportOptions(
            includeArchived: includeArchivedInValuation,
            baseCurrencyCode: valuationBaseCurrencyCode,
            insuranceTier: valuationInsuranceTier
        )
        let pdfData = BlueprintReportExporter.generateAssetInventoryPDF(
            report: report,
            documentsCount: documents.count,
            options: options
        )
        return await finalizeExport(
            kind: .assetInventory,
            title: "家庭资产清册与估值清单",
            figureCode: "INV-LIST // \(report.reportCode)",
            fileNamePrefix: "Hearth-家庭资产清单",
            pdfData: pdfData,
            report: report
        )
    }

    /// 【业务意图】：程序化生成「家庭财产保险估值报告」PDF 文件（含建议投保总额、分项明细与独立凭证附件引用页）。
    /// 【边界条件】：写入临时分享目录失败时弹出错误 Toast 并返回 `nil`。
    /// 【副作用说明】：写入临时 `.pdf` 文件并广播 `ValuationReportExportedEvent`。
    public func exportInsuranceValuationPDF() async -> ExportedBlueprintPDFArtifact? {
        valuationExportPhase = .calculatingValuation(progress: 0.45, statusText: "正在计算建议投保额与分项明细...")
        await Task.yield()
        let report = valuationReport
        valuationExportPhase = .renderingDocument(progress: 0.84, statusText: "正在渲染蓝图保险估值报告与凭证附件页...")
        await Task.yield()
        let options = ValuationExportOptions(
            includeArchived: includeArchivedInValuation,
            baseCurrencyCode: valuationBaseCurrencyCode,
            insuranceTier: valuationInsuranceTier,
            includeDocumentAppendix: true,
            includeZeroPriceNotice: true
        )
        let pdfData = BlueprintReportExporter.generateInsuranceValuationReportPDF(
            report: report,
            documents: documents,
            options: options
        )
        return await finalizeExport(
            kind: .insuranceValuationReport,
            title: "家庭财产保险估值报告",
            figureCode: "INS-VAL // \(report.reportCode)",
            fileNamePrefix: "Hearth-保险估值报告",
            pdfData: pdfData,
            report: report
        )
    }

    /// 【业务意图】：程序化生成带 UTF-8 BOM 的「家庭资产明细清单」CSV 文件，发布导出事件并返回可预览/分享/存至文件的成品。
    /// 【边界条件】：写入临时目录失败时弹出错误 Toast 并返回 `nil`。
    /// 【副作用说明】：写入临时 `.csv` 文件并广播 `ValuationReportExportedEvent`。
    public func exportAssetInventoryCSV() async -> ExportedValuationArtifact? {
        valuationExportPhase = .calculatingValuation(progress: 0.45, statusText: "正在整理多口径明细列...")
        await Task.yield()
        let report = valuationReport
        valuationExportPhase = .renderingDocument(progress: 0.85, statusText: "正在编码 UTF-8 BOM CSV 清单...")
        await Task.yield()
        let options = ValuationExportOptions(
            includeArchived: includeArchivedInValuation,
            baseCurrencyCode: valuationBaseCurrencyCode,
            insuranceTier: valuationInsuranceTier
        )
        let csvData = AssetInventoryCSVExporter.generateCSVData(report: report, options: options)
        do {
            let fileURL = try AssetInventoryCSVExporter.writeTemporaryCSV(
                data: csvData,
                fileNamePrefix: "Hearth-家庭资产清单"
            )
            let now = container.clock.now()
            await container.eventBus.publish(
                ValuationReportExportedEvent(
                    eventID: container.idGenerator.nextID(),
                    occurredAt: now,
                    reportKind: .assetInventoryCSV,
                    assetCount: report.includedAssetCount,
                    totalResidual: report.totalResidualValue,
                    totalTCO: report.totalTCO,
                    fileFormat: .csv,
                    totalReplacementCost: report.totalReplacementCost,
                    recommendedInsuredTotal: report.recommendedInsuredTotal,
                    fileSizeBytes: Int64(csvData.count)
                )
            )
            let artifact = ExportedValuationArtifact(
                kind: .assetInventoryCSV,
                format: .csv,
                title: "家庭资产明细清单 (CSV)",
                figureCode: "INV-CSV // \(report.reportCode)",
                suggestedFileName: "Hearth-家庭资产清单.csv",
                data: csvData,
                fileURL: fileURL,
                rowCount: report.assetItems.count,
                pageCount: nil,
                generatedAt: now
            )
            valuationExportPhase = .completed(artifact)
            container.toastCenter.show(code: "CSV", message: "已生成「家庭资产清单 CSV」", tone: .success)
            return artifact
        } catch {
            valuationExportPhase = .failed(error.localizedDescription)
            container.toastCenter.show(
                code: "ERR",
                message: "生成 CSV 清单失败：\(error.localizedDescription)",
                tone: .error
            )
            return nil
        }
    }

    /// 【业务意图】：程序化生成「家庭保险估值与全生命周期 TCO 报告」PDF 文件（保留第 6 步既有入口）。
    /// 【边界条件】：写入临时分享目录失败时弹出错误 Toast 并返回 `nil`。
    /// 【副作用说明】：写入临时 `.pdf` 文件并广播 `ValuationReportExportedEvent`。
    public func exportInsuranceTCOPDF() async -> ExportedBlueprintPDFArtifact? {
        let report = valuationReport
        let pdfData = BlueprintReportExporter.generateInsuranceTCOReportPDF(report: report)
        return await finalizeExport(
            kind: .insuranceTCO,
            title: "家庭保险估值与 TCO 报告",
            figureCode: "INS-TCO // \(report.reportCode)",
            fileNamePrefix: "Hearth-保险估值TCO报告",
            pdfData: pdfData,
            report: report
        )
    }

    // MARK: - 示例数据控制

    /// 【业务意图】：装载全套示范家庭档案并刷新金库与估值视图。
    /// 【边界条件】：幂等写入。
    /// 【副作用说明】：写入示例房间、资产、维保、保修与文档索引。
    public func loadSampleData() async {
        do {
            let report = try await container.sampleDataSeeder.loadSampleData()
            container.experienceState.isDemoBannerDismissed = false
            container.experienceState.markDataChanged()
            await reload(showToast: false)
            container.toastCenter.show(
                code: "SEED",
                message: "已装载 \(report.totalRecordsCount) 条示范蓝图档案",
                tone: .success
            )
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
        }
    }

    /// 【业务意图】：精准清理预置示范数据（保留用户自建档案）。
    /// 【边界条件】：安全忽略不存在样本。
    /// 【副作用说明】：删除示例记录。
    public func clearSampleData() async {
        do {
            let report = try await container.sampleDataSeeder.clearSampleData()
            container.experienceState.markDataChanged()
            await reload(showToast: false)
            container.toastCenter.show(
                code: "CLEAR",
                message: "已清理 \(report.totalRecordsCount) 条示范记录",
                tone: .warning
            )
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
        }
    }

    // MARK: - 内部辅助

    private func dispatchCommand(
        _ command: any IHearthCommand,
        successCode: String,
        successMessage: String,
        toastTone: BlueprintToastItem.Tone = .success
    ) async -> Bool {
        do {
            try await container.commandDispatcher.dispatch(command)
            container.experienceState.markDataChanged()
            await reload(showToast: false)
            container.toastCenter.show(code: successCode, message: successMessage, tone: toastTone)
            return true
        } catch {
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
            return false
        }
    }

    private func finalizeExport(
        kind: ValuationExportReportKind,
        title: String,
        figureCode: String,
        fileNamePrefix: String,
        pdfData: Data,
        report: HouseholdInsuranceValuationReport
    ) async -> ExportedBlueprintPDFArtifact? {
        do {
            let fileURL = try BlueprintReportExporter.writeTemporaryPDF(
                data: pdfData,
                fileNamePrefix: fileNamePrefix
            )
            await container.eventBus.publish(
                ValuationReportExportedEvent(
                    eventID: container.idGenerator.nextID(),
                    occurredAt: container.clock.now(),
                    reportKind: kind,
                    assetCount: report.includedAssetCount,
                    totalResidual: report.totalResidualValue,
                    totalTCO: report.totalTCO,
                    fileFormat: .pdf,
                    totalReplacementCost: report.totalReplacementCost,
                    recommendedInsuredTotal: report.recommendedInsuredTotal,
                    fileSizeBytes: Int64(pdfData.count)
                )
            )
            valuationExportPhase = .idle
            container.toastCenter.show(
                code: "PDF",
                message: "已生成「\(title)」",
                tone: .success
            )
            return ExportedBlueprintPDFArtifact(
                kind: kind,
                title: title,
                figureCode: figureCode,
                data: pdfData,
                fileURL: fileURL
            )
        } catch {
            container.toastCenter.show(
                code: "ERR",
                message: "生成 PDF 报告失败：\(error.localizedDescription)",
                tone: .error
            )
            return nil
        }
    }

    private func refreshCommandCapabilities() async {
        canUndo = await container.commandDispatcher.canUndo
        canRedo = await container.commandDispatcher.canRedo
    }
}
