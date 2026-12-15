import Foundation
import Observation

/// 【职责说明】：总览驾驶舱核心应用状态控制器（ViewModel），协调跨五模块只读聚合查询、事件总线自动刷新、估值口径切换、统计洞察筛选与全局统一深链跳转。
/// 【设计模式】：MVVM 状态控制器 (`@Observable`) + 外观模式消费端 + 观察者协调。
/// 【设计原则】：遵循单一职责原则(SRP)、依赖倒置原则(DIP)与迪米特法则(LoD)，仅消费 `IOverviewQueryService`、`CommandDispatcher` 与 `AppExperienceState`。
@MainActor
@Observable
public final class OverviewDashboardViewModel {
    /// 组合根依赖容器。
    public let container: AppDependencyContainer

    /// 最新聚合生成的总览驾驶舱完整投影。
    public private(set) var projection: OverviewDashboardProjection?
    /// 首屏或全量重算加载中状态。
    public private(set) var isLoading: Bool = true
    /// 下拉或手动刷新进行中状态。
    public private(set) var isRefreshing: Bool = false
    /// 异常诊断信息（仅在读取失败时展示）。
    public private(set) var errorMessage: String?

    /// 家庭资产估值卡当前选中的估值口径（残值 / 重置 / 建议投保 / TCO）。
    public var selectedMetricMode: OverviewValuationMetricMode = .residualValue
    /// 当前选中的保险保障测算档位。
    public var selectedInsuranceTier: InsuranceCoverageTier = .recommendedReplacement
    /// 当前结算基准币种。
    public var selectedBaseCurrency: String = "CNY"
    /// 估值趋势图当前时间范围。
    public var selectedTrendRange: ValuationTrendRange = .last90Days
    /// 支出分析当前统计时间范围。
    public var selectedExpenseRange: OverviewExpenseTimeRange = .last6Months
    /// 支出分析当前聚合维度（按时间 / 按品类 / 按房间）。
    public var selectedExpenseGrouping: OverviewExpenseGrouping = .byTime
    /// 结构分布图当前维度（品类分布 / 房间分布）。
    public var selectedDistributionDimension: OverviewDistributionDimension = .category
    /// 统一待办流时间窗筛选。
    public var selectedTodoHorizon: OverviewTodoHorizonFilter = .all
    /// 统一待办流来源模块筛选（`nil` 表示全来源）。
    public var selectedTodoSource: OverviewTodoSource?
    /// 待办流是否展开显示全部条目（默认展示前 5 条高优待办）。
    public var isShowingAllTodos: Bool = false
    /// 是否推送进入独立保修总览页面。
    public var isShowingWarrantyOverview: Bool = false

    private var eventObserver: OverviewEventRefreshObserver?
    private var pendingEventReloadTask: Task<Void, Never>?

    /// 【业务意图】：注入依赖容器初始化总览驾驶舱 ViewModel。
    /// 【边界条件】：默认展示人民币基准、推荐重置投保档与近 90 天趋势。
    /// 【副作用说明】：无立即 I/O 副作用。
    public init(container: AppDependencyContainer) {
        self.container = container
    }

    // MARK: - 生命周期与事件驱动刷新

    /// 【业务意图】：启动跨五模块领域事件观察者，确保任一模块增删改打卡或定格快照后总览立即联动刷新。
    /// 【边界条件】：幂等启动，并做 120ms 防抖合流避免批量修改重复查询。
    /// 【副作用说明】：向 `IDomainEventBus` 注册订阅。
    public func startObservingEvents() async {
        if eventObserver == nil {
            eventObserver = OverviewEventRefreshObserver(
                eventBus: container.eventBus,
                onRefreshNeeded: { [weak self] in
                    self?.scheduleCoalescedEventReload()
                }
            )
        }
        await eventObserver?.start()
    }

    /// 【业务意图】：停止总览事件监听并取消尚未触发的防抖任务。
    /// 【边界条件】：幂等安全。
    /// 【副作用说明】：退订事件令牌。
    public func stopObservingEvents() async {
        pendingEventReloadTask?.cancel()
        pendingEventReloadTask = nil
        await eventObserver?.stop()
    }

    /// 【业务意图】：全量重新聚合五大模块总览投影。
    /// 【边界条件】：支持下拉/按钮触发完成提示及 `.refreshComplete` 感官反馈；失败时保留上次投影并回显错误文案。
    /// 【副作用说明】：异步并发查询只读仓储，写时序受控。
    public func reload(showToast: Bool) async {
        isRefreshing = true
        defer {
            isLoading = false
            isRefreshing = false
        }

        do {
            let loaded = try await container.overviewQueryService.buildDashboardProjection(
                includeArchived: false,
                baseCurrencyCode: selectedBaseCurrency,
                insuranceTier: selectedInsuranceTier,
                trendRange: selectedTrendRange,
                metricMode: selectedMetricMode,
                expenseRange: selectedExpenseRange
            )
            projection = loaded
            errorMessage = nil

            if showToast {
                container.sensoryCoordinator.emit(.refreshComplete)
                container.toastCenter.show(
                    code: "SYNC",
                    message: "总览仪表盘已校准（\(loaded.activeAssetCount) 件资产 · \(loaded.todoSummary.totalCount) 项待办）",
                    tone: .info
                )
            }
        } catch {
            errorMessage = error.localizedDescription
            container.toastCenter.show(
                code: "ERR",
                message: "总览聚合失败：\(error.localizedDescription)",
                tone: .error
            )
        }
    }

    // MARK: - 交互动作与口径切换（挂接多感官反馈）

    /// 【业务意图】：切换主估值卡与分布图表的估值口径（残值 / 重置 / 投保 / TCO）。
    /// 【边界条件】：同时更新结构分布占比以保证视图读数与环图 100% 一致。
    /// 【副作用说明】：触发 `.dialStep` 感官反馈并立即重算投影。
    public func selectMetricMode(_ mode: OverviewValuationMetricMode) async {
        guard selectedMetricMode != mode else { return }
        selectedMetricMode = mode
        container.sensoryCoordinator.emit(.dialStep)
        await reload(showToast: false)
    }

    /// 【业务意图】：切换投保保障测算档位并重算建议投保总额。
    /// 【边界条件】：无。
    /// 【副作用说明】：触发 `.dialStep` 感官反馈并重算投影。
    public func selectInsuranceTier(_ tier: InsuranceCoverageTier) async {
        guard selectedInsuranceTier != tier else { return }
        selectedInsuranceTier = tier
        container.sensoryCoordinator.emit(.dialStep)
        await reload(showToast: false)
    }

    /// 【业务意图】：切换折线趋势图时间范围。
    /// 【边界条件】：无。
    /// 【副作用说明】：触发 `.dialStep` 感官反馈并重算走势投影。
    public func selectTrendRange(_ range: ValuationTrendRange) async {
        guard selectedTrendRange != range else { return }
        selectedTrendRange = range
        container.sensoryCoordinator.emit(.dialStep)
        await reload(showToast: false)
    }

    /// 【业务意图】：切换支出分析时间窗口。
    /// 【边界条件】：无。
    /// 【副作用说明】：触发 `.dialStep` 感官反馈并重算支出分析。
    public func selectExpenseRange(_ range: OverviewExpenseTimeRange) async {
        guard selectedExpenseRange != range else { return }
        selectedExpenseRange = range
        container.sensoryCoordinator.emit(.dialStep)
        await reload(showToast: false)
    }

    /// 【业务意图】：从总览估值卡一键定格当前全屋估值快照落盘，纳入可撤销命令栈。
    /// 【边界条件】：空库亦允许定格基线；成功后自动刷新历史趋势线。
    /// 【副作用说明】：写入 `ValuationSnapshotRecord`、递增全局 `dataRevision` 并触发 `.taskComplete` 反馈。
    public func captureSnapshotNow() async {
        let cmd = CaptureValuationSnapshotCommand(
            includeArchived: false,
            baseCurrencyCode: selectedBaseCurrency,
            insuranceTier: selectedInsuranceTier,
            note: "总览驾驶舱快捷定格",
            service: container.valuationSnapshotService
        )
        do {
            try await container.commandDispatcher.dispatch(cmd)
            container.sensoryCoordinator.emit(.taskComplete)
            container.experienceState.markDataChanged()
            await reload(showToast: false)
            container.toastCenter.show(
                code: "SNAP",
                message: "已定格家庭估值快照，历史趋势曲线已更新",
                tone: .success
            )
        } catch {
            container.sensoryCoordinator.emit(.warning)
            container.toastCenter.show(
                code: "ERR",
                message: "定格快照失败：\(error.localizedDescription)",
                tone: .error
            )
        }
    }

    // MARK: - 全局统一深链导航

    /// 【业务意图】：点击统一待办流条目，触发感官确认并通过全局统一深链直达维保/保修/文档详情页。
    /// 【边界条件】：自动通过 `AppExperienceState.navigate(to:)` 完成跨 Tab 路由与详情打开。
    /// 【副作用说明】：修改 `AppExperienceState` 选中页签与待打开 ID。
    public func openTodoItem(_ item: OverviewTodoItem) {
        container.sensoryCoordinator.emit(.primaryAction)
        container.experienceState.navigate(to: item.deepLink)
    }

    /// 【业务意图】：从估值卡直接唤起「资产估值与报告导出工作室」，继承当前选中的基准币种与投保档位。
    /// 【边界条件】：支持传入目标报告类型。
    /// 【副作用说明】：打开全应用级导出工作室模态抽屉并触发 `.sheetOpen` 感官反馈。
    public func openExportStudio(kind: ValuationExportReportKind = .insuranceValuationReport) {
        container.sensoryCoordinator.emit(.sheetOpen)
        let options = ValuationExportOptions(
            includeArchived: false,
            baseCurrencyCode: selectedBaseCurrency,
            insuranceTier: selectedInsuranceTier
        )
        container.experienceState.openValuationExportStudio(kind: kind, options: options)
    }

    /// 【业务意图】：点击家庭健康度或结构分布中的模块卡，经统一深链跳转至目标业务工作台。
    /// 【边界条件】：若目标为 `.warrantyOverview`，同步打开总览内嵌导航或跨模块页面。
    /// 【副作用说明】：更新导航状态并触发 `.tabSwitch` 反馈。
    public func navigate(to deepLink: HearthDeepLink) {
        container.sensoryCoordinator.emit(.tabSwitch)
        if deepLink == .warrantyOverview {
            isShowingWarrantyOverview = true
        } else {
            container.experienceState.navigate(to: deepLink)
        }
    }

    /// 【业务意图】：响应外部或内部触发的保修总览直达信号（消费后立即清零）。
    /// 【边界条件】：仅在 `pendingOpenWarrantyOverview == true` 时触发。
    /// 【副作用说明】：置位 `isShowingWarrantyOverview`。
    public func consumePendingOverviewNavigationIfNeeded() {
        if container.experienceState.pendingOpenWarrantyOverview {
            container.experienceState.pendingOpenWarrantyOverview = false
            isShowingWarrantyOverview = true
        }
    }

    // MARK: - 示例数据控制

    /// 【业务意图】：在空态引导下装载全套示范家庭数据并刷新总览驾驶舱。
    /// 【边界条件】：幂等执行。
    /// 【副作用说明】：写入示例档案、递增全局 `dataRevision` 并弹出成功反馈。
    public func loadSampleData() async {
        do {
            let report = try await container.sampleDataSeeder.loadSampleData()
            container.sensoryCoordinator.emit(.taskComplete)
            container.experienceState.isDemoBannerDismissed = false
            container.experienceState.markDataChanged()
            await reload(showToast: false)
            container.toastCenter.show(
                code: "SEED",
                message: "已装载 \(report.totalRecordsCount) 条示范蓝图档案",
                tone: .success
            )
        } catch {
            container.sensoryCoordinator.emit(.warning)
            container.toastCenter.show(
                code: "ERR",
                message: "示例装载失败：\(error.localizedDescription)",
                tone: .error
            )
        }
    }

    /// 【业务意图】：清空示例预览数据，保留真实用户数据并回归引导空态。
    /// 【边界条件】：无。
    /// 【副作用说明】：清理预置样本并递增全局 `dataRevision`。
    public func clearSampleData() async {
        do {
            let report = try await container.sampleDataSeeder.clearSampleData()
            container.sensoryCoordinator.emit(.warning)
            container.experienceState.markDataChanged()
            await reload(showToast: false)
            container.toastCenter.show(
                code: "CLEAR",
                message: "已清空 \(report.totalRecordsCount) 条预置示例记录",
                tone: .warning
            )
        } catch {
            container.toastCenter.show(
                code: "ERR",
                message: "清空失败：\(error.localizedDescription)",
                tone: .error
            )
        }
    }

    // MARK: - 内部防抖刷新

    private func scheduleCoalescedEventReload() {
        pendingEventReloadTask?.cancel()
        pendingEventReloadTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            await self?.reload(showToast: false)
        }
    }
}
