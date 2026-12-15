import Foundation
import UserNotifications

/// 【职责说明】：维保本地通知标识符与深链构建纯辅助工具，确保通知路由前缀、解析逻辑在生产与测试环境完全一致。
/// 【设计模式】：无状态工厂辅助器 (Stateless Helper)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum MaintenanceNotificationProtocol {
    /// 统一标识符前缀。
    public static let identifierPrefix = "hearth.maintenance."

    /// 【业务意图】：生成指定任务的临期提醒与到期提醒标识符列表。
    /// 【边界条件】：固定格式 `hearth.maintenance.<uuid>.lead` 与 `hearth.maintenance.<uuid>.due`。
    /// 【副作用说明】：无副作用。
    public static func identifiers(for taskID: UUID) -> (lead: String, due: String) {
        let base = "\(identifierPrefix)\(taskID.uuidString)"
        return ("\(base).lead", "\(base).due")
    }

    /// 【业务意图】：生成点击通知后跳转指定维保计划详情页的深链 URL 字符串。
    /// 【边界条件】：遵循 `Info.plist` 注册的 `hearth` Scheme。
    /// 【副作用说明】：无副作用。
    public static func deepLinkURLString(for taskID: UUID) -> String {
        "hearth://maintenance/task/\(taskID.uuidString)"
    }

    /// 【业务意图】：从 `hearth://maintenance/task/<uuid>` URL 解析出目标任务 UUID。
    /// 【边界条件】：非维保深链或 UUID 格式不合法返回 `nil`。
    /// 【副作用说明】：纯解析，无副作用。
    public static func parseTaskID(from url: URL) -> UUID? {
        guard url.scheme?.lowercased() == "hearth",
              url.host?.lowercased() == "maintenance" else {
            return nil
        }
        let segments = url.pathComponents.filter { $0 != "/" }
        guard segments.count >= 2,
              segments[0].lowercased() == "task",
              let uuid = UUID(uuidString: segments[1]) else {
            return nil
        }
        return uuid
    }
}

/// 【职责说明】：基于苹果原生 `UNUserNotificationCenter` 的维保提醒调度器，管理权限申请、临期/到期通知排程与清理。
/// 【设计模式】：适配器模式 (Adapter)。
/// 【设计原则】：遵循单一职责原则(SRP)、里氏替换原则(LSP)与依赖倒置原则(DIP)。
public final class UserNotificationMaintenanceScheduler: IMaintenanceNotificationScheduler, @unchecked Sendable {
    private let clock: any IClock
    private let scheduleEngine: MaintenanceScheduleEngine
    private let calendar: Calendar

    /// 【业务意图】：构造基于 `UNUserNotificationCenter` 的生产本地通知调度器。
    /// 【边界条件】：传入时钟与调度引擎用于计算临期/到期精确触发时刻。
    /// 【副作用说明】：无立即系统弹窗副作用。
    public init(
        clock: any IClock = SystemClock(),
        scheduleEngine: MaintenanceScheduleEngine = MaintenanceScheduleEngine(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) {
        self.clock = clock
        self.scheduleEngine = scheduleEngine
        self.calendar = calendar
    }

    /// 【业务意图】：查询系统通知授权状态。
    /// 【边界条件】：映射 `UNAuthorizationStatus` 到领域枚举。
    /// 【副作用说明】：只读异步查询 `UNUserNotificationCenter`。
    public func authorizationStatus() async -> MaintenanceNotificationAuthStatus {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            return .notDetermined
        case .authorized:
            return .authorized
        case .denied:
            return .denied
        case .provisional:
            return .provisional
        case .ephemeral:
            return .ephemeral
        @unknown default:
            return .notDetermined
        }
    }

    /// 【业务意图】：请求横幅、声音与角标通知权限。
    /// 【边界条件】：系统异常时回退当前授权状态查询结果。
    /// 【副作用说明】：首次调用可能触发 iOS 系统授权弹窗。
    public func requestAuthorization() async -> MaintenanceNotificationAuthStatus {
        let center = UNUserNotificationCenter.current()
        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            // 系统错误时不抛出崩溃，返回最新真实授权状态供 UI 展示指引
        }
        return await authorizationStatus()
    }

    /// 【业务意图】：同步单条维保任务的临期与到期通知请求。
    /// 【边界条件】：先移除该任务旧通知；仅当用户已授权且触发时间在未来时才写入系统待触发队列。
    /// 【副作用说明】：写入或移除 `UNUserNotificationCenter` 请求。
    public func syncReminder(for task: MaintenanceTaskEntity, assetName: String?) async {
        await removeReminders(forTaskID: task.id)
        let status = await authorizationStatus()
        guard status.canDeliverNotifications else { return }

        let triggers = scheduleEngine.computeReminderFireDates(for: task, asOf: clock.now())
        let ids = MaintenanceNotificationProtocol.identifiers(for: task.id)
        let center = UNUserNotificationCenter.current()
        let prefix = assetName.map { "\($0) · " } ?? ""
        let deepLink = MaintenanceNotificationProtocol.deepLinkURLString(for: task.id)

        if let leadDate = triggers.leadFireDate {
            let content = UNMutableNotificationContent()
            content.title = "维保临期提醒 · \(task.title)"
            content.body = "\(prefix)距计划维保日还有 \(task.reminderLeadDays) 天，建议提前备齐耗材（\(task.recurrenceRule.displayText)）。"
            content.sound = .default
            content.userInfo = [
                "taskID": task.id.uuidString,
                "deepLink": deepLink
            ]
            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: leadDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: ids.lead, content: content, trigger: trigger)
            try? await center.add(request)
        }

        if let dueDate = triggers.dueFireDate {
            let content = UNMutableNotificationContent()
            content.title = "今日维保到期 · \(task.title)"
            content.body = "\(prefix)计划今日执行，完成后请在「Hearth · 家档」打卡以顺延下一周期。"
            content.sound = .default
            content.userInfo = [
                "taskID": task.id.uuidString,
                "deepLink": deepLink
            ]
            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: dueDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: ids.due, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    /// 【业务意图】：全量同步全屋维保任务的系统通知队列（先清理已删除任务的孤立通知）。
    /// 【边界条件】：仅操作以 `hearth.maintenance.` 为前缀的通知请求，绝不误删其他模块通知。
    /// 【副作用说明】：批量更新 `UNUserNotificationCenter`。
    public func syncAllReminders(for tasks: [MaintenanceTaskEntity], assetNamesByID: [UUID: String]) async {
        let center = UNUserNotificationCenter.current()
        let existingRequests = await center.pendingNotificationRequests()
        let staleIDs = existingRequests
            .map(\.identifier)
            .filter { $0.hasPrefix(MaintenanceNotificationProtocol.identifierPrefix) }
        if !staleIDs.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: staleIDs)
        }

        let status = await authorizationStatus()
        guard status.canDeliverNotifications else { return }

        for task in tasks {
            let assetName = task.assetID.flatMap { assetNamesByID[$0] }
            await syncReminder(for: task, assetName: assetName)
        }
    }

    /// 【业务意图】：移除指定任务关联的临期与到期通知。
    /// 【边界条件】：同时清除 pending 与 delivered 通知。
    /// 【副作用说明】：调用 `UNUserNotificationCenter` 移除接口。
    public func removeReminders(forTaskID taskID: UUID) async {
        let ids = MaintenanceNotificationProtocol.identifiers(for: taskID)
        let idList = [ids.lead, ids.due]
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: idList)
        center.removeDeliveredNotifications(withIdentifiers: idList)
    }

    /// 【业务意图】：查询当前尚在系统等待触发队列中的维保提醒摘要。
    /// 【边界条件】：按触发时间升序返回。
    /// 【副作用说明】：只读查询。
    public func pendingReminders() async -> [ScheduledMaintenanceReminder] {
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return requests.compactMap { request in
            guard request.identifier.hasPrefix(MaintenanceNotificationProtocol.identifierPrefix),
                  let taskIDString = request.content.userInfo["taskID"] as? String,
                  let taskID = UUID(uuidString: taskIDString),
                  let calendarTrigger = request.trigger as? UNCalendarNotificationTrigger,
                  let nextDate = calendarTrigger.nextTriggerDate() else {
                return nil
            }
            let deepLink = (request.content.userInfo["deepLink"] as? String)
                ?? MaintenanceNotificationProtocol.deepLinkURLString(for: taskID)
            return ScheduledMaintenanceReminder(
                id: request.identifier,
                taskID: taskID,
                title: request.content.title,
                body: request.content.body,
                fireDate: nextDate,
                deepLinkURLString: deepLink
            )
        }
        .sorted { $0.fireDate < $1.fireDate }
    }
}

/// 【职责说明】：`UNUserNotificationCenterDelegate` 适配器，负责前台横幅展示及用户点击通知后解析深链路由至对应维保任务详情页。
/// 【设计模式】：适配器模式 (Adapter)。
/// 【设计原则】：遵循单一职责原则(SRP)与 Swift 6 严格并发隔离要求。
@MainActor
public final class MaintenanceNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    private let onOpenTask: @MainActor (UUID) -> Void
    private let onOpenWarranty: (@MainActor (UUID) -> Void)?
    private let onOpenDocument: (@MainActor (UUID) -> Void)?

    /// 【业务意图】：注入通知点击后的任务、保修与文档路由回调构造代理对象。
    /// 【边界条件】：回调固定在 `@MainActor` 执行；`onOpenWarranty` 与 `onOpenDocument` 可选以向后兼容。
    /// 【副作用说明】：无立即副作用。
    public init(
        onOpenTask: @escaping @MainActor (UUID) -> Void,
        onOpenWarranty: (@MainActor (UUID) -> Void)? = nil,
        onOpenDocument: (@MainActor (UUID) -> Void)? = nil
    ) {
        self.onOpenTask = onOpenTask
        self.onOpenWarranty = onOpenWarranty
        self.onOpenDocument = onOpenDocument
        super.init()
    }

    /// 【业务意图】：在前台使用应用时依然允许显示维保或保修提醒横幅与提示音。
    /// 【边界条件】：标准回调签名。
    /// 【副作用说明】：无数据修改。
    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    /// 【业务意图】：用户点击本地通知后提取 `taskID`、`warrantyID` 或 `deepLink` 并切到对应模块打开详情页。
    /// 【边界条件】：在非隔离回调内提前萃取纯 `UUID` 值类型再跳回 `@MainActor`，满足 Swift 6 `Sendable` 检查。
    /// 【副作用说明】：驱动 `AppExperienceState` 切换 Tab 并打开对应详情页。
    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let resolvedTaskID: UUID? = {
            if let rawTaskID = userInfo["taskID"] as? String, let parsed = UUID(uuidString: rawTaskID) {
                return parsed
            }
            if let rawLink = userInfo["deepLink"] as? String, let url = URL(string: rawLink) {
                return MaintenanceNotificationProtocol.parseTaskID(from: url)
            }
            return nil
        }()
        let resolvedWarrantyID: UUID? = {
            if let rawWarrantyID = userInfo["warrantyID"] as? String, let parsed = UUID(uuidString: rawWarrantyID) {
                return parsed
            }
            if let rawLink = userInfo["deepLink"] as? String, let url = URL(string: rawLink) {
                return WarrantyNotificationProtocol.parseWarrantyID(from: url)
            }
            return nil
        }()
        let resolvedDocumentID: UUID? = {
            if let rawDocID = userInfo["documentID"] as? String, let parsed = UUID(uuidString: rawDocID) {
                return parsed
            }
            if let rawLink = userInfo["deepLink"] as? String, let url = URL(string: rawLink) {
                return DocumentNotificationProtocol.parseDocumentID(from: url)
            }
            return nil
        }()

        if let resolvedTaskID {
            Task { @MainActor [weak self] in
                self?.onOpenTask(resolvedTaskID)
            }
        } else if let resolvedWarrantyID {
            Task { @MainActor [weak self] in
                self?.onOpenWarranty?(resolvedWarrantyID)
            }
        } else if let resolvedDocumentID {
            Task { @MainActor [weak self] in
                self?.onOpenDocument?(resolvedDocumentID)
            }
        }
        completionHandler()
    }
}

/// 【职责说明】：纯内存维保通知调度替身，专用于单元测试与 `-UITEST_MODE` 隔离运行，完全规避系统权限弹窗阻塞并支持精准断言。
/// 【设计模式】：测试替身 / 内存模拟适配器 (In-Memory Adapter)。
/// 【设计原则】：遵循里氏替换原则(LSP)与依赖倒置原则(DIP)。
public actor InMemoryMaintenanceNotificationScheduler: IMaintenanceNotificationScheduler {
    private var authStatus: MaintenanceNotificationAuthStatus
    private var requestedAuthResult: MaintenanceNotificationAuthStatus
    private var storedReminders: [String: ScheduledMaintenanceReminder] = [:]
    private let clock: any IClock
    private let scheduleEngine: MaintenanceScheduleEngine

    /// 【业务意图】：构造纯内存通知调度器。
    /// 【边界条件】：默认初始状态为 `.notDetermined`，调用 `requestAuthorization()` 后切换为 `.authorized`。
    /// 【副作用说明】：仅操作内存字典。
    public init(
        initialStatus: MaintenanceNotificationAuthStatus = .notDetermined,
        requestedStatus: MaintenanceNotificationAuthStatus = .authorized,
        clock: any IClock = SystemClock(),
        scheduleEngine: MaintenanceScheduleEngine = MaintenanceScheduleEngine()
    ) {
        self.authStatus = initialStatus
        self.requestedAuthResult = requestedStatus
        self.clock = clock
        self.scheduleEngine = scheduleEngine
    }

    /// 【业务意图】：供测试直接调整授权状态（如模拟用户拒绝权限）。
    /// 【边界条件】：无。
    /// 【副作用说明】：更新内存授权状态。
    public func setAuthorizationStatus(_ status: MaintenanceNotificationAuthStatus) {
        self.authStatus = status
    }

    /// 【业务意图】：读取当前内存模拟通知权限状态。
    /// 【边界条件】：无系统调用。
    /// 【副作用说明】：无副作用。
    public func authorizationStatus() async -> MaintenanceNotificationAuthStatus {
        authStatus
    }

    /// 【业务意图】：模拟用户授权流程并返回预设结果。
    /// 【边界条件】：不触发系统弹窗。
    /// 【副作用说明】：更新内存授权状态。
    public func requestAuthorization() async -> MaintenanceNotificationAuthStatus {
        authStatus = requestedAuthResult
        return authStatus
    }

    /// 【业务意图】：在内存中计算并写入任务的临期/到期通知排程记录。
    /// 【边界条件】：未授权、已暂停或关闭提醒时清空该任务通知。
    /// 【副作用说明】：更新内存通知表。
    public func syncReminder(for task: MaintenanceTaskEntity, assetName: String?) async {
        await removeReminders(forTaskID: task.id)
        guard authStatus.canDeliverNotifications else { return }

        let triggers = scheduleEngine.computeReminderFireDates(for: task, asOf: clock.now())
        let ids = MaintenanceNotificationProtocol.identifiers(for: task.id)
        let prefix = assetName.map { "\($0) · " } ?? ""
        let deepLink = MaintenanceNotificationProtocol.deepLinkURLString(for: task.id)

        if let leadDate = triggers.leadFireDate {
            storedReminders[ids.lead] = ScheduledMaintenanceReminder(
                id: ids.lead,
                taskID: task.id,
                title: "维保临期提醒 · \(task.title)",
                body: "\(prefix)距计划维保日还有 \(task.reminderLeadDays) 天",
                fireDate: leadDate,
                deepLinkURLString: deepLink
            )
        }
        if let dueDate = triggers.dueFireDate {
            storedReminders[ids.due] = ScheduledMaintenanceReminder(
                id: ids.due,
                taskID: task.id,
                title: "今日维保到期 · \(task.title)",
                body: "\(prefix)计划今日执行",
                fireDate: dueDate,
                deepLinkURLString: deepLink
            )
        }
    }

    /// 【业务意图】：全量重建内存通知队列。
    /// 【边界条件】：清除旧排程后重新排入当前活跃任务。
    /// 【副作用说明】：重写内存字典。
    public func syncAllReminders(for tasks: [MaintenanceTaskEntity], assetNamesByID: [UUID: String]) async {
        storedReminders.removeAll()
        guard authStatus.canDeliverNotifications else { return }
        for task in tasks {
            let assetName = task.assetID.flatMap { assetNamesByID[$0] }
            await syncReminder(for: task, assetName: assetName)
        }
    }

    /// 【业务意图】：移除指定任务关联的内存排程通知。
    /// 【边界条件】：不存在时安全忽略。
    /// 【副作用说明】：从内存字典删除对应键。
    public func removeReminders(forTaskID taskID: UUID) async {
        let ids = MaintenanceNotificationProtocol.identifiers(for: taskID)
        storedReminders.removeValue(forKey: ids.lead)
        storedReminders.removeValue(forKey: ids.due)
    }

    /// 【业务意图】：按触发时刻升序返回当前内存中的所有已排程提醒。
    /// 【边界条件】：无副作用。
    /// 【副作用说明】：只读查询。
    public func pendingReminders() async -> [ScheduledMaintenanceReminder] {
        storedReminders.values.sorted { $0.fireDate < $1.fireDate }
    }
}
