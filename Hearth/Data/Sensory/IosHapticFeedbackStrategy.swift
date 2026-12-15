import Foundation
import UIKit

/// 【职责说明】：iOS 平台 Taptic Engine 触觉反馈具体实现，负责将抽象触觉线索映射为原生精密机械震动反馈。
/// 【设计模式】：策略模式 (Strategy) 的 iOS 平台实现。
/// 【设计原则】：遵循里氏替换原则(LSP)与单一职责原则(SRP)，模拟器或旧设备下静默降级不抛错。
public struct IosHapticFeedbackStrategy: IHapticFeedbackStrategy {
    /// 【业务意图】：构造 iOS 触觉反馈策略实例。
    /// 【边界条件】：无前置条件。
    /// 【副作用说明】：无副作用。
    public init() {}

    /// 【业务意图】：在主线程驱动对应的 UIKit 触觉生成器产生工业机械颗粒感反馈。
    /// 【边界条件】：在 iOS 模拟器上 UIKit 触觉调用为空操作，保证跨设备安全替换。
    /// 【副作用说明】：触发设备震动马达硬件。
    @MainActor
    public func trigger(_ cue: HapticCue) {
        switch cue {
        case .tabSwitch:
            let generator = UISelectionFeedbackGenerator()
            generator.prepare()
            generator.selectionChanged()
        case .tactileTap:
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.prepare()
            generator.impactOccurred(intensity: 0.72)
        case .taskComplete:
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            generator.notificationOccurred(.success)
        case .warningImpact:
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            generator.notificationOccurred(.warning)
        case .blueprintSnap:
            let generator = UIImpactFeedbackGenerator(style: .rigid)
            generator.prepare()
            generator.impactOccurred(intensity: 0.58)
        case .dialDetent:
            let generator = UIImpactFeedbackGenerator(style: .rigid)
            generator.prepare()
            generator.impactOccurred(intensity: 0.42)
        case .toggleFlip:
            let generator = UIImpactFeedbackGenerator(style: .medium)
            generator.prepare()
            generator.impactOccurred(intensity: 0.85)
        case .sheetPresent:
            let generator = UIImpactFeedbackGenerator(style: .soft)
            generator.prepare()
            generator.impactOccurred(intensity: 0.65)
        case .pullRefreshTrigger:
            let generator = UIImpactFeedbackGenerator(style: .rigid)
            generator.prepare()
            generator.impactOccurred(intensity: 0.78)
        case .destructiveAlert:
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            generator.notificationOccurred(.error)
        }
    }
}
