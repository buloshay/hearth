import Foundation

/// 【职责说明】：订阅保修追踪全部领域事件（新建、更新、延保、报修、状态流转、临期预警、过期检测、批量创建、删除），驱动统一触觉与低延迟声学反馈。
/// 【设计模式】：观察者模式 (Observer)。
/// 【设计原则】：遵循单一职责原则(SRP)、依赖倒置原则(DIP)与迪米特法则(LoD)。
public actor WarrantySensoryObserver {
    private let eventBus: any IDomainEventBus
    private let sensoryCoordinator: any ISensoryFeedbackCoordinator
    private var tokens: [DomainEventToken] = []
    private var isStarted: Bool = false

    /// 【业务意图】：注入领域事件总线与多感官协调器构造保修感官观察者。
    /// 【边界条件】：需显式调用 `start()` 注册监听。
    /// 【副作用说明】：无立即副作用。
    public init(
        eventBus: any IDomainEventBus,
        sensoryCoordinator: any ISensoryFeedbackCoordinator
    ) {
        self.eventBus = eventBus
        self.sensoryCoordinator = sensoryCoordinator
    }

    /// 【业务意图】：幂等启动保修领域事件订阅并映射为机械触觉与合成音效。
    /// 【边界条件】：重复调用不会产生重复订阅。
    /// 【副作用说明】：向 `IDomainEventBus` 注册 9 类保修领域事件监听句柄。
    public func start() async {
        guard !isStarted else { return }
        isStarted = true

        let coordinator = sensoryCoordinator

        tokens.append(
            await eventBus.subscribe(WarrantyCreatedEvent.self) { _ in
                await MainActor.run {
                    coordinator.emit(.primaryAction)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(WarrantiesBatchCreatedEvent.self) { _ in
                await MainActor.run {
                    coordinator.emit(.taskComplete)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(WarrantyUpdatedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.mechanicalClick, volumeScale: 0.9)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(WarrantyExtendedEvent.self) { _ in
                await MainActor.run {
                    coordinator.emit(.taskComplete)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(WarrantyClaimRecordedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.switchToggle, volumeScale: 0.95)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(WarrantyStatusChangedEvent.self) { event in
                await MainActor.run {
                    if event.newState == .expiringSoon || event.newState == .expired {
                        coordinator.playSound(.alertPing, volumeScale: 0.85)
                    } else {
                        coordinator.playSound(.dialTick, volumeScale: 0.85)
                    }
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(WarrantyExpiringSoonDetectedEvent.self) { _ in
                await MainActor.run {
                    coordinator.emit(.warning)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(WarrantyExpiredDetectedEvent.self) { _ in
                await MainActor.run {
                    coordinator.emit(.warning)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(WarrantyDeletedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.alertPing, volumeScale: 0.95)
                }
            }
        )
    }

    /// 【业务意图】：注销全部保修事件订阅句柄并重置启动标志。
    /// 【边界条件】：未启动时安全为空操作。
    /// 【副作用说明】：从 `IDomainEventBus` 移除订阅句柄。
    public func stop() async {
        guard isStarted else { return }
        isStarted = false
        let active = tokens
        tokens.removeAll()
        for token in active {
            await eventBus.unsubscribe(token)
        }
    }
}
