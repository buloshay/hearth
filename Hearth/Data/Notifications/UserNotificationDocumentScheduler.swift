import Foundation
import UserNotifications

/// 【职责说明】：文档到期本地通知标识符、触发时刻计算与深链解析工具，通过 `hearth.document.` 前缀与维保/保修通知严格隔离。
/// 【设计模式】：无状态工厂辅助器 (Stateless Helper)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum DocumentNotificationProtocol {
    /// 文档本地通知标识符前缀。
    public static let identifierPrefix = "hearth.document."

    /// 【业务意图】：生成指定文档的临期提醒与到期提醒标识符元组。
    /// 【边界条件】：固定格式 `hearth.document.<uuid>.lead` 与 `hearth.document.<uuid>.due`。
    /// 【副作用说明】：无副作用。
    public static func identifiers(for documentID: UUID) -> (lead: String, due: String) {
        let base = "\(identifierPrefix)\(documentID.uuidString)"
        return ("\(base).lead", "\(base).due")
    }

    /// 【业务意图】：生成点击通知后跳转指定文档详情页的深链 URL 字符串。
    /// 【边界条件】：遵循 `Info.plist` 注册的 `hearth` Scheme。
    /// 【副作用说明】：无副作用。
    public static func deepLinkURLString(for documentID: UUID) -> String {
        "hearth://document/record/\(documentID.uuidString)"
    }

    /// 【业务意图】：从 `hearth://document/record/<uuid>` URL 解析出文档 UUID。
    /// 【边界条件】：非文档深链或 UUID 不合法返回 `nil`。
    /// 【副作用说明】：纯解析，无副作用。
    public static func parseDocumentID(from url: URL) -> UUID? {
        guard url.scheme?.lowercased() == "hearth",
              url.host?.lowercased() == "document" else {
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

    /// 【业务意图】：计算文档临期预警与到期日当天的未来本地通知触发时刻。
    /// 【边界条件】：
    /// - 未设置到期日、未开启提醒或已过期时返回 `(nil, nil)`；
    /// - 若提前提醒时刻已过但到期日尚未过去，仅排程到期日提醒。
    /// 【副作用说明】：纯日历推算，无外部副作用。
    public static func computeReminderFireDates(
        for document: DocumentRecordEntity,
        asOf referenceDate: Date,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> (leadFireDate: Date?, dueFireDate: Date?) {
        guard document.isExpirationReminderEnabled,
              let expirationDate = document.expirationDate else {
            return (nil, nil)
        }
        let status = document.expirationStatus(asOf: referenceDate, calendar: calendar)
        if case .expired = status {
            return (nil, nil)
        }

        let dueDay = calendar.date(
            bySettingHour: document.reminderHour,
            minute: document.reminderMinute,
            second: 0,
            of: expirationDate
        ) ?? expirationDate

        let dueFireDate = dueDay > referenceDate ? dueDay : nil

        let leadFireDate: Date?
        if document.reminderLeadDays > 0,
           let leadRaw = calendar.date(byAdding: .day, value: -document.reminderLeadDays, to: dueDay),
           leadRaw > referenceDate {
            leadFireDate = leadRaw
        } else {
            leadFireDate = nil
        }

        return (leadFireDate, dueFireDate)
    }
}

/// 【职责说明】：基于苹果原生 `UNUserNotificationCenter` 的文档到期提醒调度器，负责权限查询、排程与清理。
/// 【设计模式】：适配器模式 (Adapter)。
/// 【设计原则】：遵循单一职责原则(SRP)、里氏替换原则(LSP)与依赖倒置原则(DIP)。
public final class UserNotificationDocumentScheduler: IDocumentNotificationScheduler, @unchecked Sendable {
    private let clock: any IClock
    private let calendar: Calendar

    /// 【业务意图】：构造基于 `UNUserNotificationCenter` 的生产文档到期提醒调度器。
    /// 【边界条件】：注入时钟与日历以精确计算触发时刻。
    /// 【副作用说明】：无立即系统弹窗副作用。
    public init(
        clock: any IClock = SystemClock(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) {
        self.clock = clock
        self.calendar = calendar
    }

    /// 【业务意图】：查询系统通知授权状态。
    /// 【边界条件】：映射为领域无关枚举。
    /// 【副作用说明】：只读异步查询。
    public func authorizationStatus() async -> DocumentNotificationAuthStatus {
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
    /// 【边界条件】：系统异常时回退当前状态。
    /// 【副作用说明】：首次请求时可能弹出系统授权弹窗。
    public func requestAuthorization() async -> DocumentNotificationAuthStatus {
        let center = UNUserNotificationCenter.current()
        do {
            _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            // 权限申请失败时保持安全回退
        }
        return await authorizationStatus()
    }

    /// 【业务意图】：同步单份文档的临期预警与到期日通知。
    /// 【边界条件】：先注销旧排程；未授权或无有效触发时刻时不写入。
    /// 【副作用说明】：写入或清理 `UNUserNotificationCenter` 请求。
    public func syncReminder(for document: DocumentRecordEntity, assetName: String?) async {
        await removeReminders(forDocumentID: document.id)
        let status = await authorizationStatus()
        guard status.canDeliverNotifications else { return }

        let now = clock.now()
        let triggers = DocumentNotificationProtocol.computeReminderFireDates(
            for: document,
            asOf: now,
            calendar: calendar
        )
        let ids = DocumentNotificationProtocol.identifiers(for: document.id)
        let center = UNUserNotificationCenter.current()
        let prefix = assetName.map { "\($0) · " } ?? ""
        let deepLink = DocumentNotificationProtocol.deepLinkURLString(for: document.id)

        if let leadDate = triggers.leadFireDate {
            let content = UNMutableNotificationContent()
            content.title = "文档临期提醒 · \(document.title)"
            content.body = "\(prefix)\(document.effectiveCategoryName)将在 \(document.reminderLeadDays) 天后到期，请及时核对续签或替换归档。"
            content.sound = .default
            content.userInfo = [
                "documentID": document.id.uuidString,
                "deepLink": deepLink
            ]
            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: leadDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: ids.lead, content: content, trigger: trigger)
            try? await center.add(request)
        }

        if let dueDate = triggers.dueFireDate {
            let content = UNMutableNotificationContent()
            content.title = "文档今日到期 · \(document.title)"
            content.body = "\(prefix)\(document.effectiveCategoryName)已于今日到期，点击可在「Hearth · 家档」查看原件与续期。"
            content.sound = .default
            content.userInfo = [
                "documentID": document.id.uuidString,
                "deepLink": deepLink
            ]
            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: dueDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: ids.due, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    /// 【业务意图】：全量同步文档库本地通知队列，仅清理 `hearth.document.` 前缀通知。
    /// 【边界条件】：未授权时清理旧队列后直接返回。
    /// 【副作用说明】：批量更新系统通知队列。
    public func syncAllReminders(for documents: [DocumentRecordEntity], assetNamesByID: [UUID: String]) async {
        let center = UNUserNotificationCenter.current()
        let existing = await center.pendingNotificationRequests()
        let staleIDs = existing
            .map(\.identifier)
            .filter { $0.hasPrefix(DocumentNotificationProtocol.identifierPrefix) }
        if !staleIDs.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: staleIDs)
        }

        let status = await authorizationStatus()
        guard status.canDeliverNotifications else { return }

        for doc in documents {
            let assetName = doc.linkedAssetID.flatMap { assetNamesByID[$0] }
            await syncReminder(for: doc, assetName: assetName)
        }
    }

    /// 【业务意图】：移除指定文档的临期与到期通知请求。
    /// 【边界条件】：同时清除 pending 与 delivered。
    /// 【副作用说明】：操作 `UNUserNotificationCenter`。
    public func removeReminders(forDocumentID documentID: UUID) async {
        let ids = DocumentNotificationProtocol.identifiers(for: documentID)
        let idList = [ids.lead, ids.due]
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: idList)
        center.removeDeliveredNotifications(withIdentifiers: idList)
    }

    /// 【业务意图】：查询当前尚在等待队列中的文档到期提醒列表。
    /// 【边界条件】：按触发时间升序排序。
    /// 【副作用说明】：只读查询。
    public func pendingReminders() async -> [ScheduledDocumentReminder] {
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        return requests.compactMap { request in
            guard request.identifier.hasPrefix(DocumentNotificationProtocol.identifierPrefix),
                  let rawID = request.content.userInfo["documentID"] as? String,
                  let docID = UUID(uuidString: rawID),
                  let trigger = request.trigger as? UNCalendarNotificationTrigger,
                  let fireDate = trigger.nextTriggerDate() else {
                return nil
            }
            let deepLink = (request.content.userInfo["deepLink"] as? String)
                ?? DocumentNotificationProtocol.deepLinkURLString(for: docID)
            return ScheduledDocumentReminder(
                id: request.identifier,
                documentID: docID,
                title: request.content.title,
                body: request.content.body,
                fireDate: fireDate,
                deepLinkURLString: deepLink
            )
        }
        .sorted { $0.fireDate < $1.fireDate }
    }
}

/// 【职责说明】：纯内存文档到期本地通知调度替身，专用于单元测试与 `-UITEST_MODE` 隔离环境，完全消除系统权限弹窗阻塞。
/// 【设计模式】：测试替身 / 内存模拟适配器 (In-Memory Adapter)。
/// 【设计原则】：遵循里氏替换原则(LSP)与依赖倒置原则(DIP)。
public actor InMemoryDocumentNotificationScheduler: IDocumentNotificationScheduler {
    private var authStatus: DocumentNotificationAuthStatus
    private var requestedAuthResult: DocumentNotificationAuthStatus
    private var storedReminders: [String: ScheduledDocumentReminder] = [:]
    private let clock: any IClock
    private let calendar: Calendar

    /// 【业务意图】：构造纯内存文档到期提醒调度器。
    /// 【边界条件】：默认初始状态 `.notDetermined`，请求后切换为 `.authorized`。
    /// 【副作用说明】：仅操作内存字典。
    public init(
        initialStatus: DocumentNotificationAuthStatus = .notDetermined,
        requestedStatus: DocumentNotificationAuthStatus = .authorized,
        clock: any IClock = SystemClock(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) {
        self.authStatus = initialStatus
        self.requestedAuthResult = requestedStatus
        self.clock = clock
        self.calendar = calendar
    }

    /// 【业务意图】：供测试直接调整授权状态（如模拟用户拒绝权限）。
    /// 【边界条件】：无。
    /// 【副作用说明】：更新内存授权状态。
    public func setAuthorizationStatus(_ status: DocumentNotificationAuthStatus) {
        self.authStatus = status
    }

    /// 【业务意图】：读取模拟授权状态。
    /// 【边界条件】：无系统弹窗。
    /// 【副作用说明】：无副作用。
    public func authorizationStatus() async -> DocumentNotificationAuthStatus {
        authStatus
    }

    /// 【业务意图】：模拟用户授权流程并返回预设结果。
    /// 【边界条件】：不触发系统弹窗。
    /// 【副作用说明】：更新内存授权状态。
    public func requestAuthorization() async -> DocumentNotificationAuthStatus {
        authStatus = requestedAuthResult
        return authStatus
    }

    /// 【业务意图】：计算并写入单份文档的临期/到期内存通知。
    /// 【边界条件】：未授权、未设到期日、关闭提醒或已过期时清空。
    /// 【副作用说明】：更新内存通知字典。
    public func syncReminder(for document: DocumentRecordEntity, assetName: String?) async {
        await removeReminders(forDocumentID: document.id)
        guard authStatus.canDeliverNotifications else { return }

        let now = clock.now()
        let triggers = DocumentNotificationProtocol.computeReminderFireDates(
            for: document,
            asOf: now,
            calendar: calendar
        )
        let ids = DocumentNotificationProtocol.identifiers(for: document.id)
        let prefix = assetName.map { "\($0) · " } ?? ""
        let deepLink = DocumentNotificationProtocol.deepLinkURLString(for: document.id)

        if let leadDate = triggers.leadFireDate {
            storedReminders[ids.lead] = ScheduledDocumentReminder(
                id: ids.lead,
                documentID: document.id,
                title: "文档临期提醒 · \(document.title)",
                body: "\(prefix)\(document.effectiveCategoryName)将在 \(document.reminderLeadDays) 天后到期",
                fireDate: leadDate,
                deepLinkURLString: deepLink
            )
        }
        if let dueDate = triggers.dueFireDate {
            storedReminders[ids.due] = ScheduledDocumentReminder(
                id: ids.due,
                documentID: document.id,
                title: "文档今日到期 · \(document.title)",
                body: "\(prefix)\(document.effectiveCategoryName)今日到期",
                fireDate: dueDate,
                deepLinkURLString: deepLink
            )
        }
    }

    /// 【业务意图】：批量重建内存文档通知队列。
    /// 【边界条件】：先清空旧排程再按授权态写入。
    /// 【副作用说明】：重写内存字典。
    public func syncAllReminders(for documents: [DocumentRecordEntity], assetNamesByID: [UUID: String]) async {
        storedReminders.removeAll()
        guard authStatus.canDeliverNotifications else { return }
        for doc in documents {
            let assetName = doc.linkedAssetID.flatMap { assetNamesByID[$0] }
            await syncReminder(for: doc, assetName: assetName)
        }
    }

    /// 【业务意图】：移除指定文档 ID 的内存排程通知。
    /// 【边界条件】：不存在时安全忽略。
    /// 【副作用说明】：更新内存字典。
    public func removeReminders(forDocumentID documentID: UUID) async {
        let ids = DocumentNotificationProtocol.identifiers(for: documentID)
        storedReminders.removeValue(forKey: ids.lead)
        storedReminders.removeValue(forKey: ids.due)
    }

    /// 【业务意图】：按触发时间升序返回内存中的文档待触发提醒。
    /// 【边界条件】：无。
    /// 【副作用说明】：只读查询。
    public func pendingReminders() async -> [ScheduledDocumentReminder] {
        storedReminders.values.sorted { $0.fireDate < $1.fireDate }
    }
}
