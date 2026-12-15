import Foundation
import XCTest
@testable import Hearth

/// 【职责说明】：第 5 步「保修追踪」模块全量单元测试套件，验证期限推算边界（闰日/月末/跨年/时区）、规则引擎与自定义覆盖、五态状态机、持久化往返、单/批量命令撤销重做、报修成本计入持有成本、筛选分组排序及通知事件联动。
/// 【设计模式】：契约与行为验证测试套件 (Unit & Integration Verification Suite)。
/// 【设计原则】：遵循单一职责原则(SRP)与隔离可重复测试原则（全内存 SwiftData 与临时目录隔离）。
final class WarrantyModuleTests: XCTestCase {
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

    private func makeCalendar(timeZoneID: String = "GMT") -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timeZoneID) ?? TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        return calendar
    }

    private func makeDate(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        hour: Int = 10,
        minute: Int = 0,
        calendar: Calendar
    ) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    // MARK: - 1. 期限推算引擎边界（闰日 / 月末 / 跨年 / 时区 / 凭证锚点）

    /// 【业务意图】：验证 `WarrantyExpirationCalculator` 与 `StandardWarrantyEvaluationStrategy` 在闰日、平闰年月末、跨年、不同时区、凭证日期优先与 0 月无保修下的精确行为。
    /// 【边界条件】：覆盖 2024-02-29 (+12M/+48M)、2025-01-31 (+1M)、2024-01-31 (+1M)、2025-03-31 (+1M)、2025-11-30 (+3M) 及 UTC vs Asia/Shanghai vs America/Los_Angeles 时区差。
    /// 【副作用说明】：纯计算测试，无外部副作用。
    func testWarrantyExpirationCalculatorLeapDayMonthEndYearCrossAndTimeZone() {
        let utc = makeCalendar(timeZoneID: "GMT")
        let strategy = StandardWarrantyEvaluationStrategy(expiringSoonThresholdDays: 30, calendar: utc)
        let assetID = UUID()

        // 1) 闰日边界：2024-02-29 + 12M -> 2025-02-28；+ 48M -> 2028-02-29
        let leapStart = makeDate(2024, 2, 29, calendar: utc)
        let exp12 = WarrantyExpirationCalculator.calculateExpirationDate(from: leapStart, totalMonths: 12, calendar: utc)
        XCTAssertEqual(utc.dateComponents([.year, .month, .day], from: exp12), DateComponents(year: 2025, month: 2, day: 28))

        let exp48 = WarrantyExpirationCalculator.calculateExpirationDate(from: leapStart, totalMonths: 48, calendar: utc)
        XCTAssertEqual(utc.dateComponents([.year, .month, .day], from: exp48), DateComponents(year: 2028, month: 2, day: 29))

        // 2) 月末钳位边界：平年 01-31 + 1M -> 02-28；闰年 01-31 + 1M -> 02-29；03-31 + 1M -> 04-30
        let jan31_2025 = makeDate(2025, 1, 31, calendar: utc)
        let febEnd2025 = WarrantyExpirationCalculator.calculateExpirationDate(from: jan31_2025, totalMonths: 1, calendar: utc)
        XCTAssertEqual(utc.dateComponents([.year, .month, .day], from: febEnd2025), DateComponents(year: 2025, month: 2, day: 28))

        let jan31_2024 = makeDate(2024, 1, 31, calendar: utc)
        let febEnd2024 = WarrantyExpirationCalculator.calculateExpirationDate(from: jan31_2024, totalMonths: 1, calendar: utc)
        XCTAssertEqual(utc.dateComponents([.year, .month, .day], from: febEnd2024), DateComponents(year: 2024, month: 2, day: 29))

        let mar31_2025 = makeDate(2025, 3, 31, calendar: utc)
        let aprEnd2025 = WarrantyExpirationCalculator.calculateExpirationDate(from: mar31_2025, totalMonths: 1, calendar: utc)
        XCTAssertEqual(utc.dateComponents([.year, .month, .day], from: aprEnd2025), DateComponents(year: 2025, month: 4, day: 30))

        // 3) 跨年边界：2025-11-30 + 3M -> 2026-02-28
        let nov30 = makeDate(2025, 11, 30, calendar: utc)
        let crossYear = WarrantyExpirationCalculator.calculateExpirationDate(from: nov30, totalMonths: 3, calendar: utc)
        XCTAssertEqual(utc.dateComponents([.year, .month, .day], from: crossYear), DateComponents(year: 2026, month: 2, day: 28))

        // 4) 跨时区自然日一致性：东京/上海 +08:00 午夜后 vs 洛杉矶 -08:00 同一瞬时对应不同自然日
        let shanghai = makeCalendar(timeZoneID: "Asia/Shanghai")
        let la = makeCalendar(timeZoneID: "America/Los_Angeles")
        // 2026-01-01 02:00 Asia/Shanghai == 2025-12-31 10:00 America/Los_Angeles
        let instant = makeDate(2026, 1, 1, hour: 2, minute: 0, calendar: shanghai)
        let shanghaiExp = makeDate(2026, 1, 1, hour: 10, minute: 0, calendar: shanghai)
        XCTAssertEqual(WarrantyExpirationCalculator.remainingDays(from: instant, to: shanghaiExp, calendar: shanghai), 0)
        // 在 LA 时区，expInstant 落于 2025-12-31 18:00（同日）或 2026-01-01 00:00（次日）
        let laExpMidnight = makeDate(2026, 1, 1, hour: 0, minute: 0, calendar: la)
        XCTAssertEqual(WarrantyExpirationCalculator.remainingDays(from: instant, to: laExpMidnight, calendar: la), 1)

        // 5) 凭证日期优先起算与 30 天临期 / 0 月无保修状态边界
        let purchaseStart = makeDate(2025, 1, 1, calendar: utc)
        let receiptAnchor = makeDate(2025, 2, 1, calendar: utc)
        let voucherRecord = WarrantyRecordEntity(
            id: UUID(),
            assetID: assetID,
            providerName: "大金官方售后",
            startDate: purchaseStart,
            durationMonths: 12,
            createdAt: purchaseStart,
            updatedAt: purchaseStart,
            receiptDate: receiptAnchor
        )
        let evalWithVoucher = strategy.evaluate(record: voucherRecord, asOf: makeDate(2026, 1, 2, calendar: utc))
        // 按凭证日期 2025-02-01 + 12M = 2026-02-01，距 2026-01-02 剩 30 天 -> .expiringSoon
        XCTAssertEqual(evalWithVoucher.remainingDays, 30)
        XCTAssertEqual(evalWithVoucher.coverageState, .expiringSoon)

        let eval31Days = strategy.evaluate(record: voucherRecord, asOf: makeDate(2026, 1, 1, calendar: utc))
        XCTAssertEqual(eval31Days.remainingDays, 31)
        XCTAssertEqual(eval31Days.coverageState, .active)

        let evalExpired = strategy.evaluate(record: voucherRecord, asOf: makeDate(2026, 2, 2, calendar: utc))
        XCTAssertEqual(evalExpired.remainingDays, -1)
        XCTAssertEqual(evalExpired.coverageState, .expired)

        let zeroMonth = WarrantyRecordEntity(
            id: UUID(),
            assetID: assetID,
            providerName: "无保修记录",
            startDate: purchaseStart,
            durationMonths: 0,
            createdAt: purchaseStart,
            updatedAt: purchaseStart
        )
        XCTAssertEqual(strategy.evaluate(record: zeroMonth, asOf: purchaseStart).coverageState, .noWarranty)
    }

    // MARK: - 2. 保修规则引擎与自定义覆盖测试

    /// 【业务意图】：验证品类法定三包规则、品牌特例规则、自定义覆盖优先级与恢复默认机制。
    /// 【边界条件】：使用隔离 `UserDefaults` 测试套件避免污染宿主偏好。
    /// 【副作用说明】：仅写入测试隔离 `UserDefaults`。
    func testWarrantyRuleEngineStatutoryBrandAndCustomOverrides() throws {
        let suiteName = "com.hearth.tests.rules.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let catalog = UserDefaultsWarrantyRuleCatalog(userDefaults: defaults)
        let utc = makeCalendar(timeZoneID: "GMT")
        let engine = WarrantyRuleEngine(catalog: catalog, calendar: utc)

        // 1) 品牌规则命中（大金 36M）
        let acAsset = AssetEntity(
            id: UUID(),
            name: "中央空调",
            brand: "大金",
            category: .homeSystem,
            purchaseDate: makeDate(2025, 1, 15, calendar: utc),
            createdAt: makeDate(2025, 1, 15, calendar: utc),
            updatedAt: makeDate(2025, 1, 15, calendar: utc)
        )
        let brandRes = engine.resolve(for: acAsset)
        XCTAssertTrue(brandRes.isBrandMatched)
        XCTAssertEqual(brandRes.matchedRule.code, "RULE-BRAND-DAIKIN")
        XCTAssertEqual(brandRes.statutoryMonths, 36)
        XCTAssertEqual(utc.dateComponents([.year, .month, .day], from: brandRes.finalExpirationDate), DateComponents(year: 2028, month: 1, day: 15))

        // 2) 未命中品牌时回退品类法定三包规则（家用电器 12M / 绿植 0M）
        let genericAppliance = AssetEntity(
            id: UUID(),
            name: "烘干机",
            brand: "小众品牌",
            category: .appliance,
            purchaseDate: makeDate(2025, 6, 1, calendar: utc),
            createdAt: makeDate(2025, 6, 1, calendar: utc),
            updatedAt: makeDate(2025, 6, 1, calendar: utc)
        )
        let catRes = engine.resolve(for: genericAppliance)
        XCTAssertFalse(catRes.isBrandMatched)
        XCTAssertEqual(catRes.matchedRule.code, "RULE-CAT-APPLIANCE")
        XCTAssertEqual(catRes.statutoryMonths, 12)

        let plant = AssetEntity(
            id: UUID(),
            name: "客厅琴叶榕",
            category: .botanical,
            createdAt: makeDate(2025, 6, 1, calendar: utc),
            updatedAt: makeDate(2025, 6, 1, calendar: utc)
        )
        XCTAssertEqual(engine.resolve(for: plant).statutoryMonths, 0)

        // 3) 自定义规则覆盖品牌规则（优先级高于内置）并可重置恢复
        let customRule = WarrantyRule(
            id: UUID(),
            code: "RULE-USR-DAIKIN",
            category: .homeSystem,
            brandPattern: "大金",
            statutoryMonths: 60,
            defaultExtendedMonths: 24,
            defaultProviderName: "大金 VIP 延保专享",
            isBuiltIn: false
        )
        try catalog.saveCustomRule(customRule)
        let customRes = engine.resolve(for: acAsset, receiptDate: makeDate(2025, 3, 1, calendar: utc))
        XCTAssertTrue(customRes.isCustomOverride)
        XCTAssertEqual(customRes.statutoryMonths, 60)
        XCTAssertEqual(customRes.extendedMonths, 24)
        XCTAssertEqual(utc.dateComponents([.year, .month, .day], from: customRes.finalExpirationDate), DateComponents(year: 2032, month: 3, day: 1))

        try catalog.resetCustomOverrides()
        XCTAssertTrue(catalog.customRules().isEmpty)
        XCTAssertEqual(engine.resolve(for: acAsset).statutoryMonths, 36)
    }

    // MARK: - 3. 五态状态机合法与非法跃迁测试

    /// 【业务意图】：验证 `WarrantyCoverageState` 五态有限状态机（在保/临期/已过期/延保中/无保修）合法流转与非法跃迁拦截。
    /// 【边界条件】：验证 `.noWarranty -> .expired` 与 `.expired -> .noWarranty` 被拒绝；`.expired -> .extended` 与 `.noWarranty -> .active` 合法。
    /// 【副作用说明】：无外部副作用。
    func testWarrantyCoverageFiveStateMachineTransitions() throws {
        XCTAssertEqual(try WarrantyCoverageState.noWarranty.transition(to: .active), .active)
        XCTAssertEqual(try WarrantyCoverageState.active.transition(to: .expiringSoon), .expiringSoon)
        XCTAssertEqual(try WarrantyCoverageState.expiringSoon.transition(to: .expired), .expired)
        XCTAssertEqual(try WarrantyCoverageState.expired.transition(to: .extended), .extended)
        XCTAssertEqual(try WarrantyCoverageState.extended.transition(to: .expiringSoon), .expiringSoon)

        XCTAssertThrowsError(try WarrantyCoverageState.noWarranty.transition(to: .expired)) { error in
            guard case HearthError.invalidStateTransition = error else {
                return XCTFail("预期抛出 invalidStateTransition")
            }
        }
        XCTAssertThrowsError(try WarrantyCoverageState.expired.transition(to: .noWarranty)) { error in
            guard case HearthError.invalidStateTransition = error else {
                return XCTFail("预期抛出 invalidStateTransition")
            }
        }
    }

    // MARK: - 4. SwiftData 持久化往返（含凭证日期、规则码、关联文档 ID、凭证照片与维修商/更换零件/照片）

    /// 【业务意图】：验证 `WarrantyPersistenceRecord` 全量扩展字段无损读写。
    /// 【边界条件】：内存 SwiftData 容器隔离测试。
    /// 【副作用说明】：写入内存数据库上下文。
    @MainActor
    func testWarrantyPersistenceRoundTripWithClaimsPhotosAndVoucherLinks() async throws {
        let utc = makeCalendar(timeZoneID: "GMT")
        let now = makeDate(2026, 5, 1, calendar: utc)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: makeTempDirectory(prefix: "WrtRepoDocs"),
            photoDirectoryURL: makeTempDirectory(prefix: "WrtRepoPhotos")
        )

        let asset = AssetEntity(
            id: container.idGenerator.nextID(),
            name: "洗碗机",
            brand: "西门子",
            serialNumber: "SM-DW-9001",
            purchaseDate: makeDate(2025, 5, 1, calendar: utc),
            createdAt: now,
            updatedAt: now,
            purchaseChannel: "京东自营",
            orderNumber: "JD-99887766"
        )
        try await container.assetRepository.save(asset)

        let warrantyID = container.idGenerator.nextID()
        let linkedDocID = container.idGenerator.nextID()
        let proofPhoto = AssetPhotoReference(
            id: container.idGenerator.nextID(),
            relativeStoragePath: "proof/jd-order.jpg",
            thumbnailRelativePath: "proof/jd-order-thumb.jpg",
            caption: "京东电子发票",
            sortOrder: 0,
            byteSize: 2048,
            createdAt: now
        )
        let claimPhoto = AssetPhotoReference(
            id: container.idGenerator.nextID(),
            relativeStoragePath: "claims/door-seal.jpg",
            thumbnailRelativePath: "claims/door-seal-thumb.jpg",
            caption: "维修回执单",
            sortOrder: 0,
            byteSize: 1024,
            createdAt: now
        )

        let claim = WarrantyClaimRecordEntity(
            id: container.idGenerator.nextID(),
            warrantyID: warrantyID,
            reportedAt: makeDate(2026, 4, 20, calendar: utc),
            issueDescription: "门封胶条渗水",
            resolution: "上门更换胶条并收取辅材费",
            cost: try WarrantyValidator.parseCostAmount(from: "68.50"),
            status: .resolved,
            serviceOrderNumber: "SM-002",
            createdAt: now,
            updatedAt: now,
            repairVendor: "博西华东授权服务站",
            replacedParts: ["门封胶条", "下喷淋卡扣"],
            photos: [claimPhoto]
        )

        let record = WarrantyRecordEntity(
            id: warrantyID,
            assetID: asset.id,
            providerName: "西门子官方售后",
            policyNumber: "SM-WRT-202505",
            coverageType: .extendedPlan,
            startDate: makeDate(2025, 5, 1, calendar: utc),
            durationMonths: 24,
            supportContact: "400-889-9999",
            serviceClaimNotes: "含延保凭证",
            createdAt: now,
            updatedAt: now,
            coverageScopeAndTerms: "整机全保 2 年 + 延保 1 年",
            purchaseChannel: "京东自营",
            serialNumber: "SM-DW-9001",
            extendedMonths: 12,
            reminderLeadDays: 30,
            isReminderEnabled: true,
            reminderHour: 9,
            reminderMinute: 30,
            coverageState: .extended,
            claims: [claim],
            receiptDate: makeDate(2025, 5, 3, calendar: utc),
            appliedRuleCode: "RULE-BRAND-SIEMENS",
            isCustomDurationOverride: true,
            orderNumber: "JD-99887766",
            linkedDocumentIDs: [linkedDocID],
            proofPhotos: [proofPhoto]
        )

        try await container.warrantyRepository.save(record)
        let fetched = try await container.warrantyRepository.fetch(byID: warrantyID)
        let unwrapped = try XCTUnwrap(fetched)

        XCTAssertEqual(unwrapped.orderNumber, "JD-99887766")
        XCTAssertEqual(unwrapped.appliedRuleCode, "RULE-BRAND-SIEMENS")
        XCTAssertTrue(unwrapped.isCustomDurationOverride)
        XCTAssertEqual(unwrapped.linkedDocumentIDs, [linkedDocID])
        XCTAssertEqual(unwrapped.proofPhotos.first?.caption, "京东电子发票")
        XCTAssertEqual(unwrapped.claims.first?.repairVendor, "博西华东授权服务站")
        XCTAssertEqual(unwrapped.claims.first?.replacedParts, ["门封胶条", "下喷淋卡扣"])
        XCTAssertEqual(unwrapped.claims.first?.photos.first?.caption, "维修回执单")
        XCTAssertEqual(unwrapped.totalClaimCost.minorUnits, 6_850)
    }

    // MARK: - 5. CRUD / 延保 / 报修全链路 Command 撤销重做测试

    /// 【业务意图】：验证从资产规则预填草稿创建保修、编辑、延保、增删改维修日志及删除整单后全链路 Undo/Redo 精确还原。
    /// 【边界条件】：同时校验资产主保修摘要字段自动同步。
    /// 【副作用说明】：操作内存容器与通知替身。
    @MainActor
    func testWarrantyCrudExtendAndRepairLogCommandsUndoRedo() async throws {
        let utc = makeCalendar(timeZoneID: "GMT")
        let now = makeDate(2026, 3, 1, calendar: utc)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: makeTempDirectory(prefix: "WrtCmdDocs"),
            photoDirectoryURL: makeTempDirectory(prefix: "WrtCmdPhotos")
        )

        let asset = AssetEntity(
            id: container.idGenerator.nextID(),
            name: "燃气热水器",
            brand: "林内",
            serialNumber: "RN-9910",
            purchaseDate: makeDate(2023, 3, 10, calendar: utc),
            createdAt: now,
            updatedAt: now,
            purchaseChannel: "苏宁易购"
        )
        try await container.assetRepository.save(asset)

        let draft = container.warrantyTrackingService.makeDraft(forAsset: asset, referenceDate: now)
        XCTAssertEqual(draft.appliedRuleCode, "RULE-BRAND-RINNAI")
        XCTAssertEqual(draft.durationMonths, 36)

        // 1) CreateWarrantyCommand
        try await container.commandDispatcher.dispatch(
            CreateWarrantyCommand(warranty: draft, service: container.warrantyTrackingService)
        )
        let fetched1 = try await container.warrantyRepository.fetch(byID: draft.id)
        var saved = try XCTUnwrap(fetched1)
        XCTAssertEqual(saved.coverageState, WarrantyCoverageState.expiringSoon)

        // 2) AddWarrantyClaimCommand -> 含维修商与更换零件
        let claim = WarrantyClaimRecordEntity(
            id: container.idGenerator.nextID(),
            warrantyID: saved.id,
            reportedAt: now,
            issueDescription: "点火偶发延迟",
            resolution: "已更换点火针与密封垫",
            cost: .major(120),
            status: .resolved,
            serviceOrderNumber: "RN-1001",
            createdAt: now,
            updatedAt: now,
            repairVendor: "林内特约服务商",
            replacedParts: ["点火针", "密封垫"]
        )
        try await container.commandDispatcher.dispatch(
            AddWarrantyClaimCommand(warrantyID: saved.id, claim: claim, service: container.warrantyTrackingService)
        )
        let fetched2 = try await container.warrantyRepository.fetch(byID: draft.id)
        saved = try XCTUnwrap(fetched2)
        XCTAssertEqual(saved.claims.count, 1)
        XCTAssertEqual(saved.claims.first?.repairVendor, "林内特约服务商")
        XCTAssertEqual(saved.totalClaimCost.minorUnits, 12_000)

        // 3) ExtendWarrantyCommand -> 状态跃迁为 .extended
        try await container.commandDispatcher.dispatch(
            ExtendWarrantyCommand(
                warrantyID: saved.id,
                additionalMonths: 12,
                updatedTermsNote: "购买林内延保一年",
                service: container.warrantyTrackingService
            )
        )
        let fetched3 = try await container.warrantyRepository.fetch(byID: draft.id)
        saved = try XCTUnwrap(fetched3)
        XCTAssertEqual(saved.extendedMonths, 12)
        XCTAssertEqual(saved.coverageState, WarrantyCoverageState.extended)

        // 4) 撤销延保与撤销报修
        _ = try await container.commandDispatcher.undo()
        let fetched4 = try await container.warrantyRepository.fetch(byID: draft.id)
        saved = try XCTUnwrap(fetched4)
        XCTAssertEqual(saved.extendedMonths, 0)
        XCTAssertEqual(saved.coverageState, WarrantyCoverageState.expiringSoon)

        _ = try await container.commandDispatcher.undo()
        let fetched5 = try await container.warrantyRepository.fetch(byID: draft.id)
        saved = try XCTUnwrap(fetched5)
        XCTAssertTrue(saved.claims.isEmpty)

        // 5) 重做恢复报修与延保
        _ = try await container.commandDispatcher.redo()
        _ = try await container.commandDispatcher.redo()
        let fetched6 = try await container.warrantyRepository.fetch(byID: draft.id)
        saved = try XCTUnwrap(fetched6)
        XCTAssertEqual(saved.claims.count, 1)
        XCTAssertEqual(saved.extendedMonths, 12)

        // 6) DeleteWarrantyCommand & Undo 完整还原
        try await container.commandDispatcher.dispatch(
            DeleteWarrantyCommand(warrantyID: saved.id, service: container.warrantyTrackingService)
        )
        let deletedCheck = try await container.warrantyRepository.fetch(byID: saved.id)
        XCTAssertNil(deletedCheck)
        _ = try await container.commandDispatcher.undo()
        let fetchedRestored = try await container.warrantyRepository.fetch(byID: saved.id)
        let restored = try XCTUnwrap(fetchedRestored)
        XCTAssertEqual(restored.claims.count, 1)
        XCTAssertEqual(restored.extendedMonths, 12)
    }

    // MARK: - 6. 同订单批量建保原子命令 Undo / Redo

    /// 【业务意图】：验证同订单多件物品通过 `BatchCreateWarrantiesCommand` 批量建立保修，支持单次撤销整批回滚及重做恢复。
    /// 【边界条件】：全内存测试容器隔离执行。
    /// 【副作用说明】：写入内存数据库并触发批量领域事件。
    @MainActor
    func testBatchCreateWarrantiesCommandUndoRedoAndRuleAutoFill() async throws {
        let utc = makeCalendar(timeZoneID: "GMT")
        let now = makeDate(2026, 6, 1, calendar: utc)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: makeTempDirectory(prefix: "WrtBatchDocs"),
            photoDirectoryURL: makeTempDirectory(prefix: "WrtBatchPhotos")
        )

        let tv = AssetEntity(
            id: container.idGenerator.nextID(),
            name: "客厅电视",
            brand: "索尼",
            category: .electronics,
            purchaseDate: now,
            createdAt: now,
            updatedAt: now,
            orderNumber: "JD-BATCH-2026"
        )
        let washer = AssetEntity(
            id: container.idGenerator.nextID(),
            name: "滚筒洗衣机",
            brand: "博世",
            category: .appliance,
            purchaseDate: now,
            createdAt: now,
            updatedAt: now,
            orderNumber: "JD-BATCH-2026"
        )
        try await container.assetRepository.save(tv)
        try await container.assetRepository.save(washer)

        let draft1 = container.warrantyTrackingService.makeDraft(forAsset: tv, referenceDate: now)
        let draft2 = container.warrantyTrackingService.makeDraft(forAsset: washer, referenceDate: now)
        XCTAssertEqual(draft1.appliedRuleCode, "RULE-BRAND-SONY")
        XCTAssertEqual(draft2.appliedRuleCode, "RULE-BRAND-BOSCH")

        let vm = WarrantyViewModel(container: container)
        await vm.reload(showToast: false)
        let created = await vm.batchCreateWarranties([draft1, draft2], orderNumber: "JD-BATCH-2026")
        XCTAssertTrue(created)
        XCTAssertEqual(vm.warranties.count, 2)
        XCTAssertTrue(vm.warranties.allSatisfy { $0.orderNumber == "JD-BATCH-2026" })

        // 单次撤销整批回滚
        _ = await vm.undoLastCommand()
        XCTAssertEqual(vm.warranties.count, 0)

        // 单次重做恢复整批
        _ = await vm.redoLastCommand()
        XCTAssertEqual(vm.warranties.count, 2)
    }

    // MARK: - 7. 报修费用计入持有成本 & 总保障价值计算

    /// 【业务意图】：验证维修费用自动计入资产全生命周期持有成本（`AssetHoldingCostSummary`），并核对总保障价值按资产去重汇总与无保修资产计数。
    /// 【边界条件】：同一资产挂靠两份保单时不重复计入保障价值；报修费用从多份保单累加。
    /// 【副作用说明】：操作内存容器。
    @MainActor
    func testRepairCostIncludedInAssetHoldingCostAndCoveredValueMetrics() async throws {
        let utc = makeCalendar(timeZoneID: "GMT")
        let now = makeDate(2026, 6, 1, calendar: utc)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: makeTempDirectory(prefix: "WrtTcoDocs"),
            photoDirectoryURL: makeTempDirectory(prefix: "WrtTcoPhotos")
        )

        let asset1 = AssetEntity(
            id: container.idGenerator.nextID(),
            name: "中央空调",
            brand: "大金",
            category: .homeSystem,
            purchaseDate: makeDate(2025, 6, 1, calendar: utc),
            purchasePrice: .major(20_000),
            expectedLifespanMonths: 120,
            depreciationMethod: .straightLine,
            createdAt: now,
            updatedAt: now,
            salvageRate: 0.05
        )
        let asset2 = AssetEntity(
            id: container.idGenerator.nextID(),
            name: "实木餐桌",
            category: .furniture,
            purchaseDate: now,
            purchasePrice: .major(5_000),
            createdAt: now,
            updatedAt: now
        )
        try await container.assetRepository.save(asset1)
        try await container.assetRepository.save(asset2)

        // 为 asset1 登记主保修（含 350 元自付维修费）与附加延保（含 150 元维修费）；asset2 无保修
        let w1 = WarrantyRecordEntity(
            id: container.idGenerator.nextID(),
            assetID: asset1.id,
            providerName: "大金官方售后",
            startDate: makeDate(2025, 6, 1, calendar: utc),
            durationMonths: 36,
            createdAt: now,
            updatedAt: now,
            claims: [
                WarrantyClaimRecordEntity(
                    id: UUID(),
                    warrantyID: UUID(),
                    reportedAt: now,
                    issueDescription: "高空外机清洗支架加固",
                    cost: .major(350),
                    status: .resolved,
                    createdAt: now,
                    updatedAt: now
                )
            ]
        )
        let w2 = WarrantyRecordEntity(
            id: container.idGenerator.nextID(),
            assetID: asset1.id,
            providerName: "京东延保",
            coverageType: .extendedPlan,
            startDate: makeDate(2025, 6, 1, calendar: utc),
            durationMonths: 36,
            createdAt: now,
            updatedAt: now,
            extendedMonths: 24,
            claims: [
                WarrantyClaimRecordEntity(
                    id: UUID(),
                    warrantyID: UUID(),
                    reportedAt: now,
                    issueDescription: "线控器按键更换",
                    cost: .major(150),
                    status: .resolved,
                    createdAt: now,
                    updatedAt: now
                )
            ]
        )
        try await container.warrantyRepository.save(w1)
        try await container.warrantyRepository.save(w2)

        let ledgerVM = AssetsLedgerViewModel(container: container)
        await ledgerVM.reload(showToast: false)

        // 报修费用应汇总为 500 元并计入 totalHoldingCost
        XCTAssertEqual(ledgerVM.totalRepairSpend(forAssetID: asset1.id).minorUnits, 50_000)
        let holding = try XCTUnwrap(ledgerVM.holdingCostSummary(forAssetID: asset1.id))
        XCTAssertEqual(holding.repairSpend.minorUnits, 50_000)
        XCTAssertEqual(
            holding.totalHoldingCost.minorUnits,
            holding.accumulatedDepreciation.minorUnits + holding.maintenanceSpend.minorUnits + 50_000
        )

        // 保障价值按资产去重应为 20,000 元（而非 40,000 元），无保修资产计数为 1（asset2）
        let metrics = ledgerVM.warrantyMetricsSummary
        XCTAssertEqual(metrics.totalCoveredValue.minorUnits, 2_000_000)
        XCTAssertEqual(metrics.noWarrantyCount, 1)
    }

    // MARK: - 8. 保修查询引擎：五态筛选、按品类分组、到期日排序

    /// 【业务意图】：验证 `WarrantyQueryEngine` 按五态过滤、按资产品类分组以及到期日升/降序和保障价值排序。
    /// 【边界条件】：纯内存计算。
    /// 【副作用说明】：无副作用。
    func testWarrantyQueryEngineFilterByStateGroupByCategoryAndSortByExpiration() {
        let utc = makeCalendar(timeZoneID: "GMT")
        let ref = makeDate(2026, 6, 1, calendar: utc)
        let engine = WarrantyQueryEngine(
            evaluationStrategy: StandardWarrantyEvaluationStrategy(expiringSoonThresholdDays: 30, calendar: utc)
        )

        let a1 = AssetEntity(id: UUID(), name: "冰箱", category: .appliance, purchasePrice: .major(8000), createdAt: ref, updatedAt: ref)
        let a2 = AssetEntity(id: UUID(), name: "净水器", category: .homeSystem, purchasePrice: .major(4000), createdAt: ref, updatedAt: ref)
        let a3 = AssetEntity(id: UUID(), name: "显示器", category: .electronics, purchasePrice: .major(3000), createdAt: ref, updatedAt: ref)

        let wActive = WarrantyRecordEntity(id: UUID(), assetID: a1.id, providerName: "博世", startDate: makeDate(2025, 1, 1, calendar: utc), durationMonths: 36, createdAt: ref, updatedAt: ref)
        let wExpiring = WarrantyRecordEntity(id: UUID(), assetID: a2.id, providerName: "安吉尔", startDate: makeDate(2025, 6, 15, calendar: utc), durationMonths: 12, createdAt: ref, updatedAt: ref)
        let wExpired = WarrantyRecordEntity(id: UUID(), assetID: a3.id, providerName: "Dell", startDate: makeDate(2024, 1, 1, calendar: utc), durationMonths: 12, createdAt: ref, updatedAt: ref)

        let evaluated = engine.evaluateItems(from: [wActive, wExpiring, wExpired], assets: [a1, a2, a3], rooms: [], asOf: ref)

        // 1) 状态筛选
        XCTAssertEqual(engine.filterItems(evaluated, criteria: WarrantyFilterCriteria(state: .expiringSoon)).count, 1)
        XCTAssertEqual(engine.filterItems(evaluated, criteria: WarrantyFilterCriteria(state: .expired)).count, 1)

        // 2) 到期日升序（2025-01-01 过期 -> 2026-06-15 临期 -> 2028-01-01 在保）
        let asc = engine.sortItems(evaluated, by: .expirationAscending)
        XCTAssertEqual(asc.map(\.assetName), ["显示器", "净水器", "冰箱"])

        // 3) 保障价值降序（8000 -> 4000 -> 3000）
        let byVal = engine.sortItems(evaluated, by: .coveredValueDescending)
        XCTAssertEqual(byVal.map(\.assetName), ["冰箱", "净水器", "显示器"])

        // 4) 按品类分组
        let groups = engine.groupByCategory(from: evaluated, sortOption: .expirationAscending)
        XCTAssertEqual(groups.count, 3)
        XCTAssertEqual(groups.first?.category, .appliance)
        XCTAssertEqual(groups.first?.coveredValue.minorUnits, 800_000)
    }

    // MARK: - 9. 通知提前量排程、深链跳转与领域事件总线广播

    /// 【业务意图】：验证保修本地通知按可配置提前量排程、无保修/已过期记录不排程、深链跳转解析及临期/到期/批量事件触发 `WarrantySensoryObserver`。
    /// 【边界条件】：纯内存通知调度器与固定 UTC 时钟。
    /// 【副作用说明】：操作内存总线与通知替身。
    @MainActor
    func testWarrantyNotificationSchedulingLeadDaysDeepLinkAndDomainEvents() async throws {
        let utc = makeCalendar(timeZoneID: "GMT")
        let now = makeDate(2026, 6, 1, hour: 9, minute: 0, calendar: utc)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: makeTempDirectory(prefix: "WrtNtfDocs"),
            photoDirectoryURL: makeTempDirectory(prefix: "WrtNtfPhotos")
        )

        let expiredFlag = EventCounterBox()
        let expiringFlag = EventCounterBox()
        await container.warrantySensoryObserver.start()
        _ = await container.eventBus.subscribe(WarrantyExpiredDetectedEvent.self) { _ in
            await expiredFlag.increment()
        }
        _ = await container.eventBus.subscribe(WarrantyExpiringSoonDetectedEvent.self) { _ in
            await expiringFlag.increment()
        }

        _ = await container.warrantyNotificationScheduler.requestAuthorization()

        // 1) 提前 15 天可设，到期日 2026-07-01 -> 应在 2026-06-16 与 2026-07-01 排程两条提醒
        let activeWarranty = WarrantyRecordEntity(
            id: container.idGenerator.nextID(),
            assetID: UUID(),
            providerName: "松下官方售后",
            startDate: makeDate(2025, 7, 1, calendar: utc),
            durationMonths: 12,
            createdAt: now,
            updatedAt: now,
            reminderLeadDays: 15,
            isReminderEnabled: true,
            reminderHour: 10,
            reminderMinute: 0
        )
        _ = try await container.warrantyTrackingService.createWarranty(activeWarranty)
        let pending = await container.warrantyNotificationScheduler.pendingReminders()
        XCTAssertEqual(pending.count, 2)
        XCTAssertTrue(container.experienceState.handleDeepLink(URL(string: pending[0].deepLinkURLString)!))
        XCTAssertEqual(container.experienceState.pendingWarrantyID, activeWarranty.id)

        // 2) 0 月无保修 & 已过期保修绝不写入通知队列，且过期记录广播 WarrantyExpiredDetectedEvent
        let expiredWarranty = WarrantyRecordEntity(
            id: container.idGenerator.nextID(),
            assetID: UUID(),
            providerName: "过期厂商",
            startDate: makeDate(2024, 1, 1, calendar: utc),
            durationMonths: 12,
            createdAt: now,
            updatedAt: now
        )
        _ = try await container.warrantyTrackingService.createWarranty(expiredWarranty)
        let expiredCount = await expiredFlag.count
        XCTAssertEqual(expiredCount, 1)
        let pendingAfterExpired = await container.warrantyNotificationScheduler.pendingReminders()
        XCTAssertEqual(pendingAfterExpired.count, 2) // 仍只有 activeWarranty 的两条

        // 3) 临期记录触发 WarrantyExpiringSoonDetectedEvent
        let expiringWarranty = WarrantyRecordEntity(
            id: container.idGenerator.nextID(),
            assetID: UUID(),
            providerName: "临期厂商",
            startDate: makeDate(2025, 6, 15, calendar: utc),
            durationMonths: 12,
            createdAt: now,
            updatedAt: now
        )
        _ = try await container.warrantyTrackingService.createWarranty(expiringWarranty)
        let expiringCount = await expiringFlag.count
        XCTAssertEqual(expiringCount, 1)
    }

    // MARK: - 10. 输入校验防线测试

    /// 【业务意图】：验证保修、报修费用与自定义规则输入校验器能够准确拦截空承保方、超限月数、空故障描述及非法金额。
    /// 【边界条件】：无外部状态依赖。
    /// 【副作用说明】：无副作用。
    func testWarrantyValidationRejectsInvalidInputs() {
        let now = Date()
        let badProvider = WarrantyRecordEntity(
            id: UUID(),
            assetID: UUID(),
            providerName: "   ",
            startDate: now,
            durationMonths: 12,
            createdAt: now,
            updatedAt: now
        )
        XCTAssertThrowsError(try WarrantyValidator.validateWarranty(badProvider))

        let overMonths = WarrantyRecordEntity(
            id: UUID(),
            assetID: UUID(),
            providerName: "大金",
            startDate: now,
            durationMonths: 601,
            createdAt: now,
            updatedAt: now
        )
        XCTAssertThrowsError(try WarrantyValidator.validateWarranty(overMonths))

        let badClaim = WarrantyClaimRecordEntity(
            id: UUID(),
            warrantyID: UUID(),
            reportedAt: now,
            issueDescription: "",
            createdAt: now,
            updatedAt: now
        )
        XCTAssertThrowsError(try WarrantyValidator.validateClaim(badClaim))
        XCTAssertThrowsError(try WarrantyValidator.parseCostAmount(from: "-12.5"))
        XCTAssertThrowsError(try WarrantyValidator.parseCostAmount(from: "abc"))
        XCTAssertEqual(try WarrantyValidator.parseCostAmount(from: "¥128.50")?.minorUnits, 12_850)
        XCTAssertEqual(WarrantyValidator.parseReplacedParts(from: "主板，密封圈、主板 "), ["主板", "密封圈"])
    }
}

/// 【职责说明】：并发安全计数桩，用于验证保修领域事件回调触发次数。
/// 【设计模式】：测试桩 (Test Spy)。
/// 【设计原则】：遵循单一职责原则(SRP)。
private actor EventCounterBox {
    var count: Int = 0
    func increment() { count += 1 }
}
