import Foundation

/// 【职责说明】：总览仪表盘跨五模块领域事件刷新观察者，订阅资产、房间、维保、保修、文档与估值快照变更事件并触发总览联动重算。
/// 【设计模式】：观察者模式 (Observer) + 生命周期句柄管理。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)，不直接持有业务模块视图或仓储，仅通过 `IDomainEventBus` 解耦响应。
public actor OverviewEventRefreshObserver {
    private let eventBus: any IDomainEventBus
    private let onRefreshNeeded: @MainActor @Sendable () async -> Void
    private var tokens: [DomainEventToken] = []
    private var isStarted: Bool = false

    /// 【业务意图】：构造总览跨模块事件刷新观察者。
    /// 【边界条件】：支持幂等启动与安全停止注销。
    /// 【副作用说明】：在调用 `start()` 前不注册任何订阅。
    public init(
        eventBus: any IDomainEventBus,
        onRefreshNeeded: @escaping @MainActor @Sendable () async -> Void
    ) {
        self.eventBus = eventBus
        self.onRefreshNeeded = onRefreshNeeded
    }

    /// 【业务意图】：启动对五大模块核心领域事件的订阅监听。
    /// 【边界条件】：重复调用幂等，不会产生重复订阅。
    /// 【副作用说明】：向 `eventBus` 注册跨五模块领域事件监听令牌。
    public func start() async {
        guard !isStarted else { return }
        isStarted = true

        var registered: [DomainEventToken] = []

        // 1. 资产与房间台账事件
        registered.append(await subscribeEvent(AssetRegisteredEvent.self))
        registered.append(await subscribeEvent(AssetUpdatedEvent.self))
        registered.append(await subscribeEvent(AssetDeletedEvent.self))
        registered.append(await subscribeEvent(AssetsBatchModifiedEvent.self))
        registered.append(await subscribeEvent(RoomCreatedEvent.self))
        registered.append(await subscribeEvent(RoomUpdatedEvent.self))
        registered.append(await subscribeEvent(RoomDeletedEvent.self))
        registered.append(await subscribeEvent(RoomsReorderedEvent.self))

        // 2. 维保计划与执行事件
        registered.append(await subscribeEvent(MaintenanceTaskCompletedEvent.self))
        registered.append(await subscribeEvent(MaintenancePlanCreatedEvent.self))
        registered.append(await subscribeEvent(MaintenancePlanUpdatedEvent.self))
        registered.append(await subscribeEvent(MaintenancePlanDeletedEvent.self))
        registered.append(await subscribeEvent(MaintenancePlanSkippedEvent.self))
        registered.append(await subscribeEvent(MaintenancePlanRescheduledEvent.self))
        registered.append(await subscribeEvent(MaintenancePlanOverdueDetectedEvent.self))

        // 3. 保修与报修事件
        registered.append(await subscribeEvent(WarrantyStatusChangedEvent.self))
        registered.append(await subscribeEvent(WarrantyCreatedEvent.self))
        registered.append(await subscribeEvent(WarrantyUpdatedEvent.self))
        registered.append(await subscribeEvent(WarrantyDeletedEvent.self))
        registered.append(await subscribeEvent(WarrantyExtendedEvent.self))
        registered.append(await subscribeEvent(WarrantyClaimRecordedEvent.self))
        registered.append(await subscribeEvent(WarrantyExpiringSoonDetectedEvent.self))
        registered.append(await subscribeEvent(WarrantyExpiredDetectedEvent.self))
        registered.append(await subscribeEvent(WarrantiesBatchCreatedEvent.self))

        // 4. 家庭文档库事件
        registered.append(await subscribeEvent(DocumentArchivedEvent.self))
        registered.append(await subscribeEvent(DocumentUpdatedEvent.self))
        registered.append(await subscribeEvent(DocumentDeletedEvent.self))
        registered.append(await subscribeEvent(DocumentExpiringSoonDetectedEvent.self))
        registered.append(await subscribeEvent(DocumentExpiredDetectedEvent.self))

        // 5. 估值快照与报告导出事件
        registered.append(await subscribeEvent(ValuationSnapshotCapturedEvent.self))
        registered.append(await subscribeEvent(ValuationSnapshotDeletedEvent.self))
        registered.append(await subscribeEvent(ValuationReportExportedEvent.self))

        tokens = registered
    }

    /// 【业务意图】：退订全部总览事件监听令牌，释放内存引用。
    /// 【边界条件】：重复调用安全忽略。
    /// 【副作用说明】：从 `eventBus` 移除所有已注册令牌。
    public func stop() async {
        guard isStarted else { return }
        isStarted = false
        for token in tokens {
            await eventBus.unsubscribe(token)
        }
        tokens.removeAll()
    }

    private func subscribeEvent<E: IDomainEvent>(_ type: E.Type) async -> DomainEventToken {
        let notify = onRefreshNeeded
        return await eventBus.subscribe(type) { _ in
            await notify()
        }
    }
}
