import Foundation

/// 【职责说明】：事件总线订阅令牌，用于在观察者销毁或退出作用域时显式注销订阅。
/// 【设计模式】：观察者模式 (Observer) 的生命周期句柄。
/// 【设计原则】：遵循单一职责原则(SRP)，仅持有唯一订阅标识与事件类型键。
public struct DomainEventToken: Hashable, Sendable {
    /// 订阅唯一标识符。
    public let id: UUID
    /// 订阅绑定的事件类型名。
    public let eventTypeKey: String

    /// 【业务意图】：构造订阅句柄。
    /// 【边界条件】：内部使用，由事件总线在注册订阅时生成。
    /// 【副作用说明】：无副作用。
    init(id: UUID, eventTypeKey: String) {
        self.id = id
        self.eventTypeKey = eventTypeKey
    }
}

/// 【职责说明】：领域事件总线抽象接口，解耦事件发布者与多端订阅者（统计、通知、触觉响应等）。
/// 【设计模式】：观察者模式 (Observer) / 发布-订阅模式 (Pub-Sub)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与迪米特法则(LoD)，模块之间仅通过事件总线通信而不直接相互持有。
public protocol IDomainEventBus: Sendable {
    /// 【业务意图】：向事件总线广播一条强类型领域事件，通知所有匹配类型的活跃订阅者。
    /// 【边界条件】：若当前无匹配订阅者，事件静默完成不阻塞发布方。
    /// 【副作用说明】：异步唤醒并调用已注册的事件回调闭包。
    func publish<Event: IDomainEvent>(_ event: Event) async

    /// 【业务意图】：注册指定类型领域事件的异步监听回调，并返回用于取消订阅的令牌。
    /// 【边界条件】：回调闭包需满足 `@Sendable`，避免在回调中捕获非并发安全的状态。
    /// 【副作用说明】：在事件总线内部存储订阅表记录。
    func subscribe<Event: IDomainEvent>(
        _ eventType: Event.Type,
        handler: @escaping @Sendable (Event) async -> Void
    ) async -> DomainEventToken

    /// 【业务意图】：根据订阅令牌移除对应的监听回调，防止悬空订阅与内存增长。
    /// 【边界条件】：若令牌已注销或不存在，安全忽略不报错。
    /// 【副作用说明】：从事件总线内部订阅表中删除对应条目。
    func unsubscribe(_ token: DomainEventToken) async
}

/// 【职责说明】：基于 Swift `actor` 的线程安全领域事件总线默认实现。
/// 【设计模式】：观察者模式 (Observer)。
/// 【设计原则】：遵循单一职责原则(SRP)与里氏替换原则(LSP)，通过 actor 隔离保证高并发下的订阅表一致性。
public actor DomainEventBus: IDomainEventBus {
    private var subscribers: [String: [UUID: @Sendable (any IDomainEvent) async -> Void]] = [:]

    /// 【业务意图】：创建空订阅表的领域事件总线实例。
    /// 【边界条件】：无前置条件。
    /// 【副作用说明】：无副作用。
    public init() {}

    /// 【业务意图】：广播强类型领域事件给所有对应类型的订阅处理器。
    /// 【边界条件】：复制当前快照回调列表后再依次异步执行，避免回调内部注销订阅导致迭代异常。
    /// 【副作用说明】：按注册顺序依次 `await` 订阅处理器执行完成。
    public func publish<Event: IDomainEvent>(_ event: Event) async {
        let key = String(reflecting: Event.self)
        guard let entries = subscribers[key], !entries.isEmpty else {
            return
        }
        let handlers = Array(entries.values)
        for handler in handlers {
            await handler(event)
        }
    }

    /// 【业务意图】：订阅特定类型事件并返回取消令牌。
    /// 【边界条件】：通过类型反射名 `String(reflecting:)` 区分不同事件类型。
    /// 【副作用说明】：向 `subscribers` 字典插入类型擦除后的处理闭包。
    public func subscribe<Event: IDomainEvent>(
        _ eventType: Event.Type,
        handler: @escaping @Sendable (Event) async -> Void
    ) async -> DomainEventToken {
        let key = String(reflecting: eventType)
        let tokenID = UUID()
        var entries = subscribers[key] ?? [:]
        entries[tokenID] = { rawEvent in
            guard let typedEvent = rawEvent as? Event else { return }
            await handler(typedEvent)
        }
        subscribers[key] = entries
        return DomainEventToken(id: tokenID, eventTypeKey: key)
    }

    /// 【业务意图】：注销指定令牌对应的订阅者。
    /// 【边界条件】：若该事件类型下已无其他订阅者，则顺带清理空桶。
    /// 【副作用说明】：修改内部 `subscribers` 状态。
    public func unsubscribe(_ token: DomainEventToken) async {
        guard var entries = subscribers[token.eventTypeKey] else { return }
        entries.removeValue(forKey: token.id)
        if entries.isEmpty {
            subscribers.removeValue(forKey: token.eventTypeKey)
        } else {
            subscribers[token.eventTypeKey] = entries
        }
    }
}
