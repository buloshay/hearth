import Foundation

/// 【职责说明】：复用通知授权状态枚举，保证文档到期提醒与维保/保修本地通知权限体验一致。
/// 【设计模式】：适配器契约复用 (Contract Alias)。
/// 【设计原则】：遵循依赖倒置原则(DIP)。
public typealias DocumentNotificationAuthStatus = MaintenanceNotificationAuthStatus

/// 【职责说明】：已排程的文档到期/临期本地通知投影模型，供单元测试断言与工作台诊断使用。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct ScheduledDocumentReminder: Identifiable, Equatable, Sendable {
    /// 通知请求唯一标识符（如 `hearth.document.<uuid>.lead`）。
    public let id: String
    /// 关联的文档 ID。
    public let documentID: UUID
    /// 通知标题。
    public let title: String
    /// 通知正文。
    public let body: String
    /// 计划触发时间。
    public let fireDate: Date
    /// 深链跳转 URL 字符串（`hearth://document/record/<uuid>`）。
    public let deepLinkURLString: String

    /// 【业务意图】：构造已排程文档到期提醒条目。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        id: String,
        documentID: UUID,
        title: String,
        body: String,
        fireDate: Date,
        deepLinkURLString: String
    ) {
        self.id = id
        self.documentID = documentID
        self.title = title
        self.body = body
        self.fireDate = fireDate
        self.deepLinkURLString = deepLinkURLString
    }
}

/// 【职责说明】：家庭文档到期本地通知调度器抽象接口，隔离领域编排层与系统 `UNUserNotificationCenter`。
/// 【设计模式】：适配器 / 策略接口 (Adapter & Strategy)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与里氏替换原则(LSP)，生产注入 `UserNotificationDocumentScheduler`，测试注入 `InMemoryDocumentNotificationScheduler`。
public protocol IDocumentNotificationScheduler: Sendable {
    /// 【业务意图】：查询当前系统通知授权状态。
    /// 【边界条件】：不主动触发系统弹窗。
    /// 【副作用说明】：只读异步查询。
    func authorizationStatus() async -> DocumentNotificationAuthStatus

    /// 【业务意图】：向用户请求本地通知权限。
    /// 【边界条件】：测试实现直接返回模拟结果，不阻塞测试线程。
    /// 【副作用说明】：首次请求时可能弹出系统授权弹窗。
    func requestAuthorization() async -> DocumentNotificationAuthStatus

    /// 【业务意图】：为单份文档同步临期与到期日通知（先清除旧队列再重建）。
    /// 【边界条件】：未设置到期日、关闭提醒或已过期时仅清除旧通知不抛错。
    /// 【副作用说明】：写入或清理本地通知请求。
    func syncReminder(for document: DocumentRecordEntity, assetName: String?) async

    /// 【业务意图】：批量同步全部文档的到期本地通知队列（仅清理 `hearth.document.` 前缀通知，不干扰维保/保修）。
    /// 【边界条件】：未授权时清理已有文档待发队列后返回。
    /// 【副作用说明】：批量更新本地通知队列。
    func syncAllReminders(for documents: [DocumentRecordEntity], assetNamesByID: [UUID: String]) async

    /// 【业务意图】：移除指定文档关联的全部待触发与已送达通知。
    /// 【边界条件】：不存在时静默忽略。
    /// 【副作用说明】：从通知中心移除对应请求。
    func removeReminders(forDocumentID documentID: UUID) async

    /// 【业务意图】：查询当前尚在等待触发队列中的文档到期提醒清单。
    /// 【边界条件】：按触发时间升序返回。
    /// 【副作用说明】：只读查询。
    func pendingReminders() async -> [ScheduledDocumentReminder]
}
