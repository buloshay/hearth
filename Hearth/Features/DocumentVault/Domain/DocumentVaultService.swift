import CryptoKit
import Foundation

/// 【职责说明】：待写入或替换的文档二进制载荷值对象，隔离文件字节与扩展名/MIME。
/// 【设计模式】：数据传输值对象 (Value Object DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct DocumentBinaryPayload: Hashable, Sendable {
    /// 原始文件字节内容。
    public let data: Data
    /// 文件扩展名（如 `"pdf"`、`"jpg"`、`"png"`）。
    public let fileExtension: String
    /// 可选 MIME 类型提示。
    public let mimeTypeHint: String?
    /// 可选单页注释或说明。
    public let caption: String

    /// 【业务意图】：构造文档二进制写入载荷。
    /// 【边界条件】：校验在 `DocumentVaultService` 统一执行。
    /// 【副作用说明】：无副作用。
    public init(data: Data, fileExtension: String, mimeTypeHint: String? = nil, caption: String = "") {
        self.data = data
        self.fileExtension = fileExtension
        self.mimeTypeHint = mimeTypeHint
        self.caption = caption
    }
}

/// 【职责说明】：家庭文档库核心业务编排契约，覆盖单文件/多页连续采集/手动建档、原件替换、维保与保修双向回写、沙盒分级读取与合并 PDF 导出、孤儿文件清理及到期提醒巡检。
/// 【设计模式】：领域服务契约 (Domain Service Interface)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与接口隔离原则(ISP)。
public protocol IDocumentVaultService: Sendable {
    /// 【业务意图】：归档单文件文档至加密沙盒并建立双向关联。
    /// 【边界条件】：空文件或超限文件抛出 `HearthError.invalidInput`。
    /// 【副作用说明】：写入沙盒文件、SwiftData 索引、回写维保/保修、同步到期提醒并发布事件。
    func archiveDocument(
        draft: DocumentRecordEntity,
        binary: DocumentBinaryPayload
    ) async throws -> DocumentRecordEntity

    /// 【业务意图】：归档新文档（统一支持单文件 PDF/图片、多页连续采集影像分级落盘、以及纯手动元数据建档）。
    /// 【边界条件】：若同时未提供 `binary` 与 `pagePayloads`，视为手动纯元数据建档（`relativeStoragePath == ""`、`pages == []`）。
    /// 【副作用说明】：写入沙盒文件（如有）、写入 SwiftData 索引、同步回写关联、排程到期提醒并发布领域事件。
    func archiveDocument(
        draft: DocumentRecordEntity,
        binary: DocumentBinaryPayload?,
        pagePayloads: [DocumentBinaryPayload]
    ) async throws -> DocumentRecordEntity

    /// 【业务意图】：更新既有文档元信息（支持可选替换原件、重排/删除既有页面、追加新采集页与切换关联对象）。
    /// 【边界条件】：目标文档不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：按需写新文件、更新仓储与关联实体、同步到期通知并发布 `DocumentUpdatedEvent`。
    func updateDocument(
        _ updated: DocumentRecordEntity,
        replacementBinary: DocumentBinaryPayload?
    ) async throws -> DocumentRecordEntity

    /// 【业务意图】：更新既有文档（支持在编辑流程中连续追加多页采集图像）。
    /// 【边界条件】：目标文档不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：追加页原图+缩略图写盘、更新仓储、同步到期提醒并发布 `DocumentUpdatedEvent`。
    func updateDocument(
        _ updated: DocumentRecordEntity,
        replacementBinary: DocumentBinaryPayload?,
        appendedPagePayloads: [DocumentBinaryPayload]
    ) async throws -> DocumentRecordEntity

    /// 【业务意图】：删除指定文档索引，解除维保日志与保修单引用并注销到期通知；可选是否同步清理磁盘物理文件。
    /// 【边界条件】：目标不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除元数据、清理双向关联引用、移除通知并发布 `DocumentDeletedEvent`。
    @discardableResult
    func deleteDocument(id: UUID, purgeBinary: Bool) async throws -> DocumentRecordEntity

    /// 【业务意图】：将先前捕获的文档快照无损恢复入库，并重新回写关联引用与到期通知（供命令撤销/重做使用）。
    /// 【边界条件】：以 `snapshot.id` 幂等保存。
    /// 【副作用说明】：写入元数据与关联回写、恢复提醒并发布 `DocumentArchivedEvent`。
    func restoreDocument(_ snapshot: DocumentRecordEntity) async throws

    /// 【业务意图】：从安全沙盒读取文档原始字节；对于预置 `samples/` 示范记录在尚未落盘时自动生成可预览蓝图样件。
    /// 【边界条件】：多页文档默认返回第一页原图；纯手动建档自动生成蓝图摘要样单 PDF。
    /// 【副作用说明】：只读。
    func loadBinaryData(for document: DocumentRecordEntity) async throws -> Data

    /// 【业务意图】：读取指定分页的原图完整字节。
    /// 【边界条件】：文件缺失时抛出 `HearthError.documentStorageFailure`。
    /// 【副作用说明】：只读磁盘 I/O。
    func loadPageOriginalData(for page: DocumentPageReference, in document: DocumentRecordEntity) async throws -> Data

    /// 【业务意图】：读取指定分页的缩略图字节（自动走 LRU 缓存与缺失重建）。
    /// 【边界条件】：文件缺失时抛出异常。
    /// 【副作用说明】：缓存未命中时读盘或重建缩略图。
    func loadPageThumbnailData(for page: DocumentPageReference, in document: DocumentRecordEntity) async throws -> Data

    /// 【业务意图】：生成带安全清洗文件名的临时分享文件 URL，供 `ShareLink` 导出系统分享面板。
    /// 【边界条件】：仅写入临时目录，不改变原始沙盒路径。
    /// 【副作用说明】：在系统临时目录写入可供系统分享读取的只读副本。
    func prepareShareableFileURL(for document: DocumentRecordEntity) async throws -> URL

    /// 【业务意图】：导出多页影像文档中指定页码的单页图片临时文件 URL。
    /// 【边界条件】：页码越界时回退到单图分享或抛出异常。
    /// 【副作用说明】：写入系统临时分享目录。
    func prepareShareablePageImageURL(for document: DocumentRecordEntity, pageIndex: Int) async throws -> URL

    /// 【业务意图】：将文档的全部影像页合并导出为标准多页 A4 蓝图 PDF（若原件本身为 PDF 则直接导出原 PDF）。
    /// 【边界条件】：多页图与单图均可合成为 PDF；写入临时目录供系统分享与 `PDFKit` 预览。
    /// 【副作用说明】：写入临时 `.pdf` 文件。
    func prepareMergedPDF(for document: DocumentRecordEntity) async throws -> (data: Data, fileURL: URL)

    /// 【业务意图】：统计当前沙盒文档金库分级占用空间。
    /// 【边界条件】：无异常回退。
    /// 【副作用说明】：只读目录扫描。
    func computeStorageStats() async throws -> DocumentStorageStats

    /// 【业务意图】：以当前持久化文档索引引用路径为准，清理沙盒中所有未被引用的孤儿文件。
    /// 【边界条件】：仅删除确不在任何已保存文档路径及分页路径内的文件。
    /// 【副作用说明】：清理孤儿物理文件。
    func cleanupOrphanFiles() async throws -> OrphanCleanupReport

    /// 【业务意图】：全量巡检文档可选到期日，同步本地通知队列并广播临期/过期领域事件。
    /// 【边界条件】：仅对设置了 `expirationDate` 且开启提醒的文档排程通知。
    /// 【副作用说明】：更新本地通知队列并发布 `DocumentExpiringSoonDetectedEvent` / `DocumentExpiredDetectedEvent`。
    func inspectExpiringDocumentsAndSyncReminders() async throws -> (expiringCount: Int, expiredCount: Int)
}

/// 【职责说明】：家庭文档库核心领域服务实现，协调沙盒二进制仓库、SwiftData 元数据仓储、到期本地通知、多页采集落盘与维保日志/保修档案回写闭环。
/// 【设计模式】：门面/领域服务模式 (Facade / Domain Service) + 依赖注入消费端。
/// 【设计原则】：遵循单一职责原则(SRP)、依赖倒置原则(DIP)与迪米特法则(LoD)。
public final class DocumentVaultService: IDocumentVaultService {
    private let documentRepository: any IDocumentRepository
    private let binaryStore: any IDocumentBinaryStore
    private let maintenanceRepository: any IMaintenanceRepository
    private let warrantyRepository: any IWarrantyRepository
    private let assetRepository: any IAssetRepository
    private let notificationScheduler: any IDocumentNotificationScheduler
    private let eventBus: any IDomainEventBus
    private let clock: any IClock
    private let idGenerator: any IIDGenerator

    /// 【业务意图】：注入文档/维保/保修/资产仓储、沙盒二进制存储、到期通知调度器与领域事件总线构造文档库服务。
    /// 【边界条件】：全部依赖均为 `Sendable` 协议；`notificationScheduler` 缺省回落内存无阻塞实现以兼容旧测试构造。
    /// 【副作用说明】：无立即 I/O。
    public init(
        documentRepository: any IDocumentRepository,
        binaryStore: any IDocumentBinaryStore,
        maintenanceRepository: any IMaintenanceRepository,
        warrantyRepository: any IWarrantyRepository,
        assetRepository: any IAssetRepository,
        notificationScheduler: any IDocumentNotificationScheduler = InMemoryDocumentNotificationScheduler(),
        eventBus: any IDomainEventBus,
        clock: any IClock,
        idGenerator: any IIDGenerator
    ) {
        self.documentRepository = documentRepository
        self.binaryStore = binaryStore
        self.maintenanceRepository = maintenanceRepository
        self.warrantyRepository = warrantyRepository
        self.assetRepository = assetRepository
        self.notificationScheduler = notificationScheduler
        self.eventBus = eventBus
        self.clock = clock
        self.idGenerator = idGenerator
    }

    /// 【业务意图】：归档单文件文档至加密沙盒并建立双向关联。
    /// 【边界条件】：保留向后兼容签名，内部统一委托多模式归档入口。
    /// 【副作用说明】：写入磁盘、数据库、通知与事件广播。
    public func archiveDocument(
        draft: DocumentRecordEntity,
        binary: DocumentBinaryPayload
    ) async throws -> DocumentRecordEntity {
        try await archiveDocument(draft: draft, binary: binary, pagePayloads: [])
    }

    /// 【业务意图】：归档新文档（支持单文件、多页连续采集影像、以及无文件纯手动建档三种模式）。
    /// 【边界条件】：
    /// - 标题、备注、自定义分类、标签与二进制载荷均经过 `DocumentVaultValidator` 校验；
    /// - 若多页落盘过程中数据库保存失败，自动回滚已写入的沙盒文件防孤儿残留。
    /// 【副作用说明】：写入沙盒文件、SwiftData 索引、回写关联、排程到期提醒并广播领域事件。
    public func archiveDocument(
        draft: DocumentRecordEntity,
        binary: DocumentBinaryPayload?,
        pagePayloads: [DocumentBinaryPayload] = []
    ) async throws -> DocumentRecordEntity {
        let (cleanTitle, cleanNotes) = try DocumentVaultValidator.validateMetadata(
            title: draft.title,
            notes: draft.notes
        )
        let cleanCustomCategory = try DocumentVaultValidator.validateCustomCategory(draft.customCategory)
        let cleanTags = DocumentVaultValidator.normalizeTags(draft.tags)
        let cleanLeadDays = DocumentVaultValidator.validateReminderLeadDays(draft.reminderLeadDays)
        let now = clock.now()

        var writtenMainPath = ""
        var writtenPages: [DocumentPageReference] = []
        var resolvedMime = "application/x-hearth-metadata"
        var resolvedBytes: Int64 = 0
        var resolvedChecksum: String?

        do {
            if !pagePayloads.isEmpty {
                for (idx, payload) in pagePayloads.enumerated() {
                    let cleanExt = try DocumentVaultValidator.validateBinaryPayload(
                        data: payload.data,
                        fileExtension: payload.fileExtension
                    )
                    let pageRef = try await binaryStore.savePageImage(
                        data: payload.data,
                        fileExtension: cleanExt,
                        sortOrder: idx,
                        caption: payload.caption
                    )
                    writtenPages.append(pageRef)
                    resolvedBytes += pageRef.byteSize
                }
                writtenMainPath = writtenPages.first?.originalRelativePath ?? ""
                resolvedMime = writtenPages.first?.mimeType ?? "image/jpeg"
                if let firstPayload = pagePayloads.first {
                    resolvedChecksum = Self.sha256Hex(for: firstPayload.data)
                }
            } else if let binary {
                let cleanExt = try DocumentVaultValidator.validateBinaryPayload(
                    data: binary.data,
                    fileExtension: binary.fileExtension
                )
                let mime = DocumentVaultValidator.normalizedMIMEType(
                    fileExtension: cleanExt,
                    hintMIME: binary.mimeTypeHint
                )
                if mime.hasPrefix("image/") {
                    let pageRef = try await binaryStore.savePageImage(
                        data: binary.data,
                        fileExtension: cleanExt,
                        sortOrder: 0,
                        caption: binary.caption
                    )
                    writtenPages = [pageRef]
                    writtenMainPath = pageRef.originalRelativePath
                } else {
                    writtenMainPath = try await binaryStore.write(data: binary.data, fileExtension: cleanExt)
                }
                resolvedMime = mime
                resolvedBytes = Int64(binary.data.count)
                resolvedChecksum = Self.sha256Hex(for: binary.data)
            }
        } catch {
            // 任意页写盘失败时清理已落盘页面防止孤儿文件
            for page in writtenPages {
                try? await binaryStore.removePage(page)
            }
            if !writtenMainPath.isEmpty {
                try? await binaryStore.remove(relativePath: writtenMainPath)
            }
            throw error
        }

        let entity = DocumentRecordEntity(
            id: draft.id,
            linkedAssetID: draft.linkedAssetID,
            linkedWarrantyID: draft.linkedWarrantyID,
            title: cleanTitle,
            documentType: draft.documentType,
            relativeStoragePath: writtenMainPath,
            mimeType: resolvedMime,
            fileSizeBytes: resolvedBytes,
            checksumSHA256: resolvedChecksum,
            createdAt: now,
            linkedMaintenanceLogID: draft.linkedMaintenanceLogID,
            notes: cleanNotes,
            archivedDate: draft.archivedDate,
            updatedAt: now,
            customCategory: cleanCustomCategory,
            issueDate: draft.issueDate,
            expirationDate: draft.expirationDate,
            isExpirationReminderEnabled: draft.isExpirationReminderEnabled,
            reminderLeadDays: cleanLeadDays,
            reminderHour: draft.reminderHour,
            reminderMinute: draft.reminderMinute,
            tags: cleanTags,
            pages: writtenPages
        )

        do {
            try await documentRepository.save(entity)
        } catch {
            for page in writtenPages {
                try? await binaryStore.removePage(page)
            }
            if !writtenMainPath.isEmpty {
                try? await binaryStore.remove(relativePath: writtenMainPath)
            }
            throw error
        }

        try await attachReferences(for: entity)
        await syncNotificationAndBroadcastExpirationIfNeeded(for: entity, referenceDate: now)

        await eventBus.publish(
            DocumentArchivedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                documentID: entity.id,
                documentType: entity.documentType,
                title: entity.title,
                linkedAssetID: entity.linkedAssetID,
                linkedWarrantyID: entity.linkedWarrantyID,
                linkedMaintenanceLogID: entity.linkedMaintenanceLogID
            )
        )
        return entity
    }

    /// 【业务意图】：更新文档元信息或替换沙盒原件，并平滑迁移维保日志与保修单关联引用。
    /// 【边界条件】：兼容原 2 参数调用契约，内部委托 3 参数实现。
    /// 【副作用说明】：写入数据库、按需更新文件与通知并广播事件。
    public func updateDocument(
        _ updated: DocumentRecordEntity,
        replacementBinary: DocumentBinaryPayload? = nil
    ) async throws -> DocumentRecordEntity {
        try await updateDocument(
            updated,
            replacementBinary: replacementBinary,
            appendedPagePayloads: []
        )
    }

    /// 【业务意图】：更新文档元信息、页序重排/删页、追加新拍摄页或替换主原件，并同步关联与到期通知。
    /// 【边界条件】：目标记录需存在；保留页与追加页自动重新编号 `0..<count` 并重算总字节大小。
    /// 【副作用说明】：按需写盘、更新仓储、同步到期通知并广播 `DocumentUpdatedEvent`。
    public func updateDocument(
        _ updated: DocumentRecordEntity,
        replacementBinary: DocumentBinaryPayload? = nil,
        appendedPagePayloads: [DocumentBinaryPayload] = []
    ) async throws -> DocumentRecordEntity {
        guard let existing = try await documentRepository.fetch(byID: updated.id) else {
            throw HearthError.recordNotFound(entityName: "Document", id: updated.id)
        }

        let (cleanTitle, cleanNotes) = try DocumentVaultValidator.validateMetadata(
            title: updated.title,
            notes: updated.notes
        )
        let cleanCustomCategory = try DocumentVaultValidator.validateCustomCategory(updated.customCategory)
        let cleanTags = DocumentVaultValidator.normalizeTags(updated.tags)
        let cleanLeadDays = DocumentVaultValidator.validateReminderLeadDays(updated.reminderLeadDays)

        var newPath = updated.relativeStoragePath
        var newMime = updated.mimeType
        var newSize = updated.fileSizeBytes
        var newChecksum = updated.checksumSHA256
        var newPages = updated.pages
        var didReplaceBinary = false

        if let replacementBinary {
            let cleanExt = try DocumentVaultValidator.validateBinaryPayload(
                data: replacementBinary.data,
                fileExtension: replacementBinary.fileExtension
            )
            let mime = DocumentVaultValidator.normalizedMIMEType(
                fileExtension: cleanExt,
                hintMIME: replacementBinary.mimeTypeHint
            )
            if mime.hasPrefix("image/") {
                let pageRef = try await binaryStore.savePageImage(
                    data: replacementBinary.data,
                    fileExtension: cleanExt,
                    sortOrder: 0,
                    caption: replacementBinary.caption
                )
                newPages = [pageRef]
                newPath = pageRef.originalRelativePath
            } else {
                newPages = []
                newPath = try await binaryStore.write(data: replacementBinary.data, fileExtension: cleanExt)
            }
            newMime = mime
            newSize = Int64(replacementBinary.data.count)
            newChecksum = Self.sha256Hex(for: replacementBinary.data)
            didReplaceBinary = true
        } else if !appendedPagePayloads.isEmpty {
            var freshlyWritten: [DocumentPageReference] = []
            do {
                let startOrder = newPages.count
                for (offset, payload) in appendedPagePayloads.enumerated() {
                    let cleanExt = try DocumentVaultValidator.validateBinaryPayload(
                        data: payload.data,
                        fileExtension: payload.fileExtension
                    )
                    let pageRef = try await binaryStore.savePageImage(
                        data: payload.data,
                        fileExtension: cleanExt,
                        sortOrder: startOrder + offset,
                        caption: payload.caption
                    )
                    freshlyWritten.append(pageRef)
                }
            } catch {
                for page in freshlyWritten {
                    try? await binaryStore.removePage(page)
                }
                throw error
            }
            newPages.append(contentsOf: freshlyWritten)
            didReplaceBinary = true
        }

        // 若采用多页模式（包括重排/删页/追加），重排 sortOrder 并同步主路径与总字节
        if !newPages.isEmpty {
            newPages = newPages.enumerated().map { idx, page in
                var p = page
                p.sortOrder = idx
                return p
            }
            newPath = newPages[0].originalRelativePath
            newMime = newPages[0].mimeType
            newSize = newPages.reduce(Int64(0)) { $0 + $1.byteSize }
        } else if replacementBinary == nil
                    && existing.pages.isEmpty == false
                    && updated.relativeStoragePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            // 用户清空了全部图片页，退化为纯手动元数据档案
            newPath = ""
            newMime = "application/x-hearth-metadata"
            newSize = 0
            newChecksum = nil
        }

        let now = clock.now()
        let entity = DocumentRecordEntity(
            id: existing.id,
            linkedAssetID: updated.linkedAssetID,
            linkedWarrantyID: updated.linkedWarrantyID,
            title: cleanTitle,
            documentType: updated.documentType,
            relativeStoragePath: newPath,
            mimeType: newMime,
            fileSizeBytes: newSize,
            checksumSHA256: newChecksum,
            createdAt: existing.createdAt,
            linkedMaintenanceLogID: updated.linkedMaintenanceLogID,
            notes: cleanNotes,
            archivedDate: updated.archivedDate,
            updatedAt: now,
            customCategory: cleanCustomCategory,
            issueDate: updated.issueDate,
            expirationDate: updated.expirationDate,
            isExpirationReminderEnabled: updated.isExpirationReminderEnabled,
            reminderLeadDays: cleanLeadDays,
            reminderHour: updated.reminderHour,
            reminderMinute: updated.reminderMinute,
            tags: cleanTags,
            pages: newPages
        )

        try await documentRepository.save(entity)

        if existing.linkedMaintenanceLogID != entity.linkedMaintenanceLogID {
            if let oldLogID = existing.linkedMaintenanceLogID {
                try? await detachFromMaintenanceLog(documentID: entity.id, logID: oldLogID)
            }
            if let newLogID = entity.linkedMaintenanceLogID {
                try await attachToMaintenanceLog(documentID: entity.id, logID: newLogID)
            }
        }

        if existing.linkedWarrantyID != entity.linkedWarrantyID {
            if let oldWarrantyID = existing.linkedWarrantyID {
                try? await detachFromWarranty(documentID: entity.id, warrantyID: oldWarrantyID)
            }
            if let newWarrantyID = entity.linkedWarrantyID {
                try await attachToWarranty(documentID: entity.id, warrantyID: newWarrantyID)
            }
        }

        await syncNotificationAndBroadcastExpirationIfNeeded(for: entity, referenceDate: now)

        await eventBus.publish(
            DocumentUpdatedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                documentID: entity.id,
                documentType: entity.documentType,
                title: entity.title,
                didReplaceBinary: didReplaceBinary
            )
        )
        return entity
    }

    /// 【业务意图】：删除文档并解除所有维保日志与保修单引用、注销到期提醒；可控制是否立即物理删盘。
    /// 【边界条件】：文档不存在抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除元数据、清除双向关联、移除通知、按需删文件并发布 `DocumentDeletedEvent`。
    @discardableResult
    public func deleteDocument(id: UUID, purgeBinary: Bool) async throws -> DocumentRecordEntity {
        guard let existing = try await documentRepository.fetch(byID: id) else {
            throw HearthError.recordNotFound(entityName: "Document", id: id)
        }

        try await detachReferences(for: existing)
        try await documentRepository.delete(id: id)
        await notificationScheduler.removeReminders(forDocumentID: id)

        if purgeBinary {
            for page in existing.pages {
                try? await binaryStore.removePage(page)
            }
            if !existing.relativeStoragePath.isEmpty,
               !existing.relativeStoragePath.hasPrefix("samples/") {
                try? await binaryStore.remove(relativePath: existing.relativeStoragePath)
            }
        }

        await eventBus.publish(
            DocumentDeletedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: clock.now(),
                documentID: existing.id,
                title: existing.title,
                linkedAssetID: existing.linkedAssetID,
                linkedMaintenanceLogID: existing.linkedMaintenanceLogID
            )
        )
        return existing
    }

    /// 【业务意图】：依据历史快照无损还原文档记录、维保/保修回写关联与到期提醒。
    /// 【边界条件】：需保证关联目标记录仍存在；若已不在则安全跳过对应回写。
    /// 【副作用说明】：写入文档仓储并重新回写关联字段与提醒，广播 `DocumentArchivedEvent`。
    public func restoreDocument(_ snapshot: DocumentRecordEntity) async throws {
        try await documentRepository.save(snapshot)
        try? await attachReferences(for: snapshot)
        await syncNotificationAndBroadcastExpirationIfNeeded(for: snapshot, referenceDate: clock.now())
        await eventBus.publish(
            DocumentArchivedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: clock.now(),
                documentID: snapshot.id,
                documentType: snapshot.documentType,
                title: snapshot.title,
                linkedAssetID: snapshot.linkedAssetID,
                linkedWarrantyID: snapshot.linkedWarrantyID,
                linkedMaintenanceLogID: snapshot.linkedMaintenanceLogID
            )
        )
    }

    /// 【业务意图】：读取沙盒内的文档二进制字节流；支持多页默认首页、示范样单自动合成以及纯手动建档蓝图生成。
    /// 【边界条件】：非示范文件确实不存在时向上抛出 `HearthError.documentStorageFailure`。
    /// 【副作用说明】：只读操作。
    public func loadBinaryData(for document: DocumentRecordEntity) async throws -> Data {
        if let firstPage = document.orderedPages.first {
            return try await binaryStore.read(relativePath: firstPage.originalRelativePath)
        }
        if document.isManualMetadataOnly {
            let assetName = await resolveAssetName(for: document.linkedAssetID)
            return BlueprintDocumentSampleGenerator.generateBlueprintVoucherPDF(
                title: document.title,
                kindLabel: document.effectiveCategoryName,
                assetName: assetName,
                figureCode: "MANUAL-\(document.documentType.shortCode)",
                archivedDate: document.issueDate,
                notes: document.notes,
                extraLines: [
                    "归档模式：纯元数据手动建档",
                    document.tags.isEmpty ? "标签：无" : "标签：\(document.tags.joined(separator: " / "))"
                ]
            )
        }
        if !document.relativeStoragePath.hasPrefix("samples/") {
            return try await binaryStore.read(relativePath: document.relativeStoragePath)
        }
        if let existing = try? await binaryStore.read(relativePath: document.relativeStoragePath) {
            return existing
        }
        let assetName = await resolveAssetName(for: document.linkedAssetID)
        return BlueprintDocumentSampleGenerator.generateSampleBinary(
            for: document,
            assetName: assetName
        )
    }

    /// 【业务意图】：读取指定分页的原图完整字节。
    /// 【边界条件】：文件路径缺失时抛出 `HearthError.documentStorageFailure`。
    /// 【副作用说明】：只读沙盒 I/O。
    public func loadPageOriginalData(for page: DocumentPageReference, in document: DocumentRecordEntity) async throws -> Data {
        if page.originalRelativePath.hasPrefix("samples/") {
            return try await loadBinaryData(for: document)
        }
        return try await binaryStore.read(relativePath: page.originalRelativePath)
    }

    /// 【业务意图】：读取指定分页的缩略图字节。
    /// 【边界条件】：自动命中 LRU 缓存或按需从原图重建。
    /// 【副作用说明】：缓存未命中时读盘或重建写盘。
    public func loadPageThumbnailData(for page: DocumentPageReference, in document: DocumentRecordEntity) async throws -> Data {
        if page.thumbnailRelativePath.hasPrefix("samples/") {
            return try await loadBinaryData(for: document)
        }
        return try await binaryStore.loadThumbnail(for: page)
    }

    /// 【业务意图】：导出包含可读文件名与正确后缀的临时文件 URL，用于 iOS 原生分享面板。
    /// 【边界条件】：清理文件名中的非法斜杠字符，空文件名回退 `"HearthDocument"`。
    /// 【副作用说明】：在系统临时目录写入副本文件。
    public func prepareShareableFileURL(for document: DocumentRecordEntity) async throws -> URL {
        let data = try await loadBinaryData(for: document)
        let ext = document.isManualMetadataOnly ? "pdf" : document.fileExtensionHint
        return try writeShareTemporaryFile(
            data: data,
            baseTitle: document.title,
            suffix: String(document.id.uuidString.prefix(6)),
            fileExtension: ext
        )
    }

    /// 【业务意图】：导出多页影像中的单页图片至系统临时目录用于单页分享。
    /// 【边界条件】：若页码越界则安全钳位；非多页图片回退 `prepareShareableFileURL`。
    /// 【副作用说明】：写入临时分享目录。
    public func prepareShareablePageImageURL(for document: DocumentRecordEntity, pageIndex: Int) async throws -> URL {
        let pages = document.orderedPages
        guard !pages.isEmpty else {
            return try await prepareShareableFileURL(for: document)
        }
        let safeIndex = min(max(0, pageIndex), pages.count - 1)
        let targetPage = pages[safeIndex]
        let data = try await loadPageOriginalData(for: targetPage, in: document)
        let ext = (targetPage.originalRelativePath as NSString).pathExtension.lowercased()
        return try writeShareTemporaryFile(
            data: data,
            baseTitle: "\(document.title)-P\(safeIndex + 1)",
            suffix: String(targetPage.id.uuidString.prefix(6)),
            fileExtension: ext.isEmpty ? "jpg" : ext
        )
    }

    /// 【业务意图】：将多页影像合成为标准多页 PDF 并落盘临时目录（若文档自身已为 PDF 原件则直接导出）。
    /// 【边界条件】：支持单图、多图及手动元数据文档合成合法 PDF。
    /// 【副作用说明】：写入临时 `.pdf` 文件。
    public func prepareMergedPDF(for document: DocumentRecordEntity) async throws -> (data: Data, fileURL: URL) {
        let pdfData: Data
        if document.isPDF || document.isManualMetadataOnly {
            pdfData = try await loadBinaryData(for: document)
        } else if !document.orderedPages.isEmpty {
            var pageBytes: [Data] = []
            for page in document.orderedPages {
                if let bytes = try? await loadPageOriginalData(for: page, in: document) {
                    pageBytes.append(bytes)
                }
            }
            pdfData = BlueprintDocumentSampleGenerator.mergeImagesToPDF(
                title: document.title,
                pageImageDataList: pageBytes
            )
        } else {
            let singleImageData = try await loadBinaryData(for: document)
            pdfData = BlueprintDocumentSampleGenerator.mergeImagesToPDF(
                title: document.title,
                pageImageDataList: [singleImageData]
            )
        }

        let fileURL = try writeShareTemporaryFile(
            data: pdfData,
            baseTitle: "\(document.title)-合并PDF",
            suffix: String(document.id.uuidString.prefix(6)),
            fileExtension: "pdf"
        )
        return (pdfData, fileURL)
    }

    /// 【业务意图】：统计沙盒文档金库分级存储空间。
    /// 【边界条件】：委托 `IDocumentBinaryStore.computeStorageStats()`。
    /// 【副作用说明】：只读目录扫描。
    public func computeStorageStats() async throws -> DocumentStorageStats {
        try await binaryStore.computeStorageStats()
    }

    /// 【业务意图】：收集全库现存文档引用的所有沙盒相对路径，清理未被任何记录引用的孤儿文件。
    /// 【边界条件】：先从数据库拉取权威文档列表再调用 `purgeOrphanFiles`。
    /// 【副作用说明】：删除孤儿磁盘文件并回收容量。
    public func cleanupOrphanFiles() async throws -> OrphanCleanupReport {
        let allDocs = try await documentRepository.fetchAll()
        var referenced = Set<String>()
        for doc in allDocs {
            referenced.formUnion(doc.allReferencedRelativePaths)
        }
        return try await binaryStore.purgeOrphanFiles(referencedRelativePaths: referenced)
    }

    /// 【业务意图】：全量巡检带到期日的文档，同步本地通知队列并广播临期/过期领域事件。
    /// 【边界条件】：仅同步已开启提醒且带 `expirationDate` 的文档；已过期文档不重复排程未来通知。
    /// 【副作用说明】：更新本地通知队列并广播 `DocumentExpiringSoonDetectedEvent` / `DocumentExpiredDetectedEvent`。
    public func inspectExpiringDocumentsAndSyncReminders() async throws -> (expiringCount: Int, expiredCount: Int) {
        let now = clock.now()
        let documents = try await documentRepository.fetchAll()
        let assets = try await assetRepository.fetchAll()
        let assetNamesByID = Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0.name) })

        await notificationScheduler.syncAllReminders(for: documents, assetNamesByID: assetNamesByID)

        var expiringCount = 0
        var expiredCount = 0
        for doc in documents {
            switch doc.expirationStatus(asOf: now) {
            case .expiringSoon(let days):
                expiringCount += 1
                if let expDate = doc.expirationDate {
                    await eventBus.publish(
                        DocumentExpiringSoonDetectedEvent(
                            eventID: idGenerator.nextID(),
                            occurredAt: now,
                            documentID: doc.id,
                            title: doc.title,
                            documentType: doc.documentType,
                            expirationDate: expDate,
                            remainingDays: days,
                            linkedAssetID: doc.linkedAssetID
                        )
                    )
                }
            case .expired(let overdue):
                expiredCount += 1
                if let expDate = doc.expirationDate {
                    await eventBus.publish(
                        DocumentExpiredDetectedEvent(
                            eventID: idGenerator.nextID(),
                            occurredAt: now,
                            documentID: doc.id,
                            title: doc.title,
                            documentType: doc.documentType,
                            expirationDate: expDate,
                            expiredDays: overdue,
                            linkedAssetID: doc.linkedAssetID
                        )
                    )
                }
            case .none, .valid:
                break
            }
        }
        return (expiringCount, expiredCount)
    }

    // MARK: - 内部辅助与双向关联回写闭环（维保日志 & 保修档案）

    private func resolveAssetName(for assetID: UUID?) async -> String {
        guard let assetID,
              let asset = try? await assetRepository.fetch(byID: assetID) else {
            return ""
        }
        return asset.name
    }

    private func writeShareTemporaryFile(
        data: Data,
        baseTitle: String,
        suffix: String,
        fileExtension: String
    ) throws -> URL {
        let sanitizedTitle = baseTitle
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let baseName = sanitizedTitle.isEmpty ? "HearthDocument" : sanitizedTitle
        let exportDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("HearthDocumentShare", isDirectory: true)
        try FileManager.default.createDirectory(at: exportDir, withIntermediateDirectories: true)
        let fileURL = exportDir.appendingPathComponent("\(baseName)-\(suffix).\(fileExtension)")
        try data.write(to: fileURL, options: [.atomic])
        return fileURL
    }

    private func syncNotificationAndBroadcastExpirationIfNeeded(
        for document: DocumentRecordEntity,
        referenceDate: Date
    ) async {
        let assetName = await resolveAssetName(for: document.linkedAssetID)
        await notificationScheduler.syncReminder(
            for: document,
            assetName: assetName.isEmpty ? nil : assetName
        )
        switch document.expirationStatus(asOf: referenceDate) {
        case .expiringSoon(let days):
            if let expDate = document.expirationDate {
                await eventBus.publish(
                    DocumentExpiringSoonDetectedEvent(
                        eventID: idGenerator.nextID(),
                        occurredAt: referenceDate,
                        documentID: document.id,
                        title: document.title,
                        documentType: document.documentType,
                        expirationDate: expDate,
                        remainingDays: days,
                        linkedAssetID: document.linkedAssetID
                    )
                )
            }
        case .expired(let overdue):
            if let expDate = document.expirationDate {
                await eventBus.publish(
                    DocumentExpiredDetectedEvent(
                        eventID: idGenerator.nextID(),
                        occurredAt: referenceDate,
                        documentID: document.id,
                        title: document.title,
                        documentType: document.documentType,
                        expirationDate: expDate,
                        expiredDays: overdue,
                        linkedAssetID: document.linkedAssetID
                    )
                )
            }
        case .none, .valid:
            break
        }
    }

    private func attachReferences(for document: DocumentRecordEntity) async throws {
        if let logID = document.linkedMaintenanceLogID {
            try await attachToMaintenanceLog(documentID: document.id, logID: logID)
        }
        if let warrantyID = document.linkedWarrantyID {
            try await attachToWarranty(documentID: document.id, warrantyID: warrantyID)
        }
    }

    private func detachReferences(for document: DocumentRecordEntity) async throws {
        if let logID = document.linkedMaintenanceLogID {
            try? await detachFromMaintenanceLog(documentID: document.id, logID: logID)
        }
        if let warrantyID = document.linkedWarrantyID {
            try? await detachFromWarranty(documentID: document.id, warrantyID: warrantyID)
        }
    }

    /// 将文档 ID 幂等追加至目标维保执行日志的 `attachmentDocumentIDs` 并持久化。
    private func attachToMaintenanceLog(documentID: UUID, logID: UUID) async throws {
        let allLogs = try await maintenanceRepository.fetchAllLogs()
        guard var targetLog = allLogs.first(where: { $0.id == logID }) else { return }
        if !targetLog.attachmentDocumentIDs.contains(documentID) {
            targetLog.attachmentDocumentIDs.append(documentID)
            try await maintenanceRepository.saveLog(targetLog)
        }
    }

    /// 从目标维保执行日志的 `attachmentDocumentIDs` 移除文档 ID 并持久化。
    private func detachFromMaintenanceLog(documentID: UUID, logID: UUID) async throws {
        let allLogs = try await maintenanceRepository.fetchAllLogs()
        guard var targetLog = allLogs.first(where: { $0.id == logID }) else { return }
        let beforeCount = targetLog.attachmentDocumentIDs.count
        targetLog.attachmentDocumentIDs.removeAll { $0 == documentID }
        if targetLog.attachmentDocumentIDs.count != beforeCount {
            try await maintenanceRepository.saveLog(targetLog)
        }
    }

    /// 将文档 ID 幂等追加至目标保修档案的 `linkedDocumentIDs` 并持久化。
    private func attachToWarranty(documentID: UUID, warrantyID: UUID) async throws {
        guard var warranty = try await warrantyRepository.fetch(byID: warrantyID) else { return }
        if !warranty.linkedDocumentIDs.contains(documentID) {
            warranty.linkedDocumentIDs.append(documentID)
            try await warrantyRepository.save(warranty)
        }
    }

    /// 从目标保修档案的 `linkedDocumentIDs` 移除文档 ID 并持久化。
    private func detachFromWarranty(documentID: UUID, warrantyID: UUID) async throws {
        guard var warranty = try await warrantyRepository.fetch(byID: warrantyID) else { return }
        let beforeCount = warranty.linkedDocumentIDs.count
        warranty.linkedDocumentIDs.removeAll { $0 == documentID }
        if warranty.linkedDocumentIDs.count != beforeCount {
            try await warrantyRepository.save(warranty)
        }
    }

    /// 使用 CryptoKit 计算标准小写十六进制 SHA-256 摘要。
    public static func sha256Hex(for data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
