import Foundation

/// 【职责说明】：领域事件统一抽象契约，所有跨模块异步通知事件均需实现此协议。
/// 【设计模式】：观察者模式 (Observer) 的事件消息载体。
/// 【设计原则】：遵循接口隔离原则(ISP)与依赖倒置原则(DIP)，继承 `Sendable` 保障跨并发域安全传输。
public protocol IDomainEvent: Sendable {
    /// 事件唯一标识，用于幂等去重与追踪。
    var eventID: UUID { get }
    /// 事件发生时间点。
    var occurredAt: Date { get }
    /// 事件逻辑名称，用于日志记录与监控归类。
    var eventName: String { get }
}
