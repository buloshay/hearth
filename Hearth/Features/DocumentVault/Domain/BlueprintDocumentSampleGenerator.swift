import Foundation
import UIKit

/// 【职责说明】：纯 CoreGraphics / UIGraphicsPDFRenderer 蓝图文档样单与预置示例原件生成器，保证零外部素材下 PDFKit 与图片查看器均可完整预览真实文件。
/// 【设计模式】：工厂方法模式 (Factory Method)。
/// 【设计原则】：遵循单一职责原则(SRP)，零第三方库或外部资源依赖。
public enum BlueprintDocumentSampleGenerator {
    /// 【业务意图】：使用 `UIGraphicsPDFRenderer` 程序化绘制带蓝图网格、四角定位框、设备信息块与明细内容的单页 A4 凭证 PDF。
    /// 【边界条件】：返回非空有效 PDF 字节流，可被 `PDFKit.PDFDocument(data:)` 直接解析。
    /// 【副作用说明】：纯内存渲染，无磁盘副作用。
    public static func generateBlueprintVoucherPDF(
        title: String,
        kindLabel: String,
        assetName: String,
        figureCode: String = "DOC-VAULT",
        archivedDate: Date = Date(),
        notes: String = "",
        extraLines: [String] = []
    ) -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
        let format = UIGraphicsPDFRendererFormat()
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)

        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "zh_CN")
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let dateText = dateFormatter.string(from: archivedDate)

        return renderer.pdfData { context in
            context.beginPage()
            let cg = context.cgContext

            // 1. 硫酸纸底色与 24pt 蓝图方格网
            UIColor(red: 0.957, green: 0.937, blue: 0.902, alpha: 1.0).setFill()
            cg.fill(pageRect)

            cg.setStrokeColor(UIColor(red: 0.106, green: 0.212, blue: 0.365, alpha: 0.08).cgColor)
            cg.setLineWidth(0.75)
            stride(from: CGFloat(0), through: pageRect.width, by: 24).forEach { x in
                cg.move(to: CGPoint(x: x, y: 0))
                cg.addLine(to: CGPoint(x: x, y: pageRect.height))
            }
            stride(from: CGFloat(0), through: pageRect.height, by: 24).forEach { y in
                cg.move(to: CGPoint(x: 0, y: y))
                cg.addLine(to: CGPoint(x: pageRect.width, y: y))
            }
            cg.strokePath()

            // 2. 图纸外框与四角暖铜定位角标
            let insetRect = pageRect.insetBy(dx: 28, dy: 28)
            cg.setStrokeColor(UIColor(red: 0.106, green: 0.212, blue: 0.365, alpha: 0.38).cgColor)
            cg.setLineWidth(1.5)
            cg.stroke(insetRect)

            cg.setStrokeColor(UIColor(red: 0.784, green: 0.353, blue: 0.196, alpha: 0.9).cgColor)
            cg.setLineWidth(3.0)
            let cornerLen: CGFloat = 18
            let corners: [(CGPoint, CGFloat, CGFloat)] = [
                (CGPoint(x: insetRect.minX, y: insetRect.minY), 1, 1),
                (CGPoint(x: insetRect.maxX, y: insetRect.minY), -1, 1),
                (CGPoint(x: insetRect.minX, y: insetRect.maxY), 1, -1),
                (CGPoint(x: insetRect.maxX, y: insetRect.maxY), -1, -1)
            ]
            for (pt, dx, dy) in corners {
                cg.move(to: CGPoint(x: pt.x + dx * cornerLen, y: pt.y))
                cg.addLine(to: pt)
                cg.addLine(to: CGPoint(x: pt.x, y: pt.y + dy * cornerLen))
            }
            cg.strokePath()

            // 3. 工程制图标题栏
            let inkColor = UIColor(red: 0.106, green: 0.212, blue: 0.365, alpha: 1.0)
            let copperColor = UIColor(red: 0.784, green: 0.353, blue: 0.196, alpha: 1.0)
            let mutedColor = UIColor(red: 0.322, green: 0.392, blue: 0.478, alpha: 1.0)
            let patinaColor = UIColor(red: 0.173, green: 0.435, blue: 0.353, alpha: 1.0)

            let stampAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 10.5, weight: .bold),
                .foregroundColor: copperColor
            ]
            ("HEARTH · 家档 // \(figureCode) // \(kindLabel)" as NSString).draw(
                at: CGPoint(x: 48, y: 48),
                withAttributes: stampAttrs
            )

            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 22, weight: .bold),
                .foregroundColor: inkColor
            ]
            let displayTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "家庭归档原件凭证" : title
            (displayTitle as NSString).draw(
                in: CGRect(x: 48, y: 74, width: pageRect.width - 96, height: 64),
                withAttributes: titleAttrs
            )

            // 4. 分割线与元信息矩阵
            cg.setStrokeColor(UIColor(red: 0.106, green: 0.212, blue: 0.365, alpha: 0.25).cgColor)
            cg.setLineWidth(1.0)
            cg.move(to: CGPoint(x: 48, y: 144))
            cg.addLine(to: CGPoint(x: pageRect.width - 48, y: 144))
            cg.strokePath()

            let metaBox = CGRect(x: 48, y: 162, width: pageRect.width - 96, height: 112)
            UIColor(red: 0.992, green: 0.984, blue: 0.969, alpha: 0.92).setFill()
            cg.fill(metaBox)
            cg.setStrokeColor(UIColor(red: 0.106, green: 0.212, blue: 0.365, alpha: 0.22).cgColor)
            cg.stroke(metaBox)

            let keyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 11, weight: .semibold),
                .foregroundColor: mutedColor
            ]
            let valAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 13, weight: .semibold),
                .foregroundColor: inkColor
            ]
            let rows: [(String, String)] = [
                ("DOC KIND // 文档分类", kindLabel),
                ("ASSET LINK // 关联设备", assetName.isEmpty ? "全屋通用档案" : assetName),
                ("ARCHIVED // 归档日期", dateText),
                ("PROTECTION // 存储级别", "iOS 私有沙盒 · .completeFileProtection")
            ]
            for (index, row) in rows.enumerated() {
                let y = 174 + CGFloat(index) * 24
                (row.0 as NSString).draw(at: CGPoint(x: 64, y: y), withAttributes: keyAttrs)
                (row.1 as NSString).draw(at: CGPoint(x: 240, y: y - 1), withAttributes: valAttrs)
            }

            // 5. 正文明细与备注区
            var cursorY: CGFloat = 304
            ("ARCHIVE SPEC & DETAILS // 凭证正文摘要" as NSString).draw(
                at: CGPoint(x: 48, y: cursorY),
                withAttributes: stampAttrs
            )
            cursorY += 24

            let bodyLines: [String] = {
                var list = extraLines
                if !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    list.append("归档备注：\(notes)")
                }
                if list.isEmpty {
                    list = [
                        "1. 本凭证由「Hearth · 家档」本地安全金库生成并加签 SHA-256 校验摘要。",
                        "2. 适用于日常家庭资产备查、维保耗材核验及家庭财险理赔证据链留存。",
                        "3. 设备序列号、保修条款与维保履约费用均保持人民币“分”整数级精度追溯。"
                    ]
                }
                return list
            }()

            let bodyParagraph = NSMutableParagraphStyle()
            bodyParagraph.lineSpacing = 5
            let bodyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12.5, weight: .regular),
                .foregroundColor: inkColor,
                .paragraphStyle: bodyParagraph
            ]
            for line in bodyLines {
                let rect = CGRect(x: 48, y: cursorY, width: pageRect.width - 96, height: 56)
                (line as NSString).draw(in: rect, withAttributes: bodyAttrs)
                cursorY += 32
            }

            // 6. 右下角铜绿核验印章
            let sealRect = CGRect(x: pageRect.width - 210, y: pageRect.height - 130, width: 150, height: 64)
            cg.setStrokeColor(patinaColor.cgColor)
            cg.setLineWidth(2.0)
            cg.stroke(sealRect)
            ("VERIFIED LOCAL VAULT" as NSString).draw(
                at: CGPoint(x: sealRect.minX + 12, y: sealRect.minY + 14),
                withAttributes: [.font: UIFont.monospacedSystemFont(ofSize: 9.5, weight: .bold), .foregroundColor: patinaColor]
            )
            ("已通过本地沙盒加密校验" as NSString).draw(
                at: CGPoint(x: sealRect.minX + 12, y: sealRect.minY + 34),
                withAttributes: [.font: UIFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: patinaColor]
            )

            // 7. 页脚
            ("SHEET // \(figureCode) · GENERATED BY HEARTH LOCAL ARCHIVE ENGINE" as NSString).draw(
                at: CGPoint(x: 48, y: pageRect.height - 52),
                withAttributes: [.font: UIFont.monospacedSystemFont(ofSize: 9, weight: .medium), .foregroundColor: mutedColor]
            )
        }
    }

    /// 【业务意图】：为预置 `samples/` 示范文档按需生成真实可渲染的 PDF 或 JPEG 原件字节。
    /// 【边界条件】：仅针对 `relativeStoragePath` 以 `samples/` 开头的预置文档或沙盒读取回退时调用。
    /// 【副作用说明】：纯内存生成，不触碰外部网络。
    public static func generateSampleBinary(
        for document: DocumentRecordEntity,
        assetName: String
    ) -> Data {
        if document.isPDF {
            return generateBlueprintVoucherPDF(
                title: document.title,
                kindLabel: document.documentType.displayName,
                assetName: assetName,
                figureCode: "SAMPLE-\(document.documentType.shortCode)",
                archivedDate: document.archivedDate,
                notes: document.notes,
                extraLines: [
                    "示例原件路径：\(document.relativeStoragePath)",
                    "关联设备：\(assetName.isEmpty ? "全屋公共设施" : assetName)",
                    "说明：此 PDF 由家庭蓝图金库程序化渲染引擎即时合成，用于离线预览与分享验证。"
                ]
            )
        }
        return BlueprintDemoPhotoGenerator.generateBlueprintPhotoData(
            title: document.title,
            subtitle: "\(document.effectiveCategoryName) · \(assetName)",
            figureCode: "DOC-\(document.documentType.shortCode)"
        )
    }

    /// 【业务意图】：将多页采集图片合并渲染为标准 A4 多页蓝图 PDF，供详情页预览与系统分享导出。
    /// 【边界条件】：每张图片等比居中绘制并附页眉/页码角标；若输入为空或无有效图片，则安全返回单页蓝图说明 PDF。
    /// 【副作用说明】：纯内存 `UIGraphicsPDFRenderer` 渲染，无磁盘副作用。
    public static func mergeImagesToPDF(
        title: String,
        pageImageDataList: [Data]
    ) -> Data {
        let images = pageImageDataList.compactMap { UIImage(data: $0) }
        guard !images.isEmpty else {
            return generateBlueprintVoucherPDF(
                title: title,
                kindLabel: "文档档案",
                assetName: "家庭文档金库",
                figureCode: "MERGED-EMPTY",
                extraLines: ["该文档为手动元数据建档，当前无影像附件页面。"]
            )
        }

        let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
        let format = UIGraphicsPDFRendererFormat()
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)
        let inkColor = UIColor(red: 0.106, green: 0.212, blue: 0.365, alpha: 1.0)
        let copperColor = UIColor(red: 0.784, green: 0.353, blue: 0.196, alpha: 1.0)
        let mutedColor = UIColor(red: 0.322, green: 0.392, blue: 0.478, alpha: 1.0)
        let displayTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "合并文档原件" : title

        return renderer.pdfData { context in
            let total = images.count
            for (index, image) in images.enumerated() {
                context.beginPage()
                let cg = context.cgContext

                UIColor(red: 0.957, green: 0.937, blue: 0.902, alpha: 1.0).setFill()
                cg.fill(pageRect)

                let frameRect = pageRect.insetBy(dx: 24, dy: 24)
                cg.setStrokeColor(inkColor.withAlphaComponent(0.26).cgColor)
                cg.setLineWidth(1.0)
                cg.stroke(frameRect)

                ("HEARTH · 家档 // \(displayTitle)" as NSString).draw(
                    in: CGRect(x: 36, y: 34, width: pageRect.width - 170, height: 20),
                    withAttributes: [
                        .font: UIFont.systemFont(ofSize: 11, weight: .bold),
                        .foregroundColor: inkColor
                    ]
                )
                ("PAGE \(index + 1) / \(total)" as NSString).draw(
                    at: CGPoint(x: pageRect.width - 118, y: 35),
                    withAttributes: [
                        .font: UIFont.monospacedSystemFont(ofSize: 10, weight: .bold),
                        .foregroundColor: copperColor
                    ]
                )

                let contentRect = CGRect(
                    x: 36,
                    y: 64,
                    width: pageRect.width - 72,
                    height: pageRect.height - 108
                )
                let imgSize = image.size
                if imgSize.width > 0 && imgSize.height > 0 {
                    let scale = min(contentRect.width / imgSize.width, contentRect.height / imgSize.height)
                    let drawWidth = imgSize.width * scale
                    let drawHeight = imgSize.height * scale
                    let drawRect = CGRect(
                        x: contentRect.midX - drawWidth / 2,
                        y: contentRect.midY - drawHeight / 2,
                        width: drawWidth,
                        height: drawHeight
                    )
                    image.draw(in: drawRect)
                }

                ("MERGED ARCHIVE // 原图高清合订本 · 第 \(index + 1) 页" as NSString).draw(
                    at: CGPoint(x: 36, y: pageRect.height - 38),
                    withAttributes: [
                        .font: UIFont.monospacedSystemFont(ofSize: 8.5, weight: .medium),
                        .foregroundColor: mutedColor
                    ]
                )
            }
        }
    }
}
