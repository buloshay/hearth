import SwiftUI

/// 【职责说明】：定义单组机械阻尼弹簧物理参数值对象，支持根据系统「减弱动态效果」无障碍设置自动降级。
/// 【设计模式】：值对象模式 (Value Object) + 策略适配。
/// 【设计原则】：遵循单一职责原则(SRP)与可访问性规范。
public struct BlueprintSpringSpec: Hashable, Sendable {
    /// 弹簧响应周期（秒）。
    public let response: Double
    /// 阻尼系数（`0.0...1.0`，值越大回弹越少）。
    public let dampingFraction: Double
    /// 与进行中动画的混合过渡时长（秒）。
    public let blendDuration: Double

    /// 【业务意图】：构造弹簧阻尼参数集合。
    /// 【边界条件】：`response` 下限钳位 `0.05`，`dampingFraction` 钳位在 `0.2...1.0`。
    /// 【副作用说明】：无副作用。
    public init(response: Double, dampingFraction: Double, blendDuration: Double = 0.0) {
        self.response = max(0.05, response)
        self.dampingFraction = min(max(0.2, dampingFraction), 1.0)
        self.blendDuration = max(0.0, blendDuration)
    }

    /// 【业务意图】：依据无障碍降级标志生成最终 SwiftUI `Animation` 实例。
    /// 【边界条件】：当 `reduceMotion == true` 时收敛为克制短促的平滑淡变，消除晕动位移。
    /// 【副作用说明】：纯计算转换，无副作用。
    public func animation(reduceMotion: Bool = false) -> Animation {
        if reduceMotion {
            return .easeInOut(duration: 0.16)
        }
        return .spring(
            response: response,
            dampingFraction: dampingFraction,
            blendDuration: blendDuration
        )
    }
}

/// 【职责说明】：汇总「Hearth · 家档」全组件体系使用的工业阻尼动效参数库，杜绝视图内散落魔法数字。
/// 【设计模式】：抽象工厂模式 (Abstract Factory) 的动效产品族。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public struct BlueprintMotionTokens: Sendable {
    /// 按键按压、芯片选中的快速机械回弹（`0.22 / 0.72`）。
    public let mechanicalSnap: BlueprintSpringSpec
    /// 底部游标与分段选择器滑动弹簧（`0.28 / 0.78`）。
    public let cursorGlide: BlueprintSpringSpec
    /// 底部抽屉与工程对话框弹出阻尼弹簧（`0.36 / 0.84`）。
    public let drawerSpring: BlueprintSpringSpec
    /// 旋钮与滑块棘轮刻度吸附回弹（`0.16 / 0.68`）。
    public let dialDetent: BlueprintSpringSpec
    /// 进度环与计量表指针扫描动效（`0.65 / 0.86`）。
    public let gaugeSweep: BlueprintSpringSpec
    /// 顶部 Toast 与横幅浮出弹簧（`0.32 / 0.80`）。
    public let toastFloat: BlueprintSpringSpec
    /// 骨架屏扫描周期（秒）。
    public let skeletonPulseDuration: Double

    /// 【业务意图】：构造动效弹簧参数库。
    /// 【边界条件】：`skeletonPulseDuration` 下限钳位 `0.4` 秒。
    /// 【副作用说明】：无副作用。
    public init(
        mechanicalSnap: BlueprintSpringSpec = BlueprintSpringSpec(response: 0.22, dampingFraction: 0.72),
        cursorGlide: BlueprintSpringSpec = BlueprintSpringSpec(response: 0.28, dampingFraction: 0.78),
        drawerSpring: BlueprintSpringSpec = BlueprintSpringSpec(response: 0.36, dampingFraction: 0.84),
        dialDetent: BlueprintSpringSpec = BlueprintSpringSpec(response: 0.16, dampingFraction: 0.68),
        gaugeSweep: BlueprintSpringSpec = BlueprintSpringSpec(response: 0.65, dampingFraction: 0.86),
        toastFloat: BlueprintSpringSpec = BlueprintSpringSpec(response: 0.32, dampingFraction: 0.80),
        skeletonPulseDuration: Double = 1.35
    ) {
        self.mechanicalSnap = mechanicalSnap
        self.cursorGlide = cursorGlide
        self.drawerSpring = drawerSpring
        self.dialDetent = dialDetent
        self.gaugeSweep = gaugeSweep
        self.toastFloat = toastFloat
        self.skeletonPulseDuration = max(0.4, skeletonPulseDuration)
    }

    /// 【业务意图】：默认「工业蓝图 × 温暖家居」精密机械动效参数库。
    /// 【边界条件】：无前置条件。
    /// 【副作用说明】：无副作用。
    public static let industrialWarm = BlueprintMotionTokens()
}
