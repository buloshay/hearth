import SwiftUI

/// 【职责说明】：保修本地通知权限引导与排程状态条组件，专用于保修临期预警与到期当天通知控制。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct WarrantyNotificationBannerCard: View {
    private let authStatus: WarrantyNotificationAuthStatus
    private let pendingReminderCount: Int
    private let onRequestPermission: () -> Void
    private let onOpenSettings: () -> Void

    /// 【业务意图】：构造保修本地通知权限引导横幅。
    /// 【边界条件】：`.notDetermined` 引导授权；`.denied` 引导跳转系统设置；已授权显示当前保修提醒队列条数。
    /// 【副作用说明】：无立即副作用。
    public init(
        authStatus: WarrantyNotificationAuthStatus,
        pendingReminderCount: Int,
        onRequestPermission: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void
    ) {
        self.authStatus = authStatus
        self.pendingReminderCount = pendingReminderCount
        self.onRequestPermission = onRequestPermission
        self.onOpenSettings = onOpenSettings
    }

    /// 【业务意图】：按授权状态渲染保修通知通道横幅。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        switch authStatus {
        case .notDetermined:
            BlueprintBanner(
                code: "WRT-NTF",
                title: "开启保修临期与到期提醒",
                message: "授权本地通知后，将在各保修单提前预警窗口（默认 30 天）及过保当天准时提醒，点击通知直达保修档案。",
                tone: .copper,
                actionTitle: "立即开启预警",
                onAction: onRequestPermission
            )
        case .denied:
            BlueprintBanner(
                code: "NTF-OFF",
                title: "保修到期通知未授权",
                message: "系统通知权限处于关闭状态，无法推送临期预警与延保提示，请前往系统设置开启通知。",
                tone: .alert,
                actionTitle: "前往系统设置",
                onAction: onOpenSettings
            )
        case .authorized, .provisional, .ephemeral:
            BlueprintBanner(
                code: "NTF-ARMED",
                title: "保修到期预警已就绪",
                message: "当前待触发保修预警队列共 \(pendingReminderCount) 条，点击通知直接打开对应保修单详情。",
                tone: .patina
            )
        }
    }
}
