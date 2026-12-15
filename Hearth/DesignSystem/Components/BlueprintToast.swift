import Observation
import SwiftUI

/// 【职责说明】：全局悬浮工程 Toast 提示条目模型，封装消息文本、技术状态码、极性色及可选快捷动作。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintToastItem: Identifiable, Sendable, Equatable {
    /// Toast 语义极性。
    public enum Tone: Sendable, Equatable {
        case info
        case success
        case warning
        case error
    }

    /// 唯一标识。
    public let id: UUID
    /// 技术短码（例如 `"OK-01"`、`"SEED"`）。
    public let code: String
    /// 提示正文。
    public let message: String
    /// 语义极性。
    public let tone: Tone
    /// 自动消失时长（秒）。
    public let duration: TimeInterval

    /// 【业务意图】：构造一条悬浮工程提示条目。
    /// 【边界条件】：`duration` 钳位在 `1.2...8.0` 秒之间。
    /// 【副作用说明】：无副作用。
    public init(
        id: UUID = UUID(),
        code: String,
        message: String,
        tone: Tone = .info,
        duration: TimeInterval = 2.6
    ) {
        self.id = id
        self.code = code
        self.message = message
        self.tone = tone
        self.duration = min(max(1.2, duration), 8.0)
    }
}

/// 【职责说明】：全局 Toast 消息调度中心，管理展示队列、自动计时消除与手动关闭。
/// 【设计模式】：中介者模式 (Mediator) + 观察者（`@Observable`）。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)，页面仅向中心派发提示而无需管理定时器生命周期。
@MainActor
@Observable
public final class BlueprintToastCenter {
    /// 当前正在屏幕顶部展示的 Toast（为空表示无弹窗）。
    public private(set) var currentToast: BlueprintToastItem?

    private var dismissTask: Task<Void, Never>?
    private let sensoryBridge: SensoryFeedbackBridge

    /// 【业务意图】：构造 Toast 调度中心。
    /// 【边界条件】：可注入静默或真实感官桥以在提示出现时联动触发对应反馈。
    /// 【副作用说明】：无立即调度副作用。
    public init(sensoryBridge: SensoryFeedbackBridge = .silent) {
        self.sensoryBridge = sensoryBridge
    }

    /// 【业务意图】：弹出一条新 Toast，并在到达 `duration` 后自动收起。
    /// 【边界条件】：若前一条尚未收起，则立即替换为新提示并重置计时器。
    /// 【副作用说明】：触发与 `tone` 匹配的多感官事件并开启异步延时任务。
    public func show(
        code: String,
        message: String,
        tone: BlueprintToastItem.Tone = .info,
        duration: TimeInterval = 2.6
    ) {
        let item = BlueprintToastItem(code: code, message: message, tone: tone, duration: duration)
        show(item)
    }

    /// 【业务意图】：直接派发已构造的 `BlueprintToastItem`。
    /// 【边界条件】：主线程执行。
    /// 【副作用说明】：替换当前展示内容并启动取消旧计时器。
    public func show(_ item: BlueprintToastItem) {
        dismissTask?.cancel()
        currentToast = item

        switch item.tone {
        case .info:
            sensoryBridge.emit(.buttonTap)
        case .success:
            sensoryBridge.emit(.taskComplete)
        case .warning, .error:
            sensoryBridge.emit(.warning)
        }

        let delayNs = UInt64(item.duration * 1_000_000_000)
        let targetID = item.id
        dismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: delayNs)
            guard !Task.isCancelled else { return }
            if self?.currentToast?.id == targetID {
                self?.currentToast = nil
            }
        }
    }

    /// 【业务意图】：立即关闭当前展示的 Toast 并取消倒计时任务。
    /// 【边界条件】：无 Toast 展示时幂等安全。
    /// 【副作用说明】：置空 `currentToast`。
    public func dismissCurrent() {
        dismissTask?.cancel()
        dismissTask = nil
        currentToast = nil
    }
}

/// 【职责说明】：顶部工程 Toast 胶囊视图，支持左端语义色条、技术代码与上滑消除手势。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintToastBanner: View {
    @Environment(\.hearthTheme) private var theme
    private let item: BlueprintToastItem
    private let onDismiss: () -> Void

    /// 【业务意图】：构造单条工程 Toast 视图。
    /// 【边界条件】：无。
    /// 【副作用说明】：上滑或点击关闭按钮回调 `onDismiss`。
    public init(item: BlueprintToastItem, onDismiss: @escaping () -> Void) {
        self.item = item
        self.onDismiss = onDismiss
    }

    /// 【业务意图】：渲染硫酸纸浮层 Toast 卡片。
    /// 【边界条件】：自适应明暗模式对比度。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let accent = resolveToneColor(colors: colors)

        HStack(spacing: spacing.sm) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(accent)
                .frame(width: 4, height: 24)

            Image(systemName: symbolName)
                .font(.system(size: BlueprintIconScale.compact.rawValue, weight: .semibold))
                .foregroundStyle(accent)

            Text(item.code)
                .font(typo.microStamp)
                .foregroundStyle(accent)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(accent.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))

            Text(item.message)
                .font(typo.captionText)
                .fontWeight(.medium)
                .foregroundStyle(colors.blueprintInk)
                .lineLimit(2)

            Spacer(minLength: 0)

            Button(action: onDismiss) {
                Image(systemName: HearthSymbolCatalog.Action.close)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(colors.mutedInk)
                    .padding(6)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭提示")
        }
        .padding(.horizontal, spacing.sm)
        .padding(.vertical, spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                .fill(colors.elevatedVellum)
        )
        .overlay(
            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                .strokeBorder(accent.opacity(0.65), lineWidth: spacing.technicalStrokeWidth)
        )
        .decorated(by: theme.makeElevationDecorator(level: .floating))
        .gesture(
            DragGesture(minimumDistance: 8)
                .onEnded { value in
                    if value.translation.height < -16 {
                        onDismiss()
                    }
                }
        )
    }

    private var symbolName: String {
        switch item.tone {
        case .info: return HearthSymbolCatalog.Action.info
        case .success: return HearthSymbolCatalog.Action.check
        case .warning, .error: return HearthSymbolCatalog.Action.alert
        }
    }

    private func resolveToneColor(colors: BlueprintColorTokens) -> Color {
        switch item.tone {
        case .info: return colors.blueprintInk
        case .success: return colors.patinaGreen
        case .warning: return colors.agedBrass
        case .error: return colors.redPencilAlert
        }
    }
}

/// 【职责说明】：全局顶部 Toast 宿主修饰器，在根壳层顶层安全区上方渲染悬浮通知。
/// 【设计模式】：装饰器模式 (Decorator / `ViewModifier`)。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)。
public struct BlueprintToastHostModifier: ViewModifier {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let center: BlueprintToastCenter

    /// 【业务意图】：绑定指定 Toast 调度中心构造宿主修饰器。
    /// 【边界条件】：建议挂载在 `RootShellView` 最外层。
    /// 【副作用说明】：无副作用。
    public init(center: BlueprintToastCenter) {
        self.center = center
    }

    /// 【业务意图】：在目标视图上方叠加顶部安全区对齐的 Toast 容器。
    /// 【边界条件】：不阻断下方正常内容区域触摸响应。
    /// 【副作用说明】：无副作用。
    public func body(content: Content) -> some View {
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()

        ZStack(alignment: .top) {
            content

            if let toast = center.currentToast {
                BlueprintToastBanner(item: toast) {
                    center.dismissCurrent()
                }
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.xs)
                .transition(BlueprintTransitions.toastFloat(reduceMotion: reduceMotion))
                .zIndex(900)
            }
        }
        .animation(motion.toastFloat.animation(reduceMotion: reduceMotion), value: center.currentToast)
    }
}

public extension View {
    /// 【业务意图】：将当前视图挂载为全局 Toast 宿主容器。
    /// 【边界条件】：通常用于应用根视图与全屏模态页顶层。
    /// 【副作用说明】：挂载叠加视图层。
    func blueprintToastHost(center: BlueprintToastCenter) -> some View {
        modifier(BlueprintToastHostModifier(center: center))
    }
}
