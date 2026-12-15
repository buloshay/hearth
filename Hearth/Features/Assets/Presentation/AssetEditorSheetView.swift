import PhotosUI
import SwiftUI

/// 【职责说明】：家庭资产新建与编辑蓝图表单视图，集成品类模板预填、空间选择、实时折旧曲线预览、多图相册导入与样图生成。
/// 【设计模式】：复合表单视图模式 (Composite Form View) + 原型模板消费端 + 命令消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，所有持久化通过 `AssetsLedgerViewModel` 调度命令完成。
public struct AssetEditorSheetView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let viewModel: AssetsLedgerViewModel
    private let editingAsset: AssetEntity?
    private let onSaved: ((AssetEntity) -> Void)?

    @State private var name: String
    @State private var brand: String
    @State private var modelNumber: String
    @State private var serialNumber: String
    @State private var category: AssetCategory
    @State private var subcategory: String
    @State private var selectedRoomID: UUID?
    @State private var storageLocation: String
    @State private var lifecycleState: AssetLifecycleState
    @State private var priceText: String
    @State private var purchaseDate: Date?
    @State private var purchaseChannel: String
    @State private var orderNumber: String
    @State private var depreciationMethod: DepreciationMethodKind
    @State private var lifespanMonthsDouble: Double
    @State private var salvagePercentDouble: Double
    @State private var tagsText: String
    @State private var notes: String
    @State private var photos: [AssetPhotoReference]

    @State private var selectedPickerItems: [PhotosPickerItem] = []
    @State private var isImportingPhotos: Bool = false
    @State private var isPresentingQuickRoomSheet: Bool = false
    @State private var lightboxPhoto: AssetPhotoReference?
    @State private var nameError: String?
    @State private var priceError: String?
    @State private var isSubmitting: Bool = false

    /// 【业务意图】：构造资产新建或编辑表单。
    /// 【边界条件】：新建时支持传入 `initialRoomID` 自动预选所属空间并默认套用首选分类参数。
    /// 【副作用说明】：写入持久化记录需用户点击保存触发。
    public init(
        viewModel: AssetsLedgerViewModel,
        editingAsset: AssetEntity? = nil,
        initialRoomID: UUID? = nil,
        onSaved: ((AssetEntity) -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.editingAsset = editingAsset
        self.onSaved = onSaved

        let defaultTemplate = AssetCategoryTemplateCatalog.defaultTemplate(for: editingAsset?.category ?? .appliance)
        _name = State(initialValue: editingAsset?.name ?? "")
        _brand = State(initialValue: editingAsset?.brand ?? "")
        _modelNumber = State(initialValue: editingAsset?.modelNumber ?? "")
        _serialNumber = State(initialValue: editingAsset?.serialNumber ?? "")
        _category = State(initialValue: editingAsset?.category ?? .appliance)
        _subcategory = State(initialValue: editingAsset?.subcategory ?? "")
        _selectedRoomID = State(initialValue: editingAsset?.roomID ?? initialRoomID)
        _storageLocation = State(initialValue: editingAsset?.storageLocation ?? "")
        _lifecycleState = State(initialValue: editingAsset?.lifecycleState ?? .inService)
        _priceText = State(initialValue: AssetLedgerValidator.editablePriceString(from: editingAsset?.purchasePrice))
        _purchaseDate = State(initialValue: editingAsset?.purchaseDate)
        _purchaseChannel = State(initialValue: editingAsset?.purchaseChannel ?? "")
        _orderNumber = State(initialValue: editingAsset?.orderNumber ?? "")
        _depreciationMethod = State(initialValue: editingAsset?.depreciationMethod ?? defaultTemplate.depreciationMethod)
        _lifespanMonthsDouble = State(initialValue: Double(editingAsset?.expectedLifespanMonths ?? defaultTemplate.expectedLifespanMonths))
        _salvagePercentDouble = State(initialValue: ((editingAsset?.salvageRate ?? defaultTemplate.salvageRate) * 100.0).rounded())
        _tagsText = State(initialValue: editingAsset?.tags.joined(separator: ", ") ?? "")
        _notes = State(initialValue: editingAsset?.notes ?? "")
        _photos = State(initialValue: editingAsset?.orderedPhotos ?? [])
    }

    /// 【业务意图】：渲染蓝图多段表单与实时折旧/残值预览卡片。
    /// 【边界条件】：编辑已退役物品时尊重不可逆终态规则。
    /// 【副作用说明】：无直接写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        let previewReport = makeLiveDepreciationReport()

        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: editingAsset == nil ? "AST-NEW" : "AST-EDIT",
                title: editingAsset == nil ? "登记家庭资产" : "编辑资产档案",
                subtitle: "填写基础铭牌、归属房间、购置折旧参数与实物照片",
                primaryActionTitle: "保存",
                primaryAccessibilityID: "assetEditor.submitButton",
                isPrimaryDisabled: isSubmitting,
                onDismiss: { dismiss() },
                onPrimaryAction: {
                    Task { @MainActor in
                        await submit()
                    }
                }
            )
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.sm)

            ScrollView {
                VStack(alignment: .leading, spacing: spacing.md) {

                // 新建模式下提供快捷品类模板一键套用
                if editingAsset == nil {
                    templateStrip(colors: colors, typo: typo, spacing: spacing)
                }

                // 01 基础铭牌卡片
                BlueprintCard(
                    figureCode: "AST-01",
                    title: "设备名称与出厂铭牌",
                    badgeText: HearthSymbolCatalog.label(for: category),
                    badgeTone: .copper
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        BlueprintTextField(
                            code: "NAME",
                            title: "物品名称（必填）",
                            text: $name,
                            placeholder: "例如：客厅中央空调内机 / 净水器",
                            errorMessage: nameError,
                            accessibilityID: "assetEditor.nameField"
                        )

                        HStack(spacing: spacing.sm) {
                            BlueprintTextField(
                                code: "BRD",
                                title: "品牌",
                                text: $brand,
                                placeholder: "大金 / 索尼"
                            )
                            BlueprintTextField(
                                code: "MDL",
                                title: "型号编码",
                                text: $modelNumber,
                                placeholder: "如 FDXS50",
                                autocapitalization: .characters
                            )
                        }

                        BlueprintTextField(
                            code: "S/N",
                            title: "出厂序列号",
                            text: $serialNumber,
                            placeholder: "机身铭牌序列号，用于保修核验",
                            autocapitalization: .characters
                        )

                        VStack(alignment: .leading, spacing: spacing.xxs) {
                            Text("资产主分类")
                                .font(typo.captionText)
                                .fontWeight(.semibold)
                                .foregroundStyle(colors.blueprintInk)

                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 102), spacing: spacing.xs)], spacing: spacing.xs) {
                                ForEach(AssetCategory.allCases, id: \.self) { cat in
                                    BlueprintTagChip(
                                        title: HearthSymbolCatalog.label(for: cat),
                                        systemImage: HearthSymbolCatalog.symbol(for: cat),
                                        isSelected: category == cat
                                    ) {
                                        category = cat
                                    }
                                }
                            }
                        }

                        BlueprintTextField(
                            code: "SUB",
                            title: "细分品类（选填）",
                            text: $subcategory,
                            placeholder: "例如：反渗透净水器 / 变频滚筒"
                        )
                    }
                }

                // 02 空间归属与状态卡片
                BlueprintCard(
                    figureCode: "AST-02",
                    title: "所在空间与服役状态",
                    badgeText: HearthSymbolCatalog.badgeInfo(for: lifecycleState).label,
                    badgeTone: HearthSymbolCatalog.badgeInfo(for: lifecycleState).tone
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        HStack {
                            Text("所属房间")
                                .font(typo.captionText)
                                .fontWeight(.semibold)
                                .foregroundStyle(colors.blueprintInk)
                            Spacer()
                            Button {
                                sensory.emit(.buttonTap)
                                isPresentingQuickRoomSheet = true
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "plus")
                                        .font(.system(size: 11, weight: .bold))
                                    Text("快速新建房间")
                                        .font(typo.technicalCode)
                                }
                                .foregroundStyle(colors.hearthCopper)
                            }
                            .buttonStyle(.plain)
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: spacing.xs) {
                                BlueprintTagChip(
                                    code: "NONE",
                                    title: "未分配",
                                    systemImage: "tray",
                                    isSelected: selectedRoomID == nil
                                ) {
                                    selectedRoomID = nil
                                }

                                ForEach(viewModel.hierarchyNodes) { node in
                                    let room = node.room
                                    BlueprintTagChip(
                                        code: room.floorLabel,
                                        title: room.name,
                                        systemImage: room.resolvedIconSystemName,
                                        isSelected: selectedRoomID == room.id
                                    ) {
                                        selectedRoomID = room.id
                                    }
                                }
                            }
                        }

                        BlueprintTextField(
                            code: "LOC",
                            title: "具体存放位置（选填）",
                            text: $storageLocation,
                            placeholder: "例如：水槽下柜左侧、书房桌面扩展坞",
                            accessibilityID: "assetEditor.locationField"
                        )

                        lifecycleSection(colors: colors, typo: typo, spacing: spacing)
                    }
                }

                // 03 购置价格与实时折旧卡片
                BlueprintCard(
                    figureCode: "AST-03",
                    title: "购入成本与实时折旧测算",
                    badgeText: depreciationMethod.shortCode,
                    badgeTone: .brass
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        BlueprintTextField(
                            code: "PRC",
                            title: "购入含税价（选填）",
                            text: $priceText,
                            placeholder: "0.00",
                            unitLabel: "¥ CNY",
                            errorMessage: priceError,
                            keyboardType: .decimalPad,
                            accessibilityID: "assetEditor.priceField"
                        )

                        BlueprintOptionalDateField(
                            code: "DAT",
                            title: "记录购入或安装日期",
                            subtitle: "开启后用于推算实时服役寿命与当前折旧残值",
                            date: $purchaseDate,
                            fallbackReferenceDate: viewModel.container.clock.now()
                        )

                        VStack(alignment: .leading, spacing: spacing.xxs) {
                            Text("折旧测算模型")
                                .font(typo.captionText)
                                .fontWeight(.semibold)
                                .foregroundStyle(colors.blueprintInk)

                            BlueprintSegmentedControl(
                                options: DepreciationMethodKind.allCases.map {
                                    BlueprintSegmentOption(value: $0, code: $0.shortCode, title: shortLabel(for: $0))
                                },
                                selection: $depreciationMethod
                            )
                        }

                        BlueprintSlider(
                            code: "LSP",
                            title: "预期经济寿命",
                            value: $lifespanMonthsDouble,
                            in: 12...180,
                            step: 6,
                            unitLabel: " 个月"
                        )

                        HStack(spacing: spacing.xs) {
                            ForEach([36, 60, 96, 120], id: \.self) { months in
                                BlueprintTagChip(
                                    title: "\(months / 12) 年",
                                    isSelected: Int(lifespanMonthsDouble.rounded()) == months
                                ) {
                                    lifespanMonthsDouble = Double(months)
                                }
                            }
                        }

                        BlueprintSlider(
                            code: "SLV",
                            title: "净残值底线比例",
                            value: $salvagePercentDouble,
                            in: 0...30,
                            step: 1,
                            unitLabel: "%"
                        )

                        if let previewReport {
                            VStack(alignment: .leading, spacing: spacing.sm) {
                                Rectangle()
                                    .fill(colors.hairlineBorder)
                                    .frame(height: spacing.hairlineWidth)

                                HStack(spacing: spacing.sm) {
                                    MetricReadout(
                                        code: "EST-NET",
                                        label: "实时估算残值",
                                        value: previewReport.currentResidualValue.formattedDisplay,
                                        accentCopper: true
                                    )
                                    MetricReadout(
                                        code: "DEP",
                                        label: "累计折旧金额",
                                        value: previewReport.accumulatedDepreciation.formattedDisplay
                                    )
                                }

                                BlueprintDepreciationChart(
                                    primaryPoints: previewReport.curvePoints,
                                    elapsedMonths: previewReport.elapsedMonths,
                                    salvageRate: previewReport.salvageRate
                                )
                            }
                        } else {
                            Text("填写「购入价格」后，此处将实时演算该设备的当前折旧残值与生命周期折旧曲线。")
                                .font(typo.captionText)
                                .foregroundStyle(colors.mutedInk)
                        }

                        HStack(spacing: spacing.sm) {
                            BlueprintTextField(
                                code: "CHN",
                                title: "购入渠道（选填）",
                                text: $purchaseChannel,
                                placeholder: "京东自营 / 门店"
                            )
                            BlueprintTextField(
                                code: "ORD",
                                title: "订单/发票号（选填）",
                                text: $orderNumber,
                                placeholder: "选填单号",
                                autocapitalization: .characters
                            )
                        }
                    }
                }

                // 04 实物照片归档卡片
                BlueprintCard(
                    figureCode: "AST-04",
                    title: "实物照片与铭牌留档",
                    badgeText: "\(photos.count) PHOTOS",
                    badgeTone: .patina
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        if !photos.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: spacing.sm) {
                                    ForEach(photos) { photo in
                                        AssetPhotoPlateView(
                                            photo: photo,
                                            viewModel: viewModel,
                                            width: 108,
                                            height: 86
                                        ) {
                                            lightboxPhoto = photo
                                        }
                                        .overlay(alignment: .topTrailing) {
                                            Button {
                                                sensory.emit(.buttonTap)
                                                removePhoto(id: photo.id)
                                            } label: {
                                                Image(systemName: "xmark.circle.fill")
                                                    .font(.system(size: 16, weight: .bold))
                                                    .foregroundStyle(colors.redPencilAlert)
                                                    .background(Circle().fill(colors.vellumSurface))
                                            }
                                            .buttonStyle(.plain)
                                            .padding(4)
                                        }
                                    }
                                }
                            }
                        } else {
                            Text("可从系统相册导入整机外观、序列号铭牌或安装现场照片，或生成蓝图测绘样图。")
                                .font(typo.captionText)
                                .foregroundStyle(colors.mutedInk)
                        }

                        HStack(spacing: spacing.xs) {
                            PhotosPicker(
                                selection: $selectedPickerItems,
                                maxSelectionCount: 6,
                                matching: .images
                            ) {
                                HStack(spacing: 6) {
                                    if isImportingPhotos {
                                        ProgressView().controlSize(.small)
                                    } else {
                                        Image(systemName: HearthSymbolCatalog.Action.photo)
                                            .font(.system(size: 13, weight: .semibold))
                                    }
                                    Text("从相册添加")
                                        .font(.system(size: 13, weight: .semibold))
                                }
                                .foregroundStyle(colors.blueprintInk)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 40)
                                .background(colors.vellumSurface)
                                .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                        .strokeBorder(colors.blueprintInk.opacity(0.35), lineWidth: spacing.technicalStrokeWidth)
                                )
                            }
                            .buttonStyle(MechanicalPressButtonStyle())

                            TactileActionButton(
                                code: "GEN",
                                title: "蓝图测绘样图",
                                systemImage: HearthSymbolCatalog.Action.spark,
                                variant: .blueprintOutline,
                                size: .compact
                            ) {
                                Task { @MainActor in
                                    await appendDemoBlueprintPhoto()
                                }
                            }
                            .accessibilityIdentifier("assetEditor.addDemoPhotoButton")
                        }
                    }
                }

                // 05 标签与备注卡片
                BlueprintCard(figureCode: "AST-05", title: "标签与维护备注") {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        BlueprintTextField(
                            code: "TAG",
                            title: "自定义标签（逗号分隔）",
                            text: $tagsText,
                            placeholder: "例如：大宗基建, 涉水设备, 高频使用"
                        )

                        BlueprintTextEditor(
                            code: "NOTE",
                            title: "维护注意事项与规格补充",
                            text: $notes,
                            placeholder: "例如：需每半年更换前置滤网、售后电话或安装注意事项..."
                        )
                    }
                }

                TactileActionButton(
                    code: "SAVE",
                    title: editingAsset == nil ? "确认入库登记" : "保存档案变更",
                    systemImage: HearthSymbolCatalog.Action.check,
                    variant: .primaryCopper,
                    size: .large,
                    isLoading: isSubmitting
                ) {
                    Task { @MainActor in
                        await submit()
                    }
                }
                }
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.sm)
                .padding(.bottom, spacing.xl)
            }
            .scrollIndicators(.hidden)
        }
        .onChange(of: selectedPickerItems) { _, newItems in
            guard !newItems.isEmpty else { return }
            Task { @MainActor in
                await importPickedPhotos(newItems)
            }
        }
        .sheet(isPresented: $isPresentingQuickRoomSheet) {
            RoomEditorSheetView(viewModel: viewModel) { createdRoom in
                selectedRoomID = createdRoom.id
            }
            .decorated(by: theme.makeCanvasGridDecorator())
            .blueprintToastHost(center: viewModel.container.toastCenter)
            .hearthTheme(theme)
            .hearthSensory(sensory)
            .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(item: $lightboxPhoto) { photo in
            AssetPhotoLightboxView(
                photo: photo,
                assetTitle: name.isEmpty ? "实物照片预览" : name,
                viewModel: viewModel
            ) {
                removePhoto(id: photo.id)
            }
            .decorated(by: theme.makeCanvasGridDecorator())
            .hearthTheme(theme)
            .hearthSensory(sensory)
            .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
    }

    @ViewBuilder
    private func templateStrip(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let templates = AssetCategoryTemplateCatalog.templates(for: category)
        VStack(alignment: .leading, spacing: spacing.xxs) {
            Text("快捷套用分类参数模板")
                .font(typo.technicalCode)
                .foregroundStyle(colors.mutedInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: spacing.xs) {
                    ForEach(templates) { tpl in
                        BlueprintTagChip(
                            code: tpl.depreciationMethod.shortCode,
                            title: tpl.title,
                            systemImage: HearthSymbolCatalog.Action.spark,
                            isSelected: subcategory == tpl.subcategory
                        ) {
                            applyTemplate(tpl)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func lifecycleSection(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let allowedOptions: [AssetLifecycleState] = {
            guard let existing = editingAsset else {
                return AssetLifecycleState.allCases
            }
            if existing.lifecycleState == .retired {
                return [.retired]
            }
            return AssetLifecycleState.allCases.filter {
                $0 == existing.lifecycleState || existing.lifecycleState.canTransition(to: $0)
            }
        }()

        VStack(alignment: .leading, spacing: spacing.xxs) {
            Text("设备服役状态")
                .font(typo.captionText)
                .fontWeight(.semibold)
                .foregroundStyle(colors.blueprintInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: spacing.xs) {
                    ForEach(allowedOptions, id: \.self) { state in
                        BlueprintTagChip(
                            title: HearthSymbolCatalog.label(for: state),
                            isSelected: lifecycleState == state
                        ) {
                            lifecycleState = state
                        }
                    }
                }
            }

            if editingAsset?.lifecycleState == .retired {
                Text("说明：该资产已处于「已退役」终态，状态不可逆改回在役。")
                    .font(typo.microStamp)
                    .foregroundStyle(colors.redPencilAlert)
            }
        }
    }

    private func applyTemplate(_ tpl: AssetEntryTemplate) {
        category = tpl.category
        subcategory = tpl.subcategory
        lifespanMonthsDouble = Double(tpl.expectedLifespanMonths)
        depreciationMethod = tpl.depreciationMethod
        salvagePercentDouble = (tpl.salvageRate * 100.0).rounded()
        if storageLocation.isEmpty {
            storageLocation = tpl.suggestedStorageLocation
        }
        if tagsText.isEmpty {
            tagsText = tpl.suggestedTags.joined(separator: ", ")
        }
        if notes.isEmpty {
            notes = tpl.maintenanceNoteHint
        }
        viewModel.container.toastCenter.show(
            code: "TPL",
            message: "已应用「\(tpl.title)」寿命与折旧参数",
            tone: .info
        )
    }

    private func shortLabel(for kind: DepreciationMethodKind) -> String {
        switch kind {
        case .straightLine: return "直线"
        case .decliningBalance: return "定率"
        case .doubleDeclining: return "加速"
        case .none: return "保值"
        }
    }

    private func makeLiveDepreciationReport() -> AssetDepreciationReport? {
        guard let amount = try? AssetLedgerValidator.parseMonetaryAmount(from: priceText) else {
            return nil
        }
        let now = viewModel.container.clock.now()
        let draft = AssetEntity(
            id: editingAsset?.id ?? UUID(),
            roomID: selectedRoomID,
            name: name.isEmpty ? "预览资产" : name,
            category: category,
            lifecycleState: lifecycleState,
            purchaseDate: purchaseDate,
            purchasePrice: amount,
            expectedLifespanMonths: max(1, Int(lifespanMonthsDouble.rounded())),
            depreciationMethod: depreciationMethod,
            createdAt: editingAsset?.createdAt ?? now,
            updatedAt: now,
            salvageRate: AssetLedgerValidator.normalizedSalvageRate(percent: salvagePercentDouble)
        )
        return viewModel.depreciationReport(for: draft)
    }

    @MainActor
    private func importPickedPhotos(_ items: [PhotosPickerItem]) async {
        isImportingPhotos = true
        defer {
            isImportingPhotos = false
            selectedPickerItems = []
        }

        var nextOrder = photos.count
        var addedCount = 0
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               !data.isEmpty,
               let ref = try? await viewModel.savePhotoData(data, preferredExtension: "jpg", caption: "", sortOrder: nextOrder) {
                photos.append(ref)
                nextOrder += 1
                addedCount += 1
            }
        }
        if addedCount > 0 {
            sensory.emit(.primaryAction)
            viewModel.container.toastCenter.show(code: "IMG", message: "已导入 \(addedCount) 张实物照片", tone: .success)
        }
    }

    @MainActor
    private func appendDemoBlueprintPhoto() async {
        do {
            let ref = try await viewModel.generateDemoBlueprintPhoto(
                title: name.isEmpty ? HearthSymbolCatalog.label(for: category) : name,
                subtitle: [brand, modelNumber].filter { !$0.isEmpty }.joined(separator: " · "),
                sortOrder: photos.count
            )
            photos.append(ref)
            sensory.emit(.primaryAction)
            viewModel.container.toastCenter.show(code: "IMG", message: "已生成并归档蓝图测绘样图", tone: .success)
        } catch {
            viewModel.container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
        }
    }

    private func removePhoto(id: UUID) {
        photos.removeAll { $0.id == id }
        for index in photos.indices {
            photos[index].sortOrder = index
        }
    }

    @MainActor
    private func submit() async {
        nameError = nil
        priceError = nil

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedName.isEmpty {
            nameError = "请输入物品或设备名称"
            sensory.emit(.warning)
            return
        }

        let parsedPrice: MonetaryAmount?
        do {
            parsedPrice = try AssetLedgerValidator.parseMonetaryAmount(from: priceText)
        } catch {
            priceError = error.localizedDescription
            sensory.emit(.warning)
            return
        }

        isSubmitting = true
        defer { isSubmitting = false }

        let now = viewModel.container.clock.now()
        let lifespan = max(1, Int(lifespanMonthsDouble.rounded()))
        let salvageRate = AssetLedgerValidator.normalizedSalvageRate(percent: salvagePercentDouble)
        let tags = AssetLedgerValidator.parseTags(from: tagsText)
        let orderedPhotos = photos.enumerated().map { idx, item in
            var copy = item
            copy.sortOrder = idx
            return copy
        }

        if var existing = editingAsset {
            existing.name = trimmedName
            existing.brand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.modelNumber = modelNumber.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.serialNumber = serialNumber.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.category = category
            existing.subcategory = subcategory.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.roomID = selectedRoomID
            existing.storageLocation = storageLocation.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.lifecycleState = lifecycleState
            existing.purchasePrice = parsedPrice
            existing.purchaseDate = purchaseDate
            existing.purchaseChannel = purchaseChannel.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.orderNumber = orderNumber.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.depreciationMethod = depreciationMethod
            existing.expectedLifespanMonths = lifespan
            existing.salvageRate = salvageRate
            existing.tags = tags
            existing.photos = orderedPhotos
            existing.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

            if await viewModel.updateAsset(existing) {
                onSaved?(existing)
                dismiss()
            }
        } else {
            let draft = AssetEntity(
                id: viewModel.container.idGenerator.nextID(),
                roomID: selectedRoomID,
                name: trimmedName,
                brand: brand.trimmingCharacters(in: .whitespacesAndNewlines),
                modelNumber: modelNumber.trimmingCharacters(in: .whitespacesAndNewlines),
                serialNumber: serialNumber.trimmingCharacters(in: .whitespacesAndNewlines),
                category: category,
                lifecycleState: lifecycleState,
                purchaseDate: purchaseDate,
                purchasePrice: parsedPrice,
                expectedLifespanMonths: lifespan,
                depreciationMethod: depreciationMethod,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                createdAt: now,
                updatedAt: now,
                subcategory: subcategory.trimmingCharacters(in: .whitespacesAndNewlines),
                purchaseChannel: purchaseChannel.trimmingCharacters(in: .whitespacesAndNewlines),
                orderNumber: orderNumber.trimmingCharacters(in: .whitespacesAndNewlines),
                storageLocation: storageLocation.trimmingCharacters(in: .whitespacesAndNewlines),
                salvageRate: salvageRate,
                tags: tags,
                photos: orderedPhotos
            )
            if let created = await viewModel.createAsset(draft) {
                onSaved?(created)
                dismiss()
            }
        }
    }
}
