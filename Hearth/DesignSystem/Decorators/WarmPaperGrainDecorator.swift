import SwiftUI

/// 【职责说明】：为图纸卡片或背景叠加微弱温暖纤维纸张斜纹肌理，削弱纯数字界面的冷硬感。
/// 【设计模式】：装饰器模式 (Decorator) 的具体实现。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)，采用确定性矢量纹理避免加载位图资源。
public struct WarmPaperGrainDecorator: IViewDecorator {
    private let grainColor: Color
    private let opacity: Double

    /// 【业务意图】：构造温暖纸张肌理装饰器。
    /// 【边界条件】：`opacity` 钳位至 `0.0...0.15`，确保仅作为微妙质感而不影响文字对比度。
    /// 【副作用说明】：无副作用。
    public init(grainColor: Color, opacity: Double = 0.04) {
        self.grainColor = grainColor
        self.opacity = min(max(0.0, opacity), 0.15)
    }

    /// 【业务意图】：在目标视图上层叠加轻量化斜向制图纸纹覆盖层。
    /// 【边界条件】：不阻断点击事件。
    /// 【副作用说明】：无副作用。
    public func body(content: Content) -> some View {
        content
            .overlay(
                Canvas { context, size in
                    var path = Path()
                    let spacing: CGFloat = 14
                    var x: CGFloat = -size.height
                    while x < size.width {
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x + size.height, y: size.height))
                        x += spacing
                    }
                    context.stroke(path, with: .color(grainColor.opacity(opacity)), lineWidth: 0.5)
                }
                .allowsHitTesting(false)
            )
    }
}
