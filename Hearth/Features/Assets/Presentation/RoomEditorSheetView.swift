import SwiftUI

/// 【职责说明】：新建或编辑家庭房间蓝图表单抽屉，支持名称、楼层、面积、分类、上级空间（防循环筛选）、自定义图标网格、6 套语义色标与备注配置。
/// 【设计模式】：复合表单视图模式 (Composite Form View) + 命令消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，所有校验与持久化经 `AssetsLedgerViewModel` 完成。
public struct RoomEditorSheetView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let viewModel: AssetsLedgerViewModel
    private let editingRoom: RoomEntity?
    private let onSaved: ((RoomEntity) -> Void)?

    @State private var name: String
    @State private var floorLabel: String
    @State private var areaText: String
    @State private var category: RoomCategory
    @State private var parentRoomID: UUID?
    @State private var selectedIconName: String
    @State private var accentTone: RoomAccentTone
    @State private var notes: String

    @State private var nameError: String?
    @State private var areaError: String?
    @State private var isSubmitting: Bool = false
    @State private var deleteConfirmDialog: BlueprintDialogSpec?

    private let floorPresets = ["1F", "2F", "3F", "B1", "阁楼", "户外"]

    /// 【业务意图】：构造房间新增或编辑表单。
    /// 【边界条件】：`editingRoom == nil` 为新建模式；非空时预填原有属性并开放删除入口。
    /// 【副作用说明】：保存后通过 `CreateRoomCommand` / `UpdateRoomCommand` 写入本地仓储。
    public init(
        viewModel: AssetsLedgerViewModel,
        editingRoom: RoomEntity? = nil,
        onSaved: ((RoomEntity) -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.editingRoom = editingRoom
        self.onSaved = onSaved

        _name = State(initialValue: editingRoom?.name ?? "")
        _floorLabel = State(initialValue: editingRoom?.floorLabel ?? "1F")
        _areaText = State(initialValue: editingRoom?.areaSquareMeters.map { String(format: "%.1f", $0) } ?? "")
        _category = State(initialValue: editingRoom?.category ?? .livingRoom)
        _parentRoomID = State(initialValue: editingRoom?.parentRoomID)
        _selectedIconName = State(initialValue: editingRoom?.iconSystemName ?? "")
        _accentTone = State(initialValue: editingRoom?.accentTone ?? .copper)
        _notes = State(initialValue: editingRoom?.notes ?? "")
    }

    /// 【业务意图】：渲染蓝图房间表单与底部保存/删除操作区。
    /// 【边界条件】：禁用系统导航条并使用 `BlueprintModalHeader`。
    /// 【副作用说明】：提交时触发校验与感官反馈。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        let availableParents = viewModel.availableParentRooms(for: editingRoom?.id)
        let activeIcon = selectedIconName.isEmpty ? HearthSymbolCatalog.symbol(for: category) : selectedIconName
        let accent = colors.resolveRoomAccent(accentTone)

        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: editingRoom == nil ? "RM-NEW" : "RM-EDIT",
                title: editingRoom == nil ? "新建家庭空间" : "编辑空间档案",
                subtitle: "定义房间名称、空间层级、工程图标与语义色标",
                primaryActionTitle: "保存",
                primaryAccessibilityID: "roomEditor.submitButton",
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

                // 基础标识卡片
                BlueprintCard(
                    figureCode: "RM-01",
                    title: "空间基础测绘信息",
                    badgeText: floorLabel.isEmpty ? "1F" : floorLabel,
                    badgeTone: .neutral
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        BlueprintTextField(
                            code: "NAME",
                            title: "房间名称（必填）",
                            text: $name,
                            placeholder: "例如：主卧、开放式厨房、北阳台",
                            errorMessage: nameError,
                            accessibilityID: "roomEditor.nameField"
                        )

                        VStack(alignment: .leading, spacing: spacing.xxs) {
                            BlueprintTextField(
                                code: "FLR",
                                title: "楼层 / 区域编码",
                                text: $floorLabel,
                                placeholder: "1F",
                                autocapitalization: .characters
                            )

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: spacing.xs) {
                                    ForEach(floorPresets, id: \.self) { preset in
                                        BlueprintTagChip(
                                            title: preset,
                                            isSelected: floorLabel == preset
                                        ) {
                                            floorLabel = preset
                                        }
                                    }
                                }
                            }
                        }

                        BlueprintTextField(
                            code: "AREA",
                            title: "参考面积（选填）",
                            text: $areaText,
                            placeholder: "例如：28.5",
                            unitLabel: "㎡",
                            errorMessage: areaError,
                            keyboardType: .decimalPad
                        )
                    }
                }

                // 分类与上级空间层级卡片
                BlueprintCard(
                    figureCode: "RM-02",
                    title: "功能分类与层级归属",
                    badgeText: HearthSymbolCatalog.label(for: category),
                    badgeTone: .patina
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        Text("空间功能分类")
                            .font(typo.captionText)
                            .fontWeight(.semibold)
                            .foregroundStyle(colors.blueprintInk)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: spacing.xs)], spacing: spacing.xs) {
                            ForEach(RoomCategory.allCases, id: \.self) { item in
                                BlueprintTagChip(
                                    title: HearthSymbolCatalog.label(for: item),
                                    systemImage: HearthSymbolCatalog.symbol(for: item),
                                    isSelected: category == item
                                ) {
                                    category = item
                                }
                            }
                        }

                        if !availableParents.isEmpty || parentRoomID != nil {
                            VStack(alignment: .leading, spacing: spacing.xxs) {
                                Text("上级空间（支持最多 3 级分区，如 客厅 → 西厨区）")
                                    .font(typo.captionText)
                                    .foregroundStyle(colors.mutedInk)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: spacing.xs) {
                                        BlueprintTagChip(
                                            code: "TOP",
                                            title: "顶级空间",
                                            isSelected: parentRoomID == nil
                                        ) {
                                            parentRoomID = nil
                                        }

                                        ForEach(availableParents) { candidate in
                                            BlueprintTagChip(
                                                code: candidate.floorLabel,
                                                title: candidate.name,
                                                systemImage: candidate.resolvedIconSystemName,
                                                isSelected: parentRoomID == candidate.id
                                            ) {
                                                parentRoomID = candidate.id
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // 图标与色彩定制卡片
                BlueprintCard(
                    figureCode: "RM-03",
                    title: "空间图标与色彩标识",
                    badgeText: accentTone.shortCode,
                    badgeTone: .copper
                ) {
                    VStack(alignment: .leading, spacing: spacing.md) {
                        // 实时预览铭牌
                        HStack(spacing: spacing.sm) {
                            ZStack {
                                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                    .fill(accent.wash)
                                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                    .strokeBorder(accent.solid, lineWidth: 1.25)
                                Image(systemName: activeIcon)
                                    .font(.system(size: BlueprintIconScale.feature.rawValue, weight: .semibold))
                                    .foregroundStyle(accent.solid)
                            }
                            .frame(width: 48, height: 48)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "空间预览名称" : name)
                                    .font(typo.bodyStrong)
                                    .foregroundStyle(colors.blueprintInk)
                                Text("\(accentTone.displayName) · \(selectedIconName.isEmpty ? "随分类自动匹配" : "自定义图标")")
                                    .font(typo.captionText)
                                    .foregroundStyle(colors.mutedInk)
                            }
                            Spacer()
                        }

                        VStack(alignment: .leading, spacing: spacing.xs) {
                            Text("语义色彩标定")
                                .font(typo.captionText)
                                .fontWeight(.semibold)
                                .foregroundStyle(colors.blueprintInk)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: spacing.xs) {
                                    ForEach(RoomAccentTone.allCases) { tone in
                                        let tonePalette = colors.resolveRoomAccent(tone)
                                        let isSelected = accentTone == tone
                                        Button {
                                            sensory.emit(.buttonTap)
                                            accentTone = tone
                                        } label: {
                                            HStack(spacing: 6) {
                                                Circle()
                                                    .fill(tonePalette.solid)
                                                    .frame(width: 10, height: 10)
                                                Text(tone.displayName)
                                                    .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                                            }
                                            .foregroundStyle(isSelected ? colors.blueprintInk : colors.mutedInk)
                                            .padding(.horizontal, spacing.sm)
                                            .frame(minHeight: 34)
                                            .background(
                                                RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                                                    .fill(isSelected ? tonePalette.wash : colors.recessedSurface)
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                                                    .strokeBorder(
                                                        isSelected ? tonePalette.solid : colors.hairlineBorder,
                                                        lineWidth: isSelected ? 1.25 : spacing.hairlineWidth
                                                    )
                                            )
                                        }
                                        .buttonStyle(MechanicalPressButtonStyle())
                                    }
                                }
                            }
                        }

                        VStack(alignment: .leading, spacing: spacing.xs) {
                            HStack {
                                Text("工程空间图标")
                                    .font(typo.captionText)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(colors.blueprintInk)
                                Spacer()
                                if !selectedIconName.isEmpty {
                                    Button {
                                        sensory.emit(.buttonTap)
                                        selectedIconName = ""
                                    } label: {
                                        Text("恢复默认")
                                            .font(typo.technicalCode)
                                            .foregroundStyle(colors.hearthCopper)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: spacing.xs), count: 6), spacing: spacing.xs) {
                                ForEach(HearthSymbolCatalog.roomIconCandidates, id: \.self) { symbol in
                                    let isSelected = activeIcon == symbol
                                    Button {
                                        sensory.emit(.buttonTap)
                                        selectedIconName = symbol
                                    } label: {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                                .fill(isSelected ? accent.wash : colors.recessedSurface)
                                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                                .strokeBorder(
                                                    isSelected ? accent.solid : colors.hairlineBorder,
                                                    lineWidth: isSelected ? 1.25 : spacing.hairlineWidth
                                                )
                                            Image(systemName: symbol)
                                                .font(.system(size: 16, weight: .semibold))
                                                .foregroundStyle(isSelected ? accent.solid : colors.blueprintInk)
                                        }
                                        .frame(height: 42)
                                    }
                                    .buttonStyle(MechanicalPressButtonStyle())
                                }
                            }
                        }
                    }
                }

                // 备注卡片
                BlueprintCard(figureCode: "RM-04", title: "空间巡检备注") {
                    BlueprintTextEditor(
                        code: "NOTE",
                        title: "水电阀门位置、墙面材质或收纳备注",
                        text: $notes,
                        placeholder: "例如：总水阀位于水槽下方左侧，地暖分水器在玄关柜内..."
                    )
                }

                TactileActionButton(
                    code: "SAVE",
                    title: editingRoom == nil ? "创建空间并落库" : "保存空间修改",
                    systemImage: HearthSymbolCatalog.Action.check,
                    variant: .primaryCopper,
                    size: .large,
                    isLoading: isSubmitting
                ) {
                    Task { @MainActor in
                        await submit()
                    }
                }

                if let editingRoom {
                    let assetCount = viewModel.snapshot.assets.filter { $0.roomID == editingRoom.id }.count
                    TactileActionButton(
                        code: "DEL",
                        title: "删除此空间",
                        systemImage: HearthSymbolCatalog.Action.clear,
                        variant: .destructiveAlert,
                        size: .regular
                    ) {
                        deleteConfirmDialog = BlueprintDialogSpec(
                            code: "DEL-RM",
                            title: "确认删除「\(editingRoom.name)」？",
                            message: assetCount > 0
                                ? "该空间下当前登记有 \(assetCount) 件资产。删除空间不会删除您的物品，它们会安全转为「未分配空间」（支持随时撤销恢复）。"
                                : "删除后将移除该空间记录，若有子级空间将自动平滑提升至上一级（支持随时撤销恢复）。",
                            confirmTitle: "确认删除",
                            confirmCode: "DEL",
                            isDestructive: true
                        ) {
                            Task { @MainActor in
                                let deleted = await viewModel.deleteRoom(editingRoom)
                                if deleted {
                                    dismiss()
                                }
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
        .blueprintDialog(item: $deleteConfirmDialog)
    }

    @MainActor
    private func submit() async {
        nameError = nil
        areaError = nil

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedName.isEmpty {
            nameError = "请输入房间或空间名称"
            sensory.emit(.warning)
            return
        }

        let parsedArea: Double?
        do {
            parsedArea = try AssetLedgerValidator.parseOptionalArea(from: areaText)
        } catch {
            areaError = error.localizedDescription
            sensory.emit(.warning)
            return
        }

        isSubmitting = true
        defer { isSubmitting = false }

        if var existing = editingRoom {
            existing.name = trimmedName
            existing.floorLabel = floorLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "1F" : floorLabel.trimmingCharacters(in: .whitespacesAndNewlines)
            existing.areaSquareMeters = parsedArea
            existing.category = category
            existing.parentRoomID = parentRoomID
            existing.iconSystemName = selectedIconName
            existing.accentTone = accentTone
            existing.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)

            if await viewModel.updateRoom(existing) {
                onSaved?(existing)
                dismiss()
            }
        } else {
            if let created = await viewModel.createRoom(
                name: trimmedName,
                floorLabel: floorLabel,
                areaSquareMeters: parsedArea,
                category: category,
                parentRoomID: parentRoomID,
                iconSystemName: selectedIconName,
                accentTone: accentTone,
                notes: notes
            ) {
                onSaved?(created)
                dismiss()
            }
        }
    }
}
