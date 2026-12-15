import PDFKit
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// 【职责说明】：基于原生 `PDFKit.PDFView` 的蓝图硫酸纸底色 PDF 渲染画布，支持捏合缩放与连续翻页浏览。
/// 【设计模式】：适配器模式 (Adapter / UIViewRepresentable)。
/// 【设计原则】：遵循单一职责原则(SRP)与接口隔离原则(ISP)。
public struct BlueprintPDFKitView: UIViewRepresentable {
    private let pdfData: Data
    private let backgroundColor: UIColor

    /// 【业务意图】：注入待渲染 PDF 原始字节与画布背景色构造 PDF 视图。
    /// 【边界条件】：当 `pdfData` 无效时安全呈现空白画布而不崩溃。
    /// 【副作用说明】：在内存中解析 `PDFDocument`。
    public init(
        pdfData: Data,
        backgroundColor: UIColor = UIColor(red: 0.957, green: 0.937, blue: 0.902, alpha: 1.0)
    ) {
        self.pdfData = pdfData
        self.backgroundColor = backgroundColor
    }

    /// 【业务意图】：创建并配置 `PDFView` 实例。
    /// 【边界条件】：禁用默认灰底，改为蓝图底色并开启自适应缩放。
    /// 【副作用说明】：创建 UIKit 视图。
    public func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        pdfView.displayMode = .singlePageContinuous
        pdfView.displayDirection = .vertical
        pdfView.displaysPageBreaks = true
        pdfView.backgroundColor = backgroundColor
        pdfView.document = PDFDocument(data: pdfData)
        return pdfView
    }

    /// 【业务意图】：在输入字节流变更时同步更新 `PDFDocument`。
    /// 【边界条件】：避免重复赋值相同字节长度导致滚动复位。
    /// 【副作用说明】：更新 UIKit `PDFView.document`。
    public func updateUIView(_ pdfView: PDFView, context: Context) {
        pdfView.backgroundColor = backgroundColor
        if pdfView.document?.dataRepresentation() != pdfData {
            pdfView.document = PDFDocument(data: pdfData)
        }
    }
}

/// 【职责说明】：全屏蓝图 PDF 报表与文档原件预览抽屉，内置页数读数、`PDFKit` 画布与原生 `ShareLink` 一键导出分享。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintPDFReportPreviewSheet: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let title: String
    private let figureCode: String
    private let pdfData: Data
    private let shareFileURL: URL
    @State private var isShowingFileExporter: Bool = false

    /// 【业务意图】：使用标题、工程图号、PDF 字节及分享文件 URL 构造 PDF 预览模态窗。
    /// 【边界条件】：`pdfData` 应为合法 PDF 数据。
    /// 【副作用说明】：无副作用。
    public init(
        title: String,
        figureCode: String,
        pdfData: Data,
        shareFileURL: URL
    ) {
        self.title = title
        self.figureCode = figureCode
        self.pdfData = pdfData
        self.shareFileURL = shareFileURL
    }

    /// 【业务意图】：渲染固定顶栏、PDF 规格角标条、PDFKit 预览画布及底部导出分享栏。
    /// 【边界条件】：无。
    /// 【副作用说明】：点击分享按钮调起 iOS 系统分享面板。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let pageCount = PDFDocument(data: pdfData)?.pageCount ?? 0
        let sizeText = ByteCountFormatter.string(fromByteCount: Int64(pdfData.count), countStyle: .file)

        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: figureCode,
                title: title,
                subtitle: "共 \(pageCount) 页 · \(sizeText) · 工业蓝图 A4 排版",
                onDismiss: { dismiss() }
            )
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.md)
            .padding(.bottom, spacing.xs)
            .accessibilityIdentifier("pdfReportPreview.header")

            HStack(spacing: spacing.xs) {
                TechnicalBadge("PDFKIT // \(pageCount) PAGES", tone: .patina, showsDot: true)
                TechnicalBadge(sizeText, tone: .neutral)
                Spacer()
                Button {
                    sensory.emit(.buttonTap)
                    isShowingFileExporter = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "folder.badge.plus")
                            .font(.system(size: 12, weight: .semibold))
                        Text("存至文件")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundStyle(colors.blueprintInk)
                    .padding(.horizontal, spacing.xs + 2)
                    .frame(minHeight: 36)
                    .background(colors.vellumSurface)
                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                            .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                    )
                }
                .buttonStyle(MechanicalPressButtonStyle())
                .accessibilityIdentifier("pdfReportPreview.saveToFilesButton")

                ShareLink(item: shareFileURL) {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 12.5, weight: .semibold))
                        Text("分享")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundStyle(colors.inverseInk)
                    .padding(.horizontal, spacing.sm)
                    .frame(minHeight: 36)
                    .background(colors.hearthCopper)
                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                }
                .simultaneousGesture(TapGesture().onEnded {
                    sensory.emit(.primaryAction)
                })
                .accessibilityIdentifier("pdfReportPreview.shareButton")
            }
            .padding(.horizontal, spacing.md)
            .padding(.vertical, spacing.xs)

            Rectangle()
                .fill(colors.hairlineBorder)
                .frame(height: spacing.hairlineWidth)

            if pageCount > 0 {
                BlueprintPDFKitView(
                    pdfData: pdfData,
                    backgroundColor: UIColor(colors.draftingCanvas)
                )
                .clipShape(RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous)
                        .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                )
                .padding(spacing.sm)
                .accessibilityIdentifier("pdfReportPreview.canvas")
            } else {
                Spacer()
                BlueprintEmptyStateView(
                    figureCode: "PDF-ERR",
                    systemImage: HearthSymbolCatalog.Action.alert,
                    title: "无法解析 PDF 文档内容",
                    message: "当前文件字节格式不是有效的 PDF 文档，你可以尝试替换原件。",
                    primaryActionTitle: "关闭预览",
                    primaryActionCode: "CLOSE",
                    primaryActionSymbol: HearthSymbolCatalog.Action.close
                ) {
                    dismiss()
                }
                .padding(.horizontal, spacing.md)
                Spacer()
            }

            HStack {
                Text("本地沙盒程序化导出 · 零外部依赖")
                    .font(typo.microStamp)
                    .foregroundStyle(colors.mutedInk)
                Spacer()
                Button {
                    sensory.emit(.buttonTap)
                    dismiss()
                } label: {
                    Text("完成关闭")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(colors.blueprintInk)
                        .padding(.horizontal, spacing.md)
                        .frame(minHeight: 36)
                        .background(colors.vellumSurface)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                        )
                }
                .buttonStyle(MechanicalPressButtonStyle())
                .accessibilityIdentifier("pdfReportPreview.closeButton")
            }
            .padding(.horizontal, spacing.md)
            .padding(.bottom, spacing.md)
        }
        .fileExporter(
            isPresented: $isShowingFileExporter,
            document: BlueprintExportFileDocument(data: pdfData),
            contentType: .pdf,
            defaultFilename: shareFileURL.lastPathComponent
        ) { result in
            if case .success = result {
                sensory.emit(.taskComplete)
            }
        }
    }
}
