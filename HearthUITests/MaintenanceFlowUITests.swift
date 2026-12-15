import XCTest

/// 【职责说明】：第 4 步「维保计划与提醒」模块端到端 UI 自动化测试，覆盖维保待办打卡主流程、日历/模板库下发与撤销、以及资产详情页维保联动下发流程。
/// 【设计模式】：UI 端到端行为测试套件 (UI Flow Suite)。
/// 【设计原则】：遵循独立可重复测试原则，通过 `-UITEST_MODE -UITEST_SEED_DEMO` 隔离内存容器运行。
final class MaintenanceFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// 确保元素完整滚入避开底部悬浮 `BlueprintTabBar` 与顶部状态栏的安全可点区域后再触发点击。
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

    /// 【业务意图】：验证「03 维保」页签下：进入逾期任务详情 -> 完成维保打卡（填耗材与费用）-> 返回切换日历视角 -> 切换模板库一键下发计划 -> 撤销操作闭环。
    /// 【边界条件】：使用 `-UITEST_MODE -UITEST_SEED_DEMO` 隔离内存环境运行，跳过系统通知弹窗。
    /// 【副作用说明】：纯内存隔离运行。
    @MainActor
    func testMaintenanceTodoCheckInAndCalendarTemplateFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_MODE", "-UITEST_SEED_DEMO"]
        app.launch()

        // 1. 切换至「03 维保」页签
        let maintenanceTab = app.buttons["tab.maintenance"]
        XCTAssertTrue(maintenanceTab.waitForExistence(timeout: 8))
        maintenanceTab.tap()

        // 2. 点击逾期任务「更换一级 PPC 复合滤芯」进入计划详情页
        let ppFilterCell = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "更换一级 PPC 复合滤芯")).firstMatch
        XCTAssertTrue(ppFilterCell.waitForExistence(timeout: 8))
        scrollIntoSafeViewport(ppFilterCell, in: app)
        ppFilterCell.tap()

        // 3. 在详情页点击「完成本次维保打卡」
        let checkInButton = app.buttons["maintenanceDetail.checkInButton"]
        XCTAssertTrue(checkInButton.waitForExistence(timeout: 6))
        scrollIntoSafeViewport(checkInButton, in: app)
        checkInButton.tap()

        // 4. 在打卡表单录入实耗费用并提交
        let costField = app.textFields["maintenanceCheckIn.costField"]
        XCTAssertTrue(costField.waitForExistence(timeout: 6))
        scrollIntoSafeViewport(costField, in: app)
        costField.tap()
        costField.typeText("149")

        let submitCheckIn = app.buttons["maintenanceCheckIn.submitButton"]
        XCTAssertTrue(submitCheckIn.waitForExistence(timeout: 5))
        submitCheckIn.tap()

        // 5. 返回列表前确认详情页回到顶部并返回
        let backButton = app.buttons["maintenanceDetail.backButton"]
        for _ in 0..<4 where !backButton.isHittable {
            app.swipeDown()
        }
        XCTAssertTrue(backButton.waitForExistence(timeout: 6))
        backButton.tap()

        // 6. 切换至「日历」视角，核对工程日历渲染正常
        let calendarSegment = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "日历")).firstMatch
        XCTAssertTrue(calendarSegment.waitForExistence(timeout: 6))
        calendarSegment.tap()
        let backToTodayBtn = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "回到今日")).firstMatch
        XCTAssertTrue(backToTodayBtn.waitForExistence(timeout: 5))

        // 7. 切换至「模板库」视角，一键下发「空调/风管机回风口滤网清洗」为维保计划
        let templateSegment = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "模板库")).firstMatch
        XCTAssertTrue(templateSegment.waitForExistence(timeout: 5))
        templateSegment.tap()

        let deployButton = app.buttons["maintenance.template.deploy.TPL-AC-COIL"]
        XCTAssertTrue(deployButton.waitForExistence(timeout: 6))
        scrollIntoSafeViewport(deployButton, in: app)
        deployButton.tap()

        let savePlanButton = app.buttons["maintenancePlanEditor.submitButton"]
        XCTAssertTrue(savePlanButton.waitForExistence(timeout: 6))
        savePlanButton.tap()

        // 8. 验证顶栏「撤销」按钮可用且可触发撤销
        let undoButton = app.buttons["maintenance.undoButton"]
        XCTAssertTrue(undoButton.waitForExistence(timeout: 6))
        undoButton.tap()
    }

    /// 【业务意图】：验证从「02 资产」进入资产详情页，滚动至「关联周期维保计划」真实卡片并点击「为本设备下发维保计划」完成保存联动。
    /// 【边界条件】：使用 `-UITEST_MODE -UITEST_SEED_DEMO`。
    /// 【副作用说明】：纯内存隔离运行。
    @MainActor
    func testAssetDetailMaintenanceLinkageDispatchFlow() throws {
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

        XCTAssertTrue(app.buttons["assetDetail.backButton"].waitForExistence(timeout: 6))

        let dispatchButton = app.buttons["assetDetail.dispatchMaintenanceButton"]
        scrollIntoSafeViewport(dispatchButton, in: app)
        XCTAssertTrue(dispatchButton.waitForExistence(timeout: 6))
        dispatchButton.tap()

        let titleField = app.textFields["maintenancePlanEditor.titleField"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 6))
        titleField.tap()
        titleField.typeText("中央空调外机翅片冲洗")

        let saveButton = app.buttons["maintenancePlanEditor.submitButton"]
        XCTAssertTrue(saveButton.waitForExistence(timeout: 5))
        saveButton.tap()

        // 保存后返回详情页应可看到新增的维保计划标题
        let newPlanRow = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "中央空调外机翅片冲洗")).firstMatch
        XCTAssertTrue(newPlanRow.waitForExistence(timeout: 6))
    }
}
