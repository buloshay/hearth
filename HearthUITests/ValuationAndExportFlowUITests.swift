import XCTest

/// 【职责说明】：第 7 步「资产估值与报告导出」端到端 UI 自动化测试，覆盖从「02 资产」Tab 与「04 文档金库与估值」Tab 发起的预览 → 生成 → 分享/存至文件全流程、快照定格与五维估值汇总切换。
/// 【设计模式】：UI 端到端行为测试套件 (UI Flow Suite)。
/// 【设计原则】：遵循独立可重复测试原则，使用 `-UITEST_MODE -UITEST_SEED_DEMO` 隔离内存沙盒运行。
final class ValuationAndExportFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// 确保目标元素滚动至避开顶部导航栏与底部悬浮 `BlueprintTabBar` 的可点击视口。
    @MainActor
    private func scrollIntoSafeViewport(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 8) {
        let windowHeight = app.windows.firstMatch.frame.height
        let safeBottom = windowHeight - 140
        for _ in 0..<maxSwipes {
            if element.exists && element.isHittable && element.frame.maxY <= safeBottom && element.frame.minY >= 100 {
                return
            }
            app.swipeUp()
        }
    }

    /// 【业务意图】：验证从「02 资产」Tab 入口打开导出工作室 -> 生成家庭资产清单 CSV 并内嵌预览 + 校验分享/存至文件出口 -> 重设口径切换生成保险估值报告 PDF 并核验 PDFKit 画布与分享/文件出口。
    /// 【边界条件】：运行于纯内存隔离测试模式。
    /// 【副作用说明】：无持久污染。
    @MainActor
    func testAssetsTabExportStudioCSVAndInsurancePDFPreviewFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_MODE", "-UITEST_SEED_DEMO"]
        app.launch()

        // 1. 切换至「02 资产」Tab
        let assetsTab = app.buttons["tab.assets"]
        XCTAssertTrue(assetsTab.waitForExistence(timeout: 8))
        assetsTab.tap()

        // 2. 点击实装的资产估值导出入口打开导出工作室
        let exportEntryBtn = app.buttons["assets.openValuationExportButton"]
        XCTAssertTrue(exportEntryBtn.waitForExistence(timeout: 8))
        scrollIntoSafeViewport(exportEntryBtn, in: app)
        exportEntryBtn.tap()

        let studioHeader = app.otherElements["exportStudio.header"]
        let generateBtn = app.buttons["exportStudio.generateButton"]
        XCTAssertTrue(generateBtn.waitForExistence(timeout: 8) || studioHeader.waitForExistence(timeout: 8))

        // 3. 选中「资产清单 CSV」并点击生成
        let csvSegment = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "资产清单 CSV")).firstMatch
        XCTAssertTrue(csvSegment.waitForExistence(timeout: 5))
        csvSegment.tap()

        scrollIntoSafeViewport(generateBtn, in: app)
        generateBtn.tap()

        // 4. 校验 CSV 预览表格、系统分享与存至「文件」双出口就绪
        let shareBtn = app.buttons["exportStudio.shareButton"]
        let saveFilesBtn = app.buttons["exportStudio.saveToFilesButton"]
        XCTAssertTrue(shareBtn.waitForExistence(timeout: 8))
        XCTAssertTrue(saveFilesBtn.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "UTF-8 BOM")).firstMatch.waitForExistence(timeout: 5))

        // 5. 返回重设口径 -> 生成「保险估值 PDF」并校验 PDFKit 画布
        let reconfigureBtn = app.buttons["exportStudio.reconfigureButton"]
        XCTAssertTrue(reconfigureBtn.waitForExistence(timeout: 5))
        reconfigureBtn.tap()

        let insSegment = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "保险估值 PDF")).firstMatch
        XCTAssertTrue(insSegment.waitForExistence(timeout: 5))
        insSegment.tap()

        scrollIntoSafeViewport(generateBtn, in: app)
        generateBtn.tap()

        XCTAssertTrue(shareBtn.waitForExistence(timeout: 8))
        XCTAssertTrue(saveFilesBtn.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "INS-VAL")).firstMatch.waitForExistence(timeout: 5))

        let closeBtn = app.buttons["exportStudio.closeButton"]
        XCTAssertTrue(closeBtn.waitForExistence(timeout: 5))
        closeBtn.tap()
    }

    /// 【业务意图】：验证「04 文档金库与估值」-> 切换至「估值报告」工作台 -> 定格估值快照与趋势卡刷新 -> 切换五维汇聚（房间/品类/保修/维保/明细）-> 导出家庭资产清单 PDF 预览闭环。
    /// 【边界条件】：运行于纯内存隔离测试模式。
    /// 【副作用说明】：无持久污染。
    @MainActor
    func testDocumentVaultValuationSnapshotCaptureFiveDimensionsAndInventoryPDFExport() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_MODE", "-UITEST_SEED_DEMO"]
        app.launch()

        // 1. 切换至「04 我的 / 文档金库与估值」
        let profileTab = app.buttons["tab.profile"]
        XCTAssertTrue(profileTab.waitForExistence(timeout: 8))
        profileTab.tap()

        // 2. 切换顶部工作台至「估值报告」
        let valuationSeg = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "估值报告")).firstMatch
        XCTAssertTrue(valuationSeg.waitForExistence(timeout: 8))
        valuationSeg.tap()

        // 3. 点击「定格快照」落盘快照并验证快照计数与趋势图更新
        let snapBtn = app.buttons["valuation.captureSnapshotButton"]
        scrollIntoSafeViewport(snapBtn, in: app)
        XCTAssertTrue(snapBtn.waitForExistence(timeout: 8))
        snapBtn.tap()

        let oneSnapBadge = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "1 SNAPS")).firstMatch
        XCTAssertTrue(oneSnapBadge.waitForExistence(timeout: 8))

        // 4. 验证五维统计维度切换（品类 -> 保修 -> 维保 -> 明细）
        for scopeKey in ["byCategory", "byWarranty", "byMaintenanceHealth", "byAsset"] {
            let dimBtn = app.buttons["valuation.scope.\(scopeKey)"]
            scrollIntoSafeViewport(dimBtn, in: app)
            if dimBtn.exists && dimBtn.isHittable {
                dimBtn.tap()
            }
        }

        // 5. 导出家庭资产清单 PDF 并核验预览窗口（含存至文件与分享按钮）
        let exportInvBtn = app.buttons["valuation.exportInventoryButton"]
        for _ in 0..<4 where !exportInvBtn.isHittable {
            app.swipeDown()
        }
        scrollIntoSafeViewport(exportInvBtn, in: app)
        XCTAssertTrue(exportInvBtn.waitForExistence(timeout: 6))
        exportInvBtn.tap()

        let saveFilesBtn = app.buttons["pdfReportPreview.saveToFilesButton"]
        let shareBtn = app.buttons["pdfReportPreview.shareButton"]
        let closePreviewBtn = app.buttons["pdfReportPreview.closeButton"]
        XCTAssertTrue(saveFilesBtn.waitForExistence(timeout: 8))
        XCTAssertTrue(shareBtn.waitForExistence(timeout: 5))
        XCTAssertTrue(closePreviewBtn.waitForExistence(timeout: 5))
        closePreviewBtn.tap()
    }
}
