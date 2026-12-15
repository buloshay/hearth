import Foundation

/// 【职责说明】：订阅维保领域的全部计划下发、完成打卡、逾期检测、跳过顺延、改期与模板变更事件，驱动统一多感官触觉与声学反馈。
/// 【设计模式】：观察者模式 (Observer)。
/// 【设计原则】：遵循单一职责原则(SRP)、依赖倒置原则(DIP)与迪米特法则(LoD)。
public actor MaintenanceSensoryObserver {
    private let eventBus: any IDomainEventBus
    private let sensoryCoordinator: any ISensoryFeedbackCoordinator
    private var tokens: [DomainEventToken] = []
    private var isStarted: Bool = false

    /// 【业务意图】：注入领域事件总线与多感官协调器构造维保感官观察者。
    /// 【边界条件】：构造函数不自动订阅，需显式调用 `start()`。
    /// 【副作用说明】：无立即副作用。
    public init(
        eventBus: any IDomainEventBus,
        sensoryCoordinator: any ISensoryFeedbackCoordinator
    ) {
        self.eventBus = eventBus
        self.sensoryCoordinator = sensoryCoordinator
    }

    /// 【业务意图】：幂等启动维保领域事件监听并映射为对应声学与触觉反馈。
    /// 【边界条件】：重复调用 `start()` 不会产生重复订阅。
    /// 【副作用说明】：向 `IDomainEventBus` 注册 7 个维保事件订阅句柄。
    public func start() async {
        guard !isStarted else { return }
        isStarted = true

        let coordinator = sensoryCoordinator

        tokens.append(
            await eventBus.subscribe(MaintenanceTaskCompletedEvent.self) { _ in
                await MainActor.run {
                    coordinator.emit(.taskComplete)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(MaintenancePlanOverdueDetectedEvent.self) { _ in
                await MainActor.run {
                    coordinator.emit(.warning)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(MaintenancePlanCreatedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.mechanicalClick, volumeScale: 1.0)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(MaintenancePlanSkippedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.tabSlide, volumeScale: 0.9)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(MaintenancePlanRescheduledEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.dialTick, volumeScale: 0.9)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(MaintenancePlanDeletedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.alertPing, volumeScale: 0.95)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(MaintenanceTemplateChangedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.switchToggle, volumeScale: 0.85)
                }
            }
        )
    }

    /// 【业务意图】：注销全部维保领域事件监听句柄并重置状态。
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
