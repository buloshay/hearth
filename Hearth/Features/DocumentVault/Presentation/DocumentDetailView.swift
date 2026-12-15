import PDFKit
import SwiftUI
import UIKit

/// 【职责说明】：单份家庭文档全维度详情与原件预览视图，集成 `PDFKit` 内嵌/全屏浏览、可捏合缩放多页影像浏览器、单页分享与多页合并 PDF 导出、签发/到期日与标签展示、关联资产直达跳转以及原件替换/删除闭环。
/// 【设计模式】：响应式详情视图 (Reactive Detail View) + 命令消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，通过 `documentID` 订阅 `DocumentVaultViewModel` 最新投影。
public struct DocumentDetailView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let documentID: UUID
    private let viewModel: DocumentVaultViewModel

    @State private var binaryData: Data?
    @State private var pageImagesData: [Data] = []
    @State private var pageThumbnailsData: [Data] = []
    @State private var currentPageIndex: Int = 0
    @State private var currentPageShareURL: URL?
    @State private var isLoadingBinary: Bool = true
    @State private var shareFileURL: URL?
    @State private var mergedPDFArtifact: ExportedBlueprintPDFArtifact?
    @State private var isShowingEditor: Bool = false
    @State private var isShowingFullPDFPreview: Bool = false
    @State private var isShowingFullImageLightbox: Bool = false
    @State private var deleteDialog: BlueprintDialogSpec?

    /// 【业务意图】：构造文档详情与预览页。
    /// 【边界条件】：文档在外部被删除或撤销时展示温和提示并支持一键返回。
    /// 【副作用说明】：视图挂载时异步从沙盒金库加载文档原件及多页缩略图/原图字节流。
    public init(documentID: UUID, viewModel: DocumentVaultViewModel) {
        self.documentID = documentID
        self.viewModel = viewModel
    }

    /// 【业务意图】：渲染固定顶栏、PDFKit/多页缩放浏览器面板、元数据与标签到期状态卡、跨模块关联跳转卡及替换删除操作区。
    /// 【边界条件】：隐藏系统默认导航条并避开底部悬浮 Tab 栏。
    /// 【副作用说明】：无直接写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        Group {
            if let document = viewModel.document(byID: documentID) {
                detailContent(document: document, colors: colors, typo: typo, spacing: spacing)
            } else {
                VStack(spacing: spacing.md) {
                    topBar(document: nil, colors: colors, spacing: spacing)
                        .padding(.horizontal, spacing.md)
                        .padding(.top, spacing.xs)
                    Spacer()
                    BlueprintEmptyStateView(
                        figureCode: "DOC-GONE",
                        systemImage: HearthSymbolCatalog.Action.alert,
                        title: "该文档档案已移除",
                        message: "该文档可能已被删除或撤销，你可以返回文档金库继续浏览其他原件。",
                        primaryActionTitle: "返回文档金库",
                        primaryActionCode: "BACK",
                        primaryActionSymbol: "arrow.left"
                    ) {
                        dismiss()
                    }
                    .padding(.horizontal, spacing.md)
                    Spacer()
                }
            }
        }
        .decorated(by: theme.makeCanvasGridDecorator())
        .toolbar(.hidden, for: .navigationBar)
        .blueprintDialog(item: $deleteDialog)
        .sheet(isPresented: $isShowingEditor) {
            if let document = viewModel.document(byID: documentID) {
                DocumentEditorSheetView(viewModel: viewModel, editingDocument: document)
                    .decorated(by: theme.makeCanvasGridDecorator())
                    .blueprintToastHost(center: viewModel.container.toastCenter)
                    .hearthTheme(theme)
                    .hearthSensory(sensory)
                    .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
            }
        }
        .sheet(isPresented: $isShowingFullPDFPreview) {
            if let document = viewModel.document(byID: documentID),
               let binaryData,
               let shareFileURL {
                BlueprintPDFReportPreviewSheet(
                    title: document.title,
                    figureCode: "DOC-\(document.documentType.shortCode)",
                    pdfData: binaryData,
                    shareFileURL: shareFileURL
                )
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: viewModel.container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
            }
        }
        .sheet(item: $mergedPDFArtifact) { artifact in
            BlueprintPDFReportPreviewSheet(
                title: artifact.title,
                figureCode: artifact.figureCode,
                pdfData: artifact.data,
                shareFileURL: artifact.fileURL
            )
            .decorated(by: theme.makeCanvasGridDecorator())
            .blueprintToastHost(center: viewModel.container.toastCenter)
            .hearthTheme(theme)
            .hearthSensory(sensory)
            .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(isPresented: $isShowingFullImageLightbox) {
            if let document = viewModel.document(byID: documentID), !pageImagesData.isEmpty {
                DocumentPhotoLightboxView(
                    title: document.title,
                    pageImagesData: pageImagesData,
                    currentPageIndex: $currentPageIndex,
                    shareFileURL: currentPageShareURL ?? shareFileURL
                )
                .decorated(by: theme.makeCanvasGridDecorator())
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
            }
        }
        .task(id: "\(documentID.uuidString)-\(viewModel.document(byID: documentID)?.updatedAt.timeIntervalSince1970 ?? 0)") {
            await loadDocumentBinary()
        }
        .onChange(of: currentPageIndex) { _, newIndex in
            guard let document = viewModel.document(byID: documentID) else { return }
            Task { @MainActor in
                currentPageShareURL = await viewModel.prepareSharePageImageURL(for: document, pageIndex: newIndex)
            }
        }
    }

    @ViewBuilder
    private func detailContent(
        document: DocumentRecordEntity,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let assetName = viewModel.assetName(for: document.linkedAssetID)
        let sizeText = document.isManualMetadataOnly
            ? "纯建档"
            : ByteCountFormatter.string(fromByteCount: document.fileSizeBytes, countStyle: .file)

        VStack(spacing: 0) {
            topBar(document: document, colors: colors, spacing: spacing)
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.xs)
                .padding(.bottom, spacing.xs)

            Rectangle()
                .fill(colors.hairlineBorder)
                .frame(height: spacing.hairlineWidth)

            ScrollView {
                VStack(alignment: .leading, spacing: spacing.md) {
                    BlueprintPageHeader(
                        sheetCode: "VAULT // \(document.documentType.shortCode)",
                        title: document.title,
                        subtitle: "\(document.effectiveCategoryName) · \(assetName) · 签发 \(HouseholdSnapshotProjector.formatShortDate(document.issueDate))",
                        statusCode: document.isPDF ? "PDFKIT" : (document.isImage ? "\(max(1, document.pageCount))P IMG" : "META"),
                        statusTone: .patina
                    ) {
                        TechnicalBadge(sizeText, tone: .copper)
                    }

                    // 01 原件预览面板（PDFKit / 多页缩放浏览器）
                    BlueprintCard(
                        figureCode: "VIEW-01",
                        title: document.isPDF ? "PDF 原件交互预览" : (document.isManualMetadataOnly ? "手动建档蓝图摘要" : "多页影像缩放浏览器"),
                        badgeText: document.isPDF ? "PDF" : (document.isManualMetadataOnly ? "META" : "\(max(1, pageImagesData.count)) 页"),
                        badgeTone: .patina
                    ) {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            if isLoadingBinary {
                                BlueprintSkeletonBlock(height: 220)
                            } else if document.isPDF || document.isManualMetadataOnly, let binaryData {
                                BlueprintPDFKitView(
                                    pdfData: binaryData,
                                    backgroundColor: UIColor(colors.recessedSurface)
                                )
                                .frame(height: 320)
                                .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                        .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                                )
                                .accessibilityIdentifier("documentDetail.pdfPreviewCanvas")

                                HStack(spacing: spacing.xs) {
                                    TactileActionButton(
                                        code: "FULL",
                                        title: "全屏放大预览 PDF",
                                        systemImage: "arrow.up.left.and.arrow.down.right",
                                        variant: .primaryCopper,
                                        size: .compact
                                    ) {
                                        isShowingFullPDFPreview = true
                                    }
                                    .accessibilityIdentifier("documentDetail.fullPreviewButton")

                                    if let shareFileURL {
                                        ShareLink(item: shareFileURL) {
                                            HStack(spacing: 6) {
                                                Image(systemName: "square.and.arrow.up")
                                                    .font(.system(size: 13, weight: .semibold))
                                                Text("分享 PDF")
                                                    .font(.system(size: 13, weight: .semibold))
                                            }
                                            .foregroundStyle(colors.blueprintInk)
                                            .frame(maxWidth: .infinity, minHeight: 38)
                                            .background(colors.vellumSurface)
                                            .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                                    .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                                            )
                                        }
                                        .simultaneousGesture(TapGesture().onEnded {
                                            sensory.emit(.buttonTap)
                                        })
                                        .accessibilityIdentifier("documentDetail.sharePDFButton")
                                    }
                                }
                            } else if !pageImagesData.isEmpty {
                                MultiPageDocumentBrowserView(
                                    pageDataList: pageImagesData,
                                    thumbnailDataList: pageThumbnailsData,
                                    currentPageIndex: $currentPageIndex,
                                    height: 320
                                ) {
                                    isShowingFullImageLightbox = true
                                }

                                HStack(spacing: spacing.xs) {
                                    if let pageShareURL = currentPageShareURL ?? shareFileURL {
                                        ShareLink(item: pageShareURL) {
                                            HStack(spacing: 6) {
                                                Image(systemName: "photo.badge.arrow.down")
                                                    .font(.system(size: 13, weight: .semibold))
                                                Text("分享当前页图片")
                                                    .font(.system(size: 13, weight: .semibold))
                                            }
                                            .foregroundStyle(colors.blueprintInk)
                                            .frame(maxWidth: .infinity, minHeight: 38)
                                            .background(colors.vellumSurface)
                                            .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                                    .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                                            )
                                        }
                                        .simultaneousGesture(TapGesture().onEnded {
                                            sensory.emit(.buttonTap)
                                        })
                                        .accessibilityIdentifier("documentDetail.shareCurrentPageButton")
                                    }

                                    TactileActionButton(
                                        code: "PDF+",
                                        title: "合并导出 PDF",
                                        systemImage: "doc.richtext",
                                        variant: .primaryCopper,
                                        size: .compact
                                    ) {
                                        Task { @MainActor in
                                            mergedPDFArtifact = await viewModel.prepareMergedPDFArtifact(for: document)
                                        }
                                    }
                                    .accessibilityIdentifier("documentDetail.mergePDFButton")
                                }
                            } else {
                                Text("暂未能读取到沙盒文件字节，你可以点击下方「编辑元数据或替换原件」重新采集文件。")
                                    .font(typo.captionText)
                                    .foregroundStyle(colors.redPencilAlert)
                            }
                        }
                    }

                    // 02 沙盒安全、到期状态与元数据卡
                    BlueprintCard(
                        figureCode: "META-01",
                        title: "金库索引规格、标签与有效期",
                        badgeText: "PROTECTED",
                        badgeTone: .patina
                    ) {
                        VStack(alignment: .leading, spacing: spacing.xs) {
                            HStack(spacing: spacing.xs) {
                                MetricReadout(
                                    code: "SIZE",
                                    label: "沙盒占用体积",
                                    value: sizeText,
                                    unit: "\(document.pageCount) 页",
                                    accentCopper: true
                                )
                                MetricReadout(
                                    code: "ISSUE",
                                    label: "签发 / 归档日期",
                                    value: HouseholdSnapshotProjector.formatShortDate(document.issueDate),
                                    footnote: expirationFootnote(for: document)
                                )
                            }

                            if !document.tags.isEmpty {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        ForEach(document.tags, id: \.self) { tag in
                                            TechnicalBadge("#\(tag)", tone: .copper)
                                        }
                                    }
                                }
                                .padding(.vertical, 4)
                            }

                            VStack(spacing: 0) {
                                BlueprintListCell(
                                    indexCode: "CAT",
                                    title: document.effectiveCategoryName,
                                    subtitle: "系统分类：\(document.documentType.displayName) · MIME \(document.mimeType)",
                                    showsChevron: false
                                )
                                BlueprintListCell(
                                    indexCode: "HASH",
                                    title: document.checksumSHA256.map { String($0.prefix(24)) + "…" } ?? "纯建档或无摘要",
                                    subtitle: document.relativeStoragePath.isEmpty ? "无沙盒文件（纯元数据建档）" : "受控路径：\(document.relativeStoragePath)",
                                    showsChevron: false,
                                    showsDivider: !document.notes.isEmpty
                                )
                            }

                            if !document.notes.isEmpty {
                                Text("归档备注：\(document.notes)")
                                    .font(typo.bodyText)
                                    .foregroundStyle(colors.blueprintInk)
                                    .padding(spacing.xs)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                            .fill(colors.recessedSurface.opacity(0.65))
                                    )
                            }
                        }
                    }

                    // 03 跨模块关联档案卡（支持点击跳转关联资产 / 保修详情）
                    BlueprintCard(figureCode: "LINK-01", title: "关联家庭资产与维保/保修链路") {
                        VStack(spacing: 0) {
                            BlueprintListCell(
                                indexCode: "AST",
                                title: assetName,
                                subtitle: document.linkedAssetID == nil ? "未绑定具体设备（归入全屋公共档案）" : "点击直接跳转至家庭资产台账详情",
                                showsChevron: document.linkedAssetID != nil,
                                showsDivider: document.linkedMaintenanceLogID != nil || document.linkedWarrantyID != nil,
                                onTap: document.linkedAssetID.map { targetAssetID in
                                    {
                                        viewModel.container.experienceState.openAsset(id: targetAssetID)
                                    }
                                }
                            )
                            .accessibilityIdentifier("documentDetail.linkedAssetButton")

                            if let logSummary = viewModel.maintenanceLogSummary(for: document.linkedMaintenanceLogID) {
                                BlueprintListCell(
                                    indexCode: "MNT",
                                    title: logSummary,
                                    subtitle: "已回写至维保执行日志 attachmentDocumentIDs",
                                    badgeText: "已联动",
                                    badgeTone: .patina,
                                    showsChevron: false,
                                    showsDivider: document.linkedWarrantyID != nil
                                )
                            }

                            if let warrantyID = document.linkedWarrantyID,
                               let warrantySummary = viewModel.warrantySummary(for: warrantyID) {
                                BlueprintListCell(
                                    indexCode: "WRT",
                                    title: warrantySummary,
                                    subtitle: "点击直接跳转至保修档案详情",
                                    badgeText: "已绑定",
                                    badgeTone: .copper,
                                    showsChevron: true,
                                    showsDivider: false
                                ) {
                                    viewModel.container.experienceState.openWarranty(id: warrantyID)
                                }
                                .accessibilityIdentifier("documentDetail.linkedWarrantyButton")
                            }
                        }
                    }

                    // 04 编辑 / 替换 / 删除操作区
                    BlueprintCard(figureCode: "OPS-01", title: "文档管理操作") {
                        VStack(spacing: spacing.xs) {
                            TactileActionButton(
                                code: "EDIT",
                                title: "编辑元数据、排序页面或替换原件",
                                systemImage: HearthSymbolCatalog.Action.edit,
                                variant: .primaryCopper,
                                size: .regular
                            ) {
                                isShowingEditor = true
                            }
                            .accessibilityIdentifier("documentDetail.editActionButton")

                            TactileActionButton(
                                code: "DEL",
                                title: "移除此归档文档",
                                systemImage: HearthSymbolCatalog.Action.clear,
                                variant: .destructiveAlert,
                                size: .regular
                            ) {
                                confirmDelete(document: document)
                            }
                            .accessibilityIdentifier("documentDetail.deleteButton")
                        }
                    }
                }
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.sm)
                .padding(.bottom, 108)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func expirationFootnote(for document: DocumentRecordEntity) -> String {
        guard let expDate = document.expirationDate else {
            return "长期有效（未设到期日）"
        }
        let dateStr = HouseholdSnapshotProjector.formatShortDate(expDate)
        switch document.expirationStatus(asOf: viewModel.container.clock.now()) {
        case .none:
            return "长期有效"
        case .valid(let days):
            return "至 \(dateStr)（余 \(days) 天）"
        case .expiringSoon(let days):
            return "临期：\(dateStr)（余 \(days) 天）"
        case .expired(let overdue):
            return "已过期 \(overdue) 天（\(dateStr)）"
        }
    }

    private func topBar(
        document: DocumentRecordEntity?,
        colors: BlueprintColorTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        HStack(spacing: spacing.xs) {
            Button {
                sensory.emit(.buttonTap)
                dismiss()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 13, weight: .semibold))
                    Text("返回")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(colors.blueprintInk)
                .padding(.horizontal, spacing.sm)
                .frame(minHeight: 36)
                .background(colors.vellumSurface)
                .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                        .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                )
            }
            .buttonStyle(MechanicalPressButtonStyle())
            .accessibilityIdentifier("documentDetail.backButton")

            Spacer()

            if let shareFileURL {
                ShareLink(item: shareFileURL) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(colors.blueprintInk)
                        .frame(width: 36, height: 36)
                        .background(colors.vellumSurface)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                        )
                }
                .simultaneousGesture(TapGesture().onEnded {
                    sensory.emit(.buttonTap)
                })
                .accessibilityIdentifier("documentDetail.shareButton")
            }

            if document != nil {
                Button {
                    sensory.emit(.buttonTap)
                    isShowingEditor = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: HearthSymbolCatalog.Action.edit)
                            .font(.system(size: 12, weight: .semibold))
                        Text("编辑")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(colors.blueprintInk)
                    .padding(.horizontal, spacing.sm)
                    .frame(minHeight: 36)
                    .background(colors.vellumSurface)
                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                            .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                    )
                }
                .buttonStyle(MechanicalPressButtonStyle())
                .accessibilityIdentifier("documentDetail.editButton")
            }
        }
    }

    private func loadDocumentBinary() async {
        guard let document = viewModel.document(byID: documentID) else {
            isLoadingBinary = false
            return
        }
        isLoadingBinary = true
        binaryData = await viewModel.loadBinaryData(for: document)
        shareFileURL = await viewModel.prepareShareURL(for: document)

        if !document.orderedPages.isEmpty {
            var originals: [Data] = []
            var thumbs: [Data] = []
            for page in document.orderedPages {
                if let orig = await viewModel.loadPageOriginalData(for: page, in: document) {
                    originals.append(orig)
                    let thumb = await viewModel.loadPageThumbnailData(for: page, in: document) ?? orig
                    thumbs.append(thumb)
                }
            }
            pageImagesData = originals
            pageThumbnailsData = thumbs
            currentPageIndex = min(max(0, currentPageIndex), max(0, originals.count - 1))
            currentPageShareURL = await viewModel.prepareSharePageImageURL(for: document, pageIndex: currentPageIndex)
        } else if document.isImage, !document.isPDF, let binaryData {
            pageImagesData = [binaryData]
            pageThumbnailsData = [binaryData]
            currentPageIndex = 0
            currentPageShareURL = shareFileURL
        } else {
            pageImagesData = []
            pageThumbnailsData = []
            currentPageShareURL = nil
        }

        isLoadingBinary = false
    }

    private func confirmDelete(document: DocumentRecordEntity) {
        deleteDialog = BlueprintDialogSpec(
            code: "DEL-DOC",
            title: "移除文档「\(document.title)」？",
            message: "将删除文档索引并解除维保日志与保修单关联；误删可在金库顶栏点击「撤销」恢复。",
            confirmTitle: "确认移除",
            confirmCode: "DEL",
            isDestructive: true
        ) {
            Task { @MainActor in
                if await viewModel.deleteDocument(document) {
                    dismiss()
                }
            }
        }
    }
}

private struct DocumentPhotoLightboxView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    let title: String
    let pageImagesData: [Data]
    @Binding var currentPageIndex: Int
    let shareFileURL: URL?

    var body: some View {
        let colors = theme.makeColors()
        let spacing = theme.makeSpacing()

        VStack(spacing: spacing.md) {
            BlueprintModalHeader(
                sheetCode: "IMG-VIEW",
                title: title,
                subtitle: "第 \(min(currentPageIndex + 1, max(1, pageImagesData.count))) / \(max(1, pageImagesData.count)) 页 · 支持双指缩放",
                onDismiss: { dismiss() }
            )
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.md)

            MultiPageDocumentBrowserView(
                pageDataList: pageImagesData,
                currentPageIndex: $currentPageIndex,
                height: 460
            )
            .padding(.horizontal, spacing.md)

            Spacer()

            if let shareFileURL {
                ShareLink(item: shareFileURL) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 13, weight: .semibold))
                        Text("导出 / 分享当前页原图")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(colors.inverseInk)
                    .frame(maxWidth: .infinity, minHeight: 42)
                    .background(colors.hearthCopper)
                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                }
                .simultaneousGesture(TapGesture().onEnded {
                    sensory.emit(.buttonTap)
                })
                .padding(.horizontal, spacing.md)
                .padding(.bottom, spacing.md)
            }
        }
    }
}
