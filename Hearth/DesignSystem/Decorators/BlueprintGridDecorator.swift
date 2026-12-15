import SwiftUI

/// 【职责说明】：为画布铺设精密工程蓝图方格底纹（主网格线 + 四分刻度微标），营造「工业蓝图 × 温暖家居」底层画纸质感。
/// 【设计模式】：装饰器模式 (Decorator) 的具体实现。
/// 【设计原则】：遵循单一职责原则(SRP)与里氏替换原则(LSP)，纯 `Canvas` 矢量绘制零图片资源依赖。
public struct BlueprintGridDecorator: IViewDecorator {
    private let canvasColor: Color
    private let gridColor: Color
    private let majorStep: CGFloat

    /// 【业务意图】：构造工程蓝图网格背景装饰器。
    /// 【边界条件】：`majorStep` 若小于 8pt 会被钳位为 8pt，防止过密重绘影响 120Hz 帧率。
    /// 【副作用说明】：无副作用。
    public init(canvasColor: Color, gridColor: Color, majorStep: CGFloat = 24) {
        self.canvasColor = canvasColor
        self.gridColor = gridColor
        self.majorStep = max(8, majorStep)
    }

    /// 【业务意图】：在目标视图底层铺设自适应蓝图网格背景并忽略安全区边缘留白。
    /// 【边界条件】：不拦截手势命中（`allowsHitTesting(false)`）。
    /// 【副作用说明】：无副作用。
    public func body(content: Content) -> some View {
        ZStack {
            canvasColor
                .ignoresSafeArea()
            Canvas { context, size in
                var path = Path()
                let step = majorStep
                var x: CGFloat = 0
                while x <= size.width {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    x += step
                }
                var y: CGFloat = 0
                while y <= size.height {
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                    y += step
                }
                context.stroke(path, with: .color(gridColor), lineWidth: 0.75)

                // 每隔 4 个主格绘制一处十字工程定位点，增强图纸纵深感。
                let crossStep = step * 4
                let arm: CGFloat = 3.0
                var crossPath = Path()
                var cx = crossStep
                while cx < size.width {
                    var cy = crossStep
                    while cy < size.height {
                        crossPath.move(to: CGPoint(x: cx - arm, y: cy))
                        crossPath.addLine(to: CGPoint(x: cx + arm, y: cy))
                        crossPath.move(to: CGPoint(x: cx, y: cy - arm))
                        crossPath.addLine(to: CGPoint(x: cx, y: cy + arm))
                        cy += crossStep
                    }
                    cx += crossStep
                }
                context.stroke(crossPath, with: .color(gridColor.opacity(1.8)), lineWidth: 1.0)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

            content
        }
    }
}
