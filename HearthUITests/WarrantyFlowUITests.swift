import XCTest

/// 【职责说明】：第 5 步「保修追踪」模块端到端 UI 自动化测试，覆盖从 02 资产 Tab 进入保修总览（按品类分组/状态筛选）并登记含维修商与更换零件的报修日志、资产详情页保修登记与同订单批量建保，以及 01 总览入口跳转。
/// 【设计模式】：UI 端到端行为测试套件 (UI Flow Suite)。
/// 【设计原则】：遵循独立可重复测试原则，通过 `-UITEST_MODE` 隔离内存容器运行。
final class WarrantyFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// 确保目标元素完整滚入避开底部悬浮 `BlueprintTabBar` 与顶部状态栏的安全可点击区域后再触发点击。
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

    /// 【业务意图】：验证从「02 资产」进入「保修总览」-> 切换「按品类」与「临期预警」筛选 -> 进入安吉尔保修详情 -> 登记维修日志（含维修商、更换零件与费用）-> 验证时间线 -> 撤销闭环。
    /// 【边界条件】：使用 `-UITEST_MODE -UITEST_SEED_DEMO` 隔离内存环境运行。
    /// 【副作用说明】：纯内存隔离运行。
    @MainActor
    func testWarrantyOverviewFromAssetsFilterByCategoryAndAddRepairClaimFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_MODE", "-UITEST_SEED_DEMO"]
        app.launch()

        // 1. 切换至「02 资产」页签并点击「保修总览」入口卡
        let assetsTab = app.buttons["tab.assets"]
        XCTAssertTrue(assetsTab.waitForExistence(timeout: 8))
        assetsTab.tap()

        let openOverviewButton = app.buttons["assets.openWarrantyOverviewButton"]
        XCTAssertTrue(openOverviewButton.waitForExistence(timeout: 8))
        scrollIntoSafeViewport(openOverviewButton, in: app)
        openOverviewButton.tap()

        // 2. 确认进入独立保修总览页面并切换「按品类」分组
        let backToAssets = app.buttons["warrantyOverview.backButton"]
        XCTAssertTrue(backToAssets.waitForExistence(timeout: 6))

        let categorySegment = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "按品类")).firstMatch
        XCTAssertTrue(categorySegment.waitForExistence(timeout: 5))
        scrollIntoSafeViewport(categorySegment, in: app)
        categorySegment.tap()

        // 3. 点击「安吉尔官方售后」进入详情页
        let purifierCell = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "安吉尔官方售后")).firstMatch
        XCTAssertTrue(purifierCell.waitForExistence(timeout: 8))
        scrollIntoSafeViewport(purifierCell, in: app)
        purifierCell.tap()

        // 4. 在详情页点击「登记维修日志」，录入维修商、更换零件、故障与费用
        let addClaimButton = app.buttons["warrantyDetail.addClaimButton"]
        XCTAssertTrue(addClaimButton.waitForExistence(timeout: 6))
        scrollIntoSafeViewport(addClaimButton, in: app)
        addClaimButton.tap()

        let vendorField = app.textFields["warrantyClaimEditor.vendorField"]
        XCTAssertTrue(vendorField.waitForExistence(timeout: 6))
        vendorField.tap()
        vendorField.typeText("安吉尔直属服务站\n")

        let issueField = app.textFields["warrantyClaimEditor.issueField"]
        scrollIntoSafeViewport(issueField, in: app)
        issueField.tap()
        issueField.typeText("制水电磁阀通电轻微嗡鸣\n")

        let partsField = app.textFields["warrantyClaimEditor.partsField"]
        scrollIntoSafeViewport(partsField, in: app)
        partsField.tap()
        partsField.typeText("进水电磁阀\n")

        let costField = app.textFields["warrantyClaimEditor.costField"]
        scrollIntoSafeViewport(costField, in: app)
        costField.tap()
        costField.typeText("88")

        let submitClaimButton = app.buttons["warrantyClaimEditor.submitButton"]
        XCTAssertTrue(submitClaimButton.waitForExistence(timeout: 5))
        submitClaimButton.tap()

        // 5. 校验新维修日志出现在详情页时间线上
        let claimText = app.staticTexts["制水电磁阀通电轻微嗡鸣"]
        scrollIntoSafeViewport(claimText, in: app)
        XCTAssertTrue(claimText.waitForExistence(timeout: 6))

        // 6. 顶栏固定，直接点击「返回」并确认可撤销
        let backButton = app.buttons["warrantyDetail.backButton"]
        XCTAssertTrue(backButton.waitForExistence(timeout: 5))
        backButton.tap()

        let undoButton = app.buttons["warrantyOverview.undoButton"]
        XCTAssertTrue(undoButton.waitForExistence(timeout: 6))
        undoButton.tap()
    }

    /// 【业务意图】：验证从「02 资产」进入「客厅中央风管空调」详情页实装保修状态卡 -> 登记新保修单 -> 返回列表点击同单批量登记完成批量建保。
    /// 【边界条件】：使用 `-UITEST_MODE -UITEST_SEED_DEMO`。
    /// 【副作用说明】：纯内存隔离运行。
    @MainActor
    func testAssetDetailWarrantyRegistrationAndBatchOrderFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_MODE", "-UITEST_SEED_DEMO"]
        app.launch()

        let assetsTab = app.buttons["tab.assets"]
        XCTAssertTrue(assetsTab.waitForExistence(timeout: 8))
        assetsTab.tap()

        let acCell = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "客厅中央风管空调")).firstMatch
        XCTAssertTrue(acCell.waitForExistence(timeout: 8))
        scrollIntoSafeViewport(acCell, in: app)
        acCell.tap()

        let detailBack = app.buttons["assetDetail.backButton"]
        XCTAssertTrue(detailBack.waitForExistence(timeout: 6))

        let addWarrantyButton = app.buttons["assetDetail.addWarrantyButton"]
        scrollIntoSafeViewport(addWarrantyButton, in: app)
        XCTAssertTrue(addWarrantyButton.waitForExistence(timeout: 6))
        addWarrantyButton.tap()

        let providerField = app.textFields["warrantyEditor.providerField"]
        XCTAssertTrue(providerField.waitForExistence(timeout: 6))
        let clearButton = app.buttons["清空承保方 / 官方售后 *"]
        if clearButton.exists {
            clearButton.tap()
        }
        providerField.tap()
        providerField.typeText("京东全保修延保中心\n")

        let submitButton = app.buttons["warrantyEditor.submitButton"]
        XCTAssertTrue(submitButton.waitForExistence(timeout: 5))
        submitButton.tap()

        // 返回资产详情页应可看到新增的保修记录（向上回滚至保修卡区，防止卡片下移）
        let newWarrantyRow = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "京东全保修延保中心")).firstMatch
        for _ in 0..<4 where !newWarrantyRow.exists {
            app.swipeUp()
        }
        XCTAssertTrue(newWarrantyRow.waitForExistence(timeout: 6))

        // 收起顶部悬浮成功 Toast，防止遮挡顶部返回按钮点击坐标
        let closeToast = app.buttons["关闭提示"]
        if closeToast.exists && closeToast.isHittable {
            closeToast.tap()
        }

        // 返回资产台账主列表，点击顶部「+」->「同订单批量登记保修」
        XCTAssertTrue(detailBack.waitForExistence(timeout: 5))
        detailBack.tap()
        let addButton = app.buttons["assets.addButton"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 6))
        addButton.tap()

        let batchAction = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "同订单批量登记保修")).firstMatch
        XCTAssertTrue(batchAction.waitForExistence(timeout: 5))
        batchAction.tap()

        let orderField = app.textFields["warrantyBatch.orderField"]
        XCTAssertTrue(orderField.waitForExistence(timeout: 6))
        orderField.tap()
        orderField.typeText("JD-TEST-BATCH-99\n")

        let submitBatchButton = app.buttons["warrantyBatch.submitButton"]
        XCTAssertTrue(submitBatchButton.waitForExistence(timeout: 5))
        submitBatchButton.tap()

        // 批量登记成功后关闭抽屉回到资产列表
        XCTAssertTrue(addButton.waitForExistence(timeout: 6))
    }

    /// 【业务意图】：验证「01 总览」页签挂载的「家庭保修健康度总览」卡片及点击进入独立保修总览页面的完整导航流。
    /// 【边界条件】：使用 `-UITEST_MODE -UITEST_SEED_DEMO`。
    /// 【副作用说明】：纯内存隔离运行。
    @MainActor
    func testOverviewWarrantyHealthCardNavigatesToWarrantyOverview() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_MODE", "-UITEST_SEED_DEMO"]
        app.launch()

        let openFromOverview = app.buttons["overview.openWarrantyOverviewButton"]
        XCTAssertTrue(openFromOverview.waitForExistence(timeout: 8))
        scrollIntoSafeViewport(openFromOverview, in: app)
        openFromOverview.tap()

        let overviewBack = app.buttons["warrantyOverview.backButton"]
        XCTAssertTrue(overviewBack.waitForExistence(timeout: 6))
        let healthHeader = app.staticTexts["全家庭保修健康度总览"]
        XCTAssertTrue(healthHeader.waitForExistence(timeout: 5))
        overviewBack.tap()
        XCTAssertTrue(openFromOverview.waitForExistence(timeout: 5))
    }
}
