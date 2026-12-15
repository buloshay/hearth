import SwiftUI

/// 【职责说明】：维保计划新建、模板下发与编辑模态表单视图，支持绑定资产或家庭公共设备、周期规则、提前提醒量（1/3/7天）及作业步骤编辑。
/// 【设计模式】：复合表单视图模式 (Composite Form View) + 原型模板消费端 + 命令消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct MaintenancePlanEditorSheetView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let viewModel: MaintenanceViewModel
    private let editingTask: MaintenanceTaskEntity?
    private let lockedAsset: AssetEntity?
    private let onSaved: ((MaintenanceTaskEntity) -> Void)?

    @State private var title: String
    @State private var templateCode: String?
    @State private var category: MaintenanceCategory
    @State private var selectedAssetID: UUID?
    @State private var selectedRoomID: UUID?
    @State private var recurrenceUnit: RecurrenceUnit
    @State private var recurrenceInterval: Int
    @State private var nextDueDate: Date
    @State private var isReminderEnabled: Bool
    @State private var reminderLeadDays: Int
    @State private var reminderHour: Int
    @State private var estimatedDurationMinutes: Int
    @State private var toolsText: String
    @State private var guidanceNote: String
    @State private var checklistText: String
    @State private var notesText: String
    @State private var titleError: String?
    @State private var isSubmitting: Bool = false

    /// 【业务意图】：构造新建、模板下发或编辑维保计划的蓝图表单。
    /// 【边界条件】：可传入 `initialTemplate` 一键预填，也可传入 `preselectedAsset` 在资产详情页直接为设备下发计划。
    /// 【副作用说明】：写入持久化需用户点击保存触发。
    public init(
        viewModel: MaintenanceViewModel,
        editingTask: MaintenanceTaskEntity? = nil,
        initialTemplate: MaintenanceTemplateEntity? = nil,
        preselectedAsset: AssetEntity? = nil,
        onSaved: ((MaintenanceTaskEntity) -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.editingTask = editingTask
        self.lockedAsset = preselectedAsset
        self.onSaved = onSaved

        let sourceTask: MaintenanceTaskEntity? = {
            if let editingTask { return editingTask }
            if let initialTemplate {
                return viewModel.makeTaskDraft(
                    from: initialTemplate,
                    asset: preselectedAsset,
                    room: nil
                )
            }
            return nil
        }()

        let now = viewModel.container.clock.now()
        let defaultDue = Calendar(identifier: .gregorian).date(byAdding: .month, value: 3, to: now) ?? now

        _title = State(initialValue: sourceTask?.title ?? "")
        _templateCode = State(initialValue: sourceTask?.templateCode)
        _category = State(initialValue: sourceTask?.category ?? .appliance)
        _selectedAssetID = State(initialValue: sourceTask?.assetID ?? preselectedAsset?.id)
        _selectedRoomID = State(initialValue: sourceTask?.roomID ?? preselectedAsset?.roomID)
        _recurrenceUnit = State(initialValue: sourceTask?.recurrenceRule.unit ?? .months)
        _recurrenceInterval = State(initialValue: sourceTask?.recurrenceRule.interval ?? 3)
        _nextDueDate = State(initialValue: sourceTask?.nextDueDate ?? defaultDue)
        _isReminderEnabled = State(initialValue: sourceTask?.isReminderEnabled ?? true)
        _reminderLeadDays = State(initialValue: sourceTask?.reminderLeadDays ?? 7)
        _reminderHour = State(initialValue: sourceTask?.reminderHour ?? 9)
        _estimatedDurationMinutes = State(initialValue: sourceTask?.estimatedDurationMinutes ?? 20)
        _toolsText = State(initialValue: sourceTask?.requiredToolsAndConsumables.joined(separator: "、") ?? "")
        _guidanceNote = State(initialValue: sourceTask?.guidanceNote ?? "")
        _checklistText = State(initialValue: sourceTask?.checklistSteps.joined(separator: "\n") ?? "")
        _notesText = State(initialValue: sourceTask?.notes ?? "")
    }

    /// 【业务意图】：渲染模板推荐条、基本信息、周期规则、提前提醒窗口及标准步骤清单表单。
    /// 【边界条件】：保存前执行 `MaintenanceValidator.validateTask`。
    /// 【副作用说明】：无直接写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        let recommendedTemplates: [MaintenanceTemplateEntity] = {
            if let lockedAsset {
                return BuiltInMaintenanceTemplateCatalog.recommendedTemplates(
                    for: lockedAsset.category,
                    from: viewModel.templates
                )
            }
            return Array(viewModel.templates.filter(\.isEnabled).prefix(8))
        }()

        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: editingTask == nil ? "MNT-NEW" : "MNT-EDIT",
                title: editingTask == nil ? "下发维保计划" : "编辑维保计划",
                subtitle: lockedAsset.map { "绑定设备：\($0.name)" } ?? "关联具体资产或全屋公共设施，设定周期与提醒",
                primaryActionTitle: "保存计划",
                primaryAccessibilityID: "maintenancePlanEditor.submitButton",
                isPrimaryDisabled: isSubmitting,
                onDismiss: { dismiss() },
                onPrimaryAction: {
                    Task { @MainActor in
                        await submit()
                    }
                }
            )
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.md)
            .padding(.bottom, spacing.xs)

            ScrollView {
                VStack(alignment: .leading, spacing: spacing.md) {
                    if editingTask == nil && !recommendedTemplates.isEmpty {
                        BlueprintCard(
                            figureCode: "QUICK-TPL",
                            title: lockedAsset == nil ? "快速套用标准模板" : "针对该设备推荐方案",
                            badgeText: "\(recommendedTemplates.count) 项",
                            badgeTone: .copper
                        ) {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: spacing.xs) {
                                    ForEach(recommendedTemplates) { tpl in
                                        BlueprintTagChip(
                                            code: tpl.defaultRecurrenceRule.displayText,
                                            title: tpl.title,
                                            systemImage: tpl.category.symbolName,
                                            isSelected: templateCode == tpl.code
                                        ) {
                                            applyTemplate(tpl)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    BlueprintCard(figureCode: "PLAN-01", title: "基础档案与归属设备") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            BlueprintTextField(
                                code: "TITLE",
                                title: "维保任务名称",
                                text: $title,
                                placeholder: "例如：更换一级 PPC 复合滤芯",
                                errorMessage: titleError,
                                accessibilityID: "maintenancePlanEditor.titleField"
                            )

                            VStack(alignment: .leading, spacing: 6) {
                                Text("CATEGORY // 维保品类")
                                    .font(typo.microStamp)
                                    .foregroundStyle(colors.hearthCopper)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: spacing.xs) {
                                        ForEach(MaintenanceCategory.allCases) { cat in
                                            BlueprintTagChip(
                                                code: cat.shortCode,
                                                title: cat.displayName,
                                                systemImage: cat.symbolName,
                                                isSelected: category == cat
                                            ) {
                                                category = cat
                                            }
                                        }
                                    }
                                }
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text("ASSET // 绑定家庭资产或公共设施")
                                    .font(typo.microStamp)
                                    .foregroundStyle(colors.hearthCopper)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: spacing.xs) {
                                        BlueprintTagChip(
                                            code: "HOME",
                                            title: "家庭公共设备",
                                            isSelected: selectedAssetID == nil
                                        ) {
                                            selectedAssetID = nil
                                        }
                                        ForEach(viewModel.assets) { asset in
                                            BlueprintTagChip(
                                                code: "AST",
                                                title: asset.name,
                                                isSelected: selectedAssetID == asset.id
                                            ) {
                                                selectedAssetID = asset.id
                                                if let rID = asset.roomID {
                                                    selectedRoomID = rID
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            if !viewModel.rooms.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("ROOM // 所在房间空间")
                                        .font(typo.microStamp)
                                        .foregroundStyle(colors.hearthCopper)
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: spacing.xs) {
                                            BlueprintTagChip(
                                                code: "ALL",
                                                title: "全屋通用",
                                                isSelected: selectedRoomID == nil
                                            ) {
                                                selectedRoomID = nil
                                            }
                                            ForEach(viewModel.rooms) { room in
                                                BlueprintTagChip(
                                                    code: room.floorLabel,
                                                    title: room.name,
                                                    isSelected: selectedRoomID == room.id
                                                ) {
                                                    selectedRoomID = room.id
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    BlueprintCard(figureCode: "CYCLE-02", title: "循环周期与提醒调度") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            BlueprintSegmentedControl(
                                options: RecurrenceUnit.allCases.map {
                                    BlueprintSegmentOption(value: $0, code: $0.shortCode, title: $0.displayUnitLabel)
                                },
                                selection: $recurrenceUnit
                            )

                            BlueprintStepperField(
                                code: "STEP",
                                title: "循环间隔步长",
                                value: $recurrenceInterval,
                                in: 1...365,
                                step: 1,
                                unitLabel: recurrenceUnit.displayUnitLabel
                            )

                            HStack {
                                Text("下次计划到期日")
                                    .font(typo.bodyStrong)
                                    .foregroundStyle(colors.blueprintInk)
                                Spacer()
                                DatePicker(
                                    "下次到期日",
                                    selection: $nextDueDate,
                                    displayedComponents: .date
                                )
                                .labelsHidden()
                                .tint(colors.hearthCopper)
                            }
                            .padding(.horizontal, spacing.sm)
                            .padding(.vertical, spacing.xs)
                            .background(
                                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                    .fill(colors.recessedSurface.opacity(0.65))
                            )

                            BlueprintToggleSwitch(
                                code: "NTF",
                                title: "开启本地通知提醒",
                                subtitle: "分别在临期窗口首日与到期当天准时推送通知",
                                isOn: $isReminderEnabled
                            )

                            if isReminderEnabled {
                                VStack(alignment: .leading, spacing: spacing.xs) {
                                    Text("LEAD // 临期提前提醒天数")
                                        .font(typo.microStamp)
                                        .foregroundStyle(colors.hearthCopper)
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: spacing.xs) {
                                            ForEach([1, 3, 7, 14, 30], id: \.self) { days in
                                                BlueprintTagChip(
                                                    code: "D-\(days)",
                                                    title: "提前 \(days) 天",
                                                    isSelected: reminderLeadDays == days
                                                ) {
                                                    reminderLeadDays = days
                                                }
                                            }
                                        }
                                    }

                                    BlueprintStepperField(
                                        code: "DAYS",
                                        title: "自定义提前量",
                                        value: $reminderLeadDays,
                                        in: 0...90,
                                        step: 1,
                                        unitLabel: "天"
                                    )

                                    BlueprintStepperField(
                                        code: "HOUR",
                                        title: "提醒推送时刻",
                                        value: $reminderHour,
                                        in: 6...22,
                                        step: 1,
                                        unitLabel: ":00"
                                    )
                                }
                            }
                        }
                    }

                    BlueprintCard(figureCode: "GUIDE-03", title: "作业清单、工具耗材与要点") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            BlueprintStepperField(
                                code: "TIME",
                                title: "预计单次耗时",
                                value: $estimatedDurationMinutes,
                                in: 5...240,
                                step: 5,
                                unitLabel: "分钟"
                            )

                            BlueprintTextField(
                                code: "TOOL",
                                title: "所需工具与耗材（顿号或逗号分隔）",
                                text: $toolsText,
                                placeholder: "例如：PPC复合滤芯、TDS检测笔、干毛巾"
                            )

                            BlueprintTextEditor(
                                code: "TIP",
                                title: "安全提示与操作要点",
                                text: $guidanceNote,
                                placeholder: "例如：更换前务必关闭进水三通并泄压...",
                                minHeight: 88
                            )

                            BlueprintTextEditor(
                                code: "STEP",
                                title: "标准化作业步骤（每行一步）",
                                text: $checklistText,
                                placeholder: "步骤一：断电或关阀\n步骤二：拆卸清理旧件\n步骤三：装回并试机检漏",
                                minHeight: 108
                            )

                            BlueprintTextEditor(
                                code: "NOTE",
                                title: "补充备注（可选）",
                                text: $notesText,
                                placeholder: "例如耗材购买店铺型号或历史数值对比",
                                minHeight: 88
                            )
                        }
                    }

                    TactileActionButton(
                        code: "SAVE",
                        title: editingTask == nil ? "确认下发维保计划" : "保存计划修改",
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
    }

    private func applyTemplate(_ template: MaintenanceTemplateEntity) {
        let now = viewModel.container.clock.now()
        let draft = viewModel.makeTaskDraft(from: template, asset: lockedAsset, room: nil)
        title = draft.title
        templateCode = draft.templateCode
        category = draft.category
        recurrenceUnit = draft.recurrenceRule.unit
        recurrenceInterval = draft.recurrenceRule.interval
        nextDueDate = draft.nextDueDate ?? now
        reminderLeadDays = draft.reminderLeadDays
        estimatedDurationMinutes = draft.estimatedDurationMinutes
        toolsText = draft.requiredToolsAndConsumables.joined(separator: "、")
        guidanceNote = draft.guidanceNote
        checklistText = draft.checklistSteps.joined(separator: "\n")
    }

    private func submit() async {
        titleError = nil
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            titleError = "请填写维保计划名称"
            sensory.emit(.warning)
            return
        }

        let now = viewModel.container.clock.now()
        let anchorDay = Calendar(identifier: .gregorian).component(.day, from: nextDueDate)
        let tools = MaintenanceValidator.parseLines(from: toolsText, splitCommas: true)
        let steps = MaintenanceValidator.parseLines(from: checklistText, splitCommas: false)

        let draft = MaintenanceTaskEntity(
            id: editingTask?.id ?? viewModel.container.idGenerator.nextID(),
            assetID: selectedAssetID,
            roomID: selectedRoomID,
            title: trimmed,
            templateCode: templateCode,
            state: editingTask?.state ?? .scheduled,
            recurrenceRule: MaintenanceRecurrenceRule(unit: recurrenceUnit, interval: recurrenceInterval),
            nextDueDate: nextDueDate,
            lastCompletedAt: editingTask?.lastCompletedAt,
            reminderLeadDays: reminderLeadDays,
            checklistSteps: steps,
            createdAt: editingTask?.createdAt ?? now,
            updatedAt: now,
            category: category,
            estimatedDurationMinutes: estimatedDurationMinutes,
            guidanceNote: guidanceNote.trimmingCharacters(in: .whitespacesAndNewlines),
            requiredToolsAndConsumables: tools,
            isReminderEnabled: isReminderEnabled,
            reminderHour: reminderHour,
            reminderMinute: 0,
            anchorDayOfMonth: anchorDay,
            notes: notesText.trimmingCharacters(in: .whitespacesAndNewlines)
        )

        isSubmitting = true
        defer { isSubmitting = false }

        let ok: Bool
        if let editingTask {
            ok = await viewModel.updateTask(before: editingTask, after: draft)
        } else {
            ok = await viewModel.createTask(draft)
        }

        if ok {
            onSaved?(draft)
            dismiss()
        }
    }
}
