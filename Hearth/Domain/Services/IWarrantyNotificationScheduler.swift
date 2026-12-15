import Foundation

/// 【职责说明】：复用通知授权状态枚举以保持维保与保修两套本地通知调度器对外授权体验一致。
/// 【设计模式】：适配器契约复用 (Contract Alias)。
/// 【设计原则】：遵循依赖倒置原则(DIP)。
public typealias WarrantyNotificationAuthStatus = MaintenanceNotificationAuthStatus

/// 【职责说明】：已排程的保修临期/到期本地通知投影模型，用于单元测试断言与提醒诊断展示。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct ScheduledWarrantyReminder: Identifiable, Equatable, Sendable {
    /// 通知请求唯一标识符（如 `hearth.warranty.<uuid>.lead`）。
    public let id: String
    /// 关联的保修记录 ID。
    public let warrantyID: UUID
    /// 通知标题。
    public let title: String
    /// 通知正文。
    public let body: String
    /// 计划触发时间。
    public let fireDate: Date
    /// 深链跳转 URL 字符串（`hearth://warranty/record/<uuid>`）。
    public let deepLinkURLString: String

    /// 【业务意图】：构造已排程保修提醒记录。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        id: String,
        warrantyID: UUID,
        title: String,
        body: String,
        fireDate: Date,
        deepLinkURLString: String
    ) {
        self.id = id
        self.warrantyID = warrantyID
        self.title = title
        self.body = body
        self.fireDate = fireDate
        self.deepLinkURLString = deepLinkURLString
    }
}

/// 【职责说明】：保修临期与到期本地通知调度器抽象接口，隔离领域编排层与系统 `UNUserNotificationCenter`。
/// 【设计模式】：适配器 / 策略接口 (Adapter & Strategy)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与里氏替换原则(LSP)，生产注入 `UserNotificationWarrantyScheduler`，测试注入 `InMemoryWarrantyNotificationScheduler`。
public protocol IWarrantyNotificationScheduler: Sendable {
    /// 【业务意图】：查询当前系统通知授权状态。
    /// 【边界条件】：不主动触发系统弹窗。
    /// 【副作用说明】：只读异步查询。
    func authorizationStatus() async -> WarrantyNotificationAuthStatus

    /// 【业务意图】：向用户请求本地通知权限。
    /// 【边界条件】：测试实现直接返回模拟结果，不阻塞测试线程。
    /// 【副作用说明】：真机/常规模拟器首次请求时弹出系统授权对话框。
    func requestAuthorization() async -> WarrantyNotificationAuthStatus

    /// 【业务意图】：为单条保修档案同步 30 天临期预警与到期日通知（先清除旧队列再重建）。
    /// 【边界条件】：未授权、已关闭提醒或已过期时仅移除旧通知不抛错。
    /// 【副作用说明】：写入或清理本地通知请求。
    func syncReminder(for warranty: WarrantyRecordEntity, assetName: String?) async

    /// 【业务意图】：批量同步全屋保修档案的系统通知队列（清理孤立旧通知并重建有效排程）。
    /// 【边界条件】：仅操作 `hearth.warranty.` 前缀通知，不干扰维保通知。
    /// 【副作用说明】：批量更新本地通知队列。
    func syncAllReminders(for warranties: [WarrantyRecordEntity], assetNamesByID: [UUID: String]) async

    /// 【业务意图】：移除指定保修记录关联的全部待触发与已送达通知。
    /// 【边界条件】：不存在时静默忽略。
    /// 【副作用说明】：从通知中心移除对应请求。
    func removeReminders(forWarrantyID warrantyID: UUID) async

    /// 【业务意图】：查询当前尚在等待触发队列中的保修提醒清单。
    /// 【边界条件】：按触发时间升序返回。
    /// 【副作用说明】：只读查询。
    func pendingReminders() async -> [ScheduledWarrantyReminder]
}
