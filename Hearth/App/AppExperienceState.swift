import Foundation
import Observation

/// 【职责说明】：管理应用整体引导进度、全局搜索/设置模态入口、示例数据横幅显隐与跨页面数据版本刷新的可观察协调状态。
/// 【设计模式】：状态观察者 (`@Observable`) + 中介者 (Mediator)。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)，避免多页面之间直接持有彼此引用。
@MainActor
@Observable
public final class AppExperienceState {
    private enum PreferenceKey {
        static let hasCompletedOnboarding = "hearth.experience.hasCompletedOnboarding"
        static let isDemoBannerDismissed = "hearth.experience.isDemoBannerDismissed"
    }

    /// 是否已完成首次启动 Onboarding 引导。
    public private(set) var hasCompletedOnboarding: Bool
    /// 是否暂时收起示例模式提示横幅。
    public var isDemoBannerDismissed: Bool {
        didSet {
            userDefaults.set(isDemoBannerDismissed, forKey: PreferenceKey.isDemoBannerDismissed)
        }
    }
    /// 全局数据版本号（每当装载或清空示例数据时递增，驱动四个 Tab 视图同步刷新）。
    public private(set) var dataRevision: Int = 0
    /// 当前主工作台激活页签（由 RootShellView 绑定，同时支持通知深链编程式跳转）。
    public var selectedTab: AppTabDestination = .overview
    /// 待自动路由打开的维保任务详情标识（由本地通知点击或深链触发，消费后清零）。
    public var pendingMaintenanceTaskID: UUID?
    /// 待自动路由打开的保修记录详情标识（由本地通知点击、总览雷达或全局搜索触发，消费后清零）。
    public var pendingWarrantyID: UUID?
    /// 待自动路由打开的文档金库详情标识（由全局搜索或深链触发，消费后清零）。
    public var pendingDocumentID: UUID?
    /// 待自动路由打开的家庭资产详情标识（由文档关联跳转或全局搜索触发，消费后清零）。
    public var pendingAssetID: UUID?
    /// 待打开的估值导出工作室预设报告类型（由总览估值卡或深链触发，消费后清零）。
    public var pendingValuationExportKind: ValuationExportReportKind?
    /// 待打开的估值导出工作室预设参数口径。
    public var pendingValuationExportOptions: ValuationExportOptions = ValuationExportOptions()
    /// 待打开独立保修总览页面的深链信号（由总览健康度或外部深链触发，消费后清零）。
    public var pendingOpenWarrantyOverview: Bool = false
    /// 是否正在展示全屏全局搜索框架页。
    public var isShowingGlobalSearch: Bool = false
    /// 是否正在重播首次启动引导（来自「我的」/设置页）。
    public var isShowingOnboardingReplay: Bool = false

    private let userDefaults: UserDefaults

    /// 【业务意图】：构造应用体验协调状态，并从本地偏好恢复引导完成状态。
    /// 【边界条件】：支持注入自定义 `UserDefaults`（测试隔离专用）。
    /// 【副作用说明】：读取 `UserDefaults`。
    public init(
        userDefaults: UserDefaults = .standard,
        defaultOnboardingCompleted: Bool = false
    ) {
        self.userDefaults = userDefaults
        if userDefaults.object(forKey: PreferenceKey.hasCompletedOnboarding) != nil {
            self.hasCompletedOnboarding = userDefaults.bool(forKey: PreferenceKey.hasCompletedOnboarding)
        } else {
            self.hasCompletedOnboarding = defaultOnboardingCompleted
        }
        self.isDemoBannerDismissed = userDefaults.bool(forKey: PreferenceKey.isDemoBannerDismissed)
    }

    /// 【业务意图】：标记首次启动引导完成，切换至四 Tab 主工作台。
    /// 【边界条件】：幂等设置。
    /// 【副作用说明】：写入持久化标志位。
    public func markOnboardingCompleted() {
        hasCompletedOnboarding = true
        isShowingOnboardingReplay = false
        userDefaults.set(true, forKey: PreferenceKey.hasCompletedOnboarding)
    }

    /// 【业务意图】：重置首次引导标记以便测试或再次从头体验首启流程。
    /// 【边界条件】：无。
    /// 【副作用说明】：重置 `hasCompletedOnboarding = false` 并写入偏好。
    public func resetOnboardingState() {
        hasCompletedOnboarding = false
        userDefaults.set(false, forKey: PreferenceKey.hasCompletedOnboarding)
    }

    /// 【业务意图】：通知全部监听页面本地持久化数据发生变化，触发轻量重新加载。
    /// 【边界条件】：主线程调用。
    /// 【副作用说明】：递增 `dataRevision`。
    public func markDataChanged() {
        dataRevision &+= 1
    }

    /// 【业务意图】：跨模块或通过通知深链跳转至「03 维保」页签并打开指定维保计划详情页。
    /// 【边界条件】：若仍在展示全局搜索页或重播引导页，优先关闭浮层并切换页签。
    /// 【副作用说明】：更新 `selectedTab` 与 `pendingMaintenanceTaskID`。
    public func openMaintenanceTask(id: UUID) {
        isShowingGlobalSearch = false
        selectedTab = .maintenance
        pendingMaintenanceTaskID = id
    }

    /// 【业务意图】：跨模块或通过本地通知深链跳转至「03 维保」下的保修追踪工作台并直达指定保修档案详情页。
    /// 【边界条件】：优先关闭全屏浮层并清除旧的冲突待跳转标志。
    /// 【副作用说明】：更新 `selectedTab` 与 `pendingWarrantyID`。
    public func openWarranty(id: UUID) {
        isShowingGlobalSearch = false
        selectedTab = .maintenance
        pendingWarrantyID = id
    }

    /// 【业务意图】：跨模块或通过深链跳转至「04 文档金库」页签并直达指定文档详情预览页。
    /// 【边界条件】：优先关闭全屏搜索浮层。
    /// 【副作用说明】：更新 `selectedTab` 与 `pendingDocumentID`。
    public func openDocument(id: UUID) {
        isShowingGlobalSearch = false
        selectedTab = .profile
        pendingDocumentID = id
    }

    /// 【业务意图】：跨模块跳转至「02 资产台账」页签并直达指定资产详情页。
    /// 【边界条件】：优先关闭全屏搜索浮层。
    /// 【副作用说明】：更新 `selectedTab` 与 `pendingAssetID`。
    public func openAsset(id: UUID) {
        isShowingGlobalSearch = false
        selectedTab = .assets
        pendingAssetID = id
    }

    /// 【业务意图】：切换主工作台目标页签并关闭全屏搜索浮层。
    /// 【边界条件】：无。
    /// 【副作用说明】：更新 `selectedTab`。
    public func openTab(_ destination: AppTabDestination) {
        isShowingGlobalSearch = false
        selectedTab = destination
    }

    /// 【业务意图】：打开「01 总览」挂载的独立保修总览与规则台账页面。
    /// 【边界条件】：自动切回 `.overview` 页签并置位 `pendingOpenWarrantyOverview`。
    /// 【副作用说明】：更新 `selectedTab` 与 `pendingOpenWarrantyOverview`。
    public func openWarrantyOverview() {
        isShowingGlobalSearch = false
        selectedTab = .overview
        pendingOpenWarrantyOverview = true
    }

    /// 【业务意图】：从任意模块或深度链接唤起「资产估值与报告导出工作室」。
    /// 【边界条件】：优先关闭全屏搜索浮层，并保留目标导出报告类型与口径配置。
    /// 【副作用说明】：更新 `pendingValuationExportOptions` 与 `pendingValuationExportKind`。
    public func openValuationExportStudio(
        kind: ValuationExportReportKind = .insuranceValuationReport,
        options: ValuationExportOptions = ValuationExportOptions()
    ) {
        isShowingGlobalSearch = false
        pendingValuationExportOptions = options
        pendingValuationExportKind = kind
    }

    /// 【业务意图】：执行强类型统一深度链接导航，集中处理跨模块与详情页跳转。
    /// 【边界条件】：覆盖 `HearthDeepLink` 全部分支。
    /// 【副作用说明】：更新 `selectedTab` 及对应 `pending*` 导航目标。
    public func navigate(to deepLink: HearthDeepLink) {
        switch deepLink {
        case .overview:
            openTab(.overview)
        case .assetsTab:
            openTab(.assets)
        case .asset(let id):
            openAsset(id: id)
        case .maintenanceTab:
            openTab(.maintenance)
        case .maintenanceTask(let id):
            openMaintenanceTask(id: id)
        case .warrantyOverview:
            openWarrantyOverview()
        case .warrantyRecord(let id):
            openWarranty(id: id)
        case .documentVaultTab:
            openTab(.profile)
        case .documentRecord(let id):
            openDocument(id: id)
        case .valuationExportStudio(let kind):
            openValuationExportStudio(kind: kind)
        }
    }

    /// 【业务意图】：解析 `hearth://...` 统一深度链接（兼容既有维保/保修/文档详情与新增总览/资产/导出路由）。
    /// 【边界条件】：未识别的 URL 返回 `false` 不产生副作用。
    /// 【副作用说明】：成功解析时触发对应模块或详情导航。
    @discardableResult
    public func handleDeepLink(_ url: URL) -> Bool {
        if let deepLink = HearthDeepLink(url: url) {
            navigate(to: deepLink)
            return true
        }
        if let taskID = MaintenanceNotificationProtocol.parseTaskID(from: url) {
            openMaintenanceTask(id: taskID)
            return true
        }
        if let warrantyID = WarrantyNotificationProtocol.parseWarrantyID(from: url) {
            openWarranty(id: warrantyID)
            return true
        }
        if let documentID = Self.parseDocumentID(from: url) {
            openDocument(id: documentID)
            return true
        }
        return false
    }

    /// 【业务意图】：解析文档深链地址 `hearth://document/record/<uuid>`。
    /// 【边界条件】：仅识别 `hearth` Scheme 且 host 为 `document`。
    /// 【副作用说明】：无副作用。
    public static func parseDocumentID(from url: URL) -> UUID? {
        guard url.scheme?.lowercased() == "hearth",
              url.host?.lowercased() == "document" else {
            return nil
        }
        let segments = url.pathComponents.filter { $0 != "/" }
        guard segments.count >= 2, segments[0] == "record" else {
            return nil
        }
        return UUID(uuidString: segments[1])
    }
}
