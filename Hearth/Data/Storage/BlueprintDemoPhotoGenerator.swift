import Foundation
import UIKit

/// 【职责说明】：纯 CoreGraphics / UIKit 零版权蓝图测绘样图生成器，用于无相册设备/模拟器录入验证及工程档案占位样图生成。
/// 【设计模式】：工厂方法模式 (Factory Method)。
/// 【设计原则】：遵循单一职责原则(SRP)，零外部位图素材依赖。
public enum BlueprintDemoPhotoGenerator {
    /// 【业务意图】：动态渲染一张带工程方格、对角准星、编号与物品标题的高清 JPEG 测绘样图二进制数据。
    /// 【边界条件】：输出分辨率默认 `960x720`，可在任意测试或 iOS 模拟器直接渲染展示。
    /// 【副作用说明】：纯内存图像绘制，无磁盘 I/O。
    public static func generateBlueprintPhotoData(
        title: String,
        subtitle: String,
        figureCode: String = "FIG.IMG",
        size: CGSize = CGSize(width: 960, height: 720)
    ) -> Data {
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let image = renderer.image { context in
            let cg = context.cgContext
            let bounds = CGRect(origin: .zero, size: size)

            // 亚麻硫酸纸底色
            UIColor(red: 0.957, green: 0.937, blue: 0.902, alpha: 1.0).setFill()
            cg.fill(bounds)

            // 32pt 工程制图方格网
            cg.setStrokeColor(UIColor(red: 0.106, green: 0.212, blue: 0.365, alpha: 0.08).cgColor)
            cg.setLineWidth(1.0)
            stride(from: CGFloat(0), through: size.width, by: 32).forEach { x in
                cg.move(to: CGPoint(x: x, y: 0))
                cg.addLine(to: CGPoint(x: x, y: size.height))
            }
            stride(from: CGFloat(0), through: size.height, by: 32).forEach { y in
                cg.move(to: CGPoint(x: 0, y: y))
                cg.addLine(to: CGPoint(x: size.width, y: y))
            }
            cg.strokePath()

            // 外框与四角暖铜定位标
            let insetRect = bounds.insetBy(dx: 36, dy: 36)
            cg.setStrokeColor(UIColor(red: 0.106, green: 0.212, blue: 0.365, alpha: 0.35).cgColor)
            cg.setLineWidth(2.0)
            cg.stroke(insetRect)

            cg.setStrokeColor(UIColor(red: 0.784, green: 0.353, blue: 0.196, alpha: 0.85).cgColor)
            cg.setLineWidth(4.0)
            let corner: CGFloat = 24
            let corners: [(CGPoint, CGFloat, CGFloat)] = [
                (CGPoint(x: insetRect.minX, y: insetRect.minY), 1, 1),
                (CGPoint(x: insetRect.maxX, y: insetRect.minY), -1, 1),
                (CGPoint(x: insetRect.minX, y: insetRect.maxY), 1, -1),
                (CGPoint(x: insetRect.maxX, y: insetRect.maxY), -1, -1)
            ]
            for (pt, dx, dy) in corners {
                cg.move(to: CGPoint(x: pt.x + dx * corner, y: pt.y))
                cg.addLine(to: pt)
                cg.addLine(to: CGPoint(x: pt.x, y: pt.y + dy * corner))
            }
            cg.strokePath()

            // 中心靶标圆环与十字准星
            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.44)
            let radius: CGFloat = 96
            cg.setStrokeColor(UIColor(red: 0.784, green: 0.353, blue: 0.196, alpha: 0.65).cgColor)
            cg.setLineWidth(2.5)
            cg.strokeEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))

            cg.setStrokeColor(UIColor(red: 0.106, green: 0.212, blue: 0.365, alpha: 0.45).cgColor)
            cg.setLineWidth(1.5)
            cg.move(to: CGPoint(x: center.x - 132, y: center.y))
            cg.addLine(to: CGPoint(x: center.x + 132, y: center.y))
            cg.move(to: CGPoint(x: center.x, y: center.y - 132))
            cg.addLine(to: CGPoint(x: center.x, y: center.y + 132))
            cg.strokePath()

            // 铭牌文字信息
            let inkColor = UIColor(red: 0.106, green: 0.212, blue: 0.365, alpha: 1.0)
            let copperColor = UIColor(red: 0.784, green: 0.353, blue: 0.196, alpha: 1.0)
            let mutedColor = UIColor(red: 0.322, green: 0.392, blue: 0.478, alpha: 1.0)

            let codeAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 22, weight: .bold),
                .foregroundColor: copperColor
            ]
            (figureCode as NSString).draw(at: CGPoint(x: 64, y: 60), withAttributes: codeAttrs)

            let titleParagraph = NSMutableParagraphStyle()
            titleParagraph.alignment = .center
            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 34, weight: .bold),
                .foregroundColor: inkColor,
                .paragraphStyle: titleParagraph
            ]
            let displayTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "家庭资产实景档案" : title
            (displayTitle as NSString).draw(
                in: CGRect(x: 72, y: size.height * 0.64, width: size.width - 144, height: 48),
                withAttributes: titleAttrs
            )

            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 20, weight: .medium),
                .foregroundColor: mutedColor,
                .paragraphStyle: titleParagraph
            ]
            (subtitle as NSString).draw(
                in: CGRect(x: 72, y: size.height * 0.73, width: size.width - 144, height: 36),
                withAttributes: subAttrs
            )
        }
        return image.jpegData(compressionQuality: 0.86) ?? Data([0xFF, 0xD8, 0xFF, 0xD9])
    }
}
