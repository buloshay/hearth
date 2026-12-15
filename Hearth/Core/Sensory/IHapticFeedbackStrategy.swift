import Foundation

/// 【职责说明】：定义应用内全场景统一的语义化触觉提示类型，避免业务层直接硬编码震动强度参数。
/// 【设计模式】：策略模式 (Strategy) 的输入参数枚举。
/// 【设计原则】：遵循单一职责原则(SRP)与接口隔离原则(ISP)。
public enum HapticCue: String, Sendable, CaseIterable {
    /// 底部主导航栏 Tab 切换时的轻盈刻度切换感。
    case tabSwitch
    /// 机械按键按压、筛选切换等普通触觉确认。
    case tactileTap
    /// 维保任务打卡或资产归档完成时的成功确认震动。
    case taskComplete
    /// 保修临期或操作拦截警示触觉。
    case warningImpact
    /// 蓝图定位或卡片对齐吸附时的微弱机械棘轮感。
    case blueprintSnap
    /// 旋钮或精密刻度滑块跨越刻度线时的轻脆棘轮挡位感。
    case dialDetent
    /// 机械拨动开关切换闸刀时的清脆咔哒反冲感。
    case toggleFlip
    /// 底部动作面板或工程对话框弹出时的沉稳锁止感。
    case sheetPresent
    /// 下拉刷新达到校准阈值并锁定时触发的标定反馈。
    case pullRefreshTrigger
    /// 删除或清空数据等高危警示双脉冲反馈。
    case destructiveAlert
}

/// 【职责说明】：触觉反馈引擎抽象接口，屏蔽 iOS 真机、模拟器及无马达设备间的实现差异。
/// 【设计模式】：策略模式 (Strategy)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与接口隔离原则(ISP)，UI 与命令调度器仅依赖本协议。
public protocol IHapticFeedbackStrategy: Sendable {
    /// 【业务意图】：根据语义化的触觉线索在主线程触发对应震动波形。
    /// 【边界条件】：在模拟器或不支持触觉的硬件上应安全降级为空操作，不得抛出异常。
    /// 【副作用说明】：驱动设备 Taptic Engine 产生触觉反馈。
    @MainActor
    func trigger(_ cue: HapticCue)
}

/// 【职责说明】：空操作触觉反馈策略，用于单元测试或无声静默模式。
/// 【设计模式】：空对象模式 (Null Object) + 策略模式 (Strategy)。
/// 【设计原则】：遵循里氏替换原则(LSP)，可无副作用地替换真实硬件策略。
public struct NoOpHapticFeedbackStrategy: IHapticFeedbackStrategy {
    /// 【业务意图】：构造静默触觉策略实例。
    /// 【边界条件】：无前置条件。
    /// 【副作用说明】：无副作用。
    public init() {}

    /// 【业务意图】：空实现，不触发任何硬件震动。
    /// 【边界条件】：任意 `HapticCue` 均安全忽略。
    /// 【副作用说明】：无任何硬件或内存副作用。
    @MainActor
    public func trigger(_ cue: HapticCue) {}
}
