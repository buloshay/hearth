import SwiftUI

/// 【职责说明】：为容器视图叠加建筑制图边框与四角 L 形精密定位标线。
/// 【设计模式】：装饰器模式 (Decorator) 的具体实现。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public struct ArchitecturalFrameDecorator: IViewDecorator {
    private let strokeColor: Color
    private let cornerAccentColor: Color
    private let cornerRadius: CGFloat
    private let lineWidth: CGFloat
    private let tickLength: CGFloat

    /// 【业务意图】：初始化建筑制图框装饰器。
    /// 【边界条件】：`tickLength` 钳位在 `4...16` pt 之间以适应移动端卡片尺度。
    /// 【副作用说明】：无副作用。
    public init(
        strokeColor: Color,
        cornerAccentColor: Color,
        cornerRadius: CGFloat = 6,
        lineWidth: CGFloat = 0.75,
        tickLength: CGFloat = 8
    ) {
        self.strokeColor = strokeColor
        self.cornerAccentColor = cornerAccentColor
        self.cornerRadius = cornerRadius
        self.lineWidth = lineWidth
        self.tickLength = min(max(4, tickLength), 16)
    }

    /// 【业务意图】：在目标视图外围绘制精细线框与四角暖铜色角标。
    /// 【边界条件】：定位叠加层关闭命中测试，不影响内部按钮交互。
    /// 【副作用说明】：无副作用。
    public func body(content: Content) -> some View {
        content
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(strokeColor, lineWidth: lineWidth)
                    .allowsHitTesting(false)
            )
            .overlay(
                GeometryReader { proxy in
                    Path { path in
                        let w = proxy.size.width
                        let h = proxy.size.height
                        let t = tickLength
                        // 左上角定位线
                        path.move(to: CGPoint(x: 0, y: t))
                        path.addLine(to: CGPoint(x: 0, y: 0))
                        path.addLine(to: CGPoint(x: t, y: 0))
                        // 右上角定位线
                        path.move(to: CGPoint(x: w - t, y: 0))
                        path.addLine(to: CGPoint(x: w, y: 0))
                        path.addLine(to: CGPoint(x: w, y: t))
                        // 左下角定位线
                        path.move(to: CGPoint(x: 0, y: h - t))
                        path.addLine(to: CGPoint(x: 0, y: h))
                        path.addLine(to: CGPoint(x: t, y: h))
                        // 右下角定位线
                        path.move(to: CGPoint(x: w - t, y: h))
                        path.addLine(to: CGPoint(x: w, y: h))
                        path.addLine(to: CGPoint(x: w, y: h - t))
                    }
                    .stroke(cornerAccentColor.opacity(0.65), lineWidth: 1.25)
                }
                .allowsHitTesting(false)
            )
    }
}
