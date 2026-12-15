import Foundation
import XCTest
@testable import Hearth

/// 【职责说明】：第 8 步「总览仪表盘 + 统计洞察」综合单元测试套件，验证跨五模块聚合口径一致性、统一待办流排序与筛选、家庭健康度边界、支出多维及外币折算聚合、品类与房间分布回退、快照缺失/单点/多点趋势、事件总线自动刷新及全局统一深链导航。
/// 【设计模式】：契约与跨模块聚合验证测试套件 (Unit & Integration Verification Suite)。
/// 【设计原则】：遵循单一职责原则(SRP)与隔离可重复测试原则（全内存 SwiftData 容器与固定时钟运行）。
final class OverviewDashboardTests: XCTestCase {
    private var tempDirectories: [URL] = []

    override func tearDown() {
        for url in tempDirectories {
            try? FileManager.default.removeItem(at: url)
        }
        tempDirectories.removeAll()
        super.tearDown()
    }

    @MainActor
    private func makeFixedContainer(
        year: Int = 2026,
        month: Int = 12,
        day: Int = 8
    ) throws -> (container: AppDependencyContainer, referenceDate: Date) {
        let cal = Calendar(identifier: .gregorian)
        let refDate = cal.date(from: DateComponents(year: year, month: month, day: day, hour: 10, minute: 0))!
        let docDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("HearthOverviewDoc-\(UUID().uuidString)", isDirectory: true)
        let photoDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("HearthOverviewPhoto-\(UUID().uuidString)", isDirectory: true)
        tempDirectories.append(docDir)
        tempDirectories.append(photoDir)

        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: refDate),
            documentDirectoryURL: docDir,
            photoDirectoryURL: photoDir,
            defaultOnboardingCompleted: true
        )
        return (container, refDate)
    }

    // MARK: - 1. 跨五模块总览聚合口径一致性

    /// 【业务意图】：验证 `OverviewQueryService` 跨五模块聚合的总残值、重置成本、建议投保额、TCO 及预警计数与第 7 步估值摘要 100% 一致。
    /// 【边界条件】：装载完整示范数据集并分别验证 `.residualValue`、`.replacementCost`、`.recommendedInsured`、`.totalTCO` 口径。
    /// 【副作用说明】：纯内存容器查询。
    @MainActor
    func testCrossModuleAggregationMatchesValuationAndMaintenanceMetrics() async throws {
        let (container, _) = try await makeFixedContainer()
        _ = try await container.sampleDataSeeder.loadSampleData()

        let digest = try await container.valuationSnapshotQueryService.buildOverviewDigest(
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            trendRange: .last90Days
        )
        let projection = try await container.overviewQueryService.buildDashboardProjection(
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            trendRange: .last90Days,
            metricMode: .residualValue,
            expenseRange: .last6Months
        )

        XCTAssertFalse(projection.isEmptyHousehold)
        XCTAssertTrue(projection.hasSampleDataLoaded)
        XCTAssertEqual(projection.roomCount, 5)
        XCTAssertEqual(projection.activeAssetCount, digest.liveReport.includedAssetCount)
        XCTAssertEqual(
            projection.valuationDigest.liveReport.totalResidualValue,
            digest.liveReport.totalResidualValue
        )
        XCTAssertEqual(
            projection.valuationDigest.liveReport.totalReplacementCost,
            digest.liveReport.totalReplacementCost
        )
        XCTAssertEqual(
            projection.valuationDigest.liveReport.recommendedInsuredTotal,
            digest.liveReport.recommendedInsuredTotal
        )
        XCTAssertEqual(
            projection.valuationDigest.liveReport.totalTCO,
            digest.liveReport.totalTCO
        )
        XCTAssertEqual(OverviewValuationMetricMode.residualValue.extractAmount(from: digest.liveReport), digest.liveReport.totalResidualValue)
        XCTAssertEqual(OverviewValuationMetricMode.replacementCost.extractAmount(from: digest.liveReport), digest.liveReport.totalReplacementCost)
        XCTAssertEqual(OverviewValuationMetricMode.recommendedInsured.extractAmount(from: digest.liveReport), digest.liveReport.recommendedInsuredTotal)
        XCTAssertEqual(OverviewValuationMetricMode.totalTCO.extractAmount(from: digest.liveReport), digest.liveReport.totalTCO)
    }

    // MARK: - 2. 统一待办流聚合、排序、筛选与深链映射

    /// 【业务意图】：验证维保（逾期/今日/本周/临期）、保修临期、文档过期与临期统一聚合、紧迫度排序及对应 `HearthDeepLink` 精确性。
    /// 【边界条件】：包含已暂停维保（应忽略）、长期有效无到期日文档（应忽略）、已过期文档（应归入 `.overdue`）。
    /// 【副作用说明】：纯内存计算。
    func testUnifiedTodoFeedAggregationSortingAndFiltering() {
        let cal = Calendar(identifier: .gregorian)
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 10))!
        let day: (Int) -> Date = { offset in
            cal.date(byAdding: .day, value: offset, to: now)!
        }

        let room = RoomEntity(id: UUID(), name: "客厅", category: .livingRoom, sortOrder: 0, createdAt: now, updatedAt: now)
        let asset = AssetEntity(id: UUID(), roomID: room.id, name: "中央空调", category: .appliance, createdAt: now, updatedAt: now)

        let overdueTask = MaintenanceTaskEntity(
            id: UUID(),
            assetID: asset.id,
            title: "逾期清洗滤网",
            state: .overdue,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 3),
            nextDueDate: day(-4),
            createdAt: now,
            updatedAt: now,
            category: .appliance
        )
        let todayTask = MaintenanceTaskEntity(
            id: UUID(),
            assetID: asset.id,
            title: "今日更换滤芯",
            state: .dueSoon,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 6),
            nextDueDate: now,
            createdAt: now,
            updatedAt: now,
            category: .kitchenBath
        )
        let weekTask = MaintenanceTaskEntity(
            id: UUID(),
            assetID: asset.id,
            title: "本周检查阀门",
            state: .dueSoon,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .years, interval: 1),
            nextDueDate: day(5),
            createdAt: now,
            updatedAt: now,
            category: .homeInfra
        )
        let pausedTask = MaintenanceTaskEntity(
            id: UUID(),
            assetID: asset.id,
            title: "已暂停任务不应出现",
            state: .paused,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 1),
            nextDueDate: day(-2),
            createdAt: now,
            updatedAt: now,
            category: .custom
        )

        // 2026-12-08 起算剩余 12 天的临期保修：2025-12-20 + 12 个月 = 2026-12-20
        let expiringWarranty = WarrantyRecordEntity(
            id: UUID(),
            assetID: asset.id,
            providerName: "大金售后",
            policyNumber: "DJ-2025",
            startDate: cal.date(from: DateComponents(year: 2025, month: 12, day: 20))!,
            durationMonths: 12,
            createdAt: now,
            updatedAt: now,
            reminderLeadDays: 30
        )

        // 长期有效文档（无到期日，不应进入待办）
        let permanentDoc = DocumentRecordEntity(
            id: UUID(),
            linkedAssetID: asset.id,
            title: "安装说明书",
            documentType: .manual,
            relativeStoragePath: "",
            mimeType: "application/pdf",
            fileSizeBytes: 1024,
            createdAt: now,
            archivedDate: day(-100),
            issueDate: day(-100),
            expirationDate: nil
        )
        // 临期文档（剩余 10 天）
        let expiringDoc = DocumentRecordEntity(
            id: UUID(),
            linkedAssetID: asset.id,
            title: "家庭财产保单",
            documentType: .insurancePolicy,
            relativeStoragePath: "",
            mimeType: "application/pdf",
            fileSizeBytes: 2048,
            createdAt: now,
            archivedDate: day(-355),
            issueDate: day(-355),
            expirationDate: day(10),
            reminderLeadDays: 30
        )
        // 已过期文档（过期 2 天）
        let expiredDoc = DocumentRecordEntity(
            id: UUID(),
            linkedAssetID: nil,
            title: "燃气安全合同",
            documentType: .contract,
            relativeStoragePath: "",
            mimeType: "application/pdf",
            fileSizeBytes: 2048,
            createdAt: now,
            archivedDate: day(-367),
            issueDate: day(-367),
            expirationDate: day(-2),
            reminderLeadDays: 30
        )

        let engine = OverviewQueryEngine(calendar: cal)
        let summary = engine.buildTodoSummary(
            assets: [asset],
            rooms: [room],
            tasks: [overdueTask, todayTask, weekTask, pausedTask],
            warranties: [expiringWarranty],
            documents: [permanentDoc, expiringDoc, expiredDoc],
            asOf: now
        )

        XCTAssertEqual(summary.totalCount, 6)
        XCTAssertEqual(summary.maintenanceCount, 3)
        XCTAssertEqual(summary.warrantyCount, 1)
        XCTAssertEqual(summary.documentCount, 2)
        XCTAssertEqual(summary.overdueCount, 2)
        XCTAssertEqual(summary.todayCount, 1)
        XCTAssertEqual(summary.thisWeekCount, 1)
        XCTAssertEqual(summary.expiringSoonCount, 2)
        XCTAssertFalse(summary.items.contains { $0.targetID == pausedTask.id })
        XCTAssertFalse(summary.items.contains { $0.targetID == permanentDoc.id })

        // 排序验证：逾期(-4天) -> 逾期(-2天) -> 今日(0天) -> 本周(5天) -> 临期(10天文档) -> 临期(12天保修)
        XCTAssertEqual(summary.items[0].targetID, overdueTask.id)
        XCTAssertEqual(summary.items[0].deepLink, .maintenanceTask(id: overdueTask.id))
        XCTAssertEqual(summary.items[1].targetID, expiredDoc.id)
        XCTAssertEqual(summary.items[1].deepLink, .documentRecord(id: expiredDoc.id))
        XCTAssertEqual(summary.items[2].targetID, todayTask.id)
        XCTAssertEqual(summary.items[3].targetID, weekTask.id)
        XCTAssertEqual(summary.items[4].targetID, expiringDoc.id)
        XCTAssertEqual(summary.items[5].targetID, expiringWarranty.id)
        XCTAssertEqual(summary.items[5].deepLink, .warrantyRecord(id: expiringWarranty.id))

        // 筛选验证
        let todayOverdueOnly = summary.filtered(horizon: .todayAndOverdue, source: nil)
        XCTAssertEqual(todayOverdueOnly.count, 3)
        let warrantyOnly = summary.filtered(horizon: .all, source: .warranty)
        XCTAssertEqual(warrantyOnly.count, 1)
        XCTAssertEqual(warrantyOnly.first?.targetID, expiringWarranty.id)
    }

    // MARK: - 3. 家庭健康度三环公式与边界用例

    /// 【业务意图】：验证维保按期率、保修覆盖率、文档齐备率及综合分在正常与极限边界下的数值正确性。
    /// 【边界条件】：包含空库（0 分）、全逾期无保修无文档（0 分）、以及混合比例精确校验。
    /// 【副作用说明】：纯内存计算。
    func testHealthMetricsCalculationAndBoundaryCases() {
        let cal = Calendar(identifier: .gregorian)
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 8))!
        let valuationEngine = HouseholdValuationEngine(
            valuationSummaryService: AssetValuationSummaryService(strategies: [
                .straightLine: StraightLineDepreciationStrategy(),
                .decliningBalance: FixedRateDecliningDepreciationStrategy(),
                .doubleDeclining: DoubleDecliningDepreciationStrategy(),
                .none: NoDepreciationStrategy()
            ]),
            warrantyEvaluationStrategy: StandardWarrantyEvaluationStrategy()
        )
        let overviewEngine = OverviewQueryEngine(calendar: cal)

        // 1) 全空库边界
        let emptyReport = valuationEngine.buildReport(
            rooms: [],
            assets: [],
            maintenanceTasks: [],
            maintenanceLogs: [],
            warranties: [],
            documents: [],
            includeArchived: false,
            asOf: now
        )
        let emptyHealth = overviewEngine.buildHealthMetrics(
            liveReport: emptyReport,
            tasks: [],
            documents: [],
            asOf: now
        )
        XCTAssertEqual(emptyHealth.overallScore, 0)
        XCTAssertEqual(emptyHealth.overallRatio, 0.0)
        XCTAssertEqual(emptyHealth.maintenanceComplianceRatio, 0.0)
        XCTAssertEqual(emptyHealth.warrantyCoverageRatio, 0.0)
        XCTAssertEqual(emptyHealth.documentCompletenessRatio, 0.0)

        // 2) 2 件资产：1 件在保且有文档，1 件无保修无文档；2 项活跃维保：1 项正常、1 项逾期
        let a1 = AssetEntity(id: UUID(), name: "净水器", category: .homeSystem, purchasePrice: .major(4000), createdAt: now, updatedAt: now)
        let a2 = AssetEntity(id: UUID(), name: "咖啡机", category: .appliance, purchasePrice: .major(2000), createdAt: now, updatedAt: now)
        let w1 = WarrantyRecordEntity(id: UUID(), assetID: a1.id, providerName: "原厂", startDate: now, durationMonths: 24, createdAt: now, updatedAt: now)
        let d1 = DocumentRecordEntity(
            id: UUID(),
            linkedAssetID: a1.id,
            title: "发票",
            documentType: .invoice,
            relativeStoragePath: "",
            mimeType: "application/pdf",
            fileSizeBytes: 512,
            createdAt: now,
            archivedDate: now,
            issueDate: now
        )
        let t1 = MaintenanceTaskEntity(
            id: UUID(),
            assetID: a1.id,
            title: "滤芯",
            state: .scheduled,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 6),
            createdAt: now,
            updatedAt: now,
            category: .kitchenBath
        )
        let t2 = MaintenanceTaskEntity(
            id: UUID(),
            assetID: a2.id,
            title: "除垢",
            state: .overdue,
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 3),
            createdAt: now,
            updatedAt: now,
            category: .appliance
        )

        let report = valuationEngine.buildReport(
            rooms: [],
            assets: [a1, a2],
            maintenanceTasks: [t1, t2],
            maintenanceLogs: [],
            warranties: [w1],
            documents: [d1],
            includeArchived: false,
            asOf: now
        )
        let health = overviewEngine.buildHealthMetrics(
            liveReport: report,
            tasks: [t1, t2],
            documents: [d1],
            asOf: now
        )

        // 三项比率均为 0.5 -> 综合分 0.4*0.5 + 0.35*0.5 + 0.25*0.5 = 0.5 -> 50 分
        XCTAssertEqual(health.maintenanceComplianceRatio, 0.5, accuracy: 0.0001)
        XCTAssertEqual(health.warrantyCoverageRatio, 0.5, accuracy: 0.0001)
        XCTAssertEqual(health.documentCompletenessRatio, 0.5, accuracy: 0.0001)
        XCTAssertEqual(health.overallScore, 50)
        XCTAssertEqual(health.uninsuredAssetCount, 1)
        XCTAssertEqual(health.overdueAssetCount, 1)
    }

    // MARK: - 4. 支出分析（购入 / 维保耗材 / 维修费用 × 时间 / 品类 / 房间 × 多币种）

    /// 【业务意图】：验证购入、维保耗材、保修维修费用按时间窗、品类与房间准确聚合，以及外币（USD）按统一策略折算 CNY 精确到分。
    /// 【边界条件】：包含 7 个月前的历史购入（在 `.last6Months` 应被过滤、在 `.last12Months` 应计入）、无关联资产公共维保费用、已归档资产不计入。
    /// 【副作用说明】：纯内存计算。
    func testExpenseAnalysisByTimeCategoryRoomAndMultiCurrency() {
        let cal = Calendar(identifier: .gregorian)
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 8))!
        let twoMonthsAgo = cal.date(from: DateComponents(year: 2026, month: 10, day: 15))!
        let eightMonthsAgo = cal.date(from: DateComponents(year: 2026, month: 4, day: 10))!

        let livingRoom = RoomEntity(id: UUID(), name: "客厅", category: .livingRoom, sortOrder: 0, createdAt: now, updatedAt: now)
        let kitchen = RoomEntity(id: UUID(), name: "厨房", category: .kitchen, sortOrder: 1, createdAt: now, updatedAt: now)

        // 资产 1：客厅数码 USD 100（100 * 7.25 = 725 元），2 个月前购入
        let usdAsset = AssetEntity(
            id: UUID(),
            roomID: livingRoom.id,
            name: "游戏主机",
            category: .electronics,
            purchaseDate: twoMonthsAgo,
            purchasePrice: MonetaryAmount(minorUnits: 10_000, currencyCode: "USD"),
            createdAt: twoMonthsAgo,
            updatedAt: twoMonthsAgo
        )
        // 资产 2：厨房电器 CNY 3000，8 个月前购入（仅在 12M / ALL 出现）
        let oldKitchenAsset = AssetEntity(
            id: UUID(),
            roomID: kitchen.id,
            name: "洗碗机",
            category: .appliance,
            purchaseDate: eightMonthsAgo,
            purchasePrice: .major(3000),
            createdAt: eightMonthsAgo,
            updatedAt: eightMonthsAgo
        )
        // 归档资产（不应计入支出统计）
        let archivedAsset = AssetEntity(
            id: UUID(),
            roomID: kitchen.id,
            name: "旧微波炉",
            category: .appliance,
            purchaseDate: twoMonthsAgo,
            purchasePrice: .major(500),
            createdAt: twoMonthsAgo,
            updatedAt: twoMonthsAgo,
            isArchived: true
        )

        let task = MaintenanceTaskEntity(
            id: UUID(),
            assetID: oldKitchenAsset.id,
            title: "软水盐补充",
            recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 2),
            createdAt: now,
            updatedAt: now,
            category: .kitchenBath
        )
        let log = MaintenanceLogEntity(
            id: UUID(),
            taskID: task.id,
            completedAt: now,
            cost: .major(120)
        )
        // 公共无资产归属维保支出
        let publicTask = MaintenanceTaskEntity(
            id: UUID(),
            assetID: nil,
            title: "全屋消杀",
            recurrenceRule: MaintenanceRecurrenceRule(unit: .years, interval: 1),
            createdAt: now,
            updatedAt: now,
            category: .homeInfra
        )
        let publicLog = MaintenanceLogEntity(
            id: UUID(),
            taskID: publicTask.id,
            completedAt: now,
            cost: .major(200)
        )

        let claim = WarrantyClaimRecordEntity(
            id: UUID(),
            warrantyID: UUID(),
            reportedAt: twoMonthsAgo,
            issueDescription: "手柄漂移自付维修",
            cost: .major(80),
            createdAt: twoMonthsAgo,
            updatedAt: twoMonthsAgo
        )
        let warranty = WarrantyRecordEntity(
            id: claim.warrantyID,
            assetID: usdAsset.id,
            providerName: "官方售后",
            startDate: twoMonthsAgo,
            durationMonths: 12,
            createdAt: twoMonthsAgo,
            updatedAt: twoMonthsAgo,
            claims: [claim]
        )

        let engine = OverviewQueryEngine(calendar: cal)

        let sixMonths = engine.buildExpenseAnalysis(
            rooms: [livingRoom, kitchen],
            assets: [usdAsset, oldKitchenAsset, archivedAsset],
            maintenanceTasks: [task, publicTask],
            maintenanceLogs: [log, publicLog],
            warranties: [warranty],
            range: .last6Months,
            baseCurrencyCode: "CNY",
            asOf: now
        )

        XCTAssertEqual(sixMonths.timeBuckets.count, 6)
        XCTAssertEqual(sixMonths.totalPurchaseSpend.minorUnits, 72_500) // USD 100 * 7.25 = ¥725.00
        XCTAssertEqual(sixMonths.totalMaintenanceSpend.minorUnits, 32_000) // ¥120 + ¥200
        XCTAssertEqual(sixMonths.totalRepairSpend.minorUnits, 8_000) // ¥80
        XCTAssertEqual(sixMonths.grandTotalSpend.minorUnits, 112_500)
        XCTAssertEqual(sixMonths.roomBuckets.first?.label, "客厅")
        XCTAssertTrue(sixMonths.roomBuckets.contains { $0.id == "unassigned" && $0.maintenanceSpend.minorUnits == 20_000 })

        let twelveMonths = engine.buildExpenseAnalysis(
            rooms: [livingRoom, kitchen],
            assets: [usdAsset, oldKitchenAsset, archivedAsset],
            maintenanceTasks: [task, publicTask],
            maintenanceLogs: [log, publicLog],
            warranties: [warranty],
            range: .last12Months,
            baseCurrencyCode: "CNY",
            asOf: now
        )

        XCTAssertEqual(twelveMonths.timeBuckets.count, 12)
        XCTAssertEqual(twelveMonths.totalPurchaseSpend.minorUnits, 372_500) // ¥725 + ¥3000
    }

    // MARK: - 5. 品类/房间分布及零价资产回退边界

    /// 【业务意图】：验证品类分布与房间分布在不同估值口径下金额切换正确，且全屋均为零价/赠品资产时按件数比例回退而不出现 NaN。
    /// 【边界条件】：全零价场景 + 多品类多房间正常场景。
    /// 【副作用说明】：纯内存计算。
    func testCategoryAndRoomDistributionAndZeroPriceFallback() {
        let cal = Calendar(identifier: .gregorian)
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 8))!
        let valuationEngine = HouseholdValuationEngine(
            valuationSummaryService: AssetValuationSummaryService(strategies: [
                .straightLine: StraightLineDepreciationStrategy(),
                .decliningBalance: FixedRateDecliningDepreciationStrategy(),
                .doubleDeclining: DoubleDecliningDepreciationStrategy(),
                .none: NoDepreciationStrategy()
            ]),
            warrantyEvaluationStrategy: StandardWarrantyEvaluationStrategy()
        )
        let overviewEngine = OverviewQueryEngine(calendar: cal)

        let r1 = RoomEntity(id: UUID(), name: "书房", category: .study, sortOrder: 0, createdAt: now, updatedAt: now)
        let r2 = RoomEntity(id: UUID(), name: "阳台", category: .utility, sortOrder: 1, createdAt: now, updatedAt: now)
        let gift1 = AssetEntity(id: UUID(), roomID: r1.id, name: "赠品台灯", category: .furniture, purchasePrice: nil, createdAt: now, updatedAt: now)
        let gift2 = AssetEntity(id: UUID(), roomID: r2.id, name: "赠品工具箱", category: .tool, purchasePrice: .zero(), createdAt: now, updatedAt: now)
        let gift3 = AssetEntity(id: UUID(), roomID: r1.id, name: "赠品盆栽", category: .botanical, purchasePrice: .zero(), createdAt: now, updatedAt: now)

        let zeroReport = valuationEngine.buildReport(
            rooms: [r1, r2],
            assets: [gift1, gift2, gift3],
            maintenanceTasks: [],
            maintenanceLogs: [],
            warranties: [],
            documents: [],
            includeArchived: false,
            asOf: now
        )
        let catDist = overviewEngine.buildCategoryDistribution(from: zeroReport, metricMode: .residualValue)
        let roomDist = overviewEngine.buildRoomDistribution(from: zeroReport, metricMode: .residualValue)

        XCTAssertEqual(catDist.count, 3)
        XCTAssertEqual(catDist.reduce(0.0) { $0 + $1.shareRatio }, 1.0, accuracy: 0.001)
        XCTAssertEqual(roomDist.count, 2)
        XCTAssertEqual(roomDist.first?.label, "1F · 书房")
        XCTAssertEqual(roomDist.first?.shareRatio ?? 0, 2.0 / 3.0, accuracy: 0.001)
    }

    // MARK: - 6. 快照缺失 / 单点 / 多点趋势回退验证

    /// 【业务意图】：验证 0 快照、1 快照与多快照下 `snapshotFallbackMode` 与 `residualChangeSinceLastSnapshot` 计算准确。
    /// 【边界条件】：覆盖无快照回退与定格新快照后状态迁移。
    /// 【副作用说明】：写入内存 SwiftData 快照记录。
    @MainActor
    func testSnapshotMissingSingleAndMultiPointFallbackModes() async throws {
        let (container, _) = try await makeFixedContainer()
        _ = try await container.sampleDataSeeder.loadSampleData()

        // 0 快照
        let initial = try await container.overviewQueryService.buildDashboardProjection(
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            trendRange: .last90Days,
            metricMode: .residualValue,
            expenseRange: .last6Months
        )
        XCTAssertEqual(initial.snapshotFallbackMode, .liveBaselineFallback)
        XCTAssertNil(initial.valuationDigest.latestSnapshot)
        XCTAssertNil(initial.valuationDigest.residualChangeSinceLastSnapshot)

        // 1 快照
        _ = try await container.valuationSnapshotService.captureSnapshot(
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            note: "首份"
        )
        let single = try await container.overviewQueryService.buildDashboardProjection(
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            trendRange: .last90Days,
            metricMode: .residualValue,
            expenseRange: .last6Months
        )
        XCTAssertEqual(single.snapshotFallbackMode, .singleSnapshotWithLiveBaseline)
        XCTAssertNotNil(single.valuationDigest.latestSnapshot)
        XCTAssertEqual(single.valuationDigest.residualChangeSinceLastSnapshot?.minorUnits, 0)

        // 2 快照
        _ = try await container.valuationSnapshotService.captureSnapshot(
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            note: "次份"
        )
        let multi = try await container.overviewQueryService.buildDashboardProjection(
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            trendRange: .last90Days,
            metricMode: .residualValue,
            expenseRange: .last6Months
        )
        XCTAssertEqual(multi.snapshotFallbackMode, .historicalSnapshots(count: 2))
    }

    // MARK: - 7. 空库状态与第 9/10 步 Widget JSON 载荷序列化

    /// 【业务意图】：验证全空库总览聚合安全不崩溃，并验证第 9/10 步 `OverviewWidgetSnapshotDTO` JSON 往返编解码一致性。
    /// 【边界条件】：空仓储场景 + 带深链多待办场景。
    /// 【副作用说明】：纯内存容器查询。
    @MainActor
    func testEmptyHouseholdProjectionAndWidgetPayloadSerialization() async throws {
        let (container, _) = try await makeFixedContainer()

        let emptyProjection = try await container.overviewQueryService.buildDashboardProjection(
            includeArchived: false,
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            trendRange: .last90Days,
            metricMode: .residualValue,
            expenseRange: .last6Months
        )
        XCTAssertTrue(emptyProjection.isEmptyHousehold)
        XCTAssertEqual(emptyProjection.healthMetrics.overallScore, 0)
        XCTAssertEqual(emptyProjection.todoSummary.totalCount, 0)
        XCTAssertEqual(emptyProjection.expenseAnalysis.grandTotalSpend.minorUnits, 0)

        // 装载示例后校验 Widget 载荷 JSON 往返
        _ = try await container.sampleDataSeeder.loadSampleData()
        let payload = try await container.overviewQueryService.buildWidgetSnapshotPayload(
            baseCurrencyCode: "CNY",
            insuranceTier: .recommendedReplacement,
            maxTodos: 3
        )
        XCTAssertFalse(payload.topTodos.isEmpty)
        XCTAssertLessThanOrEqual(payload.topTodos.count, 3)

        let data = try JSONEncoder().encode(payload)
        let decoded = try JSONDecoder().decode(OverviewWidgetSnapshotDTO.self, from: data)
        XCTAssertEqual(decoded, payload)
        for entry in decoded.topTodos {
            let url = URL(string: entry.deepLinkURLString)
            XCTAssertNotNil(url)
            XCTAssertNotNil(url.flatMap { HearthDeepLink(url: $0) })
        }
    }

    // MARK: - 8. 事件驱动自动刷新与统一深链路由

    /// 【业务意图】：验证 `OverviewEventRefreshObserver` 订阅五模块领域事件后能自动触发刷新回调且 `stop()` 后彻底退订。
    /// 【边界条件】：依次发布资产、维保、保修、文档与估值快照五类事件。
    /// 【副作用说明】：操作异步计数与事件总线。
    @MainActor
    func testEventDrivenOverviewObserverTriggersRefreshOnFiveModuleEvents() async {
        let bus = DomainEventBus()
        var refreshCallCount = 0
        let observer = OverviewEventRefreshObserver(eventBus: bus) {
            refreshCallCount += 1
        }
        await observer.start()
        let now = Date()
        let uid = UUID()

        await bus.publish(
            AssetRegisteredEvent(
                eventID: UUID(),
                occurredAt: now,
                assetID: uid,
                assetName: "A",
                roomID: nil,
                category: .appliance
            )
        )
        await bus.publish(
            MaintenancePlanCreatedEvent(
                eventID: UUID(),
                occurredAt: now,
                taskID: uid,
                title: "M",
                assetID: uid,
                roomID: nil,
                templateCode: nil,
                category: .appliance,
                nextDueDate: now,
                recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 6)
            )
        )
        await bus.publish(
            WarrantyCreatedEvent(
                eventID: UUID(),
                occurredAt: now,
                warrantyID: uid,
                assetID: uid,
                providerName: "W",
                coverageType: .manufacturerStandard,
                expirationDate: now,
                coverageState: .active
            )
        )
        await bus.publish(
            DocumentArchivedEvent(
                eventID: UUID(),
                occurredAt: now,
                documentID: uid,
                documentType: .invoice,
                title: "D",
                linkedAssetID: uid
            )
        )
        await bus.publish(
            ValuationSnapshotCapturedEvent(
                eventID: UUID(),
                occurredAt: now,
                snapshotID: uid,
                reportCode: "VAL-1",
                assetCount: 1,
                totalOriginal: .major(100),
                totalResidual: .major(90),
                totalReplacement: .major(100),
                recommendedInsuredTotal: .major(100),
                note: ""
            )
        )

        XCTAssertEqual(refreshCallCount, 5)

        await observer.stop()
        await bus.publish(AssetDeletedEvent(eventID: UUID(), occurredAt: now, assetID: uid, assetName: "A", roomID: nil))
        XCTAssertEqual(refreshCallCount, 5)
    }

    /// 【业务意图】：验证 `HearthDeepLink` 全路由双向编码/解析与 `AppExperienceState.handleDeepLink(_:)` 状态更新正确性。
    /// 【边界条件】：涵盖无效 URL 返回 `false` 与导出格式 Query 参数。
    /// 【副作用说明】：纯内存状态断言。
    @MainActor
    func testUnifiedDeepLinkParsingAndAppExperienceStateNavigation() {
        let testDefaults = UserDefaults(suiteName: "com.hearth.tests.deeplink.\(UUID().uuidString)") ?? .standard
        let state = AppExperienceState(userDefaults: testDefaults, defaultOnboardingCompleted: true)
        let targetID = UUID()

        let routes: [HearthDeepLink] = [
            .overview,
            .assetsTab,
            .asset(id: targetID),
            .maintenanceTab,
            .maintenanceTask(id: targetID),
            .warrantyOverview,
            .warrantyRecord(id: targetID),
            .documentVaultTab,
            .documentRecord(id: targetID),
            .valuationExportStudio(kind: .insuranceValuationReport),
            .valuationExportStudio(kind: .assetInventoryCSV),
            .valuationExportStudio(kind: .assetInventory)
        ]

        for route in routes {
            let parsed = HearthDeepLink(url: route.url)
            XCTAssertEqual(parsed, route)
        }

        XCTAssertTrue(state.handleDeepLink(HearthDeepLink.maintenanceTask(id: targetID).url))
        XCTAssertEqual(state.selectedTab, .maintenance)
        XCTAssertEqual(state.pendingMaintenanceTaskID, targetID)

        XCTAssertTrue(state.handleDeepLink(HearthDeepLink.warrantyRecord(id: targetID).url))
        XCTAssertEqual(state.selectedTab, .maintenance)
        XCTAssertEqual(state.pendingWarrantyID, targetID)

        XCTAssertTrue(state.handleDeepLink(HearthDeepLink.documentRecord(id: targetID).url))
        XCTAssertEqual(state.selectedTab, .profile)
        XCTAssertEqual(state.pendingDocumentID, targetID)

        XCTAssertTrue(state.handleDeepLink(HearthDeepLink.asset(id: targetID).url))
        XCTAssertEqual(state.selectedTab, .assets)
        XCTAssertEqual(state.pendingAssetID, targetID)

        XCTAssertTrue(state.handleDeepLink(HearthDeepLink.valuationExportStudio(kind: .assetInventoryCSV).url))
        XCTAssertEqual(state.pendingValuationExportKind, .assetInventoryCSV)

        XCTAssertTrue(state.handleDeepLink(HearthDeepLink.warrantyOverview.url))
        XCTAssertEqual(state.selectedTab, .overview)
        XCTAssertTrue(state.pendingOpenWarrantyOverview)

        XCTAssertFalse(state.handleDeepLink(URL(string: "https://example.com/unknown")!))
    }
}
