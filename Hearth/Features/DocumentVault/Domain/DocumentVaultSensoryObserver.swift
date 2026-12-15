import Foundation

/// 【职责说明】：订阅文档归档、更新、删除与保险估值报告导出领域事件，驱动统一的触觉反馈与低延迟合成音效响应。
/// 【设计模式】：观察者模式 (Observer)。
/// 【设计原则】：遵循单一职责原则(SRP)、依赖倒置原则(DIP)与迪米特法则(LoD)。
public actor DocumentVaultSensoryObserver {
    private let eventBus: any IDomainEventBus
    private let sensoryCoordinator: any ISensoryFeedbackCoordinator
    private var tokens: [DomainEventToken] = []
    private var isStarted: Bool = false

    /// 【业务意图】：注入领域事件总线与多感官协调器构造文档库与估值感官观察者。
    /// 【边界条件】：需显式调用 `start()` 启动监听。
    /// 【副作用说明】：无立即副作用。
    public init(
        eventBus: any IDomainEventBus,
        sensoryCoordinator: any ISensoryFeedbackCoordinator
    ) {
        self.eventBus = eventBus
        self.sensoryCoordinator = sensoryCoordinator
    }

    /// 【业务意图】：幂等注册文档库与估值报表 4 类领域事件监听并映射至多感官反馈。
    /// 【边界条件】：重复调用自动忽略。
    /// 【副作用说明】：向 `IDomainEventBus` 注册订阅句柄。
    public func start() async {
        guard !isStarted else { return }
        isStarted = true

        let coordinator = sensoryCoordinator

        tokens.append(
            await eventBus.subscribe(DocumentArchivedEvent.self) { _ in
                await MainActor.run {
                    coordinator.emit(.taskComplete)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(DocumentUpdatedEvent.self) { event in
                await MainActor.run {
                    if event.didReplaceBinary {
                        coordinator.emit(.primaryAction)
                    } else {
                        coordinator.playSound(.mechanicalClick, volumeScale: 0.9)
                    }
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(DocumentDeletedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.alertPing, volumeScale: 0.9)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(ValuationReportExportedEvent.self) { _ in
                await MainActor.run {
                    coordinator.emit(.taskComplete)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(ValuationSnapshotCapturedEvent.self) { _ in
                await MainActor.run {
                    coordinator.emit(.refreshComplete)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(ValuationSnapshotDeletedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.alertPing, volumeScale: 0.9)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(DocumentExpiringSoonDetectedEvent.self) { _ in
                await MainActor.run {
                    coordinator.emit(.warning)
                }
            }
        )
        tokens.append(
            await eventBus.subscribe(DocumentExpiredDetectedEvent.self) { _ in
                await MainActor.run {
                    coordinator.playSound(.alertPing, volumeScale: 0.9)
                }
            }
        )
    }

    /// 【业务意图】：注销全部订阅句柄并复位启动标志。
    /// 【边界条件】：未启动时为空操作。
    /// 【副作用说明】：从 `IDomainEventBus` 取消订阅。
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
