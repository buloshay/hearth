import SwiftUI

/// 【职责说明】：根据蓝图海拔等级（`BlueprintElevationLevel`）为容器叠加克制清晰的工程投影装饰器。
/// 【设计模式】：装饰器模式 (Decorator) 的具体实现。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public struct BlueprintElevationDecorator: IViewDecorator {
    private let level: BlueprintElevationLevel
    private let shadowColor: Color
    private let shadowSpec: BlueprintShadowSpec

    /// 【业务意图】：构造工程海拔投影装饰器。
    /// 【边界条件】：当 `level == .flat` 时投影透明倍率为 0，不产生渲染开销。
    /// 【副作用说明】：无副作用。
    public init(
        level: BlueprintElevationLevel,
        shadowColor: Color,
        elevationTokens: BlueprintElevationTokens = .industrialWarm
    ) {
        self.level = level
        self.shadowColor = shadowColor
        self.shadowSpec = elevationTokens.shadow(for: level)
    }

    /// 【业务意图】：向目标视图叠加指定高度的工程投影。
    /// 【边界条件】：透明倍率钳位在 `0.0...1.0`。
    /// 【副作用说明】：无副作用。
    public func body(content: Content) -> some View {
        if shadowSpec.opacityMultiplier <= 0.001 || shadowSpec.radius <= 0.001 {
            content
        } else {
            content.shadow(
                color: shadowColor.opacity(min(1.0, shadowSpec.opacityMultiplier)),
                radius: shadowSpec.radius,
                x: shadowSpec.offsetX,
                y: shadowSpec.offsetY
            )
        }
    }
}
