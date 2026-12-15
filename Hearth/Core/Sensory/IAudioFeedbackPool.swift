import Foundation

/// 【职责说明】：定义应用内低延迟机械反馈音效线索，所有声学脉冲均通过本地波形合成生成，零第三方音频版权依赖。
/// 【设计模式】：策略模式 (Strategy) 的声学线索枚举。
/// 【设计原则】：遵循单一职责原则(SRP)与接口隔离原则(ISP)。
public enum SoundCue: String, Sendable, CaseIterable {
    /// 机械按键按压清脆咔哒声。
    case mechanicalClick
    /// 工业拨动开关闸刀切换声。
    case switchToggle
    /// 旋钮或游标滑块跨越刻度的短促棘轮微响。
    case dialTick
    /// 分段控件或底部导航游标滑动定位声。
    case tabSlide
    /// 任务完成或引导初始化完成的温暖铜铃和弦。
    case taskChime
    /// 临期预警、异常拦截或确认提示音。
    case alertPing
    /// 底部面板或蓝图弹窗滑出阻尼音。
    case drawerOpen
    /// 下拉刷新标定完成锁定音。
    case refreshLock
}

/// 【职责说明】：低延迟声学反馈池抽象接口，隔离 UI 交互与底层音频合成/混音引擎。
/// 【设计模式】：策略模式 (Strategy) + 对象池外观契约。
/// 【设计原则】：遵循依赖倒置原则(DIP)与接口隔离原则(ISP)。
public protocol IAudioFeedbackPool: Sendable {
    /// 当前音效反馈总开关状态。
    @MainActor var isEnabled: Bool { get }
    /// 主输出音量（范围 `0.0...1.0`）。
    @MainActor var masterVolume: Float { get }

    /// 【业务意图】：开启或关闭全局 UI 机械音效。
    /// 【边界条件】：关闭后后续 `play` 调用应立即静默返回。
    /// 【副作用说明】：可能暂停或恢复音频缓冲播放。
    @MainActor
    func setEnabled(_ enabled: Bool)

    /// 【业务意图】：设置全局声学反馈主音量。
    /// 【边界条件】：实现方应将输入值钳位至 `0.0...1.0`。
    /// 【副作用说明】：调整后续播放增益比例。
    @MainActor
    func setMasterVolume(_ volume: Float)

    /// 【业务意图】：在适当时机预生成全量 PCM 波形缓存，消除首次交互音频首帧延迟。
    /// 【边界条件】：在模拟器或无音频硬件环境下必须安全降级且不得抛出异常。
    /// 【副作用说明】：初始化本地内存音频缓冲。
    @MainActor
    func preloadAll()

    /// 【业务意图】：按指定缩放倍率低延迟播放指定音效线索。
    /// 【边界条件】：`volumeScale` 建议传入 `0.0...1.5`，内部执行安全钳位。
    /// 【副作用说明】：通过设备扬声器播放短促合成瞬态音。
    @MainActor
    func play(_ cue: SoundCue, volumeScale: Float)
}

public extension IAudioFeedbackPool {
    /// 【业务意图】：以默认标准倍率（`1.0`）播放指定声学线索的便捷重载。
    /// 【边界条件】：透传至主实现方法 `play(_:volumeScale:)`。
    /// 【副作用说明】：同主方法。
    @MainActor
    func play(_ cue: SoundCue) {
        play(cue, volumeScale: 1.0)
    }
}

/// 【职责说明】：空操作声学反馈池，用于单元测试、静默模式或无音频依赖测试环境。
/// 【设计模式】：空对象模式 (Null Object) + 策略模式 (Strategy)。
/// 【设计原则】：遵循里氏替换原则(LSP)，可无副作用地替换真实音频池。
@MainActor
public final class NoOpAudioFeedbackPool: IAudioFeedbackPool, @unchecked Sendable {
    /// 是否启用（空对象保持记录状态但不产生真实音频输出）。
    public private(set) var isEnabled: Bool
    /// 主音量（钳位至 `0.0...1.0`）。
    public private(set) var masterVolume: Float

    /// 【业务意图】：构造空操作音频池实例。
    /// 【边界条件】：默认开启状态仅用于记录调用测试，实际不初始化任何硬件引擎。
    /// 【副作用说明】：无硬件或内存缓冲副作用。
    public init(isEnabled: Bool = false, masterVolume: Float = 0.7) {
        self.isEnabled = isEnabled
        self.masterVolume = min(max(0.0, masterVolume), 1.0)
    }

    /// 【业务意图】：更新静默音频池启用标记。
    /// 【边界条件】：无。
    /// 【副作用说明】：仅更新内存状态。
    public func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
    }

    /// 【业务意图】：更新并钳位主音量标记。
    /// 【边界条件】：钳位在 `0.0...1.0` 之间。
    /// 【副作用说明】：仅更新内存状态。
    public func setMasterVolume(_ volume: Float) {
        masterVolume = min(max(0.0, volume), 1.0)
    }

    /// 【业务意图】：空预加载实现。
    /// 【边界条件】：无。
    /// 【副作用说明】：无任何副作用。
    public func preloadAll() {}

    /// 【业务意图】：空播放实现，确保测试与静默场景零崩溃、零声音输出。
    /// 【边界条件】：任意 `SoundCue` 均静默忽略。
    /// 【副作用说明】：无副作用。
    public func play(_ cue: SoundCue, volumeScale: Float) {}
}
