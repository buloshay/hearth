import Foundation
import UserNotifications

/// 【职责说明】：保修临期本地通知标识符、触发时刻计算与深链解析工具，与维保通知协议共享 `hearth://` 规范且通过独立前缀隔离。
/// 【设计模式】：无状态工厂辅助器 (Stateless Helper)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum WarrantyNotificationProtocol {
    /// 保修本地通知标识符前缀（与 `hearth.maintenance.` 严格隔离）。
    public static let identifierPrefix = "hearth.warranty."

    /// 【业务意图】：生成指定保修记录的临期预警与到期提醒标识符元组。
    /// 【边界条件】：固定格式 `hearth.warranty.<uuid>.lead` 与 `hearth.warranty.<uuid>.due`。
    /// 【副作用说明】：无副作用。
    public static func identifiers(for warrantyID: UUID) -> (lead: String, due: String) {
        let base = "\(identifierPrefix)\(warrantyID.uuidString)"
        return ("\(base).lead", "\(base).due")
    }

    /// 【业务意图】：生成点击通知后跳转指定保修详情页的深链 URL 字符串。
    /// 【边界条件】：遵循 `Info.plist` 注册的 `hearth` Scheme。
    /// 【副作用说明】：无副作用。
    public static func deepLinkURLString(for warrantyID: UUID) -> String {
        "hearth://warranty/record/\(warrantyID.uuidString)"
    }

    /// 【业务意图】：从 `hearth://warranty/record/<uuid>` URL 解析出保修记录 UUID。
    /// 【边界条件】：非保修深链或 UUID 不合法返回 `nil`。
    /// 【副作用说明】：纯解析，无副作用。
    public static func parseWarrantyID(from url: URL) -> UUID? {
        guard url.scheme?.lowercased() == "hearth",
              url.host?.lowercased() == "warranty" else {
            return nil
        }
        let segments = url.pathComponents.filter { $0 != "/" }
        guard segments.count >= 2,
              segments[0].lowercased() == "record",
              let uuid = UUID(uuidString: segments[1]) else {
            return nil
        }
        return uuid
    }

    /// 【业务意图】：计算保修临期预警与到期日当天的未来本地通知触发时刻。
    /// 【边界条件】：
    /// - 未开启提醒、总保障月数为 0 或已过期时返回 `(nil, nil)`；
    /// - 若提前提醒时刻已过但到期日尚未过去，仅排程到期日提醒。
    /// 【副作用说明】：纯日历推算，无外部副作用。
    public static func computeReminderFireDates(
        for warranty: WarrantyRecordEntity,
        evaluation: WarrantyEvaluationResult,
        asOf referenceDate: Date,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> (leadFireDate: Date?, dueFireDate: Date?) {
        guard warranty.isReminderEnabled,
              warranty.totalDurationMonths > 0,
              evaluation.coverageState != .expired,
              evaluation.coverageState != .noWarranty else {
            return (nil, nil)
        }

        let dueDay = calendar.date(
            bySettingHour: warranty.reminderHour,
            minute: warranty.reminderMinute,
            second: 0,
            of: evaluation.expirationDate
        ) ?? evaluation.expirationDate

        let dueFireDate = dueDay > referenceDate ? dueDay : nil

        let leadFireDate: Date?
        if warranty.reminderLeadDays > 0,
           let leadDayRaw = calendar.date(byAdding: .day, value: -warranty.reminderLeadDays, to: dueDay),
           leadDayRaw > referenceDate {
            leadFireDate = leadDayRaw
        } else {
            leadFireDate = nil
        }

        return (leadFireDate, dueFireDate)
    }
}

/// 【职责说明】：基于苹果原生 `UNUserNotificationCenter` 的保修临期预警调度器，负责权限检查、排程与清理。
/// 【设计模式】：适配器模式 (Adapter)。
/// 【设计原则】：遵循单一职责原则(SRP)、里氏替换原则(LSP)与依赖倒置原则(DIP)。
public final class UserNotificationWarrantyScheduler: IWarrantyNotificationScheduler, @unchecked Sendable {
    private let clock: any IClock
    private let evaluationStrategy: any IWarrantyEvaluationStrategy
    private let calendar: Calendar

    /// 【业务意图】：构造基于 `UNUserNotificationCenter` 的生产保修通知调度器。
    /// 【边界条件】：注入时钟与评估策略以精确计算到期日和提醒触发时刻。
    /// 【副作用说明】：无立即系统弹窗副作用。
    public init(
        clock: any IClock = SystemClock(),
        evaluationStrategy: any IWarrantyEvaluationStrategy = StandardWarrantyEvaluationStrategy(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) {
        self.clock = clock
        self.evaluationStrategy = evaluationStrategy
        self.calendar = calendar
    }

    /// 【业务意图】：查询系统通知授权状态。
    /// 【边界条件】：映射为领域无关的 `WarrantyNotificationAuthStatus`。
    /// 【副作用说明】：只读异步查询 `UNUserNotificationCenter`。
    public func authorizationStatus() async -> WarrantyNotificationAuthStatus {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined: return .notDetermined
        case .authorized: return .authorized
        case .denied: return .denied
        case .provisional: return .provisional
        case .ephemeral: return .ephemeral
        @unknown default: return .notDetermined
        }
    }

    /// 【业务意图】：请求系统本地通知授权。
    /// 【边界条件】：系统异常时回退最新状态。
    /// 【副作用说明】：首次请求时可能弹出系统授权弹窗。
    public func requestAuthorization() async -> WarrantyNotificationAuthStatus {
        let center = UNUserNotificationCenter.current()
        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            // 系统弹窗失败时不抛出，返回当前授权态供引导条呈现
        }
        return await authorizationStatus()
    }

    /// 【业务意图】：同步单条保修档案的临期（默认 30 天）与到期日通知。
    /// 【边界条件】：先注销旧排程；未授权或无未来触发时刻时不写入。
    /// 【副作用说明】：写入或清理 `UNUserNotificationCenter` 请求。
    public func syncReminder(for warranty: WarrantyRecordEntity, assetName: String?) async {
        await removeReminders(forWarrantyID: warranty.id)
        let status = await authorizationStatus()
        guard status.canDeliverNotifications else { return }

        let now = clock.now()
        let eval = evaluationStrategy.evaluate(record: warranty, asOf: now)
        let triggers = WarrantyNotificationProtocol.computeReminderFireDates(
            for: warranty,
            evaluation: eval,
            asOf: now,
            calendar: calendar
        )
        let ids = WarrantyNotificationProtocol.identifiers(for: warranty.id)
        let center = UNUserNotificationCenter.current()
        let prefix = assetName.map { "\($0) · " } ?? ""
        let deepLink = WarrantyNotificationProtocol.deepLinkURLString(for: warranty.id)

        if let leadDate = triggers.leadFireDate {
            let content = UNMutableNotificationContent()
            content.title = "保修临期预警 · \(assetName ?? warranty.providerName)"
            content.body = "\(prefix)\(warranty.providerName) 质保将在 \(warranty.reminderLeadDays) 天后到期，建议核对异常并及时报修或续保。"
            content.sound = .default
            content.userInfo = [
                "warrantyID": warranty.id.uuidString,
                "deepLink": deepLink
            ]
            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: leadDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: ids.lead, content: content, trigger: trigger)
            try? await center.add(request)
        }

        if let dueDate = triggers.dueFireDate {
            let content = UNMutableNotificationContent()
            content.title = "今日质保到期 · \(assetName ?? warranty.providerName)"
            content.body = "\(prefix)\(warranty.providerName) 保单今日到期，可在「Hearth · 家档」登记延保或归档。"
            content.sound = .default
            content.userInfo = [
                "warrantyID": warranty.id.uuidString,
                "deepLink": deepLink
            ]
            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: dueDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: ids.due, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    /// 【业务意图】：全量同步全屋保修通知队列，仅清理 `hearth.warranty.` 前缀通知，绝不误删维保通知。
    /// 【边界条件】：未授权时清理已有待发队列后返回。
    /// 【副作用说明】：批量更新系统通知队列。
    public func syncAllReminders(for warranties: [WarrantyRecordEntity], assetNamesByID: [UUID: String]) async {
        let center = UNUserNotificationCenter.current()
        let existing = await center.pendingNotificationRequests()
        let staleIDs = existing
            .map(\.identifier)
            .filter { $0.hasPrefix(WarrantyNotificationProtocol.identifierPrefix) }
        if !staleIDs.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: staleIDs)
        }

        let status = await authorizationStatus()
        guard status.canDeliverNotifications else { return }

        for warranty in warranties {
            await syncReminder(for: warranty, assetName: assetNamesByID[warranty.assetID])
        }
    }

    /// 【业务意图】：移除指定保修档案的临期及到期通知请求。
    /// 【边界条件】：同时移除 pending 与 delivered。
    /// 【副作用说明】：操作 `UNUserNotificationCenter`。
    public func removeReminders(forWarrantyID warrantyID: UUID) async {
        let ids = WarrantyNotificationProtocol.identifiers(for: warrantyID)
        let idList = [ids.lead, ids.due]
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: idList)
        center.removeDeliveredNotifications(withIdentifiers: idList)
    }

    /// 【业务意图】：查询当前尚在系统等待队列中的保修预警摘要。
    /// 【边界条件】：按触发时间升序排序。
    /// 【副作用说明】：只读查询。
    public func pendingReminders() async -> [ScheduledWarrantyReminder] {
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return requests.compactMap { request in
            guard request.identifier.hasPrefix(WarrantyNotificationProtocol.identifierPrefix),
                  let rawID = request.content.userInfo["warrantyID"] as? String,
                  let warrantyID = UUID(uuidString: rawID),
                  let trigger = request.trigger as? UNCalendarNotificationTrigger,
                  let fireDate = trigger.nextTriggerDate() else {
                return nil
            }
            let deepLink = (request.content.userInfo["deepLink"] as? String)
                ?? WarrantyNotificationProtocol.deepLinkURLString(for: warrantyID)
            return ScheduledWarrantyReminder(
                id: request.identifier,
                warrantyID: warrantyID,
                title: request.content.title,
                body: request.content.body,
                fireDate: fireDate,
                deepLinkURLString: deepLink
            )
        }
        .sorted { $0.fireDate < $1.fireDate }
    }
}

/// 【职责说明】：纯内存保修通知调度替身，专用于单元测试与 `-UITEST_MODE` 隔离环境，支持精准日期与深链断言。
/// 【设计模式】：测试替身 / 内存模拟适配器 (In-Memory Adapter)。
/// 【设计原则】：遵循里氏替换原则(LSP)与依赖倒置原则(DIP)。
public actor InMemoryWarrantyNotificationScheduler: IWarrantyNotificationScheduler {
    private var authStatus: WarrantyNotificationAuthStatus
    private var requestedAuthResult: WarrantyNotificationAuthStatus
    private var storedReminders: [String: ScheduledWarrantyReminder] = [:]
    private let clock: any IClock
    private let evaluationStrategy: any IWarrantyEvaluationStrategy
    private let calendar: Calendar

    /// 【业务意图】：构造纯内存保修通知调度器。
    /// 【边界条件】：默认初始为 `.notDetermined`，请求后变为 `.authorized`。
    /// 【副作用说明】：仅操作内存字典。
    public init(
        initialStatus: WarrantyNotificationAuthStatus = .notDetermined,
        requestedStatus: WarrantyNotificationAuthStatus = .authorized,
        clock: any IClock = SystemClock(),
        evaluationStrategy: any IWarrantyEvaluationStrategy = StandardWarrantyEvaluationStrategy(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) {
        self.authStatus = initialStatus
        self.requestedAuthResult = requestedStatus
        self.clock = clock
        self.evaluationStrategy = evaluationStrategy
        self.calendar = calendar
    }

    /// 【业务意图】：供单元测试调整授权状态（如模拟被拒绝场景）。
    /// 【边界条件】：无。
    /// 【副作用说明】：更新内部授权状态。
    public func setAuthorizationStatus(_ status: WarrantyNotificationAuthStatus) {
        self.authStatus = status
    }

    /// 【业务意图】：读取模拟授权状态。
    /// 【边界条件】：无系统弹窗。
    /// 【副作用说明】：无副作用。
    public func authorizationStatus() async -> WarrantyNotificationAuthStatus {
        authStatus
    }

    /// 【业务意图】：模拟用户点击授权返回预设结果。
    /// 【边界条件】：无系统交互。
    /// 【副作用说明】：更新内存状态。
    public func requestAuthorization() async -> WarrantyNotificationAuthStatus {
        authStatus = requestedAuthResult
        return authStatus
    }

    /// 【业务意图】：计算并写入单条保修记录的临期/到期内存通知。
    /// 【边界条件】：未授权、已关闭或过期时清空。
    /// 【副作用说明】：更新内存通知字典。
    public func syncReminder(for warranty: WarrantyRecordEntity, assetName: String?) async {
        await removeReminders(forWarrantyID: warranty.id)
        guard authStatus.canDeliverNotifications else { return }

        let now = clock.now()
        let eval = evaluationStrategy.evaluate(record: warranty, asOf: now)
        let triggers = WarrantyNotificationProtocol.computeReminderFireDates(
            for: warranty,
            evaluation: eval,
            asOf: now,
            calendar: calendar
        )
        let ids = WarrantyNotificationProtocol.identifiers(for: warranty.id)
        let prefix = assetName.map { "\($0) · " } ?? ""
        let deepLink = WarrantyNotificationProtocol.deepLinkURLString(for: warranty.id)

        if let leadDate = triggers.leadFireDate {
            storedReminders[ids.lead] = ScheduledWarrantyReminder(
                id: ids.lead,
                warrantyID: warranty.id,
                title: "保修临期预警 · \(assetName ?? warranty.providerName)",
                body: "\(prefix)\(warranty.providerName) 质保将在 \(warranty.reminderLeadDays) 天后到期",
                fireDate: leadDate,
                deepLinkURLString: deepLink
            )
        }
        if let dueDate = triggers.dueFireDate {
            storedReminders[ids.due] = ScheduledWarrantyReminder(
                id: ids.due,
                warrantyID: warranty.id,
                title: "今日质保到期 · \(assetName ?? warranty.providerName)",
                body: "\(prefix)\(warranty.providerName) 保单今日到期",
                fireDate: dueDate,
                deepLinkURLString: deepLink
            )
        }
    }

    /// 【业务意图】：批量重建内存保修通知表。
    /// 【边界条件】：先清空旧记录再按授权态写入。
    /// 【副作用说明】：重写内存通知字典。
    public func syncAllReminders(for warranties: [WarrantyRecordEntity], assetNamesByID: [UUID: String]) async {
        storedReminders.removeAll()
        guard authStatus.canDeliverNotifications else { return }
        for warranty in warranties {
            await syncReminder(for: warranty, assetName: assetNamesByID[warranty.assetID])
        }
    }

    /// 【业务意图】：移除指定保修 ID 的内存通知。
    /// 【边界条件】：不存在时安全忽略。
    /// 【副作用说明】：更新内存字典。
    public func removeReminders(forWarrantyID warrantyID: UUID) async {
        let ids = WarrantyNotificationProtocol.identifiers(for: warrantyID)
        storedReminders.removeValue(forKey: ids.lead)
        storedReminders.removeValue(forKey: ids.due)
    }

    /// 【业务意图】：按触发时间升序返回内存中的保修待触发提醒。
    /// 【边界条件】：无。
    /// 【副作用说明】：只读查询。
    public func pendingReminders() async -> [ScheduledWarrantyReminder] {
        storedReminders.values.sorted { $0.fireDate < $1.fireDate }
    }
}
