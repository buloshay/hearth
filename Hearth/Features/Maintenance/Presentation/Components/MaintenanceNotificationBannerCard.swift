import SwiftUI

/// 【职责说明】：维保通知权限引导与排程状态条组件，根据授权状态展示“一键开启提醒”或“前往系统设置开启”。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct MaintenanceNotificationBannerCard: View {
    private let authStatus: MaintenanceNotificationAuthStatus
    private let pendingReminderCount: Int
    private let onRequestPermission: () -> Void
    private let onOpenSettings: () -> Void

    /// 【业务意图】：构造本地通知权限引导横幅。
    /// 【边界条件】：`.notDetermined` 引导请求权限；`.denied` 引导跳转系统设置；已授权显示当前待发队列数。
    /// 【副作用说明】：无立即副作用。
    public init(
        authStatus: MaintenanceNotificationAuthStatus,
        pendingReminderCount: Int,
        onRequestPermission: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void
    ) {
        self.authStatus = authStatus
        self.pendingReminderCount = pendingReminderCount
        self.onRequestPermission = onRequestPermission
        self.onOpenSettings = onOpenSettings
    }

    /// 【业务意图】：按授权状态渲染对应工业蓝图提示条。
    /// 【边界条件】：已授权且无任何通知异常时展示紧凑状态条。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        switch authStatus {
        case .notDetermined:
            BlueprintBanner(
                code: "NOTIFY",
                title: "开启本地维保到期提醒",
                message: "允许发送本地通知后，将在提前量窗口（1/3/7天）及到期当天准时提醒，点击通知直达对应计划。",
                tone: .copper,
                actionTitle: "立即开启提醒",
                onAction: onRequestPermission
            )
        case .denied:
            BlueprintBanner(
                code: "NTF-OFF",
                title: "系统通知权限已关闭",
                message: "当前无法在后台推送滤芯到期与年检通知，请前往系统设置开启「Hearth · 家档」通知权限。",
                tone: .alert,
                actionTitle: "前往系统设置",
                onAction: onOpenSettings
            )
        case .authorized, .provisional, .ephemeral:
            BlueprintBanner(
                code: "NTF-ARMED",
                title: "本地提醒通道已就绪",
                message: "当前待触发队列共 \(pendingReminderCount) 条通知，点击通知将直接跳转至对应维保执行清单。",
                tone: .patina
            )
        }
    }
}
