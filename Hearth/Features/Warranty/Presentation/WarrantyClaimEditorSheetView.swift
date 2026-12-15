import PhotosUI
import SwiftUI

/// 【职责说明】：售后报修与维修日志新建/编辑表单抽屉，录入报修日期、工单状态、故障描述、维修商、更换零件、处理结果、照片与自付费用（费用自动计入持有成本）。
/// 【设计模式】：表单视图 + 命令消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct WarrantyClaimEditorSheetView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let warranty: WarrantyRecordEntity
    private let editingClaim: WarrantyClaimRecordEntity?
    private let viewModel: WarrantyViewModel

    @State private var reportedAt: Date
    @State private var status: WarrantyClaimStatus
    @State private var issueDescription: String
    @State private var repairVendor: String
    @State private var replacedPartsText: String
    @State private var resolution: String
    @State private var costText: String
    @State private var serviceOrderNumber: String
    @State private var photos: [AssetPhotoReference]
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var isImportingPhotos: Bool = false
    @State private var issueError: String?
    @State private var costError: String?
    @State private var isSubmitting: Bool = false

    private let commonParts = ["控制主板", "密封圈", "水泵/电磁阀", "压缩机", "电源模块", "滤网总成"]

    /// 【业务意图】：构造售后报修记录编辑抽屉。
    /// 【边界条件】：支持新增维修日志与更新已有维修进度、更换零件和照片。
    /// 【副作用说明】：提交时通过 `WarrantyViewModel` 派发可撤销报修命令。
    public init(
        warranty: WarrantyRecordEntity,
        editingClaim: WarrantyClaimRecordEntity? = nil,
        viewModel: WarrantyViewModel
    ) {
        self.warranty = warranty
        self.editingClaim = editingClaim
        self.viewModel = viewModel

        self._reportedAt = State(initialValue: editingClaim?.reportedAt ?? viewModel.container.clock.now())
        self._status = State(initialValue: editingClaim?.status ?? .submitted)
        self._issueDescription = State(initialValue: editingClaim?.issueDescription ?? "")
        self._repairVendor = State(initialValue: editingClaim?.repairVendor ?? warranty.providerName)
        self._replacedPartsText = State(initialValue: (editingClaim?.replacedParts ?? []).joined(separator: "、"))
        self._resolution = State(initialValue: editingClaim?.resolution ?? "")
        if let minor = editingClaim?.cost?.minorUnits, minor > 0 {
            let major = Double(minor) / 100.0
            self._costText = State(initialValue: String(format: "%.2f", major))
        } else {
            self._costText = State(initialValue: "")
        }
        self._serviceOrderNumber = State(initialValue: editingClaim?.serviceOrderNumber ?? "")
        self._photos = State(initialValue: editingClaim?.photos ?? [])
    }

    /// 【业务意图】：渲染固定顶栏与含维修商、更换零件及照片凭证的报修输入表单。
    /// 【边界条件】：必填故障描述；费用支持留空或 `0` 表示保内免费维修。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: editingClaim == nil ? "CLM-NEW" : "CLM-EDIT",
                title: editingClaim == nil ? "登记报修与维修日志" : "更新维修日志进度",
                subtitle: "承保方：\(warranty.providerName)",
                primaryActionTitle: "保存日志",
                primaryAccessibilityID: "warrantyClaimEditor.submitButton",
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
                    BlueprintCard(figureCode: "CLM-01", title: "报修时间、维修商与工单状态") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            HStack {
                                Text("DATE // 报修日期")
                                    .font(typo.microStamp)
                                    .foregroundStyle(colors.hearthCopper)
                                Spacer()
                                DatePicker(
                                    "报修日期",
                                    selection: $reportedAt,
                                    in: ...viewModel.container.clock.now(),
                                    displayedComponents: .date
                                )
                                .labelsHidden()
                                .datePickerStyle(.compact)
                                .tint(colors.hearthCopper)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text("STATUS // 当前进度")
                                    .font(typo.microStamp)
                                    .foregroundStyle(colors.hearthCopper)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: spacing.xs) {
                                        ForEach(WarrantyClaimStatus.allCases) { st in
                                            BlueprintTagChip(
                                                code: st.shortCode,
                                                title: st.displayName,
                                                isSelected: status == st
                                            ) {
                                                status = st
                                            }
                                        }
                                    }
                                }
                            }

                            BlueprintTextField(
                                code: "VND",
                                title: "维修商 / 服务站名称",
                                text: $repairVendor,
                                placeholder: "例如：大金华东授权服务站 / 京东上门维修",
                                accessibilityID: "warrantyClaimEditor.vendorField"
                            )

                            BlueprintTextField(
                                code: "ORD",
                                title: "售后工单号（可选）",
                                text: $serviceOrderNumber,
                                placeholder: "例如：SRV-20261208",
                                autocapitalization: .characters
                            )
                        }
                    }

                    BlueprintCard(figureCode: "CLM-02", title: "故障描述、更换零件与处理结果") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            BlueprintTextField(
                                code: "ISSUE",
                                title: "故障现象 / 问题描述 *",
                                text: $issueDescription,
                                placeholder: "例如：制冷风速异常 / 排水阀轻微渗水",
                                errorMessage: issueError,
                                accessibilityID: "warrantyClaimEditor.issueField"
                            )

                            BlueprintTextField(
                                code: "PARTS",
                                title: "更换的零件（多个请用逗号或顿号分隔）",
                                text: $replacedPartsText,
                                placeholder: "例如：控制主板、止回阀总成",
                                accessibilityID: "warrantyClaimEditor.partsField"
                            )

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: spacing.xs) {
                                    ForEach(commonParts, id: \.self) { part in
                                        let currentParts = WarrantyValidator.parseReplacedParts(from: replacedPartsText)
                                        let isIncluded = currentParts.contains(part)
                                        BlueprintTagChip(
                                            code: "+",
                                            title: part,
                                            isSelected: isIncluded
                                        ) {
                                            togglePartChip(part)
                                        }
                                    }
                                }
                            }

                            BlueprintTextEditor(
                                code: "RES",
                                title: "处理结果 / 维修方案",
                                text: $resolution,
                                placeholder: "例如：工程师上门更换控制主板，通电复测正常"
                            )

                            BlueprintTextField(
                                code: "FEE",
                                title: "自付费用（元，免费保修可留空 · 自动计入持有成本）",
                                text: $costText,
                                placeholder: "0.00",
                                unitLabel: "CNY",
                                errorMessage: costError,
                                keyboardType: .decimalPad,
                                accessibilityID: "warrantyClaimEditor.costField"
                            )
                        }
                    }

                    BlueprintCard(figureCode: "CLM-IMG", title: "维修现场与单据照片（\(photos.count) 张）") {
                        VStack(alignment: .leading, spacing: spacing.xs) {
                            HStack(spacing: spacing.xs) {
                                PhotosPicker(selection: $pickerItems, maxSelectionCount: 4, matching: .images) {
                                    HStack(spacing: 6) {
                                        Image(systemName: HearthSymbolCatalog.Action.photo)
                                            .font(.system(size: 13, weight: .semibold))
                                        Text(isImportingPhotos ? "导入中..." : "上传现场/工单照")
                                            .font(.system(size: 12, weight: .semibold))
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
                                .onChange(of: pickerItems) { _, newItems in
                                    Task { @MainActor in
                                        await importSelectedPhotos(newItems)
                                    }
                                }

                                Button {
                                    sensory.emit(.buttonTap)
                                    Task { @MainActor in
                                        if let ref = await viewModel.generateBlueprintProofPhoto(
                                            title: "维修回执 #\(photos.count + 1)",
                                            subtitle: repairVendor.isEmpty ? warranty.providerName : repairVendor,
                                            sortOrder: photos.count
                                        ) {
                                            photos.append(ref)
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: HearthSymbolCatalog.Action.spark)
                                            .font(.system(size: 12, weight: .semibold))
                                        Text("生成工单样图")
                                            .font(.system(size: 12, weight: .semibold))
                                    }
                                    .foregroundStyle(colors.hearthCopper)
                                    .padding(.horizontal, spacing.sm)
                                    .frame(minHeight: 36)
                                    .background(colors.hearthCopperWash)
                                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                                }
                                .buttonStyle(MechanicalPressButtonStyle())
                            }

                            if !photos.isEmpty {
                                let photoItems = Array(photos.enumerated())
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: spacing.xs) {
                                        ForEach(photoItems, id: \.element.id) { _, photo in
                                            ZStack(alignment: .topTrailing) {
                                                WarrantyProofPhotoPlateView(
                                                    photo: photo,
                                                    viewModel: viewModel,
                                                    width: 96,
                                                    height: 68
                                                )
                                                Button {
                                                    sensory.emit(.buttonTap)
                                                    photos.removeAll { $0.id == photo.id }
                                                } label: {
                                                    Image(systemName: "xmark.circle.fill")
                                                        .font(.system(size: 16))
                                                        .foregroundStyle(colors.redPencilAlert)
                                                        .background(Circle().fill(colors.draftingCanvas))
                                                }
                                                .offset(x: 4, y: -4)
                                            }
                                        }
                                    }
                                    .padding(.top, 4)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.sm)
                .padding(.bottom, spacing.xl)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func togglePartChip(_ part: String) {
        var parts = WarrantyValidator.parseReplacedParts(from: replacedPartsText)
        if let idx = parts.firstIndex(of: part) {
            parts.remove(at: idx)
        } else {
            parts.append(part)
        }
        replacedPartsText = parts.joined(separator: "、")
    }

    private func importSelectedPhotos(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        isImportingPhotos = true
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let ref = try? await viewModel.storeProofPhoto(
                   data: data,
                   caption: "维修照 #\(photos.count + 1)",
                   sortOrder: photos.count
               ) {
                photos.append(ref)
            }
        }
        pickerItems.removeAll()
        isImportingPhotos = false
    }

    private func submit() {
        issueError = nil
        costError = nil

        let trimmedIssue = issueDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedIssue.isEmpty {
            issueError = "请填写报修故障描述"
            sensory.emit(.warning)
            return
        }

        let parsedCost: MonetaryAmount?
        do {
            parsedCost = try WarrantyValidator.parseCostAmount(from: costText)
        } catch {
            costError = error.localizedDescription
            sensory.emit(.warning)
            return
        }

        let now = viewModel.container.clock.now()
        let parsedParts = WarrantyValidator.parseReplacedParts(from: replacedPartsText)
        let claim = WarrantyClaimRecordEntity(
            id: editingClaim?.id ?? viewModel.container.idGenerator.nextID(),
            warrantyID: warranty.id,
            reportedAt: reportedAt,
            issueDescription: trimmedIssue,
            resolution: resolution,
            cost: parsedCost,
            status: status,
            serviceOrderNumber: serviceOrderNumber,
            createdAt: editingClaim?.createdAt ?? now,
            updatedAt: now,
            repairVendor: repairVendor,
            replacedParts: parsedParts,
            photos: photos
        )

        isSubmitting = true
        Task { @MainActor in
            let success: Bool
            if editingClaim != nil {
                success = await viewModel.updateClaim(in: warranty, claim: claim)
            } else {
                success = await viewModel.addClaim(to: warranty, claim: claim)
            }
            isSubmitting = false
            if success {
                dismiss()
            }
        }
    }
}
