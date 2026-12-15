import Foundation
import PDFKit
import XCTest
@testable import Hearth

/// 【职责说明】：第 7 步「资产估值与报告导出」专项单元测试套件，覆盖零价/赠品边界、多币种交叉折算与精度守恒、4 种折旧策略交叉及重置/投保档位、四维聚合、估值快照 SwiftData 读写与趋势查询及 Undo/Redo、RFC 4180 CSV 生成与解析、工业蓝图 PDF 跨页与独立凭证附件引用页，以及导出工作室状态机与感官事件闭环。
/// 【设计模式】：契约与数值边界验证测试套件 (Unit & Integration Verification Suite)。
/// 【设计原则】：遵循单一职责原则(SRP)与隔离可重复测试原则（全内存 SwiftData 与临时沙盒目录运行）。
final class ValuationAndExportTests: XCTestCase {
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

    private func makeValuationEngine() -> HouseholdValuationEngine {
        let valuationService = AssetValuationSummaryService(strategies: [
            .straightLine: StraightLineDepreciationStrategy(),
            .decliningBalance: FixedRateDecliningDepreciationStrategy(),
            .doubleDeclining: DoubleDecliningDepreciationStrategy(),
            .none: NoDepreciationStrategy()
        ])
        return HouseholdValuationEngine(
            valuationSummaryService: valuationService,
            warrantyEvaluationStrategy: StandardWarrantyEvaluationStrategy()
        )
    }

    // MARK: - 1. 零价 / 赠品 / 空台账 / 归档边界

    /// 【业务意图】：验证零价、未填购入价赠品、`expectedLifespanMonths == 0`、未来购入日与空台账下的多口径估值边界安全无溢出且不产生负值。
    /// 【边界条件】：涵盖空集合、0 元购入价、`nil` 购入价与归档切换。
    /// 【副作用说明】：纯内存计算。
    func testZeroPriceGiftAndEdgeLifecycleBoundaries() {
        let cal = Calendar(identifier: .gregorian)
        let refDate = cal.date(from: DateComponents(year: 2026, month: 12, day: 8))!
        let futureDate = cal.date(byAdding: .month, value: 3, to: refDate)!
        let engine = makeValuationEngine()

        // 空台账边界
        let emptyReport = engine.buildReport(
            rooms: [],
            assets: [],
            maintenanceTasks: [],
            maintenanceLogs: [],
            warranties: [],
            documents: [],
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            asOf: refDate
        )
        XCTAssertEqual(emptyReport.includedAssetCount, 0)
        XCTAssertEqual(emptyReport.totalOriginalValue.minorUnits, 0)
        XCTAssertEqual(emptyReport.totalResidualValue.minorUnits, 0)
        XCTAssertEqual(emptyReport.totalReplacementCost.minorUnits, 0)
        XCTAssertEqual(emptyReport.recommendedInsuredTotal.minorUnits, 0)
        XCTAssertEqual(emptyReport.retentionRatio, 0.0)

        let zeroGift = AssetEntity(
            id: UUID(),
            name: "开发商赠品智能门锁",
            category: .homeSystem,
            purchaseDate: refDate,
            purchasePrice: .zero(currencyCode: "CNY"),
            expectedLifespanMonths: 60,
            createdAt: refDate,
            updatedAt: refDate
        )
        let nilGift = AssetEntity(
            id: UUID(),
            name: "朋友乔迁赠送挂画",
            category: .furniture,
            purchaseDate: nil,
            purchasePrice: nil,
            expectedLifespanMonths: 0,
            createdAt: refDate,
            updatedAt: refDate
        )
        let futureBought = AssetEntity(
            id: UUID(),
            name: "预售定制实木餐桌",
            category: .furniture,
            purchaseDate: futureDate,
            purchasePrice: .major(6_000),
            expectedLifespanMonths: 120,
            depreciationMethod: .straightLine,
            createdAt: refDate,
            updatedAt: refDate
        )
        let archivedOld = AssetEntity(
            id: UUID(),
            name: "退役旧扫地机",
            category: .appliance,
            purchaseDate: cal.date(byAdding: .year, value: -3, to: refDate),
            purchasePrice: .major(3_000),
            expectedLifespanMonths: 36,
            createdAt: refDate,
            updatedAt: refDate,
            isArchived: true
        )

        let activeOnly = engine.buildReport(
            rooms: [],
            assets: [zeroGift, nilGift, futureBought, archivedOld],
            maintenanceTasks: [],
            maintenanceLogs: [],
            warranties: [],
            documents: [],
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            asOf: refDate
        )

        XCTAssertEqual(activeOnly.includedAssetCount, 3)
        XCTAssertEqual(activeOnly.excludedArchivedCount, 1)
        XCTAssertEqual(activeOnly.zeroPricedAssetCount, 2)
        XCTAssertEqual(activeOnly.totalOriginalValue.minorUnits, 600_000)
        XCTAssertEqual(activeOnly.totalResidualValue.minorUnits, 600_000)
        XCTAssertEqual(activeOnly.totalReplacementCost.minorUnits, 600_000)
        XCTAssertEqual(activeOnly.recommendedInsuredTotal.minorUnits, 600_000)

        let withArchived = engine.buildReport(
            rooms: [],
            assets: [zeroGift, nilGift, futureBought, archivedOld],
            maintenanceTasks: [],
            maintenanceLogs: [],
            warranties: [],
            documents: [],
            includeArchived: true,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            asOf: refDate
        )
        XCTAssertEqual(withArchived.includedAssetCount, 4)
        XCTAssertEqual(withArchived.excludedArchivedCount, 0)
        XCTAssertGreaterThan(withArchived.totalOriginalValue.minorUnits, activeOnly.totalOriginalValue.minorUnits)
    }

    // MARK: - 2. 多币种折算与分账守恒

    /// 【业务意图】：验证 CNY / USD / EUR / JPY 与未识别外币混合资产在人民币和美元结算基准下的交叉汇率折算准确性与分项守恒性。
    /// 【边界条件】：验证未知币种 `"XYZ"` 触发 `1:1` 安全回退并进入 `unsupportedCurrencyCodes`。
    /// 【副作用说明】：纯内存计算。
    func testMultiCurrencyNormalizationAndBreakdownConservation() {
        let cal = Calendar(identifier: .gregorian)
        let refDate = cal.date(from: DateComponents(year: 2026, month: 12, day: 8))!
        let engine = makeValuationEngine()

        let room = RoomEntity(id: UUID(), name: "书房", floorLabel: "2F", category: .study, sortOrder: 1, createdAt: refDate, updatedAt: refDate)

        // 1,000 USD -> 按 7.25 = 7,250 CNY (725_000 分)
        let usdLaptop = AssetEntity(
            id: UUID(),
            roomID: room.id,
            name: "MacBook Pro 16",
            category: .electronics,
            purchaseDate: refDate,
            purchasePrice: .major(1_000, currencyCode: "USD"),
            expectedLifespanMonths: 48,
            depreciationMethod: .doubleDeclining,
            createdAt: refDate,
            updatedAt: refDate
        )
        // 100,000 JPY -> 按 0.048 = 4,800 CNY (480_000 分)
        let jpyCamera = AssetEntity(
            id: UUID(),
            roomID: room.id,
            name: "富士无反相机",
            category: .electronics,
            purchaseDate: refDate,
            purchasePrice: .major(100_000, currencyCode: "JPY"),
            expectedLifespanMonths: 60,
            depreciationMethod: .decliningBalance,
            createdAt: refDate,
            updatedAt: refDate
        )
        // 2,000 CNY -> 200_000 分
        let cnyChair = AssetEntity(
            id: UUID(),
            roomID: room.id,
            name: "人体工学椅",
            category: .furniture,
            purchaseDate: refDate,
            purchasePrice: .major(2_000, currencyCode: "CNY"),
            expectedLifespanMonths: 96,
            depreciationMethod: .straightLine,
            createdAt: refDate,
            updatedAt: refDate
        )
        // 500 XYZ -> 未知币种按 1:1 回退 = 50_000 分
        let unknownCoin = AssetEntity(
            id: UUID(),
            roomID: room.id,
            name: "海外手工收藏品",
            category: .other,
            purchaseDate: refDate,
            purchasePrice: .major(500, currencyCode: "XYZ"),
            expectedLifespanMonths: 120,
            depreciationMethod: .none,
            createdAt: refDate,
            updatedAt: refDate
        )

        let reportCNY = engine.buildReport(
            rooms: [room],
            assets: [usdLaptop, jpyCamera, cnyChair, unknownCoin],
            maintenanceTasks: [],
            maintenanceLogs: [],
            warranties: [],
            documents: [],
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            asOf: refDate
        )

        XCTAssertEqual(reportCNY.baseCurrencyCode, "CNY")
        XCTAssertEqual(reportCNY.totalOriginalValue.minorUnits, 725_000 + 480_000 + 200_000 + 50_000)
        XCTAssertEqual(reportCNY.currencyBreakdowns.count, 4)
        XCTAssertEqual(reportCNY.unsupportedCurrencyCodes, ["XYZ"])

        // 切换为 USD 基准结算：1,000 USD 保持精确 100_000 美分，2,000 CNY 折算约 275.86 USD
        let reportUSD = engine.buildReport(
            rooms: [room],
            assets: [usdLaptop, cnyChair],
            maintenanceTasks: [],
            maintenanceLogs: [],
            warranties: [],
            documents: [],
            includeArchived: false,
            baseCurrencyCode: "USD",
            insuranceTier: .recommendedReplacement,
            asOf: refDate
        )
        XCTAssertEqual(reportUSD.baseCurrencyCode, "USD")
        let usdItem = reportUSD.assetItems.first { $0.asset.id == usdLaptop.id }
        XCTAssertEqual(usdItem?.purchasePrice.minorUnits, 100_000)
        XCTAssertEqual(usdItem?.purchasePrice.currencyCode, "USD")
        let cnyInUSD = reportUSD.assetItems.first { $0.asset.id == cnyChair.id }
        XCTAssertEqual(cnyInUSD?.purchasePrice.minorUnits, Int64((200_000.0 / 7.25).rounded()))
    }

    // MARK: - 3. 折旧策略交叉、重置成本与三档投保口径

    /// 【业务意图】：验证 4 种折旧策略交叉演算、品类通胀重置系数及三档投保方案（基础现值档 <= 推荐重置档 <= 充裕保障档）大小顺序严格成立。
    /// 【边界条件】：使用持有 24 个月的各品类代表设备验证数值精度。
    /// 【副作用说明】：纯内存计算。
    func testCrossDepreciationStrategiesReplacementCostAndInsuranceTiers() {
        let cal = Calendar(identifier: .gregorian)
        let refDate = cal.date(from: DateComponents(year: 2026, month: 12, day: 8))!
        let twoYearsAgo = cal.date(byAdding: .month, value: -24, to: refDate)!
        let engine = makeValuationEngine()

        let fridge = AssetEntity(
            id: UUID(),
            name: "冰箱(直线)",
            category: .appliance,
            purchaseDate: twoYearsAgo,
            purchasePrice: .major(10_000),
            expectedLifespanMonths: 120,
            depreciationMethod: .straightLine,
            createdAt: twoYearsAgo,
            updatedAt: refDate,
            salvageRate: 0.05
        )
        let laptop = AssetEntity(
            id: UUID(),
            name: "笔电(双倍余额)",
            category: .electronics,
            purchaseDate: twoYearsAgo,
            purchasePrice: .major(10_000),
            expectedLifespanMonths: 48,
            depreciationMethod: .doubleDeclining,
            createdAt: twoYearsAgo,
            updatedAt: refDate,
            salvageRate: 0.05
        )
        let piano = AssetEntity(
            id: UUID(),
            name: "钢琴(零折旧)",
            category: .furniture,
            purchaseDate: twoYearsAgo,
            purchasePrice: .major(20_000),
            expectedLifespanMonths: 180,
            depreciationMethod: .none,
            createdAt: twoYearsAgo,
            updatedAt: refDate
        )
        let purifier = AssetEntity(
            id: UUID(),
            name: "新风主机(定率递减)",
            category: .homeSystem,
            purchaseDate: twoYearsAgo,
            purchasePrice: .major(10_000),
            expectedLifespanMonths: 96,
            depreciationMethod: .decliningBalance,
            createdAt: twoYearsAgo,
            updatedAt: refDate,
            salvageRate: 0.05
        )

        let assets = [fridge, laptop, piano, purifier]
        let baseReport = engine.buildReport(
            rooms: [],
            assets: assets,
            maintenanceTasks: [],
            maintenanceLogs: [],
            warranties: [],
            documents: [],
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .residualBaseline,
            asOf: refDate
        )
        let recReport = engine.buildReport(
            rooms: [],
            assets: assets,
            maintenanceTasks: [],
            maintenanceLogs: [],
            warranties: [],
            documents: [],
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            asOf: refDate
        )
        let enhReport = engine.buildReport(
            rooms: [],
            assets: assets,
            maintenanceTasks: [],
            maintenanceLogs: [],
            warranties: [],
            documents: [],
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .enhancedBuffer,
            asOf: refDate
        )

        // 基础现值档应严格等于总残值
        XCTAssertEqual(baseReport.recommendedInsuredTotal.minorUnits, baseReport.totalResidualValue.minorUnits)
        // 三档保额单调递增：base <= rec <= enh
        XCTAssertLessThan(baseReport.recommendedInsuredTotal.minorUnits, recReport.recommendedInsuredTotal.minorUnits)
        XCTAssertLessThan(recReport.recommendedInsuredTotal.minorUnits, enhReport.recommendedInsuredTotal.minorUnits)

        // 零折旧资产残值保持原价，重置成本因家具 +2.5%/yr 通胀大于原价
        let pianoItem = recReport.assetItems.first { $0.asset.id == piano.id }!
        XCTAssertEqual(pianoItem.residualValue.minorUnits, 2_000_000)
        XCTAssertGreaterThan(pianoItem.replacementCost.minorUnits, 2_000_000)

        // 电子设备因 -5%/yr 负通胀，重置成本低于原价
        let laptopItem = recReport.assetItems.first { $0.asset.id == laptop.id }!
        XCTAssertLessThan(laptopItem.replacementCost.minorUnits, 1_000_000)
    }

    // MARK: - 4. 四维聚合守恒（房间 / 品类 / 保修状态 / 维保健康度）

    /// 【业务意图】：验证按房间、按品类、按去重后保修 5 态与按维保健康度 4 档的汇总金额之和严格等于全屋总额。
    /// 【边界条件】：同一资产挂多条保修记录（已过期 + 延保中）按优先级去重取 `.extended`。
    /// 【副作用说明】：纯内存计算。
    func testFourDimensionalAggregationsRoomCategoryWarrantyAndMaintenanceHealth() {
        let cal = Calendar(identifier: .gregorian)
        let refDate = cal.date(from: DateComponents(year: 2026, month: 12, day: 8))!
        let oneYearAgo = cal.date(byAdding: .year, value: -1, to: refDate)!
        let engine = makeValuationEngine()

        let living = RoomEntity(id: UUID(), name: "客厅", floorLabel: "1F", category: .livingRoom, sortOrder: 1, createdAt: refDate, updatedAt: refDate)
        let kitchen = RoomEntity(id: UUID(), name: "厨房", floorLabel: "1F", category: .kitchen, sortOrder: 2, createdAt: refDate, updatedAt: refDate)

        let ac = AssetEntity(
            id: UUID(),
            roomID: living.id,
            name: "中央空调",
            category: .homeSystem,
            purchaseDate: oneYearAgo,
            purchasePrice: .major(25_000),
            expectedLifespanMonths: 120,
            createdAt: oneYearAgo,
            updatedAt: refDate
        )
        let washer = AssetEntity(
            id: UUID(),
            roomID: kitchen.id,
            name: "洗烘一体机",
            category: .appliance,
            purchaseDate: oneYearAgo,
            purchasePrice: .major(7_000),
            expectedLifespanMonths: 96,
            createdAt: oneYearAgo,
            updatedAt: refDate
        )
        let sofa = AssetEntity(
            id: UUID(),
            roomID: living.id,
            name: "真皮沙发",
            category: .furniture,
            purchaseDate: oneYearAgo,
            purchasePrice: .major(12_000),
            expectedLifespanMonths: 120,
            createdAt: oneYearAgo,
            updatedAt: refDate
        )

        // ac 拥有 2 条保修（一条已过期 + 一条延保中），去重后应归入 .extended
        let expiredW = WarrantyRecordEntity(
            id: UUID(),
            assetID: ac.id,
            providerName: "厂商原保",
            coverageType: .manufacturerStandard,
            startDate: cal.date(byAdding: .year, value: -4, to: refDate)!,
            durationMonths: 12,
            createdAt: oneYearAgo,
            updatedAt: refDate
        )
        let extendedW = WarrantyRecordEntity(
            id: UUID(),
            assetID: ac.id,
            providerName: "官方延保",
            coverageType: .extendedPlan,
            startDate: oneYearAgo,
            durationMonths: 36,
            createdAt: oneYearAgo,
            updatedAt: refDate,
            extendedMonths: 24
        )
        // washer 临期（距到期 10 天）
        let soonW = WarrantyRecordEntity(
            id: UUID(),
            assetID: washer.id,
            providerName: "博世",
            coverageType: .manufacturerStandard,
            startDate: cal.date(byAdding: .day, value: 10 - 365, to: refDate)!,
            durationMonths: 12,
            createdAt: oneYearAgo,
            updatedAt: refDate,
            reminderLeadDays: 30
        )

        // ac 有逾期维保任务 -> .overdue；washer 有未来正常任务 -> .healthy；sofa 无任务 -> .unscheduled
        let overdueTask = MaintenanceTaskEntity(
            id: UUID(),
            assetID: ac.id,
            roomID: living.id,
            title: "空调清洗滤网",
            state: .overdue,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 6),
            nextDueDate: cal.date(byAdding: .day, value: -5, to: refDate),
            createdAt: oneYearAgo,
            updatedAt: refDate
        )
        let healthyTask = MaintenanceTaskEntity(
            id: UUID(),
            assetID: washer.id,
            roomID: kitchen.id,
            title: "筒自洁清洁",
            state: .scheduled,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 3),
            nextDueDate: cal.date(byAdding: .day, value: 45, to: refDate),
            reminderLeadDays: 7,
            createdAt: oneYearAgo,
            updatedAt: refDate
        )

        let report = engine.buildReport(
            rooms: [living, kitchen],
            assets: [ac, washer, sofa],
            maintenanceTasks: [overdueTask, healthyTask],
            maintenanceLogs: [],
            warranties: [expiredW, extendedW, soonW],
            documents: [],
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            asOf: refDate
        )

        // 四个维度汇总均与总表严格守恒
        XCTAssertEqual(report.roomBreakdowns.reduce(0) { $0 + $1.assetCount }, 3)
        XCTAssertEqual(report.roomBreakdowns.reduce(0) { $0 + $1.recommendedInsuredTotal.minorUnits }, report.recommendedInsuredTotal.minorUnits)

        XCTAssertEqual(report.categoryBreakdowns.reduce(0) { $0 + $1.assetCount }, 3)
        XCTAssertEqual(report.categoryBreakdowns.reduce(0) { $0 + $1.residualTotal.minorUnits }, report.totalResidualValue.minorUnits)

        XCTAssertEqual(report.warrantyStatusBreakdowns.reduce(0) { $0 + $1.assetCount }, 3)
        XCTAssertEqual(report.warrantyStatusBreakdowns.reduce(0) { $0 + $1.recommendedInsuredTotal.minorUnits }, report.recommendedInsuredTotal.minorUnits)
        XCTAssertTrue(report.warrantyStatusBreakdowns.contains { $0.state == WarrantyCoverageState.extended && $0.assetCount == 1 })
        XCTAssertTrue(report.warrantyStatusBreakdowns.contains { $0.state == WarrantyCoverageState.expiringSoon && $0.assetCount == 1 })
        XCTAssertTrue(report.warrantyStatusBreakdowns.contains { $0.state == WarrantyCoverageState.noWarranty && $0.assetCount == 1 })

        XCTAssertEqual(report.maintenanceHealthBreakdowns.reduce(0) { $0 + $1.assetCount }, 3)
        XCTAssertEqual(report.maintenanceHealthBreakdowns.reduce(0) { $0 + $1.residualTotal.minorUnits }, report.totalResidualValue.minorUnits)
        XCTAssertTrue(report.maintenanceHealthBreakdowns.contains { $0.tier == AssetMaintenanceHealthTier.overdue && $0.assetCount == 1 })
        XCTAssertTrue(report.maintenanceHealthBreakdowns.contains { $0.tier == AssetMaintenanceHealthTier.healthy && $0.assetCount == 1 })
        XCTAssertTrue(report.maintenanceHealthBreakdowns.contains { $0.tier == AssetMaintenanceHealthTier.unscheduled && $0.assetCount == 1 })
    }

    // MARK: - 5. 快照持久化往返、趋势查询与第 8 步只读接口

    /// 【业务意图】：验证 `SwiftDataValuationSnapshotRepository` 落库往返与区间查询、`IValuationSnapshotQueryService.buildTrendSeries` 与 `buildOverviewDigest`，以及 `CaptureValuationSnapshotCommand` / `DeleteValuationSnapshotCommand` 可撤销/重做闭环。
    /// 【边界条件】：运行于纯内存 SwiftData 与固定时钟。
    /// 【副作用说明】：写入隔离测试容器。
    @MainActor
    func testValuationSnapshotPersistenceRoundTripTrendQueryAndUndoRedo() async throws {
        let cal = Calendar(identifier: .gregorian)
        let day1 = cal.date(from: DateComponents(year: 2026, month: 10, day: 1, hour: 10))!
        let day2 = cal.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 10))!

        final class MutableClock: IClock, @unchecked Sendable {
            var current: Date
            init(_ d: Date) { self.current = d }
            func now() -> Date { current }
        }
        let clock = MutableClock(day1)
        let docDir = makeTempDirectory(prefix: "SnapDocs")
        let photoDir = makeTempDirectory(prefix: "SnapPhotos")
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: clock,
            documentDirectoryURL: docDir,
            photoDirectoryURL: photoDir
        )

        _ = try await container.sampleDataSeeder.loadSampleData()

        // 1) 捕获第 1 条历史快照 (day1)
        let cmd1 = CaptureValuationSnapshotCommand(
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            note: "Q4 期初盘点",
            service: container.valuationSnapshotService
        )
        try await container.commandDispatcher.dispatch(cmd1)
        let snap1 = try XCTUnwrap(cmd1.resultSnapshot)
        XCTAssertEqual(snap1.note, "Q4 期初盘点")
        XCTAssertGreaterThan(snap1.totalResidualValue.minorUnits, 0)
        XCTAssertFalse(snap1.roomSummaries.isEmpty)
        XCTAssertFalse(snap1.categorySummaries.isEmpty)

        // 2) 推进时钟至 day2 再捕获第 2 条快照
        clock.current = day2
        let snap2 = try await container.valuationSnapshotService.captureSnapshot(
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            note: "年末投保核验"
        )
        XCTAssertGreaterThan(snap2.capturedAt, snap1.capturedAt)

        // 3) 仓储区间查询与最新快照校验
        let latest = try await container.valuationSnapshotRepository.fetchLatest()
        XCTAssertEqual(latest?.id, snap2.id)

        let range30D = try await container.valuationSnapshotQueryService.fetchHistory(
            range: .last30Days,
            referenceDate: day2
        )
        XCTAssertEqual(range30D.map(\.id), [snap2.id])

        // 4) 第 8 步总览趋势与 Digest 查询接口验证
        let trendAll = try await container.valuationSnapshotQueryService.buildTrendSeries(
            range: .all,
            referenceDate: day2
        )
        XCTAssertEqual(trendAll.points.count, 2)
        XCTAssertEqual(trendAll.points.first?.snapshotID, snap1.id)
        XCTAssertEqual(trendAll.points.last?.snapshotID, snap2.id)

        let digest = try await container.valuationSnapshotQueryService.buildOverviewDigest(
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            trendRange: .all
        )
        XCTAssertEqual(digest.latestSnapshot?.id, snap2.id)
        XCTAssertNotNil(digest.residualChangeSinceLastSnapshot)
        XCTAssertEqual(digest.liveReport.includedAssetCount, snap2.includedAssetCount)

        // 5) 删除命令 + Undo 恢复验证
        let deleteCmd = DeleteValuationSnapshotCommand(
            snapshotID: snap2.id,
            service: container.valuationSnapshotService
        )
        try await container.commandDispatcher.dispatch(deleteCmd)
        let afterDelete = try await container.valuationSnapshotRepository.fetch(byID: snap2.id)
        XCTAssertNil(afterDelete)

        let didUndo = try await container.commandDispatcher.undo()
        XCTAssertTrue(didUndo)
        let afterUndo = try await container.valuationSnapshotRepository.fetch(byID: snap2.id)
        XCTAssertEqual(afterUndo?.note, "年末投保核验")
    }

    // MARK: - 6. CSV 导出格式、BOM、公式注入防御与双向解析

    /// 【业务意图】：验证 `AssetInventoryCSVExporter` 输出 UTF-8 BOM、RFC 4180 转义（含逗号、双引号）、公式注入防御（`=`/`+` 前缀）与 `parsePreviewRows` 无损回读。
    /// 【边界条件】：包含特殊字符品牌名 `=SUM(A1)` 与带逗号标题文档引用。
    /// 【副作用说明】：写入并清理临时 `.csv` 文件。
    func testAssetInventoryCSVExporterRFC4180BOMFormulaDefenseAndPreviewParsing() throws {
        let refDate = Date(timeIntervalSince1970: 1_765_000_000)
        let engine = makeValuationEngine()
        let room = RoomEntity(id: UUID(), name: "1F 客厅", floorLabel: "1F", category: .livingRoom, sortOrder: 1, createdAt: refDate, updatedAt: refDate)

        let trickyAsset = AssetEntity(
            id: UUID(),
            roomID: room.id,
            name: "激光电视, \"旗舰版\"",
            brand: "=SUM(1,2)",
            modelNumber: "L9-PRO",
            serialNumber: "SN-998877",
            category: .electronics,
            purchaseDate: refDate,
            purchasePrice: .major(14_999.5),
            expectedLifespanMonths: 72,
            createdAt: refDate,
            updatedAt: refDate
        )
        let doc = DocumentRecordEntity(
            id: UUID(),
            linkedAssetID: trickyAsset.id,
            title: "京东专票, 第一联",
            documentType: .invoice,
            relativeStoragePath: "inv.pdf",
            mimeType: "application/pdf",
            fileSizeBytes: 1024,
            createdAt: refDate
        )

        let report = engine.buildReport(
            rooms: [room],
            assets: [trickyAsset],
            maintenanceTasks: [],
            maintenanceLogs: [],
            warranties: [],
            documents: [doc],
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            asOf: refDate
        )

        let csvData = AssetInventoryCSVExporter.generateCSVData(report: report)
        XCTAssertTrue(csvData.starts(with: AssetInventoryCSVExporter.utf8BOM))

        let parsed = AssetInventoryCSVExporter.parsePreviewRows(from: csvData)
        XCTAssertEqual(parsed.headers.count, 23)
        XCTAssertEqual(parsed.totalRowCount, 1)
        let row = try XCTUnwrap(parsed.rows.first)
        XCTAssertEqual(row[1], "激光电视, \"旗舰版\"")
        XCTAssertEqual(row[2], "'=SUM(1,2)")
        XCTAssertEqual(row[11], "14999.50")
        XCTAssertTrue(row[22].contains("[DOC-01] 京东专票, 第一联"))

        let tempURL = try AssetInventoryCSVExporter.writeTemporaryCSV(data: csvData, fileNamePrefix: "HearthUnitTest")
        XCTAssertTrue(FileManager.default.fileExists(atPath: tempURL.path))
        try? FileManager.default.removeItem(at: tempURL)
    }

    // MARK: - 7. 蓝图 PDF 跨页排版与独立凭证附件引用页

    /// 【业务意图】：验证 26 件资产跨越多个 A4 页面时 `BlueprintReportExporter` 自动分页无截断，且「保险估值报告」独立生成凭证附件引用附录页与高价值缺发票预警。
    /// 【边界条件】：通过 `PDFKit.PDFDocument` 解析校验页数及核心文案。
    /// 【副作用说明】：纯内存渲染。
    func testAssetInventoryAndInsuranceValuationPDFContentPaginationAndAppendix() throws {
        let cal = Calendar(identifier: .gregorian)
        let refDate = cal.date(from: DateComponents(year: 2026, month: 12, day: 8))!
        let engine = makeValuationEngine()

        let room = RoomEntity(id: UUID(), name: "客厅主区", floorLabel: "1F", category: .livingRoom, sortOrder: 1, createdAt: refDate, updatedAt: refDate)
        var assets: [AssetEntity] = []
        for idx in 1...26 {
            let price = idx == 1 ? MonetaryAmount.major(18_800) : MonetaryAmount.major(Double(idx * 500))
            assets.append(
                AssetEntity(
                    id: UUID(),
                    roomID: room.id,
                    name: "精密家居设备-\(idx)",
                    brand: idx % 2 == 0 ? "USD-Import" : "国产品牌",
                    category: idx % 3 == 0 ? .electronics : .appliance,
                    purchaseDate: cal.date(byAdding: .month, value: -6, to: refDate),
                    purchasePrice: idx % 2 == 0 ? .major(300, currencyCode: "USD") : price,
                    expectedLifespanMonths: 60,
                    createdAt: refDate,
                    updatedAt: refDate
                )
            )
        }
        // 为第 2 件资产绑定文档凭证，故意留第 1 件高价值设备无凭证以触发缺凭证预警
        let doc = DocumentRecordEntity(
            id: UUID(),
            linkedAssetID: assets[1].id,
            title: "进口电器报关及保单凭证",
            documentType: .insurancePolicy,
            relativeStoragePath: "policy.pdf",
            mimeType: "application/pdf",
            fileSizeBytes: 88_000,
            checksumSHA256: "abcdef1234567890abcdef1234567890",
            createdAt: refDate
        )

        let report = engine.buildReport(
            rooms: [room],
            assets: assets,
            maintenanceTasks: [],
            maintenanceLogs: [],
            warranties: [],
            documents: [doc],
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            asOf: refDate
        )

        let options = ValuationExportOptions(
            householdName: "陆家嘴蓝图公馆",
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            includeDocumentAppendix: true,
            includeZeroPriceNotice: true,
            reportNote: "2026 年度投保核验"
        )

        let inventoryPDF = BlueprintReportExporter.generateAssetInventoryPDF(
            report: report,
            documentsCount: 1,
            options: options
        )
        let invDoc = try XCTUnwrap(PDFDocument(data: inventoryPDF))
        XCTAssertGreaterThanOrEqual(invDoc.pageCount, 2)
        let invText = invDoc.string ?? ""
        XCTAssertTrue(invText.contains("陆家嘴蓝图公馆"))
        XCTAssertTrue(invText.contains("DOC-01"))

        let insurancePDF = BlueprintReportExporter.generateInsuranceValuationReportPDF(
            report: report,
            documents: [doc],
            options: options
        )
        let insDoc = try XCTUnwrap(PDFDocument(data: insurancePDF))
        XCTAssertGreaterThanOrEqual(insDoc.pageCount, 3)
        let insText = insDoc.string ?? ""
        XCTAssertTrue(insText.contains("建议投保总额"))
        XCTAssertTrue(insText.contains("进口电器报关及保单凭证"))
        XCTAssertTrue(insText.contains("abcdef"))
        XCTAssertTrue(insText.contains("精密家居设备-1"))
    }

    // MARK: - 8. 领域事件、感官观察者与导出工作室视图模型

    /// 【业务意图】：验证 `ValuationSnapshotCapturedEvent`、`ValuationSnapshotDeletedEvent` 与 `ValuationReportExportedEvent` 驱动 `DocumentVaultSensoryObserver` 触发触觉与音效，并验证 `ValuationExportStudioViewModel` 全格式导出状态机。
    /// 【边界条件】：使用 Spy 替身与内存容器隔离执行。
    /// 【副作用说明】：写入内存数据库并清理临时导出文件。
    @MainActor
    func testValuationEventsSensoryObserverAndExportStudioWorkflow() async throws {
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
        let docDir = makeTempDirectory(prefix: "StudioDocs")
        let photoDir = makeTempDirectory(prefix: "StudioPhotos")
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: now),
            documentDirectoryURL: docDir,
            photoDirectoryURL: photoDir
        )
        _ = try await container.sampleDataSeeder.loadSampleData()

        let hapticSpy = SpyHaptic()
        let audioSpy = SpyAudio()
        let coordinator = SensoryFeedbackCoordinator(
            strategies: [.mechanicalCrisp: hapticSpy],
            fallbackHapticStrategy: hapticSpy,
            audioPool: audioSpy,
            userDefaults: UserDefaults(suiteName: "com.hearth.val.tests.\(UUID().uuidString)")!,
            defaultHapticsEnabled: true,
            defaultSoundEnabled: true,
            defaultProfile: .mechanicalCrisp,
            defaultVolume: 0.9
        )
        let observer = DocumentVaultSensoryObserver(eventBus: container.eventBus, sensoryCoordinator: coordinator)
        await observer.start()

        let studioVM = ValuationExportStudioViewModel(
            container: container,
            initialKind: .assetInventoryCSV
        )
        await studioVM.reloadPreview()
        XCTAssertGreaterThan(studioVM.previewReport.includedAssetCount, 0)

        // 1) 生成 CSV 并开启同步快照
        studioVM.alsoCaptureSnapshot = true
        let csvArtifact = await studioVM.generateSelectedArtifact()
        XCTAssertNotNil(csvArtifact)
        XCTAssertEqual(csvArtifact?.format, .csv)
        if let url = csvArtifact?.fileURL {
            XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
            try? FileManager.default.removeItem(at: url)
        }
        if case .completed = studioVM.phase {
            // 符合预期
        } else {
            XCTFail("导出完成后 phase 应处于 .completed")
        }

        // 验证 FileDocument 包装与 UTType
        if let csvArtifact {
            let payload = studioVM.makeFileExportPayload(for: csvArtifact)
            XCTAssertEqual(payload.contentType, .commaSeparatedText)
            XCTAssertEqual(payload.document.data, csvArtifact.data)
        }

        // 2) 切换为保险估值报告 PDF 并重新生成
        studioVM.resetToConfiguration()
        studioVM.alsoCaptureSnapshot = false
        studioVM.selectedKind = .insuranceValuationReport
        let pdfArtifact = await studioVM.generateSelectedArtifact()
        XCTAssertNotNil(pdfArtifact)
        XCTAssertEqual(pdfArtifact?.format, .pdf)
        XCTAssertGreaterThanOrEqual(pdfArtifact?.pageCount ?? 0, 2)
        if let url = pdfArtifact?.fileURL {
            try? FileManager.default.removeItem(at: url)
        }

        // 3) 删除刚才创建的快照验证删除事件音效
        let snaps = try await container.valuationSnapshotRepository.fetchAll()
        XCTAssertEqual(snaps.count, 1)
        _ = try await container.valuationSnapshotService.deleteSnapshot(id: snaps[0].id)

        try await Task.sleep(nanoseconds: 60_000_000)
        XCTAssertTrue(audioSpy.played.contains(.taskChime))
        XCTAssertTrue(audioSpy.played.contains(.refreshLock))
        XCTAssertTrue(audioSpy.played.contains(.alertPing))
        XCTAssertTrue(hapticSpy.cues.contains(.taskComplete))
        XCTAssertTrue(hapticSpy.cues.contains(.pullRefreshTrigger))

        await observer.stop()
    }
}
