import PhotosUI
import SwiftUI

/// 【职责说明】：保修档案新建与编辑蓝图抽屉表单，集成品类/品牌规则引擎自动推算、发票凭证日期锚定、自定义覆盖、凭证照片上传与实时到期预览。
/// 【设计模式】：表单视图 + 命令消费端 + 规则引擎消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct WarrantyEditorSheetView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let viewModel: WarrantyViewModel
    private let editingWarranty: WarrantyRecordEntity?
    private let preselectedAsset: AssetEntity?
    private let onSaved: ((WarrantyRecordEntity) -> Void)?

    @State private var selectedAssetID: UUID?
    @State private var providerName: String = ""
    @State private var policyNumber: String = ""
    @State private var orderNumber: String = ""
    @State private var coverageType: WarrantyCoverageType = .manufacturerStandard
    @State private var startDate: Date
    @State private var hasReceiptDate: Bool
    @State private var receiptDate: Date
    @State private var durationMonths: Int = 12
    @State private var extendedMonths: Int = 0
    @State private var appliedRuleCode: String = ""
    @State private var isCustomDurationOverride: Bool = false
    @State private var purchaseChannel: String = ""
    @State private var serialNumber: String = ""
    @State private var supportContact: String = ""
    @State private var coverageScopeAndTerms: String = ""
    @State private var serviceClaimNotes: String = ""
    @State private var isReminderEnabled: Bool = true
    @State private var reminderLeadDays: Int = 30
    @State private var proofPhotos: [AssetPhotoReference] = []
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var isImportingPhotos: Bool = false
    @State private var providerError: String?
    @State private var isSubmitting: Bool = false

    private let durationPresets = [0, 6, 12, 24, 36, 60, 72]

    /// 【业务意图】：构造保修单录入或编辑模态表单。
    /// 【边界条件】：编辑态锁定原主键，新建态若传入 `preselectedAsset` 则自动应用规则引擎推算保修期与起保日。
    /// 【副作用说明】：提交时通过 `WarrantyViewModel` 派发可撤销命令。
    public init(
        viewModel: WarrantyViewModel,
        editingWarranty: WarrantyRecordEntity? = nil,
        preselectedAsset: AssetEntity? = nil,
        onSaved: ((WarrantyRecordEntity) -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.editingWarranty = editingWarranty
        self.preselectedAsset = preselectedAsset
        self.onSaved = onSaved

        let initialAsset = preselectedAsset ?? editingWarranty.flatMap { w in
            viewModel.assets.first(where: { $0.id == w.assetID })
        } ?? viewModel.assets.first

        if let editing = editingWarranty {
            self._selectedAssetID = State(initialValue: editing.assetID)
            self._providerName = State(initialValue: editing.providerName)
            self._policyNumber = State(initialValue: editing.policyNumber)
            self._orderNumber = State(initialValue: editing.orderNumber)
            self._coverageType = State(initialValue: editing.coverageType)
            self._startDate = State(initialValue: editing.startDate)
            self._hasReceiptDate = State(initialValue: editing.receiptDate != nil)
            self._receiptDate = State(initialValue: editing.receiptDate ?? editing.startDate)
            self._durationMonths = State(initialValue: editing.durationMonths)
            self._extendedMonths = State(initialValue: editing.extendedMonths)
            self._appliedRuleCode = State(initialValue: editing.appliedRuleCode)
            self._isCustomDurationOverride = State(initialValue: editing.isCustomDurationOverride)
            self._purchaseChannel = State(initialValue: editing.purchaseChannel)
            self._serialNumber = State(initialValue: editing.serialNumber)
            self._supportContact = State(initialValue: editing.supportContact)
            self._coverageScopeAndTerms = State(initialValue: editing.coverageScopeAndTerms)
            self._serviceClaimNotes = State(initialValue: editing.serviceClaimNotes)
            self._isReminderEnabled = State(initialValue: editing.isReminderEnabled)
            self._reminderLeadDays = State(initialValue: editing.reminderLeadDays)
            self._proofPhotos = State(initialValue: editing.orderedProofPhotos)
        } else {
            let draft = viewModel.makeDraft(forAsset: initialAsset)
            self._selectedAssetID = State(initialValue: initialAsset?.id)
            self._providerName = State(initialValue: draft.providerName)
            self._policyNumber = State(initialValue: "")
            self._orderNumber = State(initialValue: draft.orderNumber)
            self._coverageType = State(initialValue: draft.coverageType)
            self._startDate = State(initialValue: draft.startDate)
            self._hasReceiptDate = State(initialValue: draft.receiptDate != nil)
            self._receiptDate = State(initialValue: draft.receiptDate ?? draft.startDate)
            self._durationMonths = State(initialValue: draft.durationMonths)
            self._extendedMonths = State(initialValue: draft.extendedMonths)
            self._appliedRuleCode = State(initialValue: draft.appliedRuleCode)
            self._isCustomDurationOverride = State(initialValue: false)
            self._purchaseChannel = State(initialValue: draft.purchaseChannel)
            self._serialNumber = State(initialValue: draft.serialNumber)
            self._supportContact = State(initialValue: draft.supportContact)
            self._coverageScopeAndTerms = State(initialValue: draft.coverageScopeAndTerms)
            self._serviceClaimNotes = State(initialValue: "")
            self._isReminderEnabled = State(initialValue: true)
            self._reminderLeadDays = State(initialValue: 30)
            self._proofPhotos = State(initialValue: [])
        }
    }

    /// 【业务意图】：渲染置顶模态操作栏与保修规则推算、凭证日期锚定、凭证图片上传及预警设置表单。
    /// 【边界条件】：顶栏固定在滚动区外防止长表单遮挡保存按钮。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let previewEval = currentPreviewEvaluation()
        let previewDisp = HearthSymbolCatalog.display(for: previewEval.coverageState)
        let resolvedRule = viewModel.resolveRule(
            forAsset: currentSelectedAsset(),
            receiptDate: hasReceiptDate ? receiptDate : startDate
        )

        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: editingWarranty == nil ? "WRT-NEW" : "WRT-EDIT",
                title: editingWarranty == nil ? "登记设备保修单" : "编辑保修档案",
                subtitle: "依据品类/品牌规则与购入凭证日期自动推算保修截止日",
                primaryActionTitle: editingWarranty == nil ? "保存登记" : "保存修改",
                primaryAccessibilityID: "warrantyEditor.submitButton",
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
                    // 实时推算结果预览卡
                    BlueprintCard(
                        figureCode: "CALC",
                        title: "保修期推算预览",
                        badgeText: previewDisp.label,
                        badgeTone: badgeTone(for: previewEval.coverageState)
                    ) {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            HStack(spacing: spacing.sm) {
                                MetricReadout(
                                    code: "EXP",
                                    label: "预计保修截止日",
                                    value: previewEval.coverageState == .noWarranty
                                        ? "无原厂保修"
                                        : HouseholdSnapshotProjector.formatShortDate(previewEval.expirationDate),
                                    accentCopper: previewEval.coverageState == .expiringSoon
                                )
                                MetricReadout(
                                    code: "REM",
                                    label: previewEval.coverageState == .noWarranty
                                        ? "保障模式"
                                        : (previewEval.remainingDays >= 0 ? "距离到期" : "已过期"),
                                    value: previewEval.coverageState == .noWarranty ? "0 月" : "\(abs(previewEval.remainingDays)) 天",
                                    tone: previewEval.coverageState == .expired ? .alert : (previewEval.coverageState == .expiringSoon ? .brass : .patina)
                                )
                            }

                            BlueprintBanner(
                                code: resolvedRule.matchedRule.code,
                                title: resolvedRule.isBrandMatched
                                    ? "命中品牌规则（\(resolvedRule.matchedRule.brandPattern)）· 建议 \(resolvedRule.matchedRule.statutoryMonths) 月"
                                    : "命中品类法定三包规则 · 建议 \(resolvedRule.matchedRule.statutoryMonths) 月",
                                message: resolvedRule.matchedRule.coverageSummary,
                                tone: .copper,
                                actionTitle: isCustomDurationOverride ? "恢复规则推荐" : nil,
                                onAction: isCustomDurationOverride ? {
                                    applyRuleRecommendation(resolvedRule)
                                } : nil
                            )
                        }
                    }

                    // 关联资产选择（新增支持切换资产自动预填）
                    if !viewModel.assets.isEmpty {
                        BlueprintCard(figureCode: "LINK", title: "关联家庭资产", badgeText: "ASSET", badgeTone: .neutral) {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: spacing.xs) {
                                    ForEach(viewModel.assets) { asset in
                                        BlueprintTagChip(
                                            code: "EQP",
                                            title: asset.name,
                                            isSelected: selectedAssetID == asset.id
                                        ) {
                                            selectedAssetID = asset.id
                                            if editingWarranty == nil {
                                                applyDefaults(from: asset)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    BlueprintCard(figureCode: "BASE", title: "承保主体与保障类型") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            BlueprintTextField(
                                code: "ORG",
                                title: "承保方 / 官方售后 *",
                                text: $providerName,
                                placeholder: "例如：大金空调官方售后 / 京东延保",
                                errorMessage: providerError,
                                accessibilityID: "warrantyEditor.providerField"
                            )

                            VStack(alignment: .leading, spacing: 6) {
                                Text("TYPE // 保障类型")
                                    .font(typo.microStamp)
                                    .foregroundStyle(colors.hearthCopper)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: spacing.xs) {
                                        ForEach(WarrantyCoverageType.allCases, id: \.rawValue) { kind in
                                            BlueprintTagChip(
                                                title: HearthSymbolCatalog.label(for: kind),
                                                systemImage: HearthSymbolCatalog.symbol(for: kind),
                                                isSelected: coverageType == kind
                                            ) {
                                                coverageType = kind
                                            }
                                        }
                                    }
                                }
                            }

                            BlueprintTextField(
                                code: "POL",
                                title: "保单号 / 电子质保卡号",
                                text: $policyNumber,
                                placeholder: "例如：DK-WRT-202601",
                                autocapitalization: .characters
                            )

                            BlueprintTextField(
                                code: "TEL",
                                title: "售后客服热线 / 服务入口",
                                text: $supportContact,
                                placeholder: "例如：400-820-1081",
                                keyboardType: .phonePad
                            )
                        }
                    }

                    BlueprintCard(figureCode: "TERM", title: "起保/凭证日期与规则覆盖") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("START // 购入基准日")
                                        .font(typo.microStamp)
                                        .foregroundStyle(colors.hearthCopper)
                                    Text("默认同步资产购入日期")
                                        .font(typo.captionText)
                                        .foregroundStyle(colors.mutedInk)
                                }
                                Spacer()
                                DatePicker(
                                    "起保日期",
                                    selection: $startDate,
                                    displayedComponents: .date
                                )
                                .labelsHidden()
                                .datePickerStyle(.compact)
                                .tint(colors.hearthCopper)
                            }

                            BlueprintToggleSwitch(
                                code: "RCPT",
                                title: "以发票/订单凭证日期起算保修",
                                subtitle: hasReceiptDate ? "优先使用下方凭证日期作为保修起算锚点" : "当前直接按购入日期起算",
                                isOn: $hasReceiptDate
                            )

                            if hasReceiptDate {
                                HStack {
                                    Text("RECEIPT // 发票或签收凭证日")
                                        .font(typo.microStamp)
                                        .foregroundStyle(colors.patinaGreen)
                                    Spacer()
                                    DatePicker(
                                        "凭证日期",
                                        selection: $receiptDate,
                                        displayedComponents: .date
                                    )
                                    .labelsHidden()
                                    .datePickerStyle(.compact)
                                    .tint(colors.patinaGreen)
                                }
                            }

                            HStack(spacing: spacing.xs) {
                                if let selectedAsset = currentSelectedAsset(), let purchaseDate = selectedAsset.purchaseDate {
                                    quickStartChip(title: "同购入日") {
                                        startDate = purchaseDate
                                        receiptDate = purchaseDate
                                    }
                                }
                                quickStartChip(title: "今天") {
                                    let now = viewModel.container.clock.now()
                                    startDate = now
                                    receiptDate = now
                                }
                                quickStartChip(title: "1年前") {
                                    let oneYearAgo = Calendar(identifier: .gregorian).date(
                                        byAdding: .month,
                                        value: -12,
                                        to: viewModel.container.clock.now()
                                    ) ?? startDate
                                    startDate = oneYearAgo
                                    receiptDate = oneYearAgo
                                }
                            }

                            BlueprintStepperField(
                                code: "DUR",
                                title: isCustomDurationOverride ? "基础保障月数（已自定义覆盖）" : "基础保障月数（0 表示无保修）",
                                value: Binding(
                                    get: { durationMonths },
                                    set: { newValue in
                                        durationMonths = newValue
                                        isCustomDurationOverride = (newValue != resolvedRule.matchedRule.statutoryMonths)
                                    }
                                ),
                                in: 0...WarrantyValidator.maxDurationMonths,
                                step: 6,
                                unitLabel: "月"
                            )

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: spacing.xs) {
                                    ForEach(durationPresets, id: \.self) { m in
                                        BlueprintTagChip(
                                            code: "\(m)M",
                                            title: m == 0 ? "无保修" : (m >= 12 && m % 12 == 0 ? "\(m / 12) 年" : "\(m) 个月"),
                                            isSelected: durationMonths == m
                                        ) {
                                            durationMonths = m
                                            isCustomDurationOverride = (m != resolvedRule.matchedRule.statutoryMonths)
                                        }
                                    }
                                }
                            }

                            BlueprintStepperField(
                                code: "EXT",
                                title: "延保追加月数",
                                value: $extendedMonths,
                                in: 0...240,
                                step: 6,
                                unitLabel: "月"
                            )
                        }
                    }

                    BlueprintCard(figureCode: "TRACE", title: "订单渠道、序列号与发票/订单凭证") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            BlueprintTextField(
                                code: "ORD",
                                title: "购买订单号（支持同单批量追溯）",
                                text: $orderNumber,
                                placeholder: "例如：JD-20261208001",
                                autocapitalization: .characters
                            )

                            BlueprintTextField(
                                code: "CHN",
                                title: "购买渠道 / 卖家",
                                text: $purchaseChannel,
                                placeholder: "例如：京东自营 / 天猫官方旗舰店"
                            )

                            BlueprintTextField(
                                code: "S/N",
                                title: "出厂序列号",
                                text: $serialNumber,
                                placeholder: "自动同步资产序列号或手工核对",
                                autocapitalization: .characters
                            )

                            // 凭证照片（发票 / 订单截图）
                            VStack(alignment: .leading, spacing: spacing.xs) {
                                Text("PROOF // 发票与订单截图凭证（\(proofPhotos.count) 张）")
                                    .font(typo.microStamp)
                                    .foregroundStyle(colors.hearthCopper)

                                HStack(spacing: spacing.xs) {
                                    PhotosPicker(selection: $pickerItems, maxSelectionCount: 4, matching: .images) {
                                        HStack(spacing: 6) {
                                            Image(systemName: HearthSymbolCatalog.Action.photo)
                                                .font(.system(size: 13, weight: .semibold))
                                            Text(isImportingPhotos ? "导入中..." : "相册选发票/截图")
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
                                            await importSelectedProofPhotos(newItems)
                                        }
                                    }

                                    Button {
                                        sensory.emit(.buttonTap)
                                        Task { @MainActor in
                                            let title = orderNumber.isEmpty ? "保修凭证样本" : "订单 \(orderNumber)"
                                            if let ref = await viewModel.generateBlueprintProofPhoto(
                                                title: title,
                                                subtitle: providerName.isEmpty ? "官方质保电子卡" : providerName,
                                                sortOrder: proofPhotos.count
                                            ) {
                                                proofPhotos.append(ref)
                                            }
                                        }
                                    } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: HearthSymbolCatalog.Action.spark)
                                                .font(.system(size: 12, weight: .semibold))
                                            Text("生成凭证样图")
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

                                if !proofPhotos.isEmpty {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: spacing.xs) {
                                            ForEach(proofPhotos) { photo in
                                                ZStack(alignment: .topTrailing) {
                                                    WarrantyProofPhotoPlateView(
                                                        photo: photo,
                                                        viewModel: viewModel,
                                                        width: 100,
                                                        height: 72
                                                    )
                                                    Button {
                                                        sensory.emit(.buttonTap)
                                                        proofPhotos.removeAll { $0.id == photo.id }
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

                            BlueprintTextEditor(
                                code: "SCOPE",
                                title: "保障范围与免责条款",
                                text: $coverageScopeAndTerms,
                                placeholder: "例如：整机包修三年（含主板与压缩机），滤芯耗材及人为损坏不在保修范围"
                            )

                            BlueprintTextEditor(
                                code: "NOTE",
                                title: "补充备忘",
                                text: $serviceClaimNotes,
                                placeholder: "发票存放位置、电子保卡激活账号等线索"
                            )
                        }
                    }

                    BlueprintCard(figureCode: "ALERT", title: "临期预警通知设置") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            BlueprintToggleSwitch(
                                code: "NTF",
                                title: "开启保修临期本地预警",
                                subtitle: "在过保前按设定提前窗口推送提醒，直达本保修详情",
                                isOn: $isReminderEnabled
                            )

                            if isReminderEnabled {
                                BlueprintStepperField(
                                    code: "LEAD",
                                    title: "提前预警天数",
                                    value: $reminderLeadDays,
                                    in: 0...WarrantyValidator.maxReminderLeadDays,
                                    step: 5,
                                    unitLabel: "天"
                                )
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

    private func currentSelectedAsset() -> AssetEntity? {
        guard let selectedAssetID else { return nil }
        return viewModel.assets.first(where: { $0.id == selectedAssetID })
    }

    private func applyDefaults(from asset: AssetEntity) {
        let draft = viewModel.makeDraft(forAsset: asset)
        startDate = draft.startDate
        hasReceiptDate = draft.receiptDate != nil
        receiptDate = draft.receiptDate ?? draft.startDate
        durationMonths = draft.durationMonths
        extendedMonths = draft.extendedMonths
        appliedRuleCode = draft.appliedRuleCode
        isCustomDurationOverride = false
        if purchaseChannel.isEmpty { purchaseChannel = draft.purchaseChannel }
        if orderNumber.isEmpty { orderNumber = draft.orderNumber }
        if serialNumber.isEmpty { serialNumber = draft.serialNumber }
        if providerName.isEmpty { providerName = draft.providerName }
        if supportContact.isEmpty { supportContact = draft.supportContact }
        if coverageScopeAndTerms.isEmpty { coverageScopeAndTerms = draft.coverageScopeAndTerms }
    }

    private func applyRuleRecommendation(_ resolution: WarrantyRuleResolution) {
        sensory.emit(.buttonTap)
        durationMonths = resolution.matchedRule.statutoryMonths
        extendedMonths = resolution.matchedRule.defaultExtendedMonths
        appliedRuleCode = resolution.matchedRule.code
        isCustomDurationOverride = false
        if providerName.isEmpty && !resolution.matchedRule.defaultProviderName.isEmpty {
            providerName = resolution.matchedRule.defaultProviderName
        }
        if supportContact.isEmpty && !resolution.matchedRule.defaultSupportContact.isEmpty {
            supportContact = resolution.matchedRule.defaultSupportContact
        }
    }

    private func importSelectedProofPhotos(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        isImportingPhotos = true
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let ref = try? await viewModel.storeProofPhoto(
                   data: data,
                   caption: "保修凭证 #\(proofPhotos.count + 1)",
                   sortOrder: proofPhotos.count
               ) {
                proofPhotos.append(ref)
            }
        }
        pickerItems.removeAll()
        isImportingPhotos = false
    }

    private func currentPreviewEvaluation() -> WarrantyEvaluationResult {
        let now = viewModel.container.clock.now()
        let draft = WarrantyRecordEntity(
            id: editingWarranty?.id ?? UUID(),
            assetID: selectedAssetID ?? UUID(),
            providerName: providerName,
            policyNumber: policyNumber,
            coverageType: coverageType,
            startDate: startDate,
            durationMonths: durationMonths,
            supportContact: supportContact,
            serviceClaimNotes: serviceClaimNotes,
            createdAt: editingWarranty?.createdAt ?? now,
            updatedAt: now,
            coverageScopeAndTerms: coverageScopeAndTerms,
            purchaseChannel: purchaseChannel,
            serialNumber: serialNumber,
            extendedMonths: extendedMonths,
            reminderLeadDays: reminderLeadDays,
            isReminderEnabled: isReminderEnabled,
            claims: editingWarranty?.claims ?? [],
            receiptDate: hasReceiptDate ? receiptDate : nil,
            appliedRuleCode: appliedRuleCode,
            isCustomDurationOverride: isCustomDurationOverride,
            orderNumber: orderNumber,
            linkedDocumentIDs: editingWarranty?.linkedDocumentIDs ?? [],
            proofPhotos: proofPhotos
        )
        return viewModel.previewEvaluation(for: draft)
    }

    private func submit() {
        providerError = nil
        let trimmedProvider = providerName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedProvider.isEmpty {
            providerError = "请填写承保方或官方售后名称"
            sensory.emit(.warning)
            return
        }

        let targetAssetID = selectedAssetID ?? preselectedAsset?.id ?? editingWarranty?.assetID ?? UUID()
        let now = viewModel.container.clock.now()
        let resolvedRule = viewModel.resolveRule(forAsset: currentSelectedAsset(), receiptDate: hasReceiptDate ? receiptDate : startDate)
        let ruleCodeToSave = appliedRuleCode.isEmpty ? resolvedRule.matchedRule.code : appliedRuleCode

        let targetEntity = WarrantyRecordEntity(
            id: editingWarranty?.id ?? viewModel.container.idGenerator.nextID(),
            assetID: targetAssetID,
            providerName: trimmedProvider,
            policyNumber: policyNumber,
            coverageType: coverageType,
            startDate: startDate,
            durationMonths: durationMonths,
            supportContact: supportContact,
            serviceClaimNotes: serviceClaimNotes,
            createdAt: editingWarranty?.createdAt ?? now,
            updatedAt: now,
            coverageScopeAndTerms: coverageScopeAndTerms,
            purchaseChannel: purchaseChannel,
            serialNumber: serialNumber,
            extendedMonths: extendedMonths,
            reminderLeadDays: reminderLeadDays,
            isReminderEnabled: isReminderEnabled,
            reminderHour: editingWarranty?.reminderHour ?? 10,
            reminderMinute: editingWarranty?.reminderMinute ?? 0,
            coverageState: editingWarranty?.coverageState ?? .active,
            claims: editingWarranty?.claims ?? [],
            receiptDate: hasReceiptDate ? receiptDate : nil,
            appliedRuleCode: ruleCodeToSave,
            isCustomDurationOverride: isCustomDurationOverride,
            orderNumber: orderNumber,
            linkedDocumentIDs: editingWarranty?.linkedDocumentIDs ?? [],
            proofPhotos: proofPhotos
        )

        isSubmitting = true
        Task { @MainActor in
            let success: Bool
            if let editingWarranty {
                success = await viewModel.updateWarranty(before: editingWarranty, after: targetEntity)
            } else {
                success = await viewModel.createWarranty(targetEntity)
            }
            isSubmitting = false
            if success {
                onSaved?(targetEntity)
                dismiss()
            }
        }
    }

    private func quickStartChip(title: String, action: @escaping () -> Void) -> some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        return Button {
            sensory.emit(.buttonTap)
            action()
        } label: {
            Text(title)
                .font(typo.technicalCode)
                .foregroundStyle(colors.blueprintInk)
                .padding(.horizontal, spacing.xs)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                        .fill(colors.vellumSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                        .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                )
        }
        .buttonStyle(MechanicalPressButtonStyle())
    }

    private func badgeTone(for state: WarrantyCoverageState) -> TechnicalBadge.Tone {
        switch state {
        case .active: return .patina
        case .expiringSoon: return .brass
        case .expired: return .alert
        case .extended: return .copper
        case .noWarranty: return .neutral
        }
    }
}
