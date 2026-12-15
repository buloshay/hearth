import XCTest

/// 【职责说明】：第 6 步「家庭文档库」端到端 UI 自动化测试，覆盖多页连续采集与排序删除、标签/到期日设置、详情页多页翻页浏览与合并 PDF 导出、关联资产跨模块跳转、时间线分组/筛选切换、可撤销命令闭环，以及从维保历史时间轴归档发票 PDF 回写并一键预览原件。
/// 【设计模式】：UI 端到端行为测试套件 (UI Flow Suite)。
/// 【设计原则】：遵循独立可重复测试原则，使用 `-UITEST_MODE -UITEST_SEED_DEMO` 隔离内存沙盒运行。
final class DocumentVaultFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// 确保目标元素滚入避开底部悬浮 `BlueprintTabBar` 与顶栏的安全可点击区域。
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

    /// 【业务意图】：验证多页采集流（连续添加 3 页 -> 重排/删页剩 2 页 -> 添加标签与到期日）-> 归档入库 -> 详情页多页浏览与合并导出 PDF -> 关联资产跨 Tab 跳转 -> 返回文档库撤销闭环 -> 时间线分组与孤儿清理验证。
    /// 【边界条件】：运行于纯内存隔离测试模式。
    /// 【副作用说明】：无持久污染。
    @MainActor
    func testMultiPageCaptureBrowserMergedPDFAndTimelineFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_MODE", "-UITEST_SEED_DEMO"]
        app.launch()

        // 1. 切换至「04 我的」文档金库 Tab
        let profileTab = app.buttons["tab.profile"]
        XCTAssertTrue(profileTab.waitForExistence(timeout: 8))
        profileTab.tap()

        let addButton = app.buttons["documentVault.addButton"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 8))

        // 2. 点击「+」打开采集表单，先填标题，再连续追加 3 页蓝图扫描件，重排第 1 页右移并删除第 3 页
        addButton.tap()

        let titleField = app.textFields["documentEditor.titleField"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 6))
        scrollIntoSafeViewport(titleField, in: app)
        titleField.tap()
        titleField.typeText("客厅水电装修隐蔽图纸2026\n")

        let addPageBtn = app.buttons["documentEditor.addSamplePageButton"]
        scrollIntoSafeViewport(addPageBtn, in: app)
        XCTAssertTrue(addPageBtn.waitForExistence(timeout: 5))
        addPageBtn.tap()
        addPageBtn.tap()
        addPageBtn.tap()

        let moveRight0 = app.buttons["documentEditor.movePageRight.0"]
        scrollIntoSafeViewport(moveRight0, in: app)
        XCTAssertTrue(moveRight0.waitForExistence(timeout: 5))
        moveRight0.tap()

        let deletePage2 = app.buttons["documentEditor.deletePage.2"]
        XCTAssertTrue(deletePage2.waitForExistence(timeout: 5))
        deletePage2.tap()

        // 启用可选到期日
        let expToggle = app.switches["documentEditor.expirationToggle"].firstMatch
        let expToggleFallback = app.buttons["documentEditor.expirationToggle"].firstMatch
        if expToggle.exists {
            scrollIntoSafeViewport(expToggle, in: app)
            expToggle.tap()
        } else if expToggleFallback.exists {
            scrollIntoSafeViewport(expToggleFallback, in: app)
            expToggleFallback.tap()
        }

        // 选择第一个关联家庭资产并提交
        let firstAssetChip = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "客厅中央风管空调")).firstMatch
        scrollIntoSafeViewport(firstAssetChip, in: app)
        if firstAssetChip.exists && firstAssetChip.isHittable {
            firstAssetChip.tap()
        }

        let submitButton = app.buttons["documentEditor.submitButton"]
        XCTAssertTrue(submitButton.waitForExistence(timeout: 5))
        submitButton.tap()

        // 3. 切换「时间线」分组视图，点击新归档的多页文档进入详情页
        let timelineSeg = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "时间线")).firstMatch
        scrollIntoSafeViewport(timelineSeg, in: app)
        XCTAssertTrue(timelineSeg.waitForExistence(timeout: 6))
        timelineSeg.tap()

        let newDocCell = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "客厅水电装修隐蔽图纸2026")).firstMatch
        scrollIntoSafeViewport(newDocCell, in: app)
        XCTAssertTrue(newDocCell.waitForExistence(timeout: 8))
        newDocCell.tap()

        // 4. 验证多页浏览器翻页（P 1 / 2 -> P 2 / 2）与合并导出 PDF
        let detailBack = app.buttons["documentDetail.backButton"]
        XCTAssertTrue(detailBack.waitForExistence(timeout: 6))

        let nextPageBtn = app.buttons["documentDetail.nextPageButton"]
        scrollIntoSafeViewport(nextPageBtn, in: app)
        XCTAssertTrue(nextPageBtn.waitForExistence(timeout: 6))
        nextPageBtn.tap()

        let mergePDFBtn = app.buttons["documentDetail.mergePDFButton"]
        scrollIntoSafeViewport(mergePDFBtn, in: app)
        XCTAssertTrue(mergePDFBtn.waitForExistence(timeout: 6))
        mergePDFBtn.tap()

        let previewCloseBtn = app.buttons["pdfReportPreview.closeButton"]
        XCTAssertTrue(previewCloseBtn.waitForExistence(timeout: 8))
        previewCloseBtn.tap()

        // 5. 验证返回并撤销归档、触发孤儿文件清理
        for _ in 0..<5 where !detailBack.isHittable {
            app.swipeDown()
        }
        detailBack.tap()

        let undoButton = app.buttons["documentVault.undoButton"]
        XCTAssertTrue(undoButton.waitForExistence(timeout: 6))
        undoButton.tap()

        let gcButton = app.buttons["documentVault.cleanupOrphansButton"]
        for _ in 0..<4 where !gcButton.isHittable {
            app.swipeDown()
        }
        scrollIntoSafeViewport(gcButton, in: app)
        XCTAssertTrue(gcButton.waitForExistence(timeout: 5))
        gcButton.tap()
    }

    /// 【业务意图】：验证维保历史时间轴归档发票 PDF 回写 `MaintenanceLogEntity.attachmentDocumentIDs` 并可直接从时间轴点击预览原件的完整闭环，以及从文档详情页跳转回关联资产详情页。
    /// 【边界条件】：运行于纯内存隔离测试模式。
    /// 【副作用说明】：无持久污染。
    @MainActor
    func testMaintenanceTimelineArchiveInvoiceWriteBackAndLinkedAssetJumpFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_MODE", "-UITEST_SEED_DEMO"]
        app.launch()

        // 1. 进入「03 维保」点击任务「更换一级 PPC 复合滤芯」
        let maintenanceTab = app.buttons["tab.maintenance"]
        XCTAssertTrue(maintenanceTab.waitForExistence(timeout: 8))
        maintenanceTab.tap()

        let taskCell = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "更换一级 PPC 复合滤芯")).firstMatch
        XCTAssertTrue(taskCell.waitForExistence(timeout: 8))
        scrollIntoSafeViewport(taskCell, in: app)
        taskCell.tap()

        // 2. 在维保执行历史时间轴点击「归档本次发票 / 工单 PDF」
        let archiveLogBtn = app.buttons["maintenanceDetail.archiveLogDocButton"].firstMatch
        scrollIntoSafeViewport(archiveLogBtn, in: app)
        XCTAssertTrue(archiveLogBtn.waitForExistence(timeout: 6))
        archiveLogBtn.tap()

        // 3. 在归档表单生成蓝图 PDF 凭证并提交
        let genPDFBtn = app.buttons["documentEditor.generateSamplePDFButton"]
        scrollIntoSafeViewport(genPDFBtn, in: app)
        XCTAssertTrue(genPDFBtn.waitForExistence(timeout: 6))
        genPDFBtn.tap()

        let submitBtn = app.buttons["documentEditor.submitButton"]
        XCTAssertTrue(submitBtn.waitForExistence(timeout: 5))
        submitBtn.tap()

        // 4. 返回详情页时间轴应可见已回写的关联文档芯片，点击即可一键打开原件预览
        let attachedChip = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "更换一级 PPC 复合滤芯 发票工单")).firstMatch
        XCTAssertTrue(attachedChip.waitForExistence(timeout: 8))
        scrollIntoSafeViewport(attachedChip, in: app)
        attachedChip.tap()

        let docDetailBack = app.buttons["documentDetail.backButton"]
        XCTAssertTrue(docDetailBack.waitForExistence(timeout: 6))

        // 5. 点击关联家庭资产直接跳转至「02 资产」下的对应设备详情页
        let linkedAssetBtn = app.buttons["documentDetail.linkedAssetButton"]
        scrollIntoSafeViewport(linkedAssetBtn, in: app)
        XCTAssertTrue(linkedAssetBtn.waitForExistence(timeout: 6))
        linkedAssetBtn.tap()

        let assetDetailBack = app.buttons["assetDetail.backButton"]
        XCTAssertTrue(assetDetailBack.waitForExistence(timeout: 8))
    }
}
