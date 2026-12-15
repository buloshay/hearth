import Foundation
import SwiftData
import UserNotifications

/// 【职责说明】：全应用唯一的组合根（Composition Root），集中装配领域服务、本地持久化仓储、设计系统工厂、多感官引擎与功能模块注册表。
/// 【设计模式】：依赖注入容器 / 组合根模式 (Composition Root) + 外观模式 (Facade)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与迪米特法则(LoD)，模块仅通过容器获取所需接口，严禁跨层直连具体数据库或硬件单态。
@MainActor
public final class AppDependencyContainer {
    /// 应用当前引导健康状态（就绪或安全降级）。
    public let bootstrapState: AppBootstrapState
    /// 时钟策略。
    public let clock: any IClock
    /// 标识符生成器。
    public let idGenerator: any IIDGenerator
    /// 跨模块领域事件总线。
    public let eventBus: any IDomainEventBus
    /// 命令模式调度器（含撤销/重做栈）。
    public let commandDispatcher: CommandDispatcher
    /// 基础触觉反馈策略（保持初代依赖向后兼容）。
    public let hapticStrategy: any IHapticFeedbackStrategy
    /// 低延迟合成音效池。
    public let audioPool: any IAudioFeedbackPool
    /// 统一多感官反馈协调器（触觉策略族 + 声学池）。
    public let sensoryCoordinator: SensoryFeedbackCoordinator
    /// 开放式皮肤主题注册中心。
    public let themeRegistry: BlueprintThemeRegistry
    /// 可观察主题与明暗模式存储器。
    public let themeStore: ThemeStore
    /// 兼容访问当前生效的原创蓝图主题抽象工厂。
    public var themeFactory: any IBlueprintThemeFactory {
        themeStore.activeFactory
    }
    /// 全局悬浮 Toast 消息中心。
    public let toastCenter: BlueprintToastCenter
    /// 应用引导、全局搜索与数据刷新协调状态。
    public let experienceState: AppExperienceState

    /// 房间仓储接口。
    public let roomRepository: any IRoomRepository
    /// 资产仓储接口。
    public let assetRepository: any IAssetRepository
    /// 维保任务与日志仓储接口。
    public let maintenanceRepository: any IMaintenanceRepository
    /// 维保方案模板仓储接口。
    public let maintenanceTemplateRepository: any IMaintenanceTemplateRepository
    /// 保修档案仓储接口。
    public let warrantyRepository: any IWarrantyRepository
    /// 文档索引仓储接口。
    public let documentRepository: any IDocumentRepository
    /// 估值快照持久化仓储接口。
    public let valuationSnapshotRepository: any IValuationSnapshotRepository
    /// 沙盒文档二进制存储接口。
    public let documentBinaryStore: any IDocumentBinaryStore
    /// 沙盒资产实物照片存储与缩略图缓存接口。
    public let assetPhotoStore: any IAssetPhotoStore

    /// 默认折旧策略映射表（按算法类型分发，遵循 OCP）。
    public let depreciationStrategies: [DepreciationMethodKind: any IDepreciationStrategy]
    /// 统一资产折旧与估值汇总领域服务（供资产台账与总览模块共用）。
    public let valuationSummaryService: AssetValuationSummaryService
    /// 资产与房间台账核心业务编排服务。
    public let assetLedgerService: any IAssetLedgerService
    /// 资产与房间领域事件声学反馈观察者。
    public let assetSensoryObserver: AssetLedgerSensoryObserver
    /// 默认周期推算策略。
    public let recurrenceStrategy: any IMaintenanceRecurrenceStrategy
    /// 维保排期、状态流转与提醒时间计算引擎。
    public let maintenanceScheduleEngine: MaintenanceScheduleEngine
    /// 维保本地通知调度接口（生产使用 `UNUserNotificationCenter`，测试使用内存替身）。
    public let maintenanceNotificationScheduler: any IMaintenanceNotificationScheduler
    /// 维保计划与模板业务编排服务。
    public let maintenancePlanService: any IMaintenancePlanService
    /// 维保领域事件多感官观察者。
    public let maintenanceSensoryObserver: MaintenanceSensoryObserver
    /// 生产环境本地通知代理（仅生产容器安装，避免测试隔离冲突）。
    private var notificationDelegate: MaintenanceNotificationDelegate?
    private let shouldInstallNotificationDelegate: Bool
    /// 默认保修评估策略。
    public let warrantyEvaluationStrategy: any IWarrantyEvaluationStrategy
    /// 保修规则目录（内置中国三包与品牌规则 + 自定义覆盖存储）。
    public let warrantyRuleCatalog: any IWarrantyRuleCatalog
    /// 保修期自动推算规则引擎。
    public let warrantyRuleEngine: WarrantyRuleEngine
    /// 保修本地通知调度接口（生产使用 `UNUserNotificationCenter`，测试使用内存替身）。
    public let warrantyNotificationScheduler: any IWarrantyNotificationScheduler
    /// 保修追踪业务编排服务。
    public let warrantyTrackingService: any IWarrantyTrackingService
    /// 保修领域事件多感官观察者。
    public let warrantySensoryObserver: WarrantySensoryObserver
    /// 家庭文档库核心业务编排服务。
    public let documentVaultService: any IDocumentVaultService
    /// 文档到期本地通知调度接口（生产使用 `UNUserNotificationCenter`，测试使用内存替身）。
    public let documentNotificationScheduler: any IDocumentNotificationScheduler
    /// 文档库与估值报告领域事件多感官观察者。
    public let documentSensoryObserver: DocumentVaultSensoryObserver
    /// 家庭资产保险估值与全生命周期 TCO 计算引擎（面向第 7 步与第 8 步的抽象契约）。
    public let householdValuationEngine: any IHouseholdValuationEngine
    /// 多币种估值折算策略。
    public let currencyNormalizationStrategy: any ICurrencyNormalizationStrategy
    /// 品类重置成本估算策略。
    public let replacementCostStrategy: any IReplacementCostStrategy
    /// 保险估值测算策略。
    public let insuranceValuationStrategy: any IInsuranceValuationStrategy
    /// 家庭估值快照与趋势查询全功能服务。
    public let valuationSnapshotService: any IValuationSnapshotService
    /// 第 8 步「01 总览仪表盘」专用的只读估值快照与摘要消费入口。
    public var valuationSnapshotQueryService: any IValuationSnapshotQueryService {
        valuationSnapshotService
    }
    /// 总览仪表盘纯领域聚合查询引擎。
    public let overviewQueryEngine: OverviewQueryEngine
    /// 第 8 步「01 总览仪表盘」跨五模块只读查询服务（同时向第 9/10 步快捷指令与 Widget 提供摘要契约）。
    public let overviewQueryService: any IOverviewQueryService
    /// 演示示例数据装载与重置服务。
    public let sampleDataSeeder: any ISampleDataSeeder

    /// 已注册的垂直业务功能模块注册表。
    public let featureRegistry: FeatureModuleRegistry

    /// 【业务意图】：显式注入全部核心依赖以构造容器，便于生产组装与单元测试替身注入。
    /// 【边界条件】：所有参数均为抽象接口或线程安全值，确保模块间零隐式全局状态耦合。
    /// 【副作用说明】：仅持有依赖引用，不触发耗时磁盘扫描。
    public init(
        bootstrapState: AppBootstrapState,
        clock: any IClock,
        idGenerator: any IIDGenerator,
        eventBus: any IDomainEventBus,
        commandDispatcher: CommandDispatcher,
        hapticStrategy: any IHapticFeedbackStrategy,
        audioPool: any IAudioFeedbackPool,
        sensoryCoordinator: SensoryFeedbackCoordinator,
        themeRegistry: BlueprintThemeRegistry,
        themeStore: ThemeStore,
        toastCenter: BlueprintToastCenter,
        experienceState: AppExperienceState,
        roomRepository: any IRoomRepository,
        assetRepository: any IAssetRepository,
        maintenanceRepository: any IMaintenanceRepository,
        maintenanceTemplateRepository: any IMaintenanceTemplateRepository,
        warrantyRepository: any IWarrantyRepository,
        documentRepository: any IDocumentRepository,
        valuationSnapshotRepository: any IValuationSnapshotRepository,
        documentBinaryStore: any IDocumentBinaryStore,
        assetPhotoStore: any IAssetPhotoStore,
        depreciationStrategies: [DepreciationMethodKind: any IDepreciationStrategy],
        valuationSummaryService: AssetValuationSummaryService,
        assetLedgerService: any IAssetLedgerService,
        assetSensoryObserver: AssetLedgerSensoryObserver,
        recurrenceStrategy: any IMaintenanceRecurrenceStrategy,
        maintenanceScheduleEngine: MaintenanceScheduleEngine,
        maintenanceNotificationScheduler: any IMaintenanceNotificationScheduler,
        maintenancePlanService: any IMaintenancePlanService,
        maintenanceSensoryObserver: MaintenanceSensoryObserver,
        shouldInstallNotificationDelegate: Bool = false,
        warrantyEvaluationStrategy: any IWarrantyEvaluationStrategy,
        warrantyRuleCatalog: any IWarrantyRuleCatalog,
        warrantyRuleEngine: WarrantyRuleEngine,
        warrantyNotificationScheduler: any IWarrantyNotificationScheduler,
        warrantyTrackingService: any IWarrantyTrackingService,
        warrantySensoryObserver: WarrantySensoryObserver,
        documentVaultService: any IDocumentVaultService,
        documentNotificationScheduler: any IDocumentNotificationScheduler,
        documentSensoryObserver: DocumentVaultSensoryObserver,
        householdValuationEngine: any IHouseholdValuationEngine,
        currencyNormalizationStrategy: any ICurrencyNormalizationStrategy,
        replacementCostStrategy: any IReplacementCostStrategy,
        insuranceValuationStrategy: any IInsuranceValuationStrategy,
        valuationSnapshotService: any IValuationSnapshotService,
        overviewQueryEngine: OverviewQueryEngine,
        overviewQueryService: any IOverviewQueryService,
        sampleDataSeeder: any ISampleDataSeeder,
        featureRegistry: FeatureModuleRegistry
    ) {
        self.bootstrapState = bootstrapState
        self.clock = clock
        self.idGenerator = idGenerator
        self.eventBus = eventBus
        self.commandDispatcher = commandDispatcher
        self.hapticStrategy = hapticStrategy
        self.audioPool = audioPool
        self.sensoryCoordinator = sensoryCoordinator
        self.themeRegistry = themeRegistry
        self.themeStore = themeStore
        self.toastCenter = toastCenter
        self.experienceState = experienceState
        self.roomRepository = roomRepository
        self.assetRepository = assetRepository
        self.maintenanceRepository = maintenanceRepository
        self.maintenanceTemplateRepository = maintenanceTemplateRepository
        self.warrantyRepository = warrantyRepository
        self.documentRepository = documentRepository
        self.valuationSnapshotRepository = valuationSnapshotRepository
        self.documentBinaryStore = documentBinaryStore
        self.assetPhotoStore = assetPhotoStore
        self.depreciationStrategies = depreciationStrategies
        self.valuationSummaryService = valuationSummaryService
        self.assetLedgerService = assetLedgerService
        self.assetSensoryObserver = assetSensoryObserver
        self.recurrenceStrategy = recurrenceStrategy
        self.maintenanceScheduleEngine = maintenanceScheduleEngine
        self.maintenanceNotificationScheduler = maintenanceNotificationScheduler
        self.maintenancePlanService = maintenancePlanService
        self.maintenanceSensoryObserver = maintenanceSensoryObserver
        self.shouldInstallNotificationDelegate = shouldInstallNotificationDelegate
        self.warrantyEvaluationStrategy = warrantyEvaluationStrategy
        self.warrantyRuleCatalog = warrantyRuleCatalog
        self.warrantyRuleEngine = warrantyRuleEngine
        self.warrantyNotificationScheduler = warrantyNotificationScheduler
        self.warrantyTrackingService = warrantyTrackingService
        self.warrantySensoryObserver = warrantySensoryObserver
        self.documentVaultService = documentVaultService
        self.documentNotificationScheduler = documentNotificationScheduler
        self.documentSensoryObserver = documentSensoryObserver
        self.householdValuationEngine = householdValuationEngine
        self.currencyNormalizationStrategy = currencyNormalizationStrategy
        self.replacementCostStrategy = replacementCostStrategy
        self.insuranceValuationStrategy = insuranceValuationStrategy
        self.valuationSnapshotService = valuationSnapshotService
        self.overviewQueryEngine = overviewQueryEngine
        self.overviewQueryService = overviewQueryService
        self.sampleDataSeeder = sampleDataSeeder
        self.featureRegistry = featureRegistry
    }

    /// 【业务意图】：在生产宿主环境注册 `UNUserNotificationCenter` 代理，接收前台通知与维保/保修点击深链跳转。
    /// 【边界条件】：幂等安装；内存测试容器跳过系统通知中心挂载。
    /// 【副作用说明】：设置 `UNUserNotificationCenter.current().delegate`。
    public func installNotificationDelegateIfNeeded() {
        guard shouldInstallNotificationDelegate, notificationDelegate == nil else { return }
        let expState = experienceState
        let delegate = MaintenanceNotificationDelegate(
            onOpenTask: { taskID in
                expState.openMaintenanceTask(id: taskID)
            },
            onOpenWarranty: { warrantyID in
                expState.openWarranty(id: warrantyID)
            },
            onOpenDocument: { documentID in
                expState.openDocument(id: documentID)
            }
        )
        self.notificationDelegate = delegate
        UNUserNotificationCenter.current().delegate = delegate
    }

    /// 【业务意图】：组装生产环境依赖容器；若磁盘 SwiftData 启动失败，自动优雅降级为内存容器并标记 `degraded` 状态防止启动崩溃。
    /// 【边界条件】：降级仅在极端磁盘损坏/权限异常时触发，常规情况均为 `.ready`。
    /// 【副作用说明】：初始化应用沙盒 SQLite 存储、主题注册中心、多感官引擎与四大核心业务模块注册表。
    public static func makeProduction() -> AppDependencyContainer {
        let modelContainer: ModelContainer
        let state: AppBootstrapState
        do {
            modelContainer = try SwiftDataStack.makeContainer(inMemory: false)
            state = .ready
        } catch {
            // 极端环境下回退内存容器保证 App 可启动并能向用户展示工程诊断信息
            do {
                modelContainer = try SwiftDataStack.makeContainer(inMemory: true)
            } catch {
                fatalError("无法创建内存回退 SwiftData 容器：\(error)")
            }
            state = .degraded(reason: error.localizedDescription)
        }

        let audioPool = LowLatencySynthesizedAudioPool()
        let hapticStrategies = HapticStrategyRegistryFactory.makeStrategies()
        let sensoryCoordinator = SensoryFeedbackCoordinator(
            strategies: hapticStrategies,
            fallbackHapticStrategy: IosHapticFeedbackStrategy(),
            audioPool: audioPool,
            userDefaults: .standard
        )

        let recurrenceStrategy = FixedIntervalRecurrenceStrategy()
        let scheduleEngine = MaintenanceScheduleEngine(recurrenceStrategy: recurrenceStrategy)
        let notificationScheduler = UserNotificationMaintenanceScheduler(
            clock: SystemClock(),
            scheduleEngine: scheduleEngine
        )
        let warrantyStrategy = StandardWarrantyEvaluationStrategy()
        let warrantyNotificationScheduler = UserNotificationWarrantyScheduler(
            clock: SystemClock(),
            evaluationStrategy: warrantyStrategy
        )
        let documentNotificationScheduler = UserNotificationDocumentScheduler(
            clock: SystemClock()
        )

        return assemble(
            modelContainer: modelContainer,
            bootstrapState: state,
            clock: SystemClock(),
            hapticStrategy: IosHapticFeedbackStrategy(),
            audioPool: audioPool,
            sensoryCoordinator: sensoryCoordinator,
            binaryStore: FileSystemDocumentBinaryStore(),
            photoStore: FileSystemAssetPhotoStore(),
            recurrenceStrategy: recurrenceStrategy,
            scheduleEngine: scheduleEngine,
            notificationScheduler: notificationScheduler,
            warrantyEvaluationStrategy: warrantyStrategy,
            warrantyNotificationScheduler: warrantyNotificationScheduler,
            documentNotificationScheduler: documentNotificationScheduler,
            shouldInstallNotificationDelegate: true,
            preferenceDefaults: .standard,
            defaultOnboardingCompleted: false
        )
    }

    /// 【业务意图】：组装纯内存与临时目录隔离的测试专用容器，保障单元测试与 UI 测试可重复且不污染真实用户数据或系统偏好。
    /// 【边界条件】：需在测试结束后清理临时文档目录与隔离偏好域。
    /// 【副作用说明】：创建纯内存 SwiftData 容器、临时目录二进制与照片仓储及隔离 `UserDefaults`。
    public static func makeInMemoryForTesting(
        clock: any IClock = SystemClock(),
        documentDirectoryURL: URL? = nil,
        photoDirectoryURL: URL? = nil,
        defaultOnboardingCompleted: Bool = false
    ) throws -> AppDependencyContainer {
        let modelContainer = try SwiftDataStack.makeContainer(inMemory: true)
        let storeURL = documentDirectoryURL ?? FileManager.default.temporaryDirectory
            .appendingPathComponent("HearthTestVault-\(UUID().uuidString)", isDirectory: true)
        let photoURL = photoDirectoryURL ?? FileManager.default.temporaryDirectory
            .appendingPathComponent("HearthTestPhotos-\(UUID().uuidString)", isDirectory: true)
        let testSuiteName = "com.hearth.tests.\(UUID().uuidString)"
        let testDefaults = UserDefaults(suiteName: testSuiteName) ?? .standard
        let audioPool = NoOpAudioFeedbackPool()
        let sensoryCoordinator = SensoryFeedbackCoordinator(
            strategies: [.silent: NoOpHapticFeedbackStrategy()],
            fallbackHapticStrategy: NoOpHapticFeedbackStrategy(),
            audioPool: audioPool,
            userDefaults: testDefaults,
            defaultHapticsEnabled: false,
            defaultSoundEnabled: false,
            defaultProfile: .silent,
            defaultVolume: 0.0
        )

        let recurrenceStrategy = FixedIntervalRecurrenceStrategy()
        let scheduleEngine = MaintenanceScheduleEngine(recurrenceStrategy: recurrenceStrategy)
        let notificationScheduler = InMemoryMaintenanceNotificationScheduler(
            initialStatus: .notDetermined,
            requestedStatus: .authorized,
            clock: clock,
            scheduleEngine: scheduleEngine
        )
        let warrantyStrategy = StandardWarrantyEvaluationStrategy()
        let warrantyNotificationScheduler = InMemoryWarrantyNotificationScheduler(
            initialStatus: .notDetermined,
            requestedStatus: .authorized,
            clock: clock,
            evaluationStrategy: warrantyStrategy
        )
        let documentNotificationScheduler = InMemoryDocumentNotificationScheduler(
            initialStatus: .notDetermined,
            requestedStatus: .authorized,
            clock: clock
        )

        return assemble(
            modelContainer: modelContainer,
            bootstrapState: .ready,
            clock: clock,
            hapticStrategy: NoOpHapticFeedbackStrategy(),
            audioPool: audioPool,
            sensoryCoordinator: sensoryCoordinator,
            binaryStore: FileSystemDocumentBinaryStore(baseDirectoryURL: storeURL),
            photoStore: FileSystemAssetPhotoStore(baseDirectoryURL: photoURL),
            recurrenceStrategy: recurrenceStrategy,
            scheduleEngine: scheduleEngine,
            notificationScheduler: notificationScheduler,
            warrantyEvaluationStrategy: warrantyStrategy,
            warrantyNotificationScheduler: warrantyNotificationScheduler,
            documentNotificationScheduler: documentNotificationScheduler,
            shouldInstallNotificationDelegate: false,
            preferenceDefaults: testDefaults,
            defaultOnboardingCompleted: defaultOnboardingCompleted
        )
    }

    /// 【业务意图】：统一装配标准依赖图与模块注册表的内部工厂方法。
    /// 【边界条件】：保证生产与测试装配路径完全一致（消除重复装配代码）。
    /// 【副作用说明】：实例化 `@ModelActor` 仓储、主题注册中心、示例装载器、资产服务与功能模块清单。
    private static func assemble(
        modelContainer: ModelContainer,
        bootstrapState: AppBootstrapState,
        clock: any IClock,
        hapticStrategy: any IHapticFeedbackStrategy,
        audioPool: any IAudioFeedbackPool,
        sensoryCoordinator: SensoryFeedbackCoordinator,
        binaryStore: any IDocumentBinaryStore,
        photoStore: any IAssetPhotoStore,
        recurrenceStrategy: any IMaintenanceRecurrenceStrategy,
        scheduleEngine: MaintenanceScheduleEngine,
        notificationScheduler: any IMaintenanceNotificationScheduler,
        warrantyEvaluationStrategy: any IWarrantyEvaluationStrategy,
        warrantyNotificationScheduler: any IWarrantyNotificationScheduler,
        documentNotificationScheduler: any IDocumentNotificationScheduler,
        shouldInstallNotificationDelegate: Bool,
        preferenceDefaults: UserDefaults,
        defaultOnboardingCompleted: Bool
    ) -> AppDependencyContainer {
        let idGenerator = UUIDGenerator()
        let eventBus = DomainEventBus()
        let adaptiveHaptic = SensoryCoordinatorHapticAdapter(coordinator: sensoryCoordinator)
        let commandDispatcher = CommandDispatcher(maxHistoryDepth: 50, hapticStrategy: adaptiveHaptic)
        let themeRegistry = BlueprintThemeRegistry()
        let themeStore = ThemeStore(registry: themeRegistry, userDefaults: preferenceDefaults)
        let sensoryBridge = SensoryFeedbackBridge(coordinator: sensoryCoordinator)
        let toastCenter = BlueprintToastCenter(sensoryBridge: sensoryBridge)
        let experienceState = AppExperienceState(
            userDefaults: preferenceDefaults,
            defaultOnboardingCompleted: defaultOnboardingCompleted
        )

        let roomRepo = SwiftDataRoomRepository(modelContainer: modelContainer)
        let assetRepo = SwiftDataAssetRepository(modelContainer: modelContainer)
        let maintenanceRepo = SwiftDataMaintenanceRepository(modelContainer: modelContainer)
        let maintenanceTemplateRepo = SwiftDataMaintenanceTemplateRepository(modelContainer: modelContainer)
        let warrantyRepo = SwiftDataWarrantyRepository(modelContainer: modelContainer)
        let documentRepo = SwiftDataDocumentRepository(modelContainer: modelContainer)
        let valuationSnapshotRepo = SwiftDataValuationSnapshotRepository(modelContainer: modelContainer)

        let depreciationMap: [DepreciationMethodKind: any IDepreciationStrategy] = [
            .straightLine: StraightLineDepreciationStrategy(),
            .decliningBalance: FixedRateDecliningDepreciationStrategy(),
            .doubleDeclining: DoubleDecliningDepreciationStrategy(),
            .none: NoDepreciationStrategy()
        ]
        let valuationSummaryService = AssetValuationSummaryService(strategies: depreciationMap)
        let assetLedgerService = AssetLedgerService(
            assetRepository: assetRepo,
            roomRepository: roomRepo,
            photoStore: photoStore,
            eventBus: eventBus,
            clock: clock,
            idGenerator: idGenerator
        )
        let assetSensoryObserver = AssetLedgerSensoryObserver(
            eventBus: eventBus,
            sensoryCoordinator: sensoryCoordinator
        )
        let maintenancePlanService = MaintenancePlanService(
            maintenanceRepository: maintenanceRepo,
            templateRepository: maintenanceTemplateRepo,
            assetRepository: assetRepo,
            photoStore: photoStore,
            notificationScheduler: notificationScheduler,
            scheduleEngine: scheduleEngine,
            eventBus: eventBus,
            clock: clock,
            idGenerator: idGenerator,
            userDefaults: preferenceDefaults
        )
        let maintenanceSensoryObserver = MaintenanceSensoryObserver(
            eventBus: eventBus,
            sensoryCoordinator: sensoryCoordinator
        )
        let warrantyRuleCatalog = UserDefaultsWarrantyRuleCatalog(userDefaults: preferenceDefaults)
        let warrantyRuleEngine = WarrantyRuleEngine(catalog: warrantyRuleCatalog)
        let warrantyTrackingService = WarrantyTrackingService(
            warrantyRepository: warrantyRepo,
            assetRepository: assetRepo,
            evaluationStrategy: warrantyEvaluationStrategy,
            ruleEngine: warrantyRuleEngine,
            notificationScheduler: warrantyNotificationScheduler,
            eventBus: eventBus,
            clock: clock,
            idGenerator: idGenerator
        )
        let warrantySensoryObserver = WarrantySensoryObserver(
            eventBus: eventBus,
            sensoryCoordinator: sensoryCoordinator
        )
        let documentVaultService = DocumentVaultService(
            documentRepository: documentRepo,
            binaryStore: binaryStore,
            maintenanceRepository: maintenanceRepo,
            warrantyRepository: warrantyRepo,
            assetRepository: assetRepo,
            notificationScheduler: documentNotificationScheduler,
            eventBus: eventBus,
            clock: clock,
            idGenerator: idGenerator
        )
        let documentSensoryObserver = DocumentVaultSensoryObserver(
            eventBus: eventBus,
            sensoryCoordinator: sensoryCoordinator
        )
        let currencyStrategy = StaticCurrencyNormalizationStrategy()
        let replacementStrategy = CategoryInflationReplacementStrategy()
        let insuranceStrategy = StandardInsuranceValuationStrategy()
        let householdValuationEngine = HouseholdValuationEngine(
            valuationSummaryService: valuationSummaryService,
            warrantyEvaluationStrategy: warrantyEvaluationStrategy,
            currencyStrategy: currencyStrategy,
            replacementCostStrategy: replacementStrategy,
            insuranceStrategy: insuranceStrategy
        )
        let valuationSnapshotService = ValuationSnapshotService(
            roomRepository: roomRepo,
            assetRepository: assetRepo,
            maintenanceRepository: maintenanceRepo,
            warrantyRepository: warrantyRepo,
            documentRepository: documentRepo,
            snapshotRepository: valuationSnapshotRepo,
            valuationEngine: householdValuationEngine,
            eventBus: eventBus,
            clock: clock,
            idGenerator: idGenerator
        )

        let seeder = SampleDataSeeder(
            roomRepository: roomRepo,
            assetRepository: assetRepo,
            maintenanceRepository: maintenanceRepo,
            warrantyRepository: warrantyRepo,
            documentRepository: documentRepo,
            clock: clock
        )

        let overviewEngine = OverviewQueryEngine(
            warrantyEvaluationStrategy: warrantyEvaluationStrategy,
            currencyStrategy: currencyStrategy
        )
        let overviewService = OverviewQueryService(
            roomRepository: roomRepo,
            assetRepository: assetRepo,
            maintenanceRepository: maintenanceRepo,
            warrantyRepository: warrantyRepo,
            documentRepository: documentRepo,
            valuationSnapshotQueryService: valuationSnapshotService,
            valuationEngine: householdValuationEngine,
            queryEngine: overviewEngine,
            clock: clock
        )

        let registry = FeatureModuleRegistry(modules: [
            OverviewFeatureModule(),
            AssetsFeatureModule(),
            MaintenanceFeatureModule(),
            ProfileFeatureModule()
        ])

        return AppDependencyContainer(
            bootstrapState: bootstrapState,
            clock: clock,
            idGenerator: idGenerator,
            eventBus: eventBus,
            commandDispatcher: commandDispatcher,
            hapticStrategy: hapticStrategy,
            audioPool: audioPool,
            sensoryCoordinator: sensoryCoordinator,
            themeRegistry: themeRegistry,
            themeStore: themeStore,
            toastCenter: toastCenter,
            experienceState: experienceState,
            roomRepository: roomRepo,
            assetRepository: assetRepo,
            maintenanceRepository: maintenanceRepo,
            maintenanceTemplateRepository: maintenanceTemplateRepo,
            warrantyRepository: warrantyRepo,
            documentRepository: documentRepo,
            valuationSnapshotRepository: valuationSnapshotRepo,
            documentBinaryStore: binaryStore,
            assetPhotoStore: photoStore,
            depreciationStrategies: depreciationMap,
            valuationSummaryService: valuationSummaryService,
            assetLedgerService: assetLedgerService,
            assetSensoryObserver: assetSensoryObserver,
            recurrenceStrategy: recurrenceStrategy,
            maintenanceScheduleEngine: scheduleEngine,
            maintenanceNotificationScheduler: notificationScheduler,
            maintenancePlanService: maintenancePlanService,
            maintenanceSensoryObserver: maintenanceSensoryObserver,
            shouldInstallNotificationDelegate: shouldInstallNotificationDelegate,
            warrantyEvaluationStrategy: warrantyEvaluationStrategy,
            warrantyRuleCatalog: warrantyRuleCatalog,
            warrantyRuleEngine: warrantyRuleEngine,
            warrantyNotificationScheduler: warrantyNotificationScheduler,
            warrantyTrackingService: warrantyTrackingService,
            warrantySensoryObserver: warrantySensoryObserver,
            documentVaultService: documentVaultService,
            documentNotificationScheduler: documentNotificationScheduler,
            documentSensoryObserver: documentSensoryObserver,
            householdValuationEngine: householdValuationEngine,
            currencyNormalizationStrategy: currencyStrategy,
            replacementCostStrategy: replacementStrategy,
            insuranceValuationStrategy: insuranceStrategy,
            valuationSnapshotService: valuationSnapshotService,
            overviewQueryEngine: overviewEngine,
            overviewQueryService: overviewService,
            sampleDataSeeder: seeder,
            featureRegistry: registry
        )
    }
}
