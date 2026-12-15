import CoreHaptics
import Foundation
import UIKit

/// 【职责说明】：柔和轻触触觉策略实现，以较低脉冲强度呈现温润克制的触控反馈。
/// 【设计模式】：策略模式 (Strategy) 的温和风格实现。
/// 【设计原则】：遵循里氏替换原则(LSP)与单一职责原则(SRP)。
public struct GentleHapticFeedbackStrategy: IHapticFeedbackStrategy {
    /// 【业务意图】：构造柔和触觉反馈策略。
    /// 【边界条件】：无前置限制。
    /// 【副作用说明】：无副作用。
    public init() {}

    /// 【业务意图】：将全部语义线索映射为柔和低强度触感，适合夜间或对强震敏感的用户。
    /// 【边界条件】：模拟器环境下静默忽略。
    /// 【副作用说明】：触发低强度震动马达脉冲。
    @MainActor
    public func trigger(_ cue: HapticCue) {
        switch cue {
        case .tabSwitch, .dialDetent:
            let generator = UISelectionFeedbackGenerator()
            generator.prepare()
            generator.selectionChanged()
        case .tactileTap, .blueprintSnap, .sheetPresent:
            let generator = UIImpactFeedbackGenerator(style: .soft)
            generator.prepare()
            generator.impactOccurred(intensity: 0.38)
        case .toggleFlip, .pullRefreshTrigger:
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.prepare()
            generator.impactOccurred(intensity: 0.52)
        case .taskComplete:
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            generator.notificationOccurred(.success)
        case .warningImpact, .destructiveAlert:
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            generator.notificationOccurred(.warning)
        }
    }
}

/// 【职责说明】：基于 Apple `CoreHaptics` 的高精机械触觉波形策略，支持自定义锐度（Sharpness）与多段瞬态脉冲。
/// 【设计模式】：策略模式 (Strategy) + 降级代理模式 (Fallback Proxy)。
/// 【设计原则】：遵循里氏替换原则(LSP)与单一职责原则(SRP)；在不支持 CoreHaptics 的设备或模拟器上无感降级为 `IosHapticFeedbackStrategy`。
@MainActor
public final class CoreHapticsMechanicalStrategy: IHapticFeedbackStrategy, @unchecked Sendable {
    private var engine: CHHapticEngine?
    private let fallback: any IHapticFeedbackStrategy
    private let supportsHaptics: Bool

    /// 【业务意图】：构造 CoreHaptics 高精触觉引擎策略。
    /// 【边界条件】：延迟启动硬件引擎，构造器本身不阻塞主线程且不抛出错误。
    /// 【副作用说明】：查询设备 `CHHapticEngine.capabilitiesForHardware()`。
    public init(fallback: any IHapticFeedbackStrategy = IosHapticFeedbackStrategy()) {
        self.fallback = fallback
        self.supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    }

    /// 【业务意图】：生成并播放精密瞬态或复合机械波形；不支持设备自动走标准降级策略。
    /// 【边界条件】：所有引擎初始化与播放异常均安全捕获并回退 `fallback`。
    /// 【副作用说明】：按需懒启动 `CHHapticEngine` 并触发 Taptic Engine。
    public func trigger(_ cue: HapticCue) {
        guard supportsHaptics else {
            fallback.trigger(cue)
            return
        }

        do {
            let activeEngine = try ensureStartedEngine()
            let pattern = try buildPattern(for: cue)
            let player = try activeEngine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            fallback.trigger(cue)
        }
    }

    /// 【业务意图】：懒创建并确保 `CHHapticEngine` 处于运行状态。
    /// 【边界条件】：引擎在后台挂起或重置后自动重新启动。
    /// 【副作用说明】：占用系统触觉硬件资源。
    private func ensureStartedEngine() throws -> CHHapticEngine {
        if let existing = engine {
            try existing.start()
            return existing
        }

        let created = try CHHapticEngine()
        created.isAutoShutdownEnabled = true
        created.resetHandler = { [weak self] in
            Task { @MainActor in
                try? self?.engine?.start()
            }
        }
        created.stoppedHandler = { [weak self] _ in
            Task { @MainActor in
                self?.engine = nil
            }
        }
        try created.start()
        engine = created
        return created
    }

    /// 【业务意图】：将抽象 `HapticCue` 编译为精密双瞬态或阻尼包络 `CHHapticPattern`。
    /// 【边界条件】：强度与锐度参数严格落在 `0.0...1.0`。
    /// 【副作用说明】：纯内存模式对象构建。
    private func buildPattern(for cue: HapticCue) throws -> CHHapticPattern {
        let events: [CHHapticEvent]
        switch cue {
        case .tabSwitch:
            events = [transient(intensity: 0.48, sharpness: 0.72, at: 0)]
        case .tactileTap:
            events = [transient(intensity: 0.62, sharpness: 0.80, at: 0)]
        case .blueprintSnap:
            events = [
                transient(intensity: 0.70, sharpness: 0.88, at: 0),
                transient(intensity: 0.35, sharpness: 0.55, at: 0.032)
            ]
        case .dialDetent:
            events = [transient(intensity: 0.42, sharpness: 0.94, at: 0)]
        case .toggleFlip:
            events = [
                transient(intensity: 0.82, sharpness: 0.85, at: 0),
                transient(intensity: 0.45, sharpness: 0.40, at: 0.036)
            ]
        case .sheetPresent:
            events = [
                continuous(intensity: 0.36, sharpness: 0.30, duration: 0.075, at: 0),
                transient(intensity: 0.55, sharpness: 0.65, at: 0.05)
            ]
        case .pullRefreshTrigger:
            events = [
                transient(intensity: 0.55, sharpness: 0.75, at: 0),
                transient(intensity: 0.85, sharpness: 0.92, at: 0.048)
            ]
        case .taskComplete:
            events = [
                transient(intensity: 0.60, sharpness: 0.60, at: 0),
                transient(intensity: 0.90, sharpness: 0.78, at: 0.075)
            ]
        case .warningImpact:
            events = [
                transient(intensity: 0.78, sharpness: 0.62, at: 0),
                transient(intensity: 0.65, sharpness: 0.55, at: 0.095)
            ]
        case .destructiveAlert:
            events = [
                transient(intensity: 0.92, sharpness: 0.85, at: 0),
                transient(intensity: 0.85, sharpness: 0.80, at: 0.085),
                transient(intensity: 0.70, sharpness: 0.65, at: 0.17)
            ]
        }
        return try CHHapticPattern(events: events, parameters: [])
    }

    /// 【业务意图】：构造单个瞬态机械脉冲事件。
    /// 【边界条件】：参数钳位至 `0.0...1.0`。
    /// 【副作用说明】：无副作用。
    private func transient(intensity: Float, sharpness: Float, at time: TimeInterval) -> CHHapticEvent {
        CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: min(max(0, intensity), 1)),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: min(max(0, sharpness), 1))
            ],
            relativeTime: time
        )
    }

    /// 【业务意图】：构造连续阻尼震动事件。
    /// 【边界条件】：持续时长需大于 0。
    /// 【副作用说明】：无副作用。
    private func continuous(
        intensity: Float,
        sharpness: Float,
        duration: TimeInterval,
        at time: TimeInterval
    ) -> CHHapticEvent {
        CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: min(max(0, intensity), 1)),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: min(max(0, sharpness), 1))
            ],
            relativeTime: time,
            duration: duration
        )
    }
}

/// 【职责说明】：触觉反馈策略族组装工厂，按枚举键构建全套可替换策略映射表。
/// 【设计模式】：抽象工厂 / 策略注册工厂 (Strategy Registry Factory)。
/// 【设计原则】：遵循开闭原则(OCP)与依赖倒置原则(DIP)。
public enum HapticStrategyRegistryFactory {
    /// 【业务意图】：创建运行期全部可用触觉风格策略字典。
    /// 【边界条件】：应在主线程构建，供 `SensoryFeedbackCoordinator` 注入。
    /// 【副作用说明】：无硬件立即激活副作用。
    @MainActor
    public static func makeStrategies() -> [HapticProfileKind: any IHapticFeedbackStrategy] {
        let standard = IosHapticFeedbackStrategy()
        return [
            .mechanicalCrisp: standard,
            .coreHapticsPrecision: CoreHapticsMechanicalStrategy(fallback: standard),
            .gentle: GentleHapticFeedbackStrategy(),
            .silent: NoOpHapticFeedbackStrategy()
        ]
    }
}
