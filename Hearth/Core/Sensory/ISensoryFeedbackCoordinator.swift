import Foundation
import Observation

/// 【职责说明】：触觉反馈风格策略族标识，允许用户在设置中切换精密机械、CoreHaptics 高精波形、柔和或静默模式。
/// 【设计模式】：策略模式 (Strategy) 的策略选择键。
/// 【设计原则】：遵循开闭原则(OCP)与单一职责原则(SRP)。
public enum HapticProfileKind: String, CaseIterable, Codable, Sendable, Identifiable {
    /// 清脆精密机械质感（UIKit Taptic Engine 默认调校）。
    case mechanicalCrisp
    /// CoreHaptics 动态瞬态波形（细腻棘轮与闸刀反冲，不支持设备自动回退）。
    case coreHapticsPrecision
    /// 柔和轻量触觉（减弱刚性冲击）。
    case gentle
    /// 完全静默（不触发震动）。
    case silent

    /// 唯一标识。
    public var id: String { rawValue }

    /// 【业务意图】：提供面向中文设置界面的可读名称。
    /// 【边界条件】：覆盖全部枚举值。
    /// 【副作用说明】：无副作用。
    public var displayName: String {
        switch self {
        case .mechanicalCrisp:
            return "精密机械"
        case .coreHapticsPrecision:
            return "高精波形"
        case .gentle:
            return "温和轻触"
        case .silent:
            return "静默关闭"
        }
    }

    /// 【业务意图】：返回用于图纸界面的等宽英文短码。
    /// 【边界条件】：全大写 ASCII 代码。
    /// 【副作用说明】：无副作用。
    public var technicalCode: String {
        switch self {
        case .mechanicalCrisp:
            return "MECH"
        case .coreHapticsPrecision:
            return "CORE-H"
        case .gentle:
            return "GENTLE"
        case .silent:
            return "MUTE"
        }
    }
}

/// 【职责说明】：复合多感官交互事件值对象，将一次 UI 交互关联的触觉线索与声学线索绑定在一起统一调度。
/// 【设计模式】：值对象模式 (Value Object) + 外观事件封包。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)。
public struct SensoryInteractionEvent: Sendable, Equatable {
    /// 关联的触觉线索（为空表示不触发震动）。
    public let haptic: HapticCue?
    /// 关联的声学线索（为空表示不发声）。
    public let sound: SoundCue?
    /// 声学相对音量缩放系数（默认 `1.0`）。
    public let volumeScale: Float

    /// 【业务意图】：构造多感官复合反馈事件。
    /// 【边界条件】：`volumeScale` 自动钳位至 `0.0...1.5`。
    /// 【副作用说明】：无副作用。
    public init(haptic: HapticCue?, sound: SoundCue?, volumeScale: Float = 1.0) {
        self.haptic = haptic
        self.sound = sound
        self.volumeScale = min(max(0.0, volumeScale), 1.5)
    }

    /// 普通机械按钮按压事件。
    public static let buttonTap = SensoryInteractionEvent(haptic: .tactileTap, sound: .mechanicalClick, volumeScale: 0.85)
    /// 核心铜色主动作触发事件。
    public static let primaryAction = SensoryInteractionEvent(haptic: .blueprintSnap, sound: .mechanicalClick, volumeScale: 1.0)
    /// 导航栏或分段控制器切换事件。
    public static let tabSwitch = SensoryInteractionEvent(haptic: .tabSwitch, sound: .tabSlide, volumeScale: 0.78)
    /// 机械开关切换事件。
    public static let toggleSwitch = SensoryInteractionEvent(haptic: .toggleFlip, sound: .switchToggle, volumeScale: 0.95)
    /// 旋钮或滑块跨越刻度节点事件。
    public static let dialStep = SensoryInteractionEvent(haptic: .dialDetent, sound: .dialTick, volumeScale: 0.65)
    /// 底部抽屉或工程对话框弹出事件。
    public static let sheetOpen = SensoryInteractionEvent(haptic: .sheetPresent, sound: .drawerOpen, volumeScale: 0.8)
    /// 下拉刷新标定完成事件。
    public static let refreshComplete = SensoryInteractionEvent(haptic: .pullRefreshTrigger, sound: .refreshLock, volumeScale: 0.9)
    /// 任务完成或引导结束庆祝事件。
    public static let taskComplete = SensoryInteractionEvent(haptic: .taskComplete, sound: .taskChime, volumeScale: 1.0)
    /// 警示或高危确认事件。
    public static let warning = SensoryInteractionEvent(haptic: .warningImpact, sound: .alertPing, volumeScale: 0.95)
    /// 破坏性删除警示事件。
    public static let destructive = SensoryInteractionEvent(haptic: .destructiveAlert, sound: .alertPing, volumeScale: 1.05)
}

/// 【职责说明】：统一多感官协调器抽象协议，负责统筹触觉策略族切换与低延迟音效池触发。
/// 【设计模式】：外观模式 (Facade) + 策略模式 (Strategy)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与接口隔离原则(ISP)。
public protocol ISensoryFeedbackCoordinator: Sendable {
    /// 是否开启触觉反馈。
    @MainActor var isHapticsEnabled: Bool { get }
    /// 是否开启机械音效。
    @MainActor var isSoundEnabled: Bool { get }
    /// 当前选用的触觉风格策略族。
    @MainActor var hapticProfile: HapticProfileKind { get }
    /// 主音效输出音量（`0.0...1.0`）。
    @MainActor var masterVolume: Float { get }

    /// 【业务意图】：同时分派复合多感官交互事件（触觉 + 音效）。
    /// 【边界条件】：各自受独立开关控制，互不阻塞。
    /// 【副作用说明】：驱动 Taptic Engine 与/或低延迟音频池。
    @MainActor
    func emit(_ event: SensoryInteractionEvent)

    /// 【业务意图】：单独触发指定触觉线索。
    /// 【边界条件】：若触觉关闭或当前风格为 `.silent`，则安全跳过。
    /// 【副作用说明】：调用当前激活的 `IHapticFeedbackStrategy`。
    @MainActor
    func triggerHaptic(_ cue: HapticCue)

    /// 【业务意图】：单独播放指定机械音效。
    /// 【边界条件】：若音效关闭则跳过。
    /// 【副作用说明】：调用 `IAudioFeedbackPool`。
    @MainActor
    func playSound(_ cue: SoundCue, volumeScale: Float)
}

/// 【职责说明】：多感官协调器可观察实现，支持持久化开关偏好、运行时切换触觉策略族与预热音频池。
/// 【设计模式】：外观模式 (Facade) + 策略模式 (Strategy) + 观察者（`@Observable`）。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)，新增触觉策略仅需扩充 `strategies` 映射字典。
@MainActor
@Observable
public final class SensoryFeedbackCoordinator: ISensoryFeedbackCoordinator, @unchecked Sendable {
    private enum PreferenceKey {
        static let hapticsEnabled = "hearth.sensory.hapticsEnabled"
        static let soundEnabled = "hearth.sensory.soundEnabled"
        static let hapticProfile = "hearth.sensory.hapticProfile"
        static let masterVolume = "hearth.sensory.masterVolume"
    }

    /// 是否启用触觉反馈。
    public var isHapticsEnabled: Bool {
        didSet {
            userDefaults.set(isHapticsEnabled, forKey: PreferenceKey.hapticsEnabled)
        }
    }

    /// 是否启用机械反馈音效。
    public var isSoundEnabled: Bool {
        didSet {
            userDefaults.set(isSoundEnabled, forKey: PreferenceKey.soundEnabled)
            audioPool.setEnabled(isSoundEnabled)
        }
    }

    /// 当前激活的触觉策略族。
    public var hapticProfile: HapticProfileKind {
        didSet {
            userDefaults.set(hapticProfile.rawValue, forKey: PreferenceKey.hapticProfile)
        }
    }

    /// 主音效输出音量（`0.0...1.0`）。
    public var masterVolume: Float {
        didSet {
            let clamped = min(max(0.0, masterVolume), 1.0)
            if clamped != masterVolume {
                masterVolume = clamped
                return
            }
            userDefaults.set(clamped, forKey: PreferenceKey.masterVolume)
            audioPool.setMasterVolume(clamped)
        }
    }

    private let strategies: [HapticProfileKind: any IHapticFeedbackStrategy]
    private let fallbackHapticStrategy: any IHapticFeedbackStrategy
    private let audioPool: any IAudioFeedbackPool
    private let userDefaults: UserDefaults

    /// 【业务意图】：注入触觉策略字典、声学反馈池与持久化存储构造多感官协调器。
    /// 【边界条件】：`userDefaults` 默认使用 `.standard`；单元测试应传入隔离 suite 避免污染。
    /// 【副作用说明】：读取本地偏好并同步音效池开关与音量状态。
    public init(
        strategies: [HapticProfileKind: any IHapticFeedbackStrategy],
        fallbackHapticStrategy: any IHapticFeedbackStrategy = NoOpHapticFeedbackStrategy(),
        audioPool: any IAudioFeedbackPool,
        userDefaults: UserDefaults = .standard,
        defaultHapticsEnabled: Bool = true,
        defaultSoundEnabled: Bool = true,
        defaultProfile: HapticProfileKind = .mechanicalCrisp,
        defaultVolume: Float = 0.72
    ) {
        self.strategies = strategies
        self.fallbackHapticStrategy = fallbackHapticStrategy
        self.audioPool = audioPool
        self.userDefaults = userDefaults

        if userDefaults.object(forKey: PreferenceKey.hapticsEnabled) != nil {
            self.isHapticsEnabled = userDefaults.bool(forKey: PreferenceKey.hapticsEnabled)
        } else {
            self.isHapticsEnabled = defaultHapticsEnabled
        }

        if userDefaults.object(forKey: PreferenceKey.soundEnabled) != nil {
            self.isSoundEnabled = userDefaults.bool(forKey: PreferenceKey.soundEnabled)
        } else {
            self.isSoundEnabled = defaultSoundEnabled
        }

        if let rawProfile = userDefaults.string(forKey: PreferenceKey.hapticProfile),
           let parsed = HapticProfileKind(rawValue: rawProfile) {
            self.hapticProfile = parsed
        } else {
            self.hapticProfile = defaultProfile
        }

        if userDefaults.object(forKey: PreferenceKey.masterVolume) != nil {
            self.masterVolume = min(max(0.0, userDefaults.float(forKey: PreferenceKey.masterVolume)), 1.0)
        } else {
            self.masterVolume = min(max(0.0, defaultVolume), 1.0)
        }

        audioPool.setEnabled(self.isSoundEnabled)
        audioPool.setMasterVolume(self.masterVolume)
    }

    /// 【业务意图】：构建纯静默协调器，用于 SwiftUI 预览与无副作用环境默认回退。
    /// 【边界条件】：所有反馈调用均为空操作。
    /// 【副作用说明】：创建静默测试用存储隔离域。
    public static func makeSilent() -> SensoryFeedbackCoordinator {
        let suiteName = "com.hearth.sensory.silent.fallback"
        let defaults = UserDefaults(suiteName: suiteName) ?? .standard
        return SensoryFeedbackCoordinator(
            strategies: [.silent: NoOpHapticFeedbackStrategy()],
            fallbackHapticStrategy: NoOpHapticFeedbackStrategy(),
            audioPool: NoOpAudioFeedbackPool(isEnabled: false, masterVolume: 0.0),
            userDefaults: defaults,
            defaultHapticsEnabled: false,
            defaultSoundEnabled: false,
            defaultProfile: .silent,
            defaultVolume: 0.0
        )
    }

    /// 【业务意图】：预加载低延迟音频波形缓存。
    /// 【边界条件】：在应用就绪后延迟调用，避免阻塞首屏。
    /// 【副作用说明】：初始化底层音频缓冲池。
    public func preloadAudio() {
        audioPool.preloadAll()
    }

    /// 【业务意图】：触发一次复合多感官交互事件。
    /// 【边界条件】：仅分发事件中包含的非空触觉与声学线索。
    /// 【副作用说明】：按当前开关触发马达与扬声器反馈。
    public func emit(_ event: SensoryInteractionEvent) {
        if let haptic = event.haptic {
            triggerHaptic(haptic)
        }
        if let sound = event.sound {
            playSound(sound, volumeScale: event.volumeScale)
        }
    }

    /// 【业务意图】：根据当前触觉开关与激活策略族分派触觉反馈。
    /// 【边界条件】：`hapticProfile == .silent` 或 `isHapticsEnabled == false` 时不触发震动。
    /// 【副作用说明】：驱动当前选中的 `IHapticFeedbackStrategy`。
    public func triggerHaptic(_ cue: HapticCue) {
        guard isHapticsEnabled, hapticProfile != .silent else { return }
        let strategy = strategies[hapticProfile] ?? fallbackHapticStrategy
        strategy.trigger(cue)
    }

    /// 【业务意图】：根据当前音效开关与倍率播放机械反馈音。
    /// 【边界条件】：开关关闭时立即返回。
    /// 【副作用说明】：驱动底层 `IAudioFeedbackPool`。
    public func playSound(_ cue: SoundCue, volumeScale: Float = 1.0) {
        guard isSoundEnabled else { return }
        audioPool.play(cue, volumeScale: volumeScale)
    }
}

/// 【职责说明】：线程安全的值类型桥接包装器，用于在 SwiftUI `EnvironmentValues` 中无耦合传递多感官协调器。
/// 【设计模式】：适配器 / 桥接模式 (Bridge) + 空对象兜底。
/// 【设计原则】：遵循依赖倒置原则(DIP)与迪米特法则(LoD)。
public struct SensoryFeedbackBridge: Sendable {
    private let coordinator: (any ISensoryFeedbackCoordinator)?

    /// 【业务意图】：使用给定感官协调器构造环境桥接对象。
    /// 【边界条件】：传入 `nil` 时所有触发均安全忽略。
    /// 【副作用说明】：无副作用。
    public init(coordinator: (any ISensoryFeedbackCoordinator)?) {
        self.coordinator = coordinator
    }

    /// 静默桥接默认实例。
    public static let silent = SensoryFeedbackBridge(coordinator: nil)

    /// 【业务意图】：安全触发复合多感官交互事件。
    /// 【边界条件】：在无协调器（如独立预览）时安全为空操作。
    /// 【副作用说明】：转发至注入的多感官协调器。
    @MainActor
    public func emit(_ event: SensoryInteractionEvent) {
        coordinator?.emit(event)
    }

    /// 【业务意图】：安全触发单个触觉线索。
    /// 【边界条件】：无协调器时静默忽略。
    /// 【副作用说明】：转发至注入的协调器。
    @MainActor
    public func triggerHaptic(_ cue: HapticCue) {
        coordinator?.triggerHaptic(cue)
    }

    /// 【业务意图】：安全播放单个声学线索。
    /// 【边界条件】：无协调器时静默忽略。
    /// 【副作用说明】：转发至注入的协调器。
    @MainActor
    public func playSound(_ cue: SoundCue, volumeScale: Float = 1.0) {
        coordinator?.playSound(cue, volumeScale: volumeScale)
    }
}
