import Foundation
import PDFKit
import XCTest
@testable import Hearth

/// 【职责说明】：第 6 步「家庭文档库 + 估值接口边界」全量单元测试套件，覆盖沙盒原图/缩略图分级存储与 LRU 缓存、容量统计与孤儿文件清理、多页采集重排删页与手动建档、单页图片分享与多页合并 PDF、维保日志与保修双向回写及 Undo/Redo、全文检索/标签/资产/临期筛选与时间线分组、到期本地通知与深链路由、多感官观察者以及 `IHouseholdValuationEngine` 契约验证。
/// 【设计模式】：契约与行为验证测试套件 (Unit & Integration Verification Suite)。
/// 【设计原则】：遵循单一职责原则(SRP)与隔离可重复测试原则（全内存 SwiftData 与独立临时沙盒目录运行）。
final class DocumentVaultAndValuationTests: XCTestCase {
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

    // MARK: - 1. 文档输入校验、标签规范化与自定义分类

    /// 【业务意图】：验证 `DocumentVaultValidator` 对空标题、超长标题/备注/自定义分类、空字节流及标签规范化的校验与清洗能力。
    /// 【边界条件】：覆盖正常与异常边界值（120 字标题、500 字备注、24 字分类与最多 12 个去重标签）。
    /// 【副作用说明】：纯计算校验，无外部副作用。
    func testValidatorRejectsInvalidInputsAndNormalizesTagsAndCategory() throws {
        XCTAssertThrowsError(try DocumentVaultValidator.validateMetadata(title: "   ", notes: "")) { error in
            guard let hearthError = error as? HearthError else {
                return XCTFail("预期 HearthError，实际为 \(error)")
            }
            XCTAssertEqual(hearthError, HearthError.invalidInput(field: "文档标题", reason: "标题不能为空。"))
        }

        let longTitle = String(repeating: "测", count: 121)
        XCTAssertThrowsError(try DocumentVaultValidator.validateMetadata(title: longTitle, notes: ""))

        let longNotes = String(repeating: "备", count: 501)
        XCTAssertThrowsError(try DocumentVaultValidator.validateMetadata(title: "有效标题", notes: longNotes))

        let longCategory = String(repeating: "类", count: 25)
        XCTAssertThrowsError(try DocumentVaultValidator.validateCustomCategory(longCategory))
        XCTAssertEqual(try DocumentVaultValidator.validateCustomCategory("  隐蔽工程图纸  "), "隐蔽工程图纸")

        let normalizedTags = DocumentVaultValidator.normalizeTags([
            " 发票 ", "电子发票", "发票", "", "  ", "保修", "INVOICE", "invoice"
        ])
        XCTAssertEqual(normalizedTags, ["发票", "电子发票", "保修", "INVOICE"])
        XCTAssertEqual(DocumentVaultValidator.validateReminderLeadDays(-10), 0)
        XCTAssertEqual(DocumentVaultValidator.validateReminderLeadDays(300), 180)

        XCTAssertThrowsError(try DocumentVaultValidator.validateBinaryPayload(data: Data(), fileExtension: "pdf"))

        let cleanExt = try DocumentVaultValidator.validateBinaryPayload(
            data: Data([0x25, 0x50, 0x44, 0x46]),
            fileExtension: "../PDF!"
        )
        XCTAssertEqual(cleanExt, "pdf")
        XCTAssertEqual(DocumentVaultValidator.normalizedMIMEType(fileExtension: "pdf", hintMIME: nil), "application/pdf")
        XCTAssertEqual(DocumentVaultValidator.normalizedMIMEType(fileExtension: "jpg", hintMIME: nil), "image/jpeg")
    }

    // MARK: - 2. 沙盒原图+缩略图分级存储、容量统计、孤儿清理与 SwiftData 全字段往返

    /// 【业务意图】：验证 `FileSystemDocumentBinaryStore` 的原图/缩略图分级写盘、缩略图磁盘缺失自动重建、容量统计、孤儿文件清理、路径穿越拦截及 `SwiftDataDocumentRepository` 全扩展字段往返。
    /// 【边界条件】：使用隔离临时目录与内存 SwiftData 容器。
    /// 【副作用说明】：写入并自动清理临时测试目录。
    @MainActor
    func testBinaryStoreTieredStorageStatsOrphanCleanupAndRepositoryRoundTrip() async throws {
        let now = Date(timeIntervalSince1970: 1_765_000_000)
        let expDate = now.addingTimeInterval(15 * 86_400)
        let docDir = makeTempDirectory(prefix: "DocVaultUnit")
        let photoDir = makeTempDirectory(prefix: "DocPhotosUnit")
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: docDir,
            photoDirectoryURL: photoDir
        )

        // 路径穿越拦截验证
        do {
            _ = try await container.documentBinaryStore.read(relativePath: "../secret.pdf")
            XCTFail("必须拦截 .. 路径穿越")
        } catch let error as HearthError {
            if case .documentStorageFailure = error {
                // 符合预期
            } else {
                XCTFail("期望 documentStorageFailure，实际为 \(error)")
            }
        }

        // 原图+缩略图分级保存与缩略图读取
        let imgBytes1 = BlueprintDemoPhotoGenerator.generateBlueprintPhotoData(title: "水电管线平面图 P1", subtitle: "客厅")
        let imgBytes2 = BlueprintDemoPhotoGenerator.generateBlueprintPhotoData(title: "水电管线平面图 P2", subtitle: "厨房")
        let page1 = try await container.documentBinaryStore.savePageImage(
            data: imgBytes1,
            fileExtension: "jpg",
            sortOrder: 0,
            caption: "客厅走线"
        )
        let page2 = try await container.documentBinaryStore.savePageImage(
            data: imgBytes2,
            fileExtension: "jpg",
            sortOrder: 1,
            caption: "厨房走线"
        )
        XCTAssertTrue(page1.originalRelativePath.hasPrefix("originals/"))
        XCTAssertTrue(page1.thumbnailRelativePath.hasPrefix("thumbnails/"))

        let thumb1 = try await container.documentBinaryStore.loadThumbnail(for: page1)
        XCTAssertFalse(thumb1.isEmpty)

        // 删除缩略图磁盘文件并通过冷缓存实例验证从原图自动重建并写回磁盘
        let thumb1URL = docDir.appendingPathComponent(page1.thumbnailRelativePath)
        try FileManager.default.removeItem(at: thumb1URL)
        let coldBinaryStore = FileSystemDocumentBinaryStore(baseDirectoryURL: docDir)
        let rebuiltThumb1 = try await coldBinaryStore.loadThumbnail(for: page1)
        XCTAssertFalse(rebuiltThumb1.isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: thumb1URL.path))

        // 额外写入一个孤儿文件（无任何文档索引引用）
        let orphanPath = try await container.documentBinaryStore.write(
            data: Data("ORPHAN-PAYLOAD-BYTES".utf8),
            fileExtension: "pdf"
        )

        let statsBeforeCleanup = try await container.documentBinaryStore.computeStorageStats()
        XCTAssertEqual(statsBeforeCleanup.originalFileCount, 2)
        XCTAssertEqual(statsBeforeCleanup.thumbnailFileCount, 2)
        XCTAssertEqual(statsBeforeCleanup.fileCount, 5)
        XCTAssertGreaterThan(statsBeforeCleanup.originalsBytes, 0)
        XCTAssertGreaterThan(statsBeforeCleanup.thumbnailsBytes, 0)

        let logID = UUID()
        let warrantyID = UUID()
        let assetID = UUID()
        let doc = DocumentRecordEntity(
            id: UUID(),
            linkedAssetID: assetID,
            linkedWarrantyID: warrantyID,
            title: "全屋隐蔽工程装修图纸",
            documentType: .renovationDrawing,
            relativeStoragePath: page1.originalRelativePath,
            mimeType: "image/jpeg",
            fileSizeBytes: page1.byteSize + page2.byteSize,
            checksumSHA256: DocumentVaultService.sha256Hex(for: imgBytes1),
            createdAt: now,
            linkedMaintenanceLogID: logID,
            notes: "含主卧强弱电点位图",
            archivedDate: now,
            updatedAt: now,
            customCategory: "隐蔽工程竣工图",
            issueDate: now.addingTimeInterval(-86_400),
            expirationDate: expDate,
            isExpirationReminderEnabled: true,
            reminderLeadDays: 20,
            tags: ["装修图纸", "水电点位"],
            pages: [page1, page2]
        )
        try await container.documentRepository.save(doc)

        // 全字段往返验证
        let byID = try await container.documentRepository.fetch(byID: doc.id)
        XCTAssertEqual(byID?.documentType, .renovationDrawing)
        XCTAssertEqual(byID?.customCategory, "隐蔽工程竣工图")
        XCTAssertEqual(byID?.effectiveCategoryName, "隐蔽工程竣工图")
        XCTAssertEqual(byID?.tags, ["装修图纸", "水电点位"])
        XCTAssertEqual(byID?.pages.count, 2)
        XCTAssertEqual(byID?.expirationDate, expDate)
        XCTAssertEqual(byID?.reminderLeadDays, 20)
        XCTAssertEqual(byID?.linkedMaintenanceLogID, logID)
        XCTAssertEqual(byID?.linkedWarrantyID, warrantyID)

        // 通过 DocumentVaultService 清理孤儿文件：应仅移除 orphanPath，保留 page1/page2
        let cleanupReport = try await container.documentVaultService.cleanupOrphanFiles()
        XCTAssertEqual(cleanupReport.removedFilePaths, [orphanPath])
        XCTAssertGreaterThan(cleanupReport.reclaimedBytes, 0)

        let statsAfterCleanup = try await container.documentBinaryStore.computeStorageStats()
        XCTAssertEqual(statsAfterCleanup.fileCount, 4)

        try await container.documentRepository.delete(id: doc.id)
        let missing = try await container.documentRepository.fetch(byID: doc.id)
        XCTAssertNil(missing)
    }

    // MARK: - 3. 多页连续采集、页序重排/删除、手动建档与单页/合并 PDF 导出

    /// 【业务意图】：验证通过 `DocumentVaultService` 执行多页连续采集、页序重排、单页删除、手动纯元数据建档，以及导出单页图片与合并多页 PDF（用 `PDFKit` 校验页数一致）。
    /// 【边界条件】：涵盖 3 页 -> 重排删页至 2 页 -> 合并导出 2 页 PDF 与纯手动 0 字节文件建档。
    /// 【副作用说明】：写入隔离临时目录与内存数据库。
    @MainActor
    func testMultiPageCaptureReorderDeleteManualArchiveAndMergedPDFExport() async throws {
        let now = Date(timeIntervalSince1970: 1_765_050_000)
        let docDir = makeTempDirectory(prefix: "DocMultiPage")
        let photoDir = makeTempDirectory(prefix: "DocMultiPhoto")
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: docDir,
            photoDirectoryURL: photoDir
        )

        let p1Data = BlueprintDemoPhotoGenerator.generateBlueprintPhotoData(title: "合同第1页", subtitle: "首页")
        let p2Data = BlueprintDemoPhotoGenerator.generateBlueprintPhotoData(title: "合同第2页", subtitle: "条款")
        let p3Data = BlueprintDemoPhotoGenerator.generateBlueprintPhotoData(title: "合同第3页", subtitle: "签章")

        let draft = DocumentRecordEntity(
            id: UUID(),
            title: "全屋定制装修合同",
            documentType: .contract,
            relativeStoragePath: "",
            mimeType: "image/jpeg",
            fileSizeBytes: 0,
            createdAt: now,
            tags: ["合同原件", "装修"]
        )
        let archived = try await container.documentVaultService.archiveDocument(
            draft: draft,
            binary: nil,
            pagePayloads: [
                DocumentBinaryPayload(data: p1Data, fileExtension: "jpg"),
                DocumentBinaryPayload(data: p2Data, fileExtension: "jpg"),
                DocumentBinaryPayload(data: p3Data, fileExtension: "jpg")
            ]
        )
        XCTAssertEqual(archived.pages.count, 3)
        XCTAssertEqual(archived.pageCount, 3)
        XCTAssertTrue(archived.isMultiPageImage)

        // 重排页序并删除第 2 页 -> 剩余 2 页 [原第3页, 原第1页]
        var edited = archived
        edited.pages = [archived.orderedPages[2], archived.orderedPages[0]]
        let reordered = try await container.documentVaultService.updateDocument(
            edited,
            replacementBinary: nil,
            appendedPagePayloads: []
        )
        XCTAssertEqual(reordered.orderedPages.count, 2)
        XCTAssertEqual(reordered.orderedPages[0].id, archived.orderedPages[2].id)
        XCTAssertEqual(reordered.orderedPages[0].sortOrder, 0)
        XCTAssertEqual(reordered.orderedPages[1].sortOrder, 1)

        // 分享单页图片
        let singlePageURL = try await container.documentVaultService.prepareShareablePageImageURL(for: reordered, pageIndex: 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: singlePageURL.path))
        let singlePageBytes = try Data(contentsOf: singlePageURL)
        XCTAssertEqual(singlePageBytes, p1Data)
        try? FileManager.default.removeItem(at: singlePageURL)

        // 合并导出多页 PDF 并验证页数 = 2
        let (mergedData, mergedURL) = try await container.documentVaultService.prepareMergedPDF(for: reordered)
        XCTAssertTrue(FileManager.default.fileExists(atPath: mergedURL.path))
        let pdfDoc = PDFDocument(data: mergedData)
        XCTAssertNotNil(pdfDoc)
        XCTAssertEqual(pdfDoc?.pageCount, 2)
        try? FileManager.default.removeItem(at: mergedURL)

        // 手动纯元数据建档（无二进制附件）
        let manualDraft = DocumentRecordEntity(
            id: UUID(),
            title: "纸质燃气表安装回执（存放客厅档案盒）",
            documentType: .other,
            relativeStoragePath: "",
            mimeType: "",
            fileSizeBytes: 0,
            createdAt: now,
            notes: "实体原件放在客厅立柜第 2 格",
            tags: ["纸质索引"]
        )
        let manualDoc = try await container.documentVaultService.archiveDocument(
            draft: manualDraft,
            binary: nil,
            pagePayloads: []
        )
        XCTAssertTrue(manualDoc.isManualMetadataOnly)
        XCTAssertEqual(manualDoc.pageCount, 0)
        let synthesizedPreview = try await container.documentVaultService.loadBinaryData(for: manualDoc)
        XCTAssertNotNil(PDFDocument(data: synthesizedPreview))
    }

    // MARK: - 4. 维保日志 attachmentDocumentIDs 与保修 linkedDocumentIDs 回写闭环 + Command Undo/Redo

    /// 【业务意图】：验证通过 `ArchiveDocumentCommand`、`UpdateDocumentCommand` 与 `DeleteDocumentCommand` 归档/替换原件/删除文档时，精准回写并维护 `MaintenanceLogEntity.attachmentDocumentIDs` 与 `WarrantyRecordEntity.linkedDocumentIDs`，且完整支持 Undo/Redo。
    /// 【边界条件】：覆盖维保日志从空附件到回写、撤销清空、重做复原及切换关联原件替换。
    /// 【副作用说明】：写入内存 SwiftData 与隔离临时目录。
    @MainActor
    func testArchiveUpdateDeleteDocumentCommandsWriteBackMaintenanceAndWarrantyWithUndoRedo() async throws {
        let now = Date(timeIntervalSince1970: 1_765_100_000)
        let docDir = makeTempDirectory(prefix: "DocCmdVault")
        let photoDir = makeTempDirectory(prefix: "DocCmdPhotos")
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: docDir,
            photoDirectoryURL: photoDir
        )

        // 准备前置房间、资产、维保任务、维保日志、保修单
        let room = RoomEntity(id: UUID(), name: "厨房", floorLabel: "1F", category: .kitchen, sortOrder: 1, createdAt: now, updatedAt: now)
        try await container.roomRepository.save(room)

        let asset = AssetEntity(
            id: UUID(),
            roomID: room.id,
            name: "反渗透净水器",
            brand: "安吉尔",
            modelNumber: "J3480",
            category: .homeSystem,
            purchaseDate: now,
            purchasePrice: .major(3_299),
            expectedLifespanMonths: 72,
            createdAt: now,
            updatedAt: now
        )
        try await container.assetRepository.save(asset)

        let task = MaintenanceTaskEntity(
            id: UUID(),
            assetID: asset.id,
            roomID: room.id,
            title: "更换 PPC 滤芯",
            state: .scheduled,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 6),
            nextDueDate: now,
            createdAt: now,
            updatedAt: now
        )
        try await container.maintenanceRepository.saveTask(task)

        let log = MaintenanceLogEntity(
            id: UUID(),
            taskID: task.id,
            completedAt: now,
            cost: .major(149),
            performerNote: "滤芯更换完成"
        )
        try await container.maintenanceRepository.appendLog(log)

        let warranty = WarrantyRecordEntity(
            id: UUID(),
            assetID: asset.id,
            providerName: "安吉尔售后",
            policyNumber: "AG-8801",
            coverageType: .manufacturerStandard,
            startDate: now,
            durationMonths: 24,
            createdAt: now,
            updatedAt: now
        )
        try await container.warrantyRepository.save(warranty)

        // 1) 执行归档命令：绑定资产、维保日志与保修单
        let pdf1 = BlueprintDocumentSampleGenerator.generateBlueprintVoucherPDF(
            title: "PPC 滤芯采购电子发票",
            kindLabel: "购置发票",
            assetName: asset.name
        )
        let docID = UUID()
        let draft = DocumentRecordEntity(
            id: docID,
            linkedAssetID: asset.id,
            linkedWarrantyID: warranty.id,
            title: "PPC 滤芯采购电子发票",
            documentType: .invoice,
            relativeStoragePath: "",
            mimeType: "application/pdf",
            fileSizeBytes: Int64(pdf1.count),
            createdAt: now,
            linkedMaintenanceLogID: log.id,
            notes: "含增值税发票联"
        )
        let archiveCmd = ArchiveDocumentCommand(
            draft: draft,
            binary: DocumentBinaryPayload(data: pdf1, fileExtension: "pdf", mimeTypeHint: "application/pdf"),
            service: container.documentVaultService
        )
        try await container.commandDispatcher.dispatch(archiveCmd)

        var updatedLog = try await container.maintenanceRepository.fetchLogs(forTaskID: task.id).first
        XCTAssertEqual(updatedLog?.attachmentDocumentIDs, [docID])
        var updatedWarranty = try await container.warrantyRepository.fetch(byID: warranty.id)
        XCTAssertEqual(updatedWarranty?.linkedDocumentIDs, [docID])

        // 2) 撤销归档：双向回写 ID 应同步移除
        let didUndoArchive = try await container.commandDispatcher.undo()
        XCTAssertTrue(didUndoArchive)
        updatedLog = try await container.maintenanceRepository.fetchLogs(forTaskID: task.id).first
        XCTAssertEqual(updatedLog?.attachmentDocumentIDs, [])
        updatedWarranty = try await container.warrantyRepository.fetch(byID: warranty.id)
        XCTAssertEqual(updatedWarranty?.linkedDocumentIDs, [])

        // 3) 重做归档：文档、维保日志附件与保修关联完整复原
        let didRedoArchive = try await container.commandDispatcher.redo()
        XCTAssertTrue(didRedoArchive)
        let restoredDoc = try await container.documentRepository.fetch(byID: docID)
        XCTAssertNotNil(restoredDoc)
        updatedLog = try await container.maintenanceRepository.fetchLogs(forTaskID: task.id).first
        XCTAssertEqual(updatedLog?.attachmentDocumentIDs, [docID])

        // 4) 编辑并替换原件为蓝图样照 JPG
        guard let beforeDoc = restoredDoc else {
            return XCTFail("重做后文档必须存在")
        }
        var afterDoc = beforeDoc
        afterDoc.title = "PPC 滤芯发票（已替换高清件）"
        afterDoc.documentType = .photo
        let jpgBytes = BlueprintDemoPhotoGenerator.generateBlueprintPhotoData(title: "替换发票", subtitle: "高清件")
        let updateCmd = UpdateDocumentCommand(
            before: beforeDoc,
            after: afterDoc,
            replacementBinary: DocumentBinaryPayload(data: jpgBytes, fileExtension: "jpg", mimeTypeHint: "image/jpeg"),
            service: container.documentVaultService
        )
        try await container.commandDispatcher.dispatch(updateCmd)

        let replacedDoc = try await container.documentRepository.fetch(byID: docID)
        XCTAssertEqual(replacedDoc?.title, "PPC 滤芯发票（已替换高清件）")
        XCTAssertEqual(replacedDoc?.fileSizeBytes, Int64(jpgBytes.count))
        XCTAssertNotEqual(replacedDoc?.relativeStoragePath, beforeDoc.relativeStoragePath)

        // 撤销更新恢复原 PDF 路径与体积
        let didUndoUpdate = try await container.commandDispatcher.undo()
        XCTAssertTrue(didUndoUpdate)
        let revertedDoc = try await container.documentRepository.fetch(byID: docID)
        XCTAssertEqual(revertedDoc?.relativeStoragePath, beforeDoc.relativeStoragePath)
        XCTAssertEqual(revertedDoc?.fileSizeBytes, Int64(pdf1.count))

        // 5) 删除文档并撤销恢复
        let deleteCmd = DeleteDocumentCommand(documentID: docID, service: container.documentVaultService)
        try await container.commandDispatcher.dispatch(deleteCmd)
        let afterDeleteDoc = try await container.documentRepository.fetch(byID: docID)
        XCTAssertNil(afterDeleteDoc)
        let logsAfterDelete = try await container.maintenanceRepository.fetchLogs(forTaskID: task.id)
        XCTAssertEqual(logsAfterDelete.first?.attachmentDocumentIDs, [])

        let didUndoDelete = try await container.commandDispatcher.undo()
        XCTAssertTrue(didUndoDelete)
        let afterUndoDeleteDoc = try await container.documentRepository.fetch(byID: docID)
        XCTAssertNotNil(afterUndoDeleteDoc)
        let logsAfterUndoDelete = try await container.maintenanceRepository.fetchLogs(forTaskID: task.id)
        XCTAssertEqual(logsAfterUndoDelete.first?.attachmentDocumentIDs, [docID])
    }

    // MARK: - 5. 文档全文检索、多维筛选、时间线分组与指标汇总

    /// 【业务意图】：验证 `DocumentVaultQueryEngine` 的全文检索（含备注、标签与自定义分类）、按类型/资产/标签/临期筛选、按时间线分组与指标汇总。
    /// 【边界条件】：覆盖无到期日、临期、已过期及跨月签发时间线倒序分组。
    /// 【副作用说明】：纯计算测试。
    func testDocumentVaultQueryEngineFilteringTimelineGroupingAndTags() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 8))!
        let prevMonth = cal.date(byAdding: .month, value: -1, to: now)!
        let expiringSoonDate = cal.date(byAdding: .day, value: 10, to: now)!

        let assetA = AssetEntity(id: UUID(), name: "博世冰箱", category: .appliance, createdAt: now, updatedAt: now)
        let assetB = AssetEntity(id: UUID(), name: "大金风管机", category: .homeSystem, createdAt: now, updatedAt: now)

        let d1 = DocumentRecordEntity(
            id: UUID(),
            linkedAssetID: assetA.id,
            title: "冰箱购买发票",
            documentType: .invoice,
            relativeStoragePath: "a.pdf",
            mimeType: "application/pdf",
            fileSizeBytes: 20_000,
            createdAt: now,
            linkedMaintenanceLogID: UUID(),
            notes: "京东电子专票",
            archivedDate: now.addingTimeInterval(-3600),
            issueDate: now,
            tags: ["增值税专票", "客厅设备"]
        )
        let d2 = DocumentRecordEntity(
            id: UUID(),
            linkedAssetID: assetB.id,
            title: "风管机管线施工图",
            documentType: .renovationDrawing,
            relativeStoragePath: "b.pdf",
            mimeType: "application/pdf",
            fileSizeBytes: 500_000,
            createdAt: prevMonth,
            notes: "含吊顶检修口尺寸",
            customCategory: "暖通竣工图",
            issueDate: prevMonth,
            tags: ["水电点位"]
        )
        let d3 = DocumentRecordEntity(
            id: UUID(),
            linkedAssetID: nil,
            title: "家庭财产综合险保单",
            documentType: .insurancePolicy,
            relativeStoragePath: "c.pdf",
            mimeType: "application/pdf",
            fileSizeBytes: 120_000,
            createdAt: prevMonth,
            notes: "平安家财险 2026",
            archivedDate: prevMonth,
            issueDate: prevMonth,
            expirationDate: expiringSoonDate,
            reminderLeadDays: 30,
            tags: ["家财理赔"]
        )

        let engine = DocumentVaultQueryEngine()
        let metrics = engine.summarize(documents: [d1, d2, d3], asOf: now)
        XCTAssertEqual(metrics.totalCount, 3)
        XCTAssertEqual(metrics.pdfCount, 3)
        XCTAssertEqual(metrics.linkedAssetDocCount, 2)
        XCTAssertEqual(metrics.linkedMaintenanceDocCount, 1)
        XCTAssertEqual(metrics.expiringCount, 1)
        XCTAssertEqual(metrics.expiredCount, 0)
        XCTAssertEqual(metrics.totalBytes, 640_000)

        // 自定义分类全文检索
        let customCatHit = engine.filterAndSort(
            documents: [d1, d2, d3],
            criteria: DocumentFilterCriteria(searchText: "暖通竣工图"),
            sortOption: .archivedDateDesc,
            assets: [assetA, assetB],
            referenceDate: now
        )
        XCTAssertEqual(customCatHit.map(\.id), [d2.id])

        // 按标签精确筛选
        let tagHit = engine.filterAndSort(
            documents: [d1, d2, d3],
            criteria: DocumentFilterCriteria(tag: "水电点位"),
            sortOption: .archivedDateDesc,
            assets: [assetA, assetB],
            referenceDate: now
        )
        XCTAssertEqual(tagHit.map(\.id), [d2.id])

        // 按临期筛选
        let expiringOnly = engine.filterAndSort(
            documents: [d1, d2, d3],
            criteria: DocumentFilterCriteria(onlyExpiring: true),
            sortOption: .archivedDateDesc,
            assets: [assetA, assetB],
            referenceDate: now
        )
        XCTAssertEqual(expiringOnly.map(\.id), [d3.id])

        // 按关联资产筛选 + 维保关联筛选
        let maintOnly = engine.filterAndSort(
            documents: [d1, d2, d3],
            criteria: DocumentFilterCriteria(assetID: assetA.id, onlyMaintenanceLinked: true),
            sortOption: .fileSizeDesc,
            assets: [assetA, assetB],
            referenceDate: now
        )
        XCTAssertEqual(maintOnly.map(\.id), [d1.id])

        // 按时间线年月倒序分组（2026-12 与 2026-11 两段）
        let timelineSections = engine.buildSections(
            from: [d1, d2, d3],
            grouping: .timeline,
            assets: [assetA, assetB],
            calendar: cal
        )
        XCTAssertEqual(timelineSections.count, 2)
        XCTAssertEqual(timelineSections.first?.code, "TL-2026.12")
        XCTAssertEqual(timelineSections.last?.code, "TL-2026.11")

        // 按资产分组：未绑定归入末尾
        let byAsset = engine.buildSections(from: [d1, d2, d3], grouping: .byAsset, assets: [assetA, assetB])
        XCTAssertEqual(byAsset.count, 3)
        XCTAssertEqual(byAsset.last?.id, "unlinked")
    }

    // MARK: - 6. 文档到期本地通知排程与事件广播

    /// 【业务意图】：验证 `InMemoryDocumentNotificationScheduler` 仅对有未来到期日且启用提醒的文档排程通知、无到期日或已过期不误排、深链格式与删除注销正确性，以及 `inspectExpiringDocumentsAndSyncReminders` 广播临期与过期领域事件。
    /// 【边界条件】：使用固定公历基准日与隔离事件总线。
    /// 【副作用说明】：写入内存仓储。
    @MainActor
    func testDocumentExpirationNotificationsAndDomainEvents() async throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 8))!

        let docDir = makeTempDirectory(prefix: "DocNtfVault")
        let photoDir = makeTempDirectory(prefix: "DocNtfPhotos")
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: docDir,
            photoDirectoryURL: photoDir
        )

        final class EventCapture: @unchecked Sendable {
            var expiringIDs: [UUID] = []
            var expiredIDs: [UUID] = []
        }
        let capture = EventCapture()
        let tok1 = await container.eventBus.subscribe(DocumentExpiringSoonDetectedEvent.self) { event in
            capture.expiringIDs.append(event.documentID)
        }
        let tok2 = await container.eventBus.subscribe(DocumentExpiredDetectedEvent.self) { event in
            capture.expiredIDs.append(event.documentID)
        }
        defer {
            Task {
                await container.eventBus.unsubscribe(tok1)
                await container.eventBus.unsubscribe(tok2)
            }
        }

        _ = await container.documentNotificationScheduler.requestAuthorization()

        let docExpiring = DocumentRecordEntity(
            id: UUID(),
            title: "家财险保单 2026",
            documentType: .insurancePolicy,
            relativeStoragePath: "",
            mimeType: "application/pdf",
            fileSizeBytes: 0,
            createdAt: now,
            expirationDate: cal.date(byAdding: .day, value: 12, to: now),
            isExpirationReminderEnabled: true,
            reminderLeadDays: 30
        )
        let docLongFuture = DocumentRecordEntity(
            id: UUID(),
            title: "长期质保延长协议",
            documentType: .contract,
            relativeStoragePath: "",
            mimeType: "application/pdf",
            fileSizeBytes: 0,
            createdAt: now,
            expirationDate: cal.date(byAdding: .day, value: 60, to: now),
            isExpirationReminderEnabled: true,
            reminderLeadDays: 30
        )
        let docExpired = DocumentRecordEntity(
            id: UUID(),
            title: "旧宽带合同",
            documentType: .contract,
            relativeStoragePath: "",
            mimeType: "application/pdf",
            fileSizeBytes: 0,
            createdAt: now,
            expirationDate: cal.date(byAdding: .day, value: -3, to: now),
            isExpirationReminderEnabled: true,
            reminderLeadDays: 30
        )
        let docNoExpiration = DocumentRecordEntity(
            id: UUID(),
            title: "油烟机说明书",
            documentType: .manual,
            relativeStoragePath: "",
            mimeType: "application/pdf",
            fileSizeBytes: 0,
            createdAt: now
        )

        for d in [docExpiring, docLongFuture, docExpired, docNoExpiration] {
            try await container.documentRepository.save(d)
        }

        let summary = try await container.documentVaultService.inspectExpiringDocumentsAndSyncReminders()
        XCTAssertEqual(summary.expiringCount, 1)
        XCTAssertEqual(summary.expiredCount, 1)
        XCTAssertEqual(capture.expiringIDs, [docExpiring.id])
        XCTAssertEqual(capture.expiredIDs, [docExpired.id])

        // 排程结果校验：docExpiring 有 1 条到期通知（lead 日已过），docLongFuture 有 2 条（lead+due），过期和无到期日不排程
        let pending = await container.documentNotificationScheduler.pendingReminders()
        XCTAssertEqual(pending.count, 3)
        XCTAssertTrue(pending.allSatisfy { $0.deepLinkURLString.hasPrefix("hearth://document/record/") })

        // 删除 docLongFuture 应自动移除其待发通知
        _ = try await container.documentVaultService.deleteDocument(id: docLongFuture.id, purgeBinary: true)
        let pendingAfterDelete = await container.documentNotificationScheduler.pendingReminders()
        XCTAssertEqual(pendingAfterDelete.count, 1)
        XCTAssertEqual(pendingAfterDelete.first?.documentID, docExpiring.id)
    }

    // MARK: - 7. 估值引擎接口边界契约（保留第 7 步干净起点）

    /// 【业务意图】：验证 `IHouseholdValuationEngine` 以人民币“分”精确计算 `TCO = (购入价 - 残值) + 维保 + 报修` 并可与 `BlueprintReportExporter` 正常对接。
    /// 【边界条件】：包含在役资产、已归档资产（默认排除）与无购入价资产。
    /// 【副作用说明】：纯内存计算与 PDF 渲染。
    func testHouseholdValuationEngineContractAndPDFExport() {
        let cal = Calendar(identifier: .gregorian)
        let refDate = cal.date(from: DateComponents(year: 2026, month: 12, day: 8))!
        let oneYearAgo = cal.date(byAdding: .month, value: -12, to: refDate)!

        let kitchen = RoomEntity(id: UUID(), name: "厨房", floorLabel: "1F", category: .kitchen, sortOrder: 1, createdAt: refDate, updatedAt: refDate)
        let study = RoomEntity(id: UUID(), name: "书房", floorLabel: "2F", category: .study, sortOrder: 2, createdAt: refDate, updatedAt: refDate)

        let asset1 = AssetEntity(
            id: UUID(),
            roomID: kitchen.id,
            name: "嵌入式洗碗机",
            brand: "西门子",
            modelNumber: "SJ636",
            category: .appliance,
            purchaseDate: oneYearAgo,
            purchasePrice: .major(10_000),
            expectedLifespanMonths: 100,
            depreciationMethod: .straightLine,
            createdAt: oneYearAgo,
            updatedAt: refDate,
            salvageRate: 0.0
        )
        let asset2 = AssetEntity(
            id: UUID(),
            roomID: study.id,
            name: "新风墙控面板",
            category: .homeSystem,
            purchaseDate: oneYearAgo,
            purchasePrice: nil,
            expectedLifespanMonths: 60,
            createdAt: oneYearAgo,
            updatedAt: refDate
        )
        let archivedAsset = AssetEntity(
            id: UUID(),
            roomID: study.id,
            name: "旧激光打印机",
            category: .electronics,
            purchaseDate: oneYearAgo,
            purchasePrice: .major(2_000),
            expectedLifespanMonths: 60,
            createdAt: oneYearAgo,
            updatedAt: refDate,
            isArchived: true
        )

        let task1 = MaintenanceTaskEntity(
            id: UUID(),
            assetID: asset1.id,
            roomID: kitchen.id,
            title: "洗碗机管道除垢",
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 6),
            createdAt: oneYearAgo,
            updatedAt: refDate
        )
        let task2 = MaintenanceTaskEntity(
            id: UUID(),
            assetID: asset2.id,
            roomID: study.id,
            title: "新风传感器校准",
            recurrenceRule: MaintenanceRecurrenceRule(unit: .years, interval: 1),
            createdAt: oneYearAgo,
            updatedAt: refDate
        )
        let logs = [
            MaintenanceLogEntity(id: UUID(), taskID: task1.id, completedAt: refDate, cost: .major(300)),
            MaintenanceLogEntity(id: UUID(), taskID: task2.id, completedAt: refDate, cost: .major(200))
        ]
        let warrantyID = UUID()
        let warranties = [
            WarrantyRecordEntity(
                id: warrantyID,
                assetID: asset1.id,
                providerName: "西门子官方",
                coverageType: .manufacturerStandard,
                startDate: oneYearAgo,
                durationMonths: 36,
                createdAt: oneYearAgo,
                updatedAt: refDate,
                claims: [
                    WarrantyClaimRecordEntity(
                        id: UUID(),
                        warrantyID: warrantyID,
                        reportedAt: refDate,
                        issueDescription: "门封渗水",
                        cost: .major(150),
                        status: .resolved,
                        createdAt: refDate,
                        updatedAt: refDate
                    )
                ]
            )
        ]

        let valuationService = AssetValuationSummaryService(strategies: [
            .straightLine: StraightLineDepreciationStrategy(),
            .decliningBalance: FixedRateDecliningDepreciationStrategy(),
            .doubleDeclining: DoubleDecliningDepreciationStrategy(),
            .none: NoDepreciationStrategy()
        ])
        let engine: any IHouseholdValuationEngine = HouseholdValuationEngine(
            valuationSummaryService: valuationService,
            warrantyEvaluationStrategy: StandardWarrantyEvaluationStrategy()
        )

        let report = engine.buildReport(
            rooms: [kitchen, study],
            assets: [asset1, asset2, archivedAsset],
            maintenanceTasks: [task1, task2],
            maintenanceLogs: logs,
            warranties: warranties,
            documents: [],
            includeArchived: false,
            asOf: refDate
        )

        XCTAssertEqual(report.includedAssetCount, 2)
        XCTAssertEqual(report.excludedArchivedCount, 1)
        XCTAssertEqual(report.totalOriginalValue.minorUnits, 1_000_000)
        XCTAssertEqual(report.totalResidualValue.minorUnits, 880_000)
        XCTAssertEqual(report.totalAccumulatedDepreciation.minorUnits, 120_000)
        XCTAssertEqual(report.totalMaintenanceSpend.minorUnits, 50_000)
        XCTAssertEqual(report.totalRepairSpend.minorUnits, 15_000)
        XCTAssertEqual(report.totalTCO.minorUnits, 185_000)
        XCTAssertEqual(report.insuredCoveredValue.minorUnits, 1_000_000)
        XCTAssertEqual(report.roomBreakdowns.count, 2)

        let inventoryPDF = BlueprintReportExporter.generateAssetInventoryPDF(report: report, documentsCount: 4)
        let inventoryDoc = PDFDocument(data: inventoryPDF)
        XCTAssertNotNil(inventoryDoc)
        XCTAssertGreaterThanOrEqual(inventoryDoc?.pageCount ?? 0, 1)
        XCTAssertTrue(inventoryDoc?.string?.contains("嵌入式洗碗机") == true)

        let tcoPDF = BlueprintReportExporter.generateInsuranceTCOReportPDF(report: report)
        let tcoDoc = PDFDocument(data: tcoPDF)
        XCTAssertNotNil(tcoDoc)
        XCTAssertGreaterThanOrEqual(tcoDoc?.pageCount ?? 0, 1)
        XCTAssertTrue(tcoDoc?.string?.contains("1,850") == true || tcoDoc?.string?.contains("嵌入式洗碗机") == true)
    }

    // MARK: - 8. 多感官观察者与 ViewModel 端到端闭环

    /// 【业务意图】：验证 `DocumentVaultSensoryObserver` 订阅归档/更新/删除/估值导出/临期事件触发对应触觉与音效，且 `DocumentVaultViewModel` 完整走通示例装载、文档归档、报表导出与深链路由。
    /// 【边界条件】：使用 Spy 替身与内存容器隔离执行。
    /// 【副作用说明】：写入内存数据库并清理临时目录。
    @MainActor
    func testSensoryObserverAndViewModelEndToEndWorkflow() async throws {
        @MainActor
        final class SpyHaptic: IHapticFeedbackStrategy, @unchecked Sendable {
            var cues: [HapticCue] = []
            func trigger(_ cue: HapticCue) { cues.append(cue) }
        }
        @MainActor
        final class SpyAudio: IAudioFeedbackPool, @unchecked Sendable {
            var isEnabled: Bool = true
            var masterVolume: Float = 1.0
            var played: [SoundCue] = []
            func setEnabled(_ enabled: Bool) { isEnabled = enabled }
            func preloadAll() {}
            func play(_ cue: SoundCue, volumeScale: Float) { played.append(cue) }
            func setMasterVolume(_ volume: Float) { masterVolume = volume }
        }

        let now = Date(timeIntervalSince1970: 1_765_300_000)
        let docDir = makeTempDirectory(prefix: "DocVMMock")
        let photoDir = makeTempDirectory(prefix: "DocVMPhotos")
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: docDir,
            photoDirectoryURL: photoDir
        )

        let hapticSpy = SpyHaptic()
        let audioSpy = SpyAudio()
        let coordinator = SensoryFeedbackCoordinator(
            strategies: [.mechanicalCrisp: hapticSpy],
            fallbackHapticStrategy: hapticSpy,
            audioPool: audioSpy,
            userDefaults: UserDefaults(suiteName: "com.hearth.doc.tests.\(UUID().uuidString)")!,
            defaultHapticsEnabled: true,
            defaultSoundEnabled: true,
            defaultProfile: .mechanicalCrisp,
            defaultVolume: 0.9
        )
        let observer = DocumentVaultSensoryObserver(eventBus: container.eventBus, sensoryCoordinator: coordinator)
        await observer.start()

        let vm = DocumentVaultViewModel(container: container)
        await vm.loadSampleData()
        XCTAssertEqual(vm.documents.count, 4)
        XCTAssertGreaterThan(vm.valuationReport.includedAssetCount, 0)
        XCTAssertEqual(vm.vaultMetrics.expiringCount, 1)

        if let samplePDF = vm.documents.first(where: { $0.isPDF }) {
            let bytes = await vm.loadBinaryData(for: samplePDF)
            XCTAssertNotNil(bytes)
            XCTAssertNotNil(bytes.flatMap { PDFDocument(data: $0) })
        }

        let exported = await vm.exportInsuranceTCOPDF()
        XCTAssertNotNil(exported)
        if let fileURL = exported?.fileURL {
            XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))
            try? FileManager.default.removeItem(at: fileURL)
        }

        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertTrue(audioSpy.played.contains(.taskChime))

        // 验证文档与资产跨模块深链跳转
        let targetID = vm.documents.first!.id
        let handledDoc = container.experienceState.handleDeepLink(
            URL(string: "hearth://document/record/\(targetID.uuidString)")!
        )
        XCTAssertTrue(handledDoc)
        XCTAssertEqual(container.experienceState.selectedTab, .profile)
        XCTAssertEqual(container.experienceState.pendingDocumentID, targetID)

        if let linkedAssetID = vm.documents.first?.linkedAssetID {
            container.experienceState.openAsset(id: linkedAssetID)
            XCTAssertEqual(container.experienceState.selectedTab, .assets)
            XCTAssertEqual(container.experienceState.pendingAssetID, linkedAssetID)
        }

        await observer.stop()
    }
}
