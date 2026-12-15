import PhotosUI
import SwiftUI

/// 【职责说明】：同订单多件物品批量登记保修流，共享订单号、购买渠道、凭证日期与发票截图，并调用规则引擎自动为每件商品推算保修期与截止日。
/// 【设计模式】：批处理向导表单 (Batch Wizard View) + 命令消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct WarrantyBatchRegisterSheetView: View {
    private struct DraftLine: Identifiable {
        let asset: AssetEntity
        var isSelected: Bool
        var providerName: String
        var durationMonths: Int
        var extendedMonths: Int
        var ruleCode: String
        var supportContact: String
        var coverageSummary: String

        var id: UUID { asset.id }
    }

    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let viewModel: WarrantyViewModel

    @State private var orderNumber: String = ""
    @State private var purchaseChannel: String = ""
    @State private var receiptDate: Date
    @State private var reminderLeadDays: Int = 30
    @State private var sharedProofPhotos: [AssetPhotoReference] = []
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var draftLines: [DraftLine] = []
    @State private var isSubmitting: Bool = false

    /// 【业务意图】：构造同订单批量建立保修向导表单。
    /// 【边界条件】：默认自动勾选当前尚未建保修单的在役资产；若全屋均有保修则开放全部资产多选。
    /// 【副作用说明】：提交时通过 `BatchCreateWarrantiesCommand` 原子创建整批保修单。
    public init(viewModel: WarrantyViewModel) {
        self.viewModel = viewModel
        let now = viewModel.container.clock.now()
        self._receiptDate = State(initialValue: now)

        self._draftLines = State(initialValue: Self.buildDraftLines(for: viewModel))
    }

    private static func buildDraftLines(for viewModel: WarrantyViewModel) -> [DraftLine] {
        let coveredIDs = Set(viewModel.warranties.map(\.assetID))
        let activeAssets = viewModel.assets.filter { !$0.isArchived && $0.lifecycleState != .retired }
        let uninsuredIDs = Set(activeAssets.filter { !coveredIDs.contains($0.id) }.map(\.id))

        return activeAssets.map { asset in
            let draft = viewModel.makeDraft(forAsset: asset)
            let preselect = uninsuredIDs.isEmpty ? false : uninsuredIDs.contains(asset.id)
            return DraftLine(
                asset: asset,
                isSelected: preselect,
                providerName: draft.providerName.isEmpty ? "品牌官方售后" : draft.providerName,
                durationMonths: draft.durationMonths,
                extendedMonths: draft.extendedMonths,
                ruleCode: draft.appliedRuleCode,
                supportContact: draft.supportContact,
                coverageSummary: draft.coverageScopeAndTerms
            )
        }
    }

    /// 【业务意图】：渲染固定顶栏、订单共性凭证区与多选资产保修推算矩阵。
    /// 【边界条件】：无任何在役资产时展示引导空态。
    /// 【副作用说明】：无直接写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let selectedCount = draftLines.filter(\.isSelected).count

        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: "BATCH-WRT",
                title: "同订单批量建立保修",
                subtitle: "已选 \(selectedCount) 件物品 · 按规则引擎自动推算各自质保期",
                primaryActionTitle: "批量登记(\(selectedCount))",
                primaryAccessibilityID: "warrantyBatch.submitButton",
                isPrimaryDisabled: isSubmitting || selectedCount == 0,
                onDismiss: { dismiss() },
                onPrimaryAction: { submitBatch() }
            )
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.md)
            .padding(.bottom, spacing.xs)

            Rectangle()
                .fill(colors.hairlineBorder)
                .frame(height: spacing.hairlineWidth)

            if draftLines.isEmpty {
                Spacer()
                BlueprintEmptyStateView(
                    figureCode: "BATCH-0",
                    systemImage: "shippingbox",
                    title: "暂无可批量建保的在役物品",
                    message: "请先在「02 资产」页签录入家庭物品档案，再从订单批量生成保修单。",
                    primaryActionTitle: "关闭",
                    primaryActionCode: "CLOSE",
                    primaryActionSymbol: HearthSymbolCatalog.Action.close
                ) {
                    dismiss()
                }
                .padding(.horizontal, spacing.md)
                Spacer()
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: spacing.md) {
                        BlueprintCard(figureCode: "ORD-01", title: "同一订单共性信息与凭证") {
                            VStack(alignment: .leading, spacing: spacing.sm) {
                                BlueprintTextField(
                                    code: "ORD",
                                    title: "共享订单号 / 发票号",
                                    text: $orderNumber,
                                    placeholder: "例如：JD-20261208-8812",
                                    autocapitalization: .characters,
                                    accessibilityID: "warrantyBatch.orderField"
                                )

                                let existingOrders = Array(Set(viewModel.assets.map(\.orderNumber).filter { !$0.isEmpty })).sorted()
                                if !existingOrders.isEmpty {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: spacing.xs) {
                                            ForEach(existingOrders, id: \.self) { ord in
                                                BlueprintTagChip(
                                                    code: "同单",
                                                    title: ord,
                                                    isSelected: orderNumber == ord
                                                ) {
                                                    applyOrderGrouping(ord)
                                                }
                                            }
                                        }
                                    }
                                }

                                BlueprintTextField(
                                    code: "CHN",
                                    title: "购买渠道（留空则沿用各物品自有渠道）",
                                    text: $purchaseChannel,
                                    placeholder: "例如：京东自营家电馆"
                                )

                                HStack {
                                    Text("RCPT // 统一凭证/签收日期")
                                        .font(typo.microStamp)
                                        .foregroundStyle(colors.hearthCopper)
                                    Spacer()
                                    DatePicker(
                                        "统一凭证日期",
                                        selection: $receiptDate,
                                        displayedComponents: .date
                                    )
                                    .labelsHidden()
                                    .datePickerStyle(.compact)
                                    .tint(colors.hearthCopper)
                                }

                                BlueprintStepperField(
                                    code: "LEAD",
                                    title: "统一临期预警提前天数",
                                    value: $reminderLeadDays,
                                    in: 0...WarrantyValidator.maxReminderLeadDays,
                                    step: 5,
                                    unitLabel: "天"
                                )

                                HStack(spacing: spacing.xs) {
                                    PhotosPicker(selection: $pickerItems, maxSelectionCount: 2, matching: .images) {
                                        HStack(spacing: 6) {
                                            Image(systemName: HearthSymbolCatalog.Action.photo)
                                                .font(.system(size: 13, weight: .semibold))
                                            Text("附加共享发票/订单截图")
                                                .font(.system(size: 12, weight: .semibold))
                                        }
                                        .foregroundStyle(colors.blueprintInk)
                                        .padding(.horizontal, spacing.sm)
                                        .frame(minHeight: 34)
                                        .background(colors.vellumSurface)
                                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                                        )
                                    }
                                    .onChange(of: pickerItems) { _, items in
                                        Task { @MainActor in
                                            await importSharedProofs(items)
                                        }
                                    }

                                    Button {
                                        sensory.emit(.buttonTap)
                                        Task { @MainActor in
                                            if let ref = await viewModel.generateBlueprintProofPhoto(
                                                title: orderNumber.isEmpty ? "合并订单凭证" : "订单 \(orderNumber)",
                                                subtitle: "批量建保凭证",
                                                sortOrder: sharedProofPhotos.count
                                            ) {
                                                sharedProofPhotos.append(ref)
                                            }
                                        }
                                    } label: {
                                        Text("生成订单样图")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(colors.hearthCopper)
                                            .padding(.horizontal, spacing.sm)
                                            .frame(minHeight: 34)
                                            .background(colors.hearthCopperWash)
                                            .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                                    }
                                    .buttonStyle(MechanicalPressButtonStyle())
                                }
                            }
                        }

                        BlueprintCard(
                            figureCode: "ITEMS",
                            title: "选择同订单商品并核对保修期",
                            badgeText: "\(selectedCount)/\(draftLines.count)",
                            badgeTone: .copper
                        ) {
                            VStack(alignment: .leading, spacing: spacing.sm) {
                                HStack(spacing: spacing.xs) {
                                    BlueprintTagChip(code: "ALL", title: "全选全部", isSelected: selectedCount == draftLines.count) {
                                        setAllSelection(true)
                                    }
                                    BlueprintTagChip(code: "UNINS", title: "仅选无保修", isSelected: false) {
                                        selectUninsuredOnly()
                                    }
                                    BlueprintTagChip(code: "NONE", title: "清空", isSelected: selectedCount == 0) {
                                        setAllSelection(false)
                                    }
                                }

                                ForEach($draftLines) { $line in
                                    batchAssetRow(line: $line, colors: colors, typo: typo, spacing: spacing)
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
        .task {
            if draftLines.isEmpty {
                await viewModel.reload(showToast: false)
                draftLines = Self.buildDraftLines(for: viewModel)
            }
        }
    }

    private func batchAssetRow(
        line: Binding<DraftLine>,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let item = line.wrappedValue
        let expDate = WarrantyExpirationCalculator.calculateExpirationDate(
            from: receiptDate,
            totalMonths: item.durationMonths + item.extendedMonths
        )

        return VStack(alignment: .leading, spacing: spacing.xs) {
            Button {
                sensory.emit(.buttonTap)
                line.isSelected.wrappedValue.toggle()
            } label: {
                HStack(spacing: spacing.xs) {
                    Image(systemName: item.isSelected ? "checkmark.square.fill" : "square")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(item.isSelected ? colors.hearthCopper : colors.mutedInk)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.asset.name)
                            .font(typo.bodyStrong)
                            .foregroundStyle(colors.blueprintInk)
                        Text("\(HearthSymbolCatalog.label(for: item.asset.category)) · \(item.ruleCode)")
                            .font(typo.microStamp)
                            .foregroundStyle(colors.mutedInk)
                    }

                    Spacer()

                    TechnicalBadge(
                        item.durationMonths + item.extendedMonths > 0
                            ? "\(item.durationMonths + item.extendedMonths)M · \(HouseholdSnapshotProjector.formatShortDate(expDate))"
                            : "无保修",
                        tone: item.isSelected ? .patina : .neutral
                    )
                }
            }
            .buttonStyle(.plain)

            if item.isSelected {
                VStack(alignment: .leading, spacing: 6) {
                    BlueprintTextField(
                        code: "ORG",
                        title: "承保方",
                        text: line.providerName,
                        placeholder: "官方售后名称"
                    )
                    BlueprintStepperField(
                        code: "DUR",
                        title: "基础保修月数",
                        value: line.durationMonths,
                        in: 0...WarrantyValidator.maxDurationMonths,
                        step: 6,
                        unitLabel: "月"
                    )
                }
                .padding(.leading, 26)
                .padding(.top, 2)
            }

            Rectangle()
                .fill(colors.hairlineBorder.opacity(0.6))
                .frame(height: spacing.hairlineWidth)
        }
    }

    private func applyOrderGrouping(_ ord: String) {
        sensory.emit(.buttonTap)
        orderNumber = ord
        for index in draftLines.indices {
            draftLines[index].isSelected = (draftLines[index].asset.orderNumber == ord)
        }
    }

    private func setAllSelection(_ selected: Bool) {
        sensory.emit(.buttonTap)
        for index in draftLines.indices {
            draftLines[index].isSelected = selected
        }
    }

    private func selectUninsuredOnly() {
        sensory.emit(.buttonTap)
        let coveredIDs = Set(viewModel.warranties.map(\.assetID))
        for index in draftLines.indices {
            draftLines[index].isSelected = !coveredIDs.contains(draftLines[index].asset.id)
        }
    }

    private func importSharedProofs(_ items: [PhotosPickerItem]) async {
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let ref = try? await viewModel.storeProofPhoto(
                   data: data,
                   caption: orderNumber.isEmpty ? "订单凭证" : "订单 \(orderNumber)",
                   sortOrder: sharedProofPhotos.count
               ) {
                sharedProofPhotos.append(ref)
            }
        }
        pickerItems.removeAll()
    }

    private func submitBatch() {
        let selected = draftLines.filter(\.isSelected)
        guard !selected.isEmpty else { return }

        let now = viewModel.container.clock.now()
        let cleanedOrder = orderNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedChannel = purchaseChannel.trimmingCharacters(in: .whitespacesAndNewlines)

        let entities: [WarrantyRecordEntity] = selected.map { line in
            let provider = line.providerName.trimmingCharacters(in: .whitespacesAndNewlines)
            return WarrantyRecordEntity(
                id: viewModel.container.idGenerator.nextID(),
                assetID: line.asset.id,
                providerName: provider.isEmpty ? "品牌官方售后" : provider,
                policyNumber: cleanedOrder.isEmpty ? "" : "\(cleanedOrder)-\(String(line.asset.name.prefix(4)))",
                coverageType: line.extendedMonths > 0 ? .extendedPlan : .manufacturerStandard,
                startDate: line.asset.purchaseDate ?? receiptDate,
                durationMonths: line.durationMonths,
                supportContact: line.supportContact,
                serviceClaimNotes: cleanedOrder.isEmpty ? "批量登记保修" : "来源订单：\(cleanedOrder)",
                createdAt: now,
                updatedAt: now,
                coverageScopeAndTerms: line.coverageSummary,
                purchaseChannel: cleanedChannel.isEmpty ? line.asset.purchaseChannel : cleanedChannel,
                serialNumber: line.asset.serialNumber,
                extendedMonths: line.extendedMonths,
                reminderLeadDays: reminderLeadDays,
                isReminderEnabled: line.durationMonths + line.extendedMonths > 0,
                coverageState: .active,
                claims: [],
                receiptDate: receiptDate,
                appliedRuleCode: line.ruleCode,
                isCustomDurationOverride: false,
                orderNumber: cleanedOrder,
                linkedDocumentIDs: [],
                proofPhotos: sharedProofPhotos
            )
        }

        isSubmitting = true
        Task { @MainActor in
            let ok = await viewModel.batchCreateWarranties(entities, orderNumber: cleanedOrder)
            isSubmitting = false
            if ok {
                dismiss()
            }
        }
    }
}
