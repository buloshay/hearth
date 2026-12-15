import Foundation

/// 【职责说明】：将 `CommandDispatcher` 的触觉提示回调桥接至 `SensoryFeedbackCoordinator`，确保命令执行与撤销的震动反馈严格受控于用户设置的开关与触觉策略族。
/// 【设计模式】：适配器模式 (Adapter)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，仅依赖抽象协调器接口。
public final class SensoryCoordinatorHapticAdapter: IHapticFeedbackStrategy {
    private let coordinator: any ISensoryFeedbackCoordinator

    /// 【业务意图】：使用多感官协调器构造触觉适配器。
    /// 【边界条件】：无前置条件，协调器内部自动检查开关与静默模式。
    /// 【副作用说明】：无副作用。
    public init(coordinator: any ISensoryFeedbackCoordinator) {
        self.coordinator = coordinator
    }

    /// 【业务意图】：将命令调度层发起的触觉线索转发至主线程多感官协调器执行。
    /// 【边界条件】：始终在 `@MainActor` 上下文安全触发。
    /// 【副作用说明】：驱动当前启用的触觉反馈策略。
    @MainActor
    public func trigger(_ cue: HapticCue) {
        coordinator.triggerHaptic(cue)
    }
}
