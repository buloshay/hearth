import XCTest

/// 【职责说明】：第 8 步「01 总览仪表盘 + 统计洞察」端到端 UI 自动化测试套件，覆盖空数据引导与示例数据装载、估值口径切换与定格快照、深链唤起导出工作室、统一待办流跨模块直达详情（维保/保修/文档）、健康度模块跳转及统计洞察图表交互。
/// 【设计模式】：UI 端到端行为测试套件 (UI Flow Suite)。
/// 【设计原则】：遵循独立可重复测试原则，通过 `-UITEST_MODE` 纯内存隔离容器运行。
final class OverviewDashboardFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// 确保目标元素滚入避开底部悬浮 `BlueprintTabBar` 与顶栏的安全可点击区域。
    @MainActor
    private func scrollIntoSafeViewport(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 20) {
        let windowHeight = app.windows.firstMatch.frame.height
        let safeBottom = windowHeight - 140
        for _ in 0..<maxSwipes {
            if element.exists && element.isHittable && element.frame.maxY <= safeBottom && element.frame.minY >= 100 {
                return
            }
            app.swipeUp()
        }
    }

    /// 向上回滚查找顶部区域按钮或元素。
    @MainActor
    private func scrollUpToElement(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 8) {
        for _ in 0..<maxSwipes {
            if element.exists && element.isHittable && element.frame.minY >= 90 {
                return
            }
            app.swipeDown()
        }
    }

    /// 【业务意图】：验证从完全空库引导态装载示例数据 -> 家庭估值卡切换口径 -> 定格快照更新趋势图 -> 点击导出工作室直达并关闭闭环。
    /// 【边界条件】：以 `-UITEST_MODE`（空库启动）运行，验证冷启动引导。
    /// 【副作用说明】：纯内存隔离运行。
    @MainActor
    func testOverviewEmptyStateLoadSampleDataMetricSwitchSnapshotAndExportStudio() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_MODE"]
        app.launch()

        // 1. 验证空库首屏引导态及快捷装载示例按钮存在
        let loadSampleBtn = app.buttons["overview.loadSampleDataButton"]
        scrollIntoSafeViewport(loadSampleBtn, in: app)
        XCTAssertTrue(loadSampleBtn.waitForExistence(timeout: 8))
        loadSampleBtn.tap()

        // 2. 示例装载后应渲染家庭估值卡（包含估值切换与快照按钮）
        let captureSnapshotBtn = app.buttons["overview.captureSnapshotButton"]
        XCTAssertTrue(captureSnapshotBtn.waitForExistence(timeout: 8))

        // 3. 切换估值口径：「重置」与「投保」
        let repSegment = app.buttons["overview.metric.replacement"]
        scrollUpToElement(repSegment, in: app)
        XCTAssertTrue(repSegment.waitForExistence(timeout: 6))
        repSegment.tap()

        let insSegment = app.buttons["overview.metric.insured"]
        XCTAssertTrue(insSegment.waitForExistence(timeout: 5))
        insSegment.tap()

        // 4. 点击「定格估值快照」，随后滚至趋势图核验图表存在
        scrollIntoSafeViewport(captureSnapshotBtn, in: app)
        captureSnapshotBtn.tap()

        let trendCanvas = app.otherElements["overview.trendChartCanvas"]
        scrollIntoSafeViewport(trendCanvas, in: app)
        XCTAssertTrue(trendCanvas.exists || app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "家庭资产估值趋势")).firstMatch.exists)

        // 5. 滚回估值卡点击「导出报表工作室」直达模态页并核验关闭
        scrollUpToElement(app.buttons["overview.openExportStudioButton"], in: app)
        let exportStudioBtn = app.buttons["overview.openExportStudioButton"]
        XCTAssertTrue(exportStudioBtn.waitForExistence(timeout: 6))
        exportStudioBtn.tap()

        let generateBtn = app.buttons["exportStudio.generateButton"]
        XCTAssertTrue(generateBtn.waitForExistence(timeout: 8))
        let closeBtn = app.buttons["exportStudio.closeButton"]
        if closeBtn.exists && closeBtn.isHittable {
            closeBtn.tap()
        } else {
            let headerDismiss = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "关闭")).firstMatch
            XCTAssertTrue(headerDismiss.waitForExistence(timeout: 5))
            headerDismiss.tap()
        }
        XCTAssertTrue(app.buttons["overview.refreshButton"].waitForExistence(timeout: 6))
    }

    /// 【业务意图】：验证总览「统一待办流」点击维保待办、保修临期与文档临期分别通过全局深链直达各自模块详情页并返回闭环。
    /// 【边界条件】：使用 `-UITEST_MODE -UITEST_SEED_DEMO` 运行。
    /// 【副作用说明】：纯内存隔离运行。
    @MainActor
    func testOverviewUnifiedTodoDeepLinksToMaintenanceWarrantyAndDocumentDetails() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_MODE", "-UITEST_SEED_DEMO"]
        app.launch()

        let overviewTab = app.buttons["tab.overview"]
        XCTAssertTrue(overviewTab.waitForExistence(timeout: 8))

        // 1. 筛选「维保」待办并点击第一项直达维保详情
        let mntSeg = app.buttons["overview.todoSource.maintenance"]
        scrollIntoSafeViewport(mntSeg, in: app)
        XCTAssertTrue(mntSeg.waitForExistence(timeout: 6))
        mntSeg.tap()

        let firstMntTodo = app.buttons["overview.todoItem.maintenance.0"]
        scrollIntoSafeViewport(firstMntTodo, in: app)
        XCTAssertTrue(firstMntTodo.waitForExistence(timeout: 6))
        firstMntTodo.tap()

        let mntBack = app.buttons["maintenanceDetail.backButton"]
        XCTAssertTrue(mntBack.waitForExistence(timeout: 8))
        mntBack.tap()

        // 切回「01 总览」
        XCTAssertTrue(overviewTab.waitForExistence(timeout: 6))
        overviewTab.tap()

        // 2. 筛选「保修」待办并点击第一项直达保修详情
        let wrtSeg = app.buttons["overview.todoSource.warranty"]
        scrollIntoSafeViewport(wrtSeg, in: app)
        XCTAssertTrue(wrtSeg.waitForExistence(timeout: 6))
        wrtSeg.tap()

        let firstWrtTodo = app.buttons["overview.todoItem.warranty.0"]
        scrollIntoSafeViewport(firstWrtTodo, in: app)
        XCTAssertTrue(firstWrtTodo.waitForExistence(timeout: 6))
        firstWrtTodo.tap()

        let wrtBack = app.buttons["warrantyDetail.backButton"]
        XCTAssertTrue(wrtBack.waitForExistence(timeout: 8))
        wrtBack.tap()

        // 切回「01 总览」
        XCTAssertTrue(overviewTab.waitForExistence(timeout: 6))
        overviewTab.tap()

        // 3. 筛选「文档」待办并点击第一项直达文档详情
        let docSeg = app.buttons["overview.todoSource.document"]
        scrollIntoSafeViewport(docSeg, in: app)
        XCTAssertTrue(docSeg.waitForExistence(timeout: 6))
        docSeg.tap()

        let firstDocTodo = app.buttons["overview.todoItem.document.0"]
        scrollIntoSafeViewport(firstDocTodo, in: app)
        XCTAssertTrue(firstDocTodo.waitForExistence(timeout: 6))
        firstDocTodo.tap()

        let docBack = app.buttons["documentDetail.backButton"]
        XCTAssertTrue(docBack.waitForExistence(timeout: 8))
        docBack.tap()
    }

    /// 【业务意图】：验证健康度三环入口导航、统计洞察区（趋势图时间窗、支出分析分组切换、品类/房间分布切换）及顶栏刷新动作完整闭环。
    /// 【边界条件】：使用 `-UITEST_MODE -UITEST_SEED_DEMO` 运行。
    /// 【副作用说明】：纯内存隔离运行。
    @MainActor
    func testOverviewInsightsChartsHealthModuleNavigationAndRefresh() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_MODE", "-UITEST_SEED_DEMO"]
        app.launch()

        // 1. 切换趋势时间窗「近 1 年」
        let range1Y = app.buttons["overview.trendRange.last1Year"]
        scrollIntoSafeViewport(range1Y, in: app)
        XCTAssertTrue(range1Y.waitForExistence(timeout: 8))
        range1Y.tap()

        // 2. 切换支出分析维度「按品类」与「按房间」
        let expenseByCategory = app.buttons["overview.expenseGroup.category"]
        scrollIntoSafeViewport(expenseByCategory, in: app)
        XCTAssertTrue(expenseByCategory.waitForExistence(timeout: 6))
        expenseByCategory.tap()

        let expenseByRoom = app.buttons["overview.expenseGroup.room"]
        XCTAssertTrue(expenseByRoom.waitForExistence(timeout: 5))
        expenseByRoom.tap()

        // 3. 切换结构分布维度「房间分布」
        let distRoom = app.buttons["overview.distribution.room"]
        scrollIntoSafeViewport(distRoom, in: app)
        XCTAssertTrue(distRoom.waitForExistence(timeout: 6))
        distRoom.tap()

        // 4. 点击分布区跳转资产台账深链按钮并核验切至「02 资产」
        let openAssetsBtn = app.buttons["overview.openAssetsFromDistributionButton"]
        scrollIntoSafeViewport(openAssetsBtn, in: app)
        XCTAssertTrue(openAssetsBtn.waitForExistence(timeout: 6))
        openAssetsBtn.tap()
        XCTAssertTrue(app.buttons["assets.addButton"].waitForExistence(timeout: 8))

        // 5. 返回「01 总览」并点击顶栏「刷新」验证数据刷新反馈（防止并发模拟器焦点干扰丢失点击）
        let overviewTab = app.buttons["tab.overview"]
        XCTAssertTrue(overviewTab.waitForExistence(timeout: 6))
        overviewTab.tap()

        let refreshBtn = app.buttons["overview.refreshButton"]
        if !refreshBtn.waitForExistence(timeout: 4) {
            overviewTab.tap()
            scrollUpToElement(refreshBtn, in: app, maxSwipes: 12)
        }
        XCTAssertTrue(refreshBtn.waitForExistence(timeout: 6))
        refreshBtn.tap()

        let syncToast = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "总览仪表盘已校准")).firstMatch
        XCTAssertTrue(syncToast.waitForExistence(timeout: 6))
    }
}
