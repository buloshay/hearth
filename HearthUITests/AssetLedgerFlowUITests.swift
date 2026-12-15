import XCTest

/// 【职责说明】：第 3 步「资产台账」模块端到端 UI 自动化测试，覆盖列表浏览/搜索切换、物品详情展示与新建资产全流程。
/// 【设计模式】：UI 端到端行为测试套件 (UI Flow Suite)。
/// 【设计原则】：遵循独立可重复测试原则，通过 `-UITEST_MODE` 隔离内存容器运行。
final class AssetLedgerFlowUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// 【业务意图】：确保目标元素完整滚入避开底部悬浮 `BlueprintTabBar` 与顶部状态栏的安全可点击区域后再触发点击。
    /// 【边界条件】：最多向上轻扫 `maxSwipes` 次，避免在列表未出现前提前空滑。
    /// 【副作用说明】：在 UI 测试窗口中触发滚动手势。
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

    /// 【业务意图】：验证从空台账切换至「02 资产」-> 一键装载示例数据 -> 按空间/全量清单切换 -> 搜索过滤的列表主流程。
    /// 【边界条件】：使用 `-UITEST_MODE` 启动隔离空白内存库。
    /// 【副作用说明】：仅运行于内存沙盒实例，不污染真机/常规模拟器数据。
    @MainActor
    func testAssetsListSeedToggleAndSearchFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_MODE"]
        app.launch()

        // 1. 切换至「02 资产」页签
        let assetsTab = app.buttons["tab.assets"]
        XCTAssertTrue(assetsTab.waitForExistence(timeout: 8))
        assetsTab.tap()

        // 2. 空态下点击「一键装载家庭示例数据」
        let seedButton = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "一键装载家庭示例数据")).firstMatch
        XCTAssertTrue(seedButton.waitForExistence(timeout: 5))
        seedButton.tap()

        // 3. 验证按空间展示的示范资产出现
        let acCell = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "客厅中央风管空调")).firstMatch
        XCTAssertTrue(acCell.waitForExistence(timeout: 8))

        // 4. 切换至「全量清单」模式
        let flatModeButton = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "全量清单")).firstMatch
        XCTAssertTrue(flatModeButton.waitForExistence(timeout: 5))
        flatModeButton.tap()
        XCTAssertTrue(acCell.waitForExistence(timeout: 5))

        // 5. 在搜索栏输入关键词过滤，验证匹配结果并清空恢复
        let searchField = app.textFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("咖啡机")

        let coffeeCell = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "双加热块半自动咖啡机")).firstMatch
        XCTAssertTrue(coffeeCell.waitForExistence(timeout: 5))

        let clearSearch = app.buttons["清空搜索内容"]
        if clearSearch.exists {
            clearSearch.tap()
        }
        XCTAssertTrue(acCell.waitForExistence(timeout: 5))
    }

    /// 【业务意图】：验证预置示范模式下进入「客厅中央风管空调」详情页，核对折旧估值分析、保修状态区块与维保/文档接入点，随后顺利返航。
    /// 【边界条件】：使用 `-UITEST_MODE -UITEST_SEED_DEMO` 自动装载示例数据。
    /// 【副作用说明】：纯内存隔离环境。
    @MainActor
    func testAssetDetailViewDisplaysValuationWarrantyAndMaintenanceHook() throws {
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

        // 验证已进入详情页并存在返回按钮
        let backButton = app.buttons["assetDetail.backButton"]
        XCTAssertTrue(backButton.waitForExistence(timeout: 6))

        // 验证详情页核心工程卡片与跨模块接入点可见
        let valuationHeader = app.staticTexts["设备铭牌与折旧估值分析"]
        scrollIntoSafeViewport(valuationHeader, in: app)
        XCTAssertTrue(valuationHeader.waitForExistence(timeout: 5))

        let warrantySection = app.staticTexts["保修期限与保障状态"]
        scrollIntoSafeViewport(warrantySection, in: app)
        XCTAssertTrue(warrantySection.waitForExistence(timeout: 5))

        let maintenanceHook = app.staticTexts["关联周期维保计划"]
        scrollIntoSafeViewport(maintenanceHook, in: app)
        XCTAssertTrue(maintenanceHook.waitForExistence(timeout: 5))

        let docsHook = app.staticTexts["关联说明书与发票凭证"]
        scrollIntoSafeViewport(docsHook, in: app)
        XCTAssertTrue(docsHook.waitForExistence(timeout: 5))
        XCTAssertTrue(docsHook.waitForExistence(timeout: 5))

        // 顶部返回按钮已固定在导航栏上方，可直接点击返航至台账列表
        XCTAssertTrue(backButton.waitForExistence(timeout: 5))
        backButton.tap()
        XCTAssertTrue(app.buttons["assets.addButton"].waitForExistence(timeout: 5))
    }

    /// 【业务意图】：验证通过顶部 `+` 按钮唤起台账新建面板，填写资产名称与购入价并保存入库后在台账清单中可见。
    /// 【边界条件】：使用 `-UITEST_MODE -UITEST_SEED_DEMO` 保证已有房间可供挂靠。
    /// 【副作用说明】：纯内存隔离环境。
    @MainActor
    func testCreateAssetAndVerifyInLedgerFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_MODE", "-UITEST_SEED_DEMO"]
        app.launch()

        let assetsTab = app.buttons["tab.assets"]
        XCTAssertTrue(assetsTab.waitForExistence(timeout: 8))
        assetsTab.tap()

        // 点击新建资产入口并选择「登记新物品 / 家庭资产」
        let addButton = app.buttons["assets.addButton"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 8))
        addButton.tap()

        let newAssetAction = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "登记新物品 / 家庭资产")).firstMatch
        XCTAssertTrue(newAssetAction.waitForExistence(timeout: 5))
        newAssetAction.tap()

        // 录入物品名称并收起键盘
        let nameField = app.textFields["assetEditor.nameField"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("测试工作站显示器\n")

        // 向下滚动并录入购入价格
        let priceField = app.textFields["assetEditor.priceField"]
        for _ in 0..<5 where !priceField.exists || !priceField.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(priceField.waitForExistence(timeout: 5))
        priceField.tap()
        priceField.typeText("3899")

        // 点击右上角常驻保存按钮
        let submitButton = app.buttons["assetEditor.submitButton"]
        XCTAssertTrue(submitButton.waitForExistence(timeout: 5))
        submitButton.tap()

        // 返回台账主列表，切换至「全量清单」核验新入库物品存在
        let flatModeButton = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "全量清单")).firstMatch
        XCTAssertTrue(flatModeButton.waitForExistence(timeout: 6))
        flatModeButton.tap()

        let createdCell = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "测试工作站显示器")).firstMatch
        XCTAssertTrue(createdCell.waitForExistence(timeout: 8))
    }

    /// 【业务意图】：验证通过顶部 `+` 按钮唤起新建家庭空间面板，录入房间名称并保存后，在台账页面可见新空间分组卡片。
    /// 【边界条件】：使用 `-UITEST_MODE -UITEST_SEED_DEMO` 隔离内存容器运行。
    /// 【副作用说明】：纯内存隔离环境。
    @MainActor
    func testCreateRoomAndVerifyInLedgerFlow() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITEST_MODE", "-UITEST_SEED_DEMO"]
        app.launch()

        let assetsTab = app.buttons["tab.assets"]
        XCTAssertTrue(assetsTab.waitForExistence(timeout: 8))
        assetsTab.tap()

        let addButton = app.buttons["assets.addButton"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 8))
        addButton.tap()

        let newRoomAction = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "新建家庭房间 / 分区")).firstMatch
        XCTAssertTrue(newRoomAction.waitForExistence(timeout: 5))
        newRoomAction.tap()

        let roomNameField = app.textFields["roomEditor.nameField"]
        XCTAssertTrue(roomNameField.waitForExistence(timeout: 5))
        roomNameField.tap()
        roomNameField.typeText("阳光露台\n")

        let submitRoomButton = app.buttons["roomEditor.submitButton"]
        XCTAssertTrue(submitRoomButton.waitForExistence(timeout: 5))
        submitRoomButton.tap()

        let createdRoomTitle = app.staticTexts["阳光露台"]
        for _ in 0..<5 where !createdRoomTitle.exists {
            app.swipeUp()
        }
        XCTAssertTrue(createdRoomTitle.waitForExistence(timeout: 8))
    }
}
