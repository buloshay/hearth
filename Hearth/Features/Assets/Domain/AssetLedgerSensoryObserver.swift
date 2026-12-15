import Foundation

/// 【职责说明】：订阅资产与房间领域的全部 CRUD 与批量操作事件，在主线程协同调度相应的机械声学反馈，实现业务层与感官引擎的彻底解耦。
/// 【设计模式】：观察者模式 (Observer)。
/// 【设计原则】：遵循单一职责原则(SRP)、依赖倒置原则(DIP)与迪米特法则(LoD)。
public actor AssetLedgerSensoryObserver {
    private let eventBus: any IDomainEventBus
    private let sensoryCoordinator: any ISensoryFeedbackCoordinator
    private var tokens: [DomainEventToken] = []
    private var isStarted: Bool = false

    /// 【业务意图】：注入领域事件总线与多感官协调器构造资产台账感官观察者。
    /// 【边界条件】：构造函数不自动订阅，需显式调用 `start()`。
    /// 【副作用说明】：无立即副作用。
    public init(
        eventBus: any IDomainEventBus,
        sensoryCoordinator: any ISensoryFeedbackCoordinator
    ) {
        self.eventBus = eventBus
        self.sensoryCoordinator = sensoryCoordinator
    }

    /// 【业务意图】：幂等启动领域事件监听，为资产登记、更新、删除、批量变更及房间增删改重排绑定声学提示。
    /// 【边界条件】：重复调用 `start()` 不会产生重复订阅。
    /// 【副作用说明】：向 `IDomainEventBus` 注册 8 个事件订阅句柄。
    public func start() async {
        guard !isStarted else { return }
        isStarted = true

        let coordinator = sensoryCoordinator

        tokens.append(
            await eventBus.subscribe(AssetRegisteredEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.taskChime, volumeScale: 1.0)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(AssetUpdatedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.mechanicalClick, volumeScale: 0.95)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(AssetDeletedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.alertPing, volumeScale: 1.0)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(AssetsBatchModifiedEvent.self) { event in
                await MainActor.run {
                    let cue: SoundCue = (event.operationKind == .deleted) ? .alertPing : .mechanicalClick
                    coordinator.playSound(cue, volumeScale: 1.0)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(RoomCreatedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.taskChime, volumeScale: 0.92)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(RoomUpdatedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.mechanicalClick, volumeScale: 0.9)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(RoomDeletedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.alertPing, volumeScale: 0.95)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(RoomsReorderedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.tabSlide, volumeScale: 0.85)
                }
            }
        )
    }

    /// 【业务意图】：注销全部领域事件监听句柄并恢复未启动状态。
    /// 【边界条件】：未启动或已停止时安全为空操作。
    /// 【副作用说明】：从 `IDomainEventBus` 移除订阅记录。
    public func stop() async {
        guard isStarted else { return }
        isStarted = false
        let activeTokens = tokens
        tokens.removeAll()
        for token in activeTokens {
            await eventBus.unsubscribe(token)
        }
    }
}
