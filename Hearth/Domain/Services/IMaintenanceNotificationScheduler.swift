import Foundation

/// 【职责说明】：本地通知权限状态跨平台抽象枚举，隔离领域层与 `UserNotifications` 框架类型。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与单一职责原则(SRP)。
public enum MaintenanceNotificationAuthStatus: String, Sendable, Equatable {
    /// 用户尚未做出授权决定。
    case notDetermined
    /// 已获得系统通知发送权限。
    case authorized
    /// 用户在系统设置中拒绝通知权限。
    case denied
    /// 静默临时授权。
    case provisional
    /// 轻应用临时授权。
    case ephemeral

    /// 【业务意图】：判断是否具备排程通知能力。
    /// 【边界条件】：`.authorized`、`.provisional`、`.ephemeral` 均视为可投递。
    /// 【副作用说明】：纯计算属性，无副作用。
    public var canDeliverNotifications: Bool {
        switch self {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined, .denied:
            return false
        }
    }
}

/// 【职责说明】：已排程的维保本地通知投影描述，用于测试验证与提醒诊断列表展示。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct ScheduledMaintenanceReminder: Identifiable, Equatable, Sendable {
    /// 通知请求唯一标识符（例如 `hearth.maintenance.<uuid>.lead`）。
    public let id: String
    /// 关联的维保任务 ID。
    public let taskID: UUID
    /// 通知标题。
    public let title: String
    /// 通知正文。
    public let body: String
    /// 计划触发时间。
    public let fireDate: Date
    /// 深链跳转 URL 字符串。
    public let deepLinkURLString: String

    /// 【业务意图】：构造已排程维保提醒记录。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        id: String,
        taskID: UUID,
        title: String,
        body: String,
        fireDate: Date,
        deepLinkURLString: String
    ) {
        self.id = id
        self.taskID = taskID
        self.title = title
        self.body = body
        self.fireDate = fireDate
        self.deepLinkURLString = deepLinkURLString
    }
}

/// 【职责说明】：维保本地通知提醒调度器抽象契约，负责权限查询/申请、按任务同步临期/到期通知及移除取消。
/// 【设计模式】：适配器 / 策略接口 (Adapter & Strategy)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与里氏替换原则(LSP)，生产注入 `UserNotificationMaintenanceScheduler`，测试注入 `InMemoryMaintenanceNotificationScheduler`。
public protocol IMaintenanceNotificationScheduler: Sendable {
    /// 【业务意图】：查询当前系统通知授权状态。
    /// 【边界条件】：不主动弹出系统授权窗。
    /// 【副作用说明】：只读异步查询。
    func authorizationStatus() async -> MaintenanceNotificationAuthStatus

    /// 【业务意图】：向用户请求本地通知权限（横幅/声音/角标）。
    /// 【边界条件】：测试实现直接返回模拟结果，不阻塞测试线程。
    /// 【副作用说明】：在真机/常规模拟器首次请求时弹出系统授权对话框。
    func requestAuthorization() async -> MaintenanceNotificationAuthStatus

    /// 【业务意图】：根据任务周期、提前量、开关与状态，全量刷新单条任务的本地通知（先清旧后重建）。
    /// 【边界条件】：未授权、已暂停、关闭提醒或缺少合法未来触发时刻时仅清理旧通知不报错。
    /// 【副作用说明】：写入或移除待投递本地通知队列。
    func syncReminder(for task: MaintenanceTaskEntity, assetName: String?) async

    /// 【业务意图】：批量同步全屋维保任务的本地通知队列。
    /// 【边界条件】：会清理无效/已关闭任务的残留通知。
    /// 【副作用说明】：批量更新本地通知队列。
    func syncAllReminders(for tasks: [MaintenanceTaskEntity], assetNamesByID: [UUID: String]) async

    /// 【业务意图】：移除指定任务关联的全部待触发与已送达通知。
    /// 【边界条件】：不存在时静默忽略。
    /// 【副作用说明】：从通知中心移除对应请求。
    func removeReminders(forTaskID taskID: UUID) async

    /// 【业务意图】：读取当前尚未触发的维保通知排程清单。
    /// 【边界条件】：仅包含本应用以 `hearth.maintenance.` 前缀创建的通知。
    /// 【副作用说明】：只读查询。
    func pendingReminders() async -> [ScheduledMaintenanceReminder]
}
