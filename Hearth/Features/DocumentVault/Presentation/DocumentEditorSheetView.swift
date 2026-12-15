import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// 【职责说明】：文档归档与编辑/替换蓝图抽屉表单，支持相机拍摄、相册多页连续导入、文件 App (.pdf/.image)、连续拍页重排/删除、手动纯元数据建档，以及签发日/可选到期日/标签/自定义分类与维保/保修双向绑定。
/// 【设计模式】：表单视图 + 命令消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct DocumentEditorSheetView: View {
    private struct DraftPageItem: Identifiable, Hashable {
        let id: UUID
        let existingReference: DocumentPageReference?
        let payload: DocumentBinaryPayload?
        let previewData: Data

        var label: String {
            existingReference != nil ? "已存档页" : "新增扫描页"
        }
    }

    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let viewModel: DocumentVaultViewModel
    private let editingDocument: DocumentRecordEntity?
    private let onArchived: ((DocumentRecordEntity) -> Void)?

    @State private var title: String
    @State private var documentType: DocumentKind
    @State private var customCategory: String
    @State private var issueDate: Date
    @State private var hasExpirationDate: Bool
    @State private var expirationDate: Date
    @State private var isExpirationReminderEnabled: Bool
    @State private var reminderLeadDays: Int
    @State private var linkedAssetID: UUID?
    @State private var linkedMaintenanceLogID: UUID?
    @State private var linkedWarrantyID: UUID?
    @State private var notes: String
    @State private var tags: [String]
    @State private var tagInput: String = ""

    @State private var pendingBinary: DocumentBinaryPayload?
    @State private var draftPages: [DraftPageItem] = []
    @State private var selectedSourceLabel: String
    @State private var isShowingFileImporter: Bool = false
    @State private var isShowingCameraCapture: Bool = false
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var titleError: String?
    @State private var customCategoryError: String?
    @State private var fileError: String?
    @State private var isSubmitting: Bool = false

    private let presetTags = ["电子发票", "纸质原件", "保修必留", "装修图纸", "家财理赔", "官方延保"]

    /// 【业务意图】：构造新建归档或编辑替换文档表单（支持从资产详情、维保历史时间轴或保修详情预填关联上下文）。
    /// 【边界条件】：编辑态加载既有分页缩略图与标签、到期日配置；新建态允许纯手动元数据建档或多页连续采集。
    /// 【副作用说明】：提交时通过 `DocumentVaultViewModel` 派发可撤销命令。
    public init(
        viewModel: DocumentVaultViewModel,
        editingDocument: DocumentRecordEntity? = nil,
        preselectedAssetID: UUID? = nil,
        preselectedMaintenanceLogID: UUID? = nil,
        preselectedWarrantyID: UUID? = nil,
        preselectedKind: DocumentKind = .invoice,
        preselectedTitle: String = "",
        preselectedNotes: String = "",
        onArchived: ((DocumentRecordEntity) -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.editingDocument = editingDocument
        self.onArchived = onArchived

        let now = viewModel.container.clock.now()
        let oneYearLater = Calendar(identifier: .gregorian).date(byAdding: .year, value: 1, to: now) ?? now

        if let editing = editingDocument {
            self._title = State(initialValue: editing.title)
            self._documentType = State(initialValue: editing.documentType)
            self._customCategory = State(initialValue: editing.customCategory)
            self._issueDate = State(initialValue: editing.issueDate)
            self._hasExpirationDate = State(initialValue: editing.expirationDate != nil)
            self._expirationDate = State(initialValue: editing.expirationDate ?? oneYearLater)
            self._isExpirationReminderEnabled = State(initialValue: editing.isExpirationReminderEnabled)
            self._reminderLeadDays = State(initialValue: editing.reminderLeadDays)
            self._linkedAssetID = State(initialValue: editing.linkedAssetID)
            self._linkedMaintenanceLogID = State(initialValue: editing.linkedMaintenanceLogID)
            self._linkedWarrantyID = State(initialValue: editing.linkedWarrantyID)
            self._notes = State(initialValue: editing.notes)
            self._tags = State(initialValue: editing.tags)
            let sourceDesc: String = {
                if !editing.orderedPages.isEmpty {
                    return "当前已包含 \(editing.orderedPages.count) 页影像 · 可重排或追加"
                }
                if editing.isManualMetadataOnly {
                    return "当前为手动纯元数据档案 · 可补充拍摄或保持"
                }
                return "当前原件：\(editing.fileExtensionHint.uppercased()) · \(ByteCountFormatter.string(fromByteCount: editing.fileSizeBytes, countStyle: .file))"
            }()
            self._selectedSourceLabel = State(initialValue: sourceDesc)
        } else {
            self._title = State(initialValue: preselectedTitle)
            self._documentType = State(initialValue: preselectedKind)
            self._customCategory = State(initialValue: "")
            self._issueDate = State(initialValue: now)
            self._hasExpirationDate = State(initialValue: false)
            self._expirationDate = State(initialValue: oneYearLater)
            self._isExpirationReminderEnabled = State(initialValue: true)
            self._reminderLeadDays = State(initialValue: 30)
            self._linkedAssetID = State(initialValue: preselectedAssetID)
            self._linkedMaintenanceLogID = State(initialValue: preselectedMaintenanceLogID)
            self._linkedWarrantyID = State(initialValue: preselectedWarrantyID)
            self._notes = State(initialValue: preselectedNotes)
            self._tags = State(initialValue: [])
            self._selectedSourceLabel = State(initialValue: "支持相机连拍、相册多选、导入 PDF 或直接手动建档")
        }
    }

    /// 【业务意图】：渲染置顶页眉、多源采集与分页重排删除栏、元数据（自定义分类/签发日/到期日/标签）与跨模块关联选择器。
    /// 【边界条件】：顶栏置顶防止长表单遮挡提交钮；相机不可用环境自动引导连续采集样页。
    /// 【副作用说明】：无立即磁盘写入，仅在提交时归档入库。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: editingDocument == nil ? "DOC-ADD" : "DOC-EDIT",
                title: editingDocument == nil ? "归档文档原件" : "编辑或替换文档",
                subtitle: "支持相机连拍、多页缩略图重排、PDF 导入及手动建档",
                primaryActionTitle: editingDocument == nil ? "立即归档" : "保存变更",
                primaryAccessibilityID: "documentEditor.submitButton",
                isPrimaryDisabled: isSubmitting,
                onDismiss: { dismiss() },
                onPrimaryAction: { submit() }
            )
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.md)
            .padding(.bottom, spacing.xs)

            Rectangle()
                .fill(colors.hairlineBorder)
                .frame(height: spacing.hairlineWidth)

            ScrollView {
                VStack(alignment: .leading, spacing: spacing.md) {
                    captureSectionCard(colors: colors, typo: typo, spacing: spacing)
                    metadataSectionCard(colors: colors, typo: typo, spacing: spacing)
                    tagsAndExpirationCard(colors: colors, typo: typo, spacing: spacing)
                    linkageSectionCard(colors: colors, typo: typo, spacing: spacing)
                }
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.sm)
                .padding(.bottom, spacing.xl)
            }
            .scrollIndicators(.hidden)
        }
        .fileImporter(
            isPresented: $isShowingFileImporter,
            allowedContentTypes: [.pdf, .image],
            allowsMultipleSelection: true
        ) { result in
            handleFileImport(result)
        }
        .sheet(isPresented: $isShowingCameraCapture) {
            BlueprintCameraCaptureSheet { capturedData in
                appendCapturedPageImage(data: capturedData, sourceTitle: "相机拍摄页")
            }
        }
        .onChange(of: selectedPhotoItems) { _, newItems in
            guard !newItems.isEmpty else { return }
            Task { @MainActor in
                await handlePhotoSelections(newItems)
            }
        }
        .task {
            await preloadExistingPagesIfNeeded()
        }
    }

    // MARK: - 01 采集流与多页排序/删除区块

    @ViewBuilder
    private func captureSectionCard(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let badgeText: String = {
            if !draftPages.isEmpty { return "\(draftPages.count) PAGES" }
            if pendingBinary != nil { return "READY" }
            return editingDocument == nil ? "OPTIONAL" : "KEEP"
        }()

        BlueprintCard(
            figureCode: "FILE-01",
            title: editingDocument == nil ? "多源采集与分页整理" : "原件管理与追加拍摄",
            badgeText: badgeText,
            badgeTone: (!draftPages.isEmpty || pendingBinary != nil) ? .patina : .neutral
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                HStack(spacing: spacing.xs) {
                    Image(systemName: (!draftPages.isEmpty || pendingBinary != nil) ? "checkmark.seal.fill" : "doc.badge.plus")
                        .foregroundStyle((!draftPages.isEmpty || pendingBinary != nil) ? colors.patinaGreen : colors.hearthCopper)
                    Text(selectedSourceLabel)
                        .font(typo.captionText)
                        .foregroundStyle(colors.blueprintInk)
                        .lineLimit(2)
                }
                .padding(spacing.xs)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                        .fill(colors.recessedSurface.opacity(0.7))
                )

                if let fileError {
                    Text(fileError)
                        .font(typo.captionText)
                        .foregroundStyle(colors.redPencilAlert)
                }

                // 相机拍摄 + 相册多选
                HStack(spacing: spacing.xs) {
                    TactileActionButton(
                        code: "CAM",
                        title: "相机连续拍摄",
                        systemImage: "camera.fill",
                        variant: .primaryCopper,
                        size: .compact
                    ) {
                        triggerCameraOrFallback()
                    }
                    .accessibilityIdentifier("documentEditor.cameraButton")

                    PhotosPicker(
                        selection: $selectedPhotoItems,
                        maxSelectionCount: 20,
                        matching: .images,
                        photoLibrary: .shared()
                    ) {
                        HStack(spacing: 6) {
                            Text("ALB")
                                .font(typo.microStamp)
                                .foregroundStyle(colors.hearthCopper)
                            Image(systemName: HearthSymbolCatalog.Action.photo)
                                .font(.system(size: 13, weight: .semibold))
                            Text("照片库多选")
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
                    .buttonStyle(MechanicalPressButtonStyle())
                    .accessibilityIdentifier("documentEditor.photosPickerButton")
                }

                // 文件导入 + 多页蓝图样页追加 / PDF 样单
                HStack(spacing: spacing.xs) {
                    TactileActionButton(
                        code: "FILE",
                        title: "导入 PDF / 图片",
                        systemImage: "folder.badge.plus",
                        variant: .blueprintOutline,
                        size: .compact
                    ) {
                        isShowingFileImporter = true
                    }
                    .accessibilityIdentifier("documentEditor.fileImporterButton")

                    TactileActionButton(
                        code: "SCAN+",
                        title: "追加蓝图扫描页",
                        systemImage: "doc.viewfinder",
                        variant: .blueprintOutline,
                        size: .compact
                    ) {
                        appendSampleScanPage()
                    }
                    .accessibilityIdentifier("documentEditor.addSamplePageButton")
                }

                HStack(spacing: spacing.xs) {
                    TactileActionButton(
                        code: "GEN-PDF",
                        title: "生成蓝图凭证样单 PDF",
                        systemImage: "doc.richtext",
                        variant: .ghostInk,
                        size: .compact
                    ) {
                        generateSamplePDF()
                    }
                    .accessibilityIdentifier("documentEditor.generateSamplePDFButton")

                    TactileActionButton(
                        code: "MANUAL",
                        title: "清除附件(手动建档)",
                        systemImage: "square.and.pencil",
                        variant: .ghostInk,
                        size: .compact
                    ) {
                        clearAttachmentsForManualMode()
                    }
                    .accessibilityIdentifier("documentEditor.manualModeButton")
                }

                if !draftPages.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("PAGES // 多页顺序整理（共 \(draftPages.count) 页，支持左/右调序与删页）")
                                .font(typo.microStamp)
                                .foregroundStyle(colors.patinaGreen)
                            Spacer()
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: spacing.xs) {
                                ForEach(Array(draftPages.enumerated()), id: \.element.id) { index, page in
                                    VStack(spacing: 4) {
                                        ZStack(alignment: .topLeading) {
                                            if let uiImg = UIImage(data: page.previewData) {
                                                Image(uiImage: uiImg)
                                                    .resizable()
                                                    .scaledToFill()
                                                    .frame(width: 82, height: 102)
                                                    .clipped()
                                            } else {
                                                Rectangle()
                                                    .fill(colors.recessedSurface)
                                                    .frame(width: 82, height: 102)
                                            }
                                            Text(String(format: "P%02d", index + 1))
                                                .font(typo.microStamp)
                                                .foregroundStyle(colors.inverseInk)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 2)
                                                .background(colors.hearthCopper)
                                                .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))
                                                .padding(4)
                                        }
                                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                                        )

                                        HStack(spacing: 4) {
                                            Button {
                                                movePage(at: index, offset: -1)
                                            } label: {
                                                Image(systemName: "chevron.left")
                                                    .font(.system(size: 10, weight: .bold))
                                                    .foregroundStyle(index == 0 ? colors.mutedInk : colors.blueprintInk)
                                                    .frame(width: 24, height: 22)
                                                    .background(colors.recessedSurface)
                                                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                            }
                                            .disabled(index == 0)
                                            .accessibilityIdentifier("documentEditor.movePageLeft.\(index)")

                                            Button {
                                                movePage(at: index, offset: 1)
                                            } label: {
                                                Image(systemName: "chevron.right")
                                                    .font(.system(size: 10, weight: .bold))
                                                    .foregroundStyle(index >= draftPages.count - 1 ? colors.mutedInk : colors.blueprintInk)
                                                    .frame(width: 24, height: 22)
                                                    .background(colors.recessedSurface)
                                                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                            }
                                            .disabled(index >= draftPages.count - 1)
                                            .accessibilityIdentifier("documentEditor.movePageRight.\(index)")

                                            Button {
                                                removeDraftPage(at: index)
                                            } label: {
                                                Image(systemName: HearthSymbolCatalog.Action.clear)
                                                    .font(.system(size: 10, weight: .bold))
                                                    .foregroundStyle(colors.redPencilAlert)
                                                    .frame(width: 24, height: 22)
                                                    .background(colors.recessedSurface)
                                                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                            }
                                            .accessibilityIdentifier("documentEditor.deletePage.\(index)")
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(.top, 4)
                }
            }
        }
    }

    // MARK: - 02 标题、分类与签发日

    @ViewBuilder
    private func metadataSectionCard(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        BlueprintCard(figureCode: "META-01", title: "文档标题、分类与签发日期") {
            VStack(alignment: .leading, spacing: spacing.sm) {
                BlueprintTextField(
                    code: "TITLE",
                    title: "文档标题 *",
                    text: $title,
                    placeholder: "例如：博世冰箱电子发票 / 全屋水电装修图纸",
                    errorMessage: titleError,
                    accessibilityID: "documentEditor.titleField"
                )

                VStack(alignment: .leading, spacing: 6) {
                    Text("KIND // 文档分类")
                        .font(typo.microStamp)
                        .foregroundStyle(colors.hearthCopper)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: spacing.xs) {
                            ForEach(DocumentKind.allCases, id: \.rawValue) { kind in
                                BlueprintTagChip(
                                    code: kind.shortCode,
                                    title: kind.displayName,
                                    systemImage: HearthSymbolCatalog.symbol(for: kind),
                                    isSelected: documentType == kind
                                ) {
                                    documentType = kind
                                }
                                .accessibilityIdentifier("documentEditor.kind.\(kind.rawValue)")
                            }
                        }
                    }
                }

                BlueprintTextField(
                    code: "CUSTOM",
                    title: "自定义分类（可选）",
                    text: $customCategory,
                    placeholder: "例如：物业交房文件 / 隐蔽工程竣工图",
                    errorMessage: customCategoryError,
                    accessibilityID: "documentEditor.customCategoryField"
                )

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("ISSUE // 签发 / 开票日期")
                            .font(typo.microStamp)
                            .foregroundStyle(colors.hearthCopper)
                        Text(HouseholdSnapshotProjector.formatShortDate(issueDate))
                            .font(typo.technicalCode)
                            .foregroundStyle(colors.blueprintInk)
                    }
                    Spacer()
                    DatePicker(
                        "签发日期",
                        selection: $issueDate,
                        displayedComponents: .date
                    )
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .tint(colors.hearthCopper)
                }
                .padding(spacing.xs)
                .background(
                    RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                        .fill(colors.recessedSurface.opacity(0.65))
                )

                BlueprintTextEditor(
                    code: "NOTE",
                    title: "备注与票据摘要（可选）",
                    text: $notes,
                    placeholder: "例如：含增值税专用发票号、服务工程师签字或续保特别条款"
                )
            }
        }
    }

    // MARK: - 03 标签与可选到期日提醒

    @ViewBuilder
    private func tagsAndExpirationCard(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        BlueprintCard(
            figureCode: "TAG-EXP",
            title: "标签归类与可选到期提醒",
            badgeText: hasExpirationDate ? "EXP ON" : "LONG TERM",
            badgeTone: hasExpirationDate ? .copper : .neutral
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("TAGS // 自定义标签（点击移除或快捷追加）")
                        .font(typo.microStamp)
                        .foregroundStyle(colors.hearthCopper)

                    if !tags.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: spacing.xs) {
                                ForEach(tags, id: \.self) { tag in
                                    BlueprintTagChip(
                                        code: "#",
                                        title: "\(tag) ×",
                                        isSelected: true
                                    ) {
                                        tags.removeAll { $0 == tag }
                                    }
                                }
                            }
                        }
                    }

                    HStack(spacing: spacing.xs) {
                        BlueprintTextField(
                            code: "TAG",
                            title: "新增标签",
                            text: $tagInput,
                            placeholder: "输入自定义标签（如：物业维保）",
                            accessibilityID: "documentEditor.tagInputField"
                        )
                        TactileActionButton(
                            code: "+",
                            title: "添加",
                            systemImage: "tag",
                            variant: .blueprintOutline,
                            size: .compact
                        ) {
                            appendTagFromInput()
                        }
                        .frame(width: 92)
                        .accessibilityIdentifier("documentEditor.addTagButton")
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: spacing.xs) {
                            ForEach(presetTags, id: \.self) { preset in
                                let isSelected = tags.contains { $0.caseInsensitiveCompare(preset) == .orderedSame }
                                BlueprintTagChip(
                                    code: "+",
                                    title: preset,
                                    isSelected: isSelected
                                ) {
                                    toggleTag(preset)
                                }
                            }
                        }
                    }
                }

                BlueprintToggleSwitch(
                    code: "EXP",
                    title: "设置文档到期日期（保单/合同/证照）",
                    subtitle: "启用后将在到期前自动发送本地通知提醒",
                    isOn: $hasExpirationDate
                )
                .accessibilityIdentifier("documentEditor.expirationToggle")

                if hasExpirationDate {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("EXPIRES // 到期截止日期")
                                .font(typo.microStamp)
                                .foregroundStyle(colors.hearthCopper)
                            Text(HouseholdSnapshotProjector.formatShortDate(expirationDate))
                                .font(typo.technicalCode)
                                .foregroundStyle(colors.blueprintInk)
                        }
                        Spacer()
                        DatePicker(
                            "到期日期",
                            selection: $expirationDate,
                            displayedComponents: .date
                        )
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .tint(colors.hearthCopper)
                    }
                    .padding(spacing.xs)
                    .background(
                        RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                            .fill(colors.recessedSurface.opacity(0.65))
                    )

                    BlueprintToggleSwitch(
                        code: "NTF",
                        title: "启用本地通知提前预警",
                        isOn: $isExpirationReminderEnabled
                    )

                    if isExpirationReminderEnabled {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: spacing.xs) {
                                ForEach([7, 15, 30, 60], id: \.self) { lead in
                                    BlueprintTagChip(
                                        code: "D-\(lead)",
                                        title: "提前 \(lead) 天",
                                        isSelected: reminderLeadDays == lead
                                    ) {
                                        reminderLeadDays = lead
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 04 跨模块关联档案

    @ViewBuilder
    private func linkageSectionCard(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        BlueprintCard(figureCode: "LINK-01", title: "关联设备、维保记录与保修单") {
            VStack(alignment: .leading, spacing: spacing.sm) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("ASSET // 所属家庭资产")
                        .font(typo.microStamp)
                        .foregroundStyle(colors.hearthCopper)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: spacing.xs) {
                            BlueprintTagChip(
                                code: "GEN",
                                title: "全屋通用档案",
                                isSelected: linkedAssetID == nil
                            ) {
                                linkedAssetID = nil
                            }
                            ForEach(viewModel.assets) { asset in
                                BlueprintTagChip(
                                    code: "AST",
                                    title: asset.name,
                                    isSelected: linkedAssetID == asset.id
                                ) {
                                    linkedAssetID = asset.id
                                    if let currentLog = linkedMaintenanceLogID,
                                       !viewModel.maintenanceLogs(forAssetID: asset.id).contains(where: { $0.id == currentLog }) {
                                        linkedMaintenanceLogID = nil
                                    }
                                    if let currentWrt = linkedWarrantyID,
                                       !viewModel.warranties(forAssetID: asset.id).contains(where: { $0.id == currentWrt }) {
                                        linkedWarrantyID = nil
                                    }
                                }
                            }
                        }
                    }
                }

                let candidateLogs = viewModel.maintenanceLogs(forAssetID: linkedAssetID)
                if !candidateLogs.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("MNT-LOG // 回写维保执行日志（可选）")
                            .font(typo.microStamp)
                            .foregroundStyle(colors.patinaGreen)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: spacing.xs) {
                                BlueprintTagChip(
                                    code: "NONE",
                                    title: "不关联日志",
                                    isSelected: linkedMaintenanceLogID == nil
                                ) {
                                    linkedMaintenanceLogID = nil
                                }
                                ForEach(candidateLogs.prefix(8)) { log in
                                    let summary = viewModel.maintenanceLogSummary(for: log.id) ?? "维保打卡"
                                    BlueprintTagChip(
                                        code: log.logKind.shortCode,
                                        title: summary,
                                        isSelected: linkedMaintenanceLogID == log.id
                                    ) {
                                        linkedMaintenanceLogID = log.id
                                    }
                                }
                            }
                        }
                    }
                }

                let candidateWarranties = viewModel.warranties(forAssetID: linkedAssetID)
                if !candidateWarranties.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("WRT-LINK // 回写保修档案（可选）")
                            .font(typo.microStamp)
                            .foregroundStyle(colors.hearthCopper)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: spacing.xs) {
                                BlueprintTagChip(
                                    code: "NONE",
                                    title: "不关联保修",
                                    isSelected: linkedWarrantyID == nil
                                ) {
                                    linkedWarrantyID = nil
                                }
                                ForEach(candidateWarranties) { warranty in
                                    BlueprintTagChip(
                                        code: "WRT",
                                        title: warranty.providerName,
                                        isSelected: linkedWarrantyID == warranty.id
                                    ) {
                                        linkedWarrantyID = warranty.id
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 采集、分页调整与提交处理

    private func preloadExistingPagesIfNeeded() async {
        guard let editingDocument,
              !editingDocument.orderedPages.isEmpty,
              draftPages.isEmpty else {
            return
        }
        var loaded: [DraftPageItem] = []
        for page in editingDocument.orderedPages {
            let thumbData = await viewModel.loadPageThumbnailData(for: page, in: editingDocument)
                ?? Data()
            loaded.append(
                DraftPageItem(
                    id: page.id,
                    existingReference: page,
                    payload: nil,
                    previewData: thumbData
                )
            )
        }
        draftPages = loaded
    }

    private func triggerCameraOrFallback() {
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            isShowingCameraCapture = true
        } else {
            // 模拟器无物理相机硬件时，退回蓝图扫描样页拍摄并提示用户
            appendSampleScanPage()
            viewModel.container.toastCenter.show(
                code: "CAM-SIM",
                message: "当前模拟器无物理相机，已自动拍摄一张蓝图测绘页（支持连拍）",
                tone: .info
            )
        }
    }

    private func appendCapturedPageImage(data: Data, sourceTitle: String) {
        pendingBinary = nil
        let payload = DocumentBinaryPayload(
            data: data,
            fileExtension: "jpg",
            mimeTypeHint: "image/jpeg",
            caption: "\(sourceTitle) #\(draftPages.count + 1)"
        )
        draftPages.append(
            DraftPageItem(
                id: UUID(),
                existingReference: nil,
                payload: payload,
                previewData: data
            )
        )
        selectedSourceLabel = "已连续采集 \(draftPages.count) 页影像（可调整页序或继续连拍）"
        fileError = nil
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            title = "\(viewModel.assetName(for: linkedAssetID))多页归档"
        }
        sensory.emit(.primaryAction)
    }

    private func appendSampleScanPage() {
        let pageNumber = draftPages.count + 1
        let resolvedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "\(viewModel.assetName(for: linkedAssetID))扫描件"
            : title
        let data = BlueprintDemoPhotoGenerator.generateBlueprintPhotoData(
            title: "\(resolvedTitle) · 第 \(pageNumber) 页",
            subtitle: "\(documentType.displayName) · PAGE \(String(format: "%02d", pageNumber))",
            figureCode: "DOC-P\(String(format: "%02d", pageNumber))"
        )
        appendCapturedPageImage(data: data, sourceTitle: "蓝图扫描页")
    }

    private func movePage(at index: Int, offset: Int) {
        let target = index + offset
        guard draftPages.indices.contains(index),
              draftPages.indices.contains(target) else {
            return
        }
        draftPages.swapAt(index, target)
        sensory.emit(.dialStep)
    }

    private func removeDraftPage(at index: Int) {
        guard draftPages.indices.contains(index) else { return }
        draftPages.remove(at: index)
        if draftPages.isEmpty {
            selectedSourceLabel = "已清空图片页（可重新采集或直接手动建档）"
        } else {
            selectedSourceLabel = "当前保留 \(draftPages.count) 页影像"
        }
        sensory.emit(.buttonTap)
    }

    private func clearAttachmentsForManualMode() {
        pendingBinary = nil
        draftPages.removeAll()
        selectedSourceLabel = "已切换为手动纯元数据建档（无需扫描原件）"
        fileError = nil
        sensory.emit(.buttonTap)
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            fileError = "读取文件失败：\(error.localizedDescription)"
        case .success(let urls):
            guard !urls.isEmpty else { return }
            var importedImageCount = 0
            for url in urls {
                let accessed = url.startAccessingSecurityScopedResource()
                defer {
                    if accessed {
                        url.stopAccessingSecurityScopedResource()
                    }
                }
                do {
                    let data = try Data(contentsOf: url)
                    let ext = url.pathExtension.isEmpty ? "pdf" : url.pathExtension.lowercased()
                    let mime = ext == "pdf" ? "application/pdf" : "image/\(ext == "jpg" ? "jpeg" : ext)"
                    if mime == "application/pdf" {
                        draftPages.removeAll()
                        pendingBinary = DocumentBinaryPayload(data: data, fileExtension: ext, mimeTypeHint: mime)
                        selectedSourceLabel = "已导入：\(url.lastPathComponent)（\(ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file))）"
                        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            title = url.deletingPathExtension().lastPathComponent
                        }
                        fileError = nil
                        sensory.emit(.taskComplete)
                        return
                    } else {
                        pendingBinary = nil
                        let payload = DocumentBinaryPayload(data: data, fileExtension: ext, mimeTypeHint: mime)
                        draftPages.append(DraftPageItem(id: UUID(), existingReference: nil, payload: payload, previewData: data))
                        importedImageCount += 1
                        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            title = url.deletingPathExtension().lastPathComponent
                        }
                    }
                } catch {
                    fileError = "无法读取所选文件：\(error.localizedDescription)"
                }
            }
            if importedImageCount > 0 {
                selectedSourceLabel = "已导入 \(draftPages.count) 页图片影像"
                fileError = nil
                sensory.emit(.taskComplete)
            }
        }
    }

    private func handlePhotoSelections(_ items: [PhotosPickerItem]) async {
        var addedCount = 0
        for item in items {
            do {
                if let data = try await item.loadTransferable(type: Data.self) {
                    appendCapturedPageImage(data: data, sourceTitle: "相册图片")
                    addedCount += 1
                }
            } catch {
                fileError = "导入相册照片失败：\(error.localizedDescription)"
            }
        }
        if addedCount > 0 && documentType == .manual {
            documentType = .photo
        }
        selectedPhotoItems = []
    }

    private func generateSamplePDF() {
        draftPages.removeAll()
        let resolvedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "\(viewModel.assetName(for: linkedAssetID))\(documentType.displayName)"
            : title
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            title = resolvedTitle
        }
        let logText = viewModel.maintenanceLogSummary(for: linkedMaintenanceLogID)
        var lines: [String] = [
            "归档标题：\(resolvedTitle)",
            "文档类型：\(customCategory.isEmpty ? documentType.displayName : customCategory) (\(documentType.shortCode))"
        ]
        if let logText {
            lines.append("关联维保工单：\(logText)")
        }
        let data = BlueprintDocumentSampleGenerator.generateBlueprintVoucherPDF(
            title: resolvedTitle,
            kindLabel: customCategory.isEmpty ? documentType.displayName : customCategory,
            assetName: viewModel.assetName(for: linkedAssetID),
            figureCode: "VAULT-\(documentType.shortCode)",
            archivedDate: issueDate,
            notes: notes,
            extraLines: lines
        )
        pendingBinary = DocumentBinaryPayload(data: data, fileExtension: "pdf", mimeTypeHint: "application/pdf")
        selectedSourceLabel = "已生成蓝图 PDF 凭证（\(ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file))）"
        fileError = nil
        sensory.emit(.primaryAction)
    }

    private func appendTagFromInput() {
        let trimmed = tagInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        tags = DocumentVaultValidator.normalizeTags(tags + [trimmed])
        tagInput = ""
        sensory.emit(.dialStep)
    }

    private func toggleTag(_ tag: String) {
        if tags.contains(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) {
            tags.removeAll { $0.caseInsensitiveCompare(tag) == .orderedSame }
        } else {
            tags = DocumentVaultValidator.normalizeTags(tags + [tag])
        }
        sensory.emit(.dialStep)
    }

    private func submit() {
        titleError = nil
        customCategoryError = nil
        fileError = nil

        let cleanTitle: String
        let cleanNotes: String
        let cleanCustomCategory: String

        do {
            let meta = try DocumentVaultValidator.validateMetadata(title: title, notes: notes)
            cleanTitle = meta.cleanTitle
            cleanNotes = meta.cleanNotes
        } catch {
            titleError = error.localizedDescription
            sensory.emit(.warning)
            return
        }

        do {
            cleanCustomCategory = try DocumentVaultValidator.validateCustomCategory(customCategory)
        } catch {
            customCategoryError = error.localizedDescription
            sensory.emit(.warning)
            return
        }

        let finalTags = DocumentVaultValidator.normalizeTags(
            tagInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? tags : tags + [tagInput]
        )
        let resolvedExpiration: Date? = hasExpirationDate ? expirationDate : nil

        isSubmitting = true
        Task { @MainActor in
            defer { isSubmitting = false }
            let now = viewModel.container.clock.now()
            if let editing = editingDocument {
                var updated = editing
                updated.title = cleanTitle
                updated.documentType = documentType
                updated.customCategory = cleanCustomCategory
                updated.issueDate = issueDate
                updated.archivedDate = issueDate
                updated.expirationDate = resolvedExpiration
                updated.isExpirationReminderEnabled = isExpirationReminderEnabled
                updated.reminderLeadDays = reminderLeadDays
                updated.tags = finalTags
                updated.linkedAssetID = linkedAssetID
                updated.linkedMaintenanceLogID = linkedMaintenanceLogID
                updated.linkedWarrantyID = linkedWarrantyID
                updated.notes = cleanNotes
                updated.updatedAt = now

                // 编辑多页时同步保留页顺序，仅把尚未落盘的新增页放到 appendedPagePayloads
                let keptRefs = draftPages.compactMap(\.existingReference)
                let newPayloads = draftPages.compactMap(\.payload)
                if pendingBinary == nil {
                    updated.pages = keptRefs
                }

                if await viewModel.updateDocument(
                    before: editing,
                    after: updated,
                    replacementBinary: pendingBinary,
                    appendedPagePayloads: newPayloads
                ) {
                    let latest = viewModel.document(byID: editing.id) ?? updated
                    onArchived?(latest)
                    dismiss()
                }
            } else {
                let pagePayloads = draftPages.compactMap(\.payload)
                let draft = DocumentRecordEntity(
                    id: viewModel.container.idGenerator.nextID(),
                    linkedAssetID: linkedAssetID,
                    linkedWarrantyID: linkedWarrantyID,
                    title: cleanTitle,
                    documentType: documentType,
                    relativeStoragePath: "",
                    mimeType: pendingBinary.map {
                        DocumentVaultValidator.normalizedMIMEType(
                            fileExtension: $0.fileExtension,
                            hintMIME: $0.mimeTypeHint
                        )
                    } ?? (pagePayloads.isEmpty ? "application/x-hearth-metadata" : "image/jpeg"),
                    fileSizeBytes: pendingBinary.map { Int64($0.data.count) }
                        ?? pagePayloads.reduce(Int64(0)) { $0 + Int64($1.data.count) },
                    checksumSHA256: nil,
                    createdAt: now,
                    linkedMaintenanceLogID: linkedMaintenanceLogID,
                    notes: cleanNotes,
                    archivedDate: issueDate,
                    updatedAt: now,
                    customCategory: cleanCustomCategory,
                    issueDate: issueDate,
                    expirationDate: resolvedExpiration,
                    isExpirationReminderEnabled: isExpirationReminderEnabled,
                    reminderLeadDays: reminderLeadDays,
                    tags: finalTags
                )

                if await viewModel.archiveDocument(
                    draft: draft,
                    binary: pendingBinary,
                    pagePayloads: pagePayloads
                ) {
                    if let saved = viewModel.document(byID: draft.id) {
                        onArchived?(saved)
                    } else {
                        onArchived?(draft)
                    }
                    dismiss()
                }
            }
        }
    }
}
