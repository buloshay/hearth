import Foundation
import Observation
import PDFKit
import UniformTypeIdentifiers

/// 【职责说明】：资产清单与保险估值导出工作室主视图模型，统一协调实时口径预览、分阶段进度生成、快照同步定格与 PDF/CSV 双格式落盘分享。
/// 【设计模式】：MVVM 视图模型 + 状态机协调端 + 外观消费端。
/// 【设计原则】：遵循单一职责原则(SRP)、依赖倒置原则(DIP)与迪米特法则(LoD)，可复用于「02 资产」与「04 文档金库」双入口。
@MainActor
@Observable
public final class ValuationExportStudioViewModel {
    /// 全局依赖容器。
    public let container: AppDependencyContainer
    /// 当前选定的导出报告类型（清单 PDF / 清单 CSV / 保险估值 PDF）。
    public var selectedKind: ValuationExportReportKind {
        didSet {
            if case .completed = phase {
                phase = .idle
            }
        }
    }
    /// 导出选项配置。
    public var options: ValuationExportOptions
    /// 生成报告时是否顺便定格一条历史估值快照。
    public var alsoCaptureSnapshot: Bool = false
    /// 是否正在加载基础数据。
    public private(set) var isLoadingData: Bool = true
    /// 当前分阶段导出状态机。
    public private(set) var phase: ValuationExportPhase = .idle
    /// 最近生成的导出成品。
    public private(set) var lastArtifact: ExportedValuationArtifact?

    private var rooms: [RoomEntity] = []
    private var assets: [AssetEntity] = []
    private var maintenanceTasks: [MaintenanceTaskEntity] = []
    private var maintenanceLogs: [MaintenanceLogEntity] = []
    private var warranties: [WarrantyRecordEntity] = []
    private var documents: [DocumentRecordEntity] = []

    /// 【业务意图】：注入依赖容器与预设导出报告类型初始化导出向导视图模型。
    /// 【边界条件】：默认选用 `.insuranceValuationReport` 或调用方传入预设。
    /// 【副作用说明】：无立即 I/O 副作用，由 `.task` 触发 `reloadPreview()`。
    public init(
        container: AppDependencyContainer,
        initialKind: ValuationExportReportKind = .insuranceValuationReport,
        initialOptions: ValuationExportOptions = ValuationExportOptions()
    ) {
        self.container = container
        self.selectedKind = initialKind
        self.options = initialOptions
    }

    /// 实时全屋多口径估值预览报告（随 `options` 变动即时重算）。
    public var previewReport: HouseholdInsuranceValuationReport {
        container.householdValuationEngine.buildReport(
            rooms: rooms,
            assets: assets,
            maintenanceTasks: maintenanceTasks,
            maintenanceLogs: maintenanceLogs,
            warranties: warranties,
            documents: documents,
            includeArchived: options.includeArchived,
            baseCurrencyCode: options.baseCurrencyCode,
            insuranceTier: options.insuranceTier,
            asOf: container.clock.now()
        )
    }

    /// 已归档文档总份数。
    public var documentsCount: Int {
        documents.count
    }

    /// 导出工作室支持的常用结算币种列表。
    public var availableCurrencies: [CurrencyRateTableEntry] {
        container.currencyNormalizationStrategy.supportedEntries
    }

    /// 【业务意图】：从 6 大领域仓储并行拉取最新数据以支撑实时预览与生成。
    /// 【边界条件】：异常时进入 `.failed` 并展示 Toast。
    /// 【副作用说明】：只读数据库查询。
    public func reloadPreview() async {
        isLoadingData = true
        do {
            async let r = container.roomRepository.fetchAll()
            async let a = container.assetRepository.fetchAll()
            async let t = container.maintenanceRepository.fetchAllTasks()
            async let l = container.maintenanceRepository.fetchAllLogs()
            async let w = container.warrantyRepository.fetchAll()
            async let d = container.documentRepository.fetchAll()

            let (fetchedR, fetchedA, fetchedT, fetchedL, fetchedW, fetchedD) = try await (r, a, t, l, w, d)
            rooms = fetchedR
            assets = fetchedA
            maintenanceTasks = fetchedT
            maintenanceLogs = fetchedL
            warranties = fetchedW
            documents = fetchedD
            isLoadingData = false
        } catch {
            isLoadingData = false
            phase = .failed(error.localizedDescription)
            container.toastCenter.show(code: "ERR", message: "读取估值数据失败：\(error.localizedDescription)", tone: .error)
        }
    }

    /// 【业务意图】：按「准备数据 → 多口径计算 → 蓝图排版/CSV序列化 → 写入临时文件与广播事件」分阶段生成导出成品。
    /// 【边界条件】：运行期间防重入；若 `alsoCaptureSnapshot == true` 则通过命令调度器定格一条快照。
    /// 【副作用说明】：写入临时导出文件、发布 `ValuationReportExportedEvent`，可选写入估值快照。
    @discardableResult
    public func generateSelectedArtifact() async -> ExportedValuationArtifact? {
        guard !phase.isRunning else { return lastArtifact }

        do {
            phase = .preparingData(progress: 0.25, statusText: "正在汇总空间台账、维保记录与凭证索引...")
            await Task.yield()

            async let r = container.roomRepository.fetchAll()
            async let a = container.assetRepository.fetchAll()
            async let t = container.maintenanceRepository.fetchAllTasks()
            async let l = container.maintenanceRepository.fetchAllLogs()
            async let w = container.warrantyRepository.fetchAll()
            async let d = container.documentRepository.fetchAll()
            let (fetchedR, fetchedA, fetchedT, fetchedL, fetchedW, fetchedD) = try await (r, a, t, l, w, d)
            rooms = fetchedR
            assets = fetchedA
            maintenanceTasks = fetchedT
            maintenanceLogs = fetchedL
            warranties = fetchedW
            documents = fetchedD

            phase = .calculatingValuation(progress: 0.58, statusText: "正在核算取得成本、残值折旧与重置保额...")
            await Task.yield()

            let now = container.clock.now()
            let report = container.householdValuationEngine.buildReport(
                rooms: rooms,
                assets: assets,
                maintenanceTasks: maintenanceTasks,
                maintenanceLogs: maintenanceLogs,
                warranties: warranties,
                documents: documents,
                includeArchived: options.includeArchived,
                baseCurrencyCode: options.baseCurrencyCode,
                insuranceTier: options.insuranceTier,
                asOf: now
            )

            phase = .renderingDocument(
                progress: 0.86,
                statusText: selectedKind.fileFormat == .csv
                    ? "正在生成带 UTF-8 BOM 的资产清单 CSV 表格..."
                    : "正在渲染工业蓝图 A4 矢量 PDF 文档..."
            )
            await Task.yield()

            let artifact = try buildAndPersistArtifact(for: selectedKind, report: report, now: now)

            if alsoCaptureSnapshot {
                let cmd = CaptureValuationSnapshotCommand(
                    includeArchived: options.includeArchived,
                    baseCurrencyCode: options.baseCurrencyCode,
                    insuranceTier: options.insuranceTier,
                    note: "导出「\(selectedKind.displayName)」自动定格",
                    service: container.valuationSnapshotService
                )
                try? await container.commandDispatcher.dispatch(cmd)
                container.experienceState.markDataChanged()
            }

            await container.eventBus.publish(
                ValuationReportExportedEvent(
                    eventID: container.idGenerator.nextID(),
                    occurredAt: now,
                    reportKind: selectedKind,
                    assetCount: report.includedAssetCount,
                    totalResidual: report.totalResidualValue,
                    totalTCO: report.totalTCO,
                    fileFormat: artifact.format,
                    totalReplacementCost: report.totalReplacementCost,
                    recommendedInsuredTotal: report.recommendedInsuredTotal,
                    fileSizeBytes: Int64(artifact.data.count)
                )
            )

            lastArtifact = artifact
            phase = .completed(artifact)
            container.toastCenter.show(
                code: artifact.format == .csv ? "CSV" : "PDF",
                message: "已生成「\(artifact.title)」",
                tone: .success
            )
            return artifact
        } catch {
            phase = .failed(error.localizedDescription)
            container.toastCenter.show(code: "ERR", message: "导出失败：\(error.localizedDescription)", tone: .error)
            return nil
        }
    }

    /// 【业务意图】：将已完成导出重置回配置预览态以便修改口径重新生成。
    /// 【边界条件】：无。
    /// 【副作用说明】：重置 `phase = .idle`。
    public func resetToConfiguration() {
        phase = .idle
    }

    /// 【业务意图】：构造适配 SwiftUI `.fileExporter` 的文档与内容类型。
    /// 【边界条件】：仅在 `lastArtifact` 或传入 `artifact` 存在时调用。
    /// 【副作用说明】：纯内存包装。
    public func makeFileExportPayload(for artifact: ExportedValuationArtifact) -> (document: BlueprintExportFileDocument, contentType: UTType) {
        let type: UTType = artifact.format == .csv ? .commaSeparatedText : .pdf
        return (BlueprintExportFileDocument(data: artifact.data), type)
    }

    // MARK: - 内部渲染与写盘辅助

    private func buildAndPersistArtifact(
        for kind: ValuationExportReportKind,
        report: HouseholdInsuranceValuationReport,
        now: Date
    ) throws -> ExportedValuationArtifact {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyyMMdd"
        let dateStamp = formatter.string(from: now)

        switch kind {
        case .assetInventoryCSV:
            let csvData = AssetInventoryCSVExporter.generateCSVData(report: report, options: options)
            let url = try AssetInventoryCSVExporter.writeTemporaryCSV(
                data: csvData,
                fileNamePrefix: "Hearth-家庭资产清单"
            )
            return ExportedValuationArtifact(
                kind: kind,
                format: .csv,
                title: "家庭资产明细清单 (CSV)",
                figureCode: "INV-CSV // \(report.reportCode)",
                suggestedFileName: "Hearth-家庭资产清单-\(dateStamp).csv",
                data: csvData,
                fileURL: url,
                rowCount: report.assetItems.count,
                pageCount: nil,
                generatedAt: now
            )

        case .assetInventory:
            let pdfData = BlueprintReportExporter.generateAssetInventoryPDF(
                report: report,
                documentsCount: documents.count,
                options: options
            )
            let url = try BlueprintReportExporter.writeTemporaryPDF(
                data: pdfData,
                fileNamePrefix: "Hearth-家庭资产清单"
            )
            let pages = PDFDocument(data: pdfData)?.pageCount ?? 1
            return ExportedValuationArtifact(
                kind: kind,
                format: .pdf,
                title: "家庭资产清册与估值清单 (PDF)",
                figureCode: "INV-LIST // \(report.reportCode)",
                suggestedFileName: "Hearth-家庭资产清单-\(dateStamp).pdf",
                data: pdfData,
                fileURL: url,
                rowCount: report.assetItems.count,
                pageCount: pages,
                generatedAt: now
            )

        case .insuranceValuationReport:
            let pdfData = BlueprintReportExporter.generateInsuranceValuationReportPDF(
                report: report,
                documents: documents,
                options: options
            )
            let url = try BlueprintReportExporter.writeTemporaryPDF(
                data: pdfData,
                fileNamePrefix: "Hearth-保险估值报告"
            )
            let pages = PDFDocument(data: pdfData)?.pageCount ?? 1
            return ExportedValuationArtifact(
                kind: kind,
                format: .pdf,
                title: "家庭财产保险估值报告 (PDF)",
                figureCode: "INS-VAL // \(report.reportCode)",
                suggestedFileName: "Hearth-保险估值报告-\(dateStamp).pdf",
                data: pdfData,
                fileURL: url,
                rowCount: report.assetItems.count,
                pageCount: pages,
                generatedAt: now
            )

        case .insuranceTCO:
            let pdfData = BlueprintReportExporter.generateInsuranceTCOReportPDF(report: report)
            let url = try BlueprintReportExporter.writeTemporaryPDF(
                data: pdfData,
                fileNamePrefix: "Hearth-保险估值TCO报告"
            )
            let pages = PDFDocument(data: pdfData)?.pageCount ?? 1
            return ExportedValuationArtifact(
                kind: kind,
                format: .pdf,
                title: "家庭保险估值与 TCO 报告 (PDF)",
                figureCode: "INS-TCO // \(report.reportCode)",
                suggestedFileName: "Hearth-保险估值TCO报告-\(dateStamp).pdf",
                data: pdfData,
                fileURL: url,
                rowCount: report.assetItems.count,
                pageCount: pages,
                generatedAt: now
            )
        }
    }
}
