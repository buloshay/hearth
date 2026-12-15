import SwiftUI

/// 【职责说明】：维保方案模板新建与编辑蓝图表单视图，支持自定义模板编码、品类、周期、工时、所需耗材与标准作业步骤。
/// 【设计模式】：复合表单视图模式 (Composite Form View) + 命令消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct MaintenanceTemplateEditorSheetView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let viewModel: MaintenanceViewModel
    private let editingTemplate: MaintenanceTemplateEntity?

    @State private var code: String
    @State private var title: String
    @State private var category: MaintenanceCategory
    @State private var unit: RecurrenceUnit
    @State private var interval: Int
    @State private var durationMinutes: Int
    @State private var leadDays: Int
    @State private var toolsText: String
    @State private var guidanceNote: String
    @State private var stepsText: String
    @State private var isEnabled: Bool
    @State private var codeError: String?
    @State private var titleError: String?
    @State private var isSubmitting: Bool = false

    /// 【业务意图】：构造模板新建或编辑抽屉。
    /// 【边界条件】：新建时自动生成唯一自定义模板编码建议。
    /// 【副作用说明】：提交时通过 `SaveMaintenanceTemplateCommand` 入库并支持撤销。
    public init(viewModel: MaintenanceViewModel, editingTemplate: MaintenanceTemplateEntity? = nil) {
        self.viewModel = viewModel
        self.editingTemplate = editingTemplate

        let defaultCode = "TPL-CST-\(Int.random(in: 100...999))"
        _code = State(initialValue: editingTemplate?.code ?? defaultCode)
        _title = State(initialValue: editingTemplate?.title ?? "")
        _category = State(initialValue: editingTemplate?.category ?? .custom)
        _unit = State(initialValue: editingTemplate?.defaultRecurrenceRule.unit ?? .months)
        _interval = State(initialValue: editingTemplate?.defaultRecurrenceRule.interval ?? 3)
        _durationMinutes = State(initialValue: editingTemplate?.estimatedDurationMinutes ?? 25)
        _leadDays = State(initialValue: editingTemplate?.reminderLeadDays ?? 7)
        _toolsText = State(initialValue: editingTemplate?.requiredToolsAndConsumables.joined(separator: "、") ?? "")
        _guidanceNote = State(initialValue: editingTemplate?.guidanceNote ?? "")
        _stepsText = State(initialValue: editingTemplate?.checklistSteps.joined(separator: "\n") ?? "")
        _isEnabled = State(initialValue: editingTemplate?.isEnabled ?? true)
    }

    /// 【业务意图】：渲染模板参数录入表单。
    /// 【边界条件】：编码与标题均做非空检验。
    /// 【副作用说明】：无直接写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: editingTemplate == nil ? "TPL-NEW" : "TPL-EDIT",
                title: editingTemplate == nil ? "新建维保模板" : "编辑维保模板",
                subtitle: "沉淀家庭高频打理方案，支持一键下发为周期计划",
                primaryActionTitle: "保存模板",
                primaryAccessibilityID: "maintenanceTemplateEditor.submitButton",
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
                    BlueprintCard(figureCode: "TPL-SPEC", title: "模板定义与周期") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            BlueprintTextField(
                                code: "CODE",
                                title: "模板工程编码",
                                text: $code,
                                placeholder: "例如：TPL-CST-001",
                                errorMessage: codeError,
                                autocapitalization: .characters
                            )

                            BlueprintTextField(
                                code: "NAME",
                                title: "模板名称",
                                text: $title,
                                placeholder: "例如：鱼缸过滤棉清洗与换水",
                                errorMessage: titleError,
                                accessibilityID: "maintenanceTemplateEditor.titleField"
                            )

                            VStack(alignment: .leading, spacing: 6) {
                                Text("CATEGORY // 归属品类")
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

                            BlueprintSegmentedControl(
                                options: RecurrenceUnit.allCases.map {
                                    BlueprintSegmentOption(value: $0, code: $0.shortCode, title: $0.displayUnitLabel)
                                },
                                selection: $unit
                            )

                            BlueprintStepperField(
                                code: "STEP",
                                title: "默认周期步长",
                                value: $interval,
                                in: 1...365,
                                step: 1,
                                unitLabel: unit.displayUnitLabel
                            )

                            BlueprintStepperField(
                                code: "TIME",
                                title: "预计耗时",
                                value: $durationMinutes,
                                in: 5...240,
                                step: 5,
                                unitLabel: "分钟"
                            )

                            BlueprintStepperField(
                                code: "LEAD",
                                title: "默认提前提醒",
                                value: $leadDays,
                                in: 0...90,
                                step: 1,
                                unitLabel: "天"
                            )

                            BlueprintToggleSwitch(
                                code: "ON",
                                title: "启用此模板",
                                isOn: $isEnabled
                            )
                        }
                    }

                    BlueprintCard(figureCode: "TPL-BODY", title: "耗材说明、提示与步骤") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            BlueprintTextField(
                                code: "TOOL",
                                title: "所需工具与耗材（顿号或逗号分隔）",
                                text: $toolsText,
                                placeholder: "例如：过滤棉、除氯剂、虹吸管"
                            )

                            BlueprintTextEditor(
                                code: "TIP",
                                title: "维保提示文案",
                                text: $guidanceNote,
                                placeholder: "说明关键安全注意事项或判断标准",
                                minHeight: 88
                            )

                            BlueprintTextEditor(
                                code: "STEP",
                                title: "标准检查步骤（每行一步）",
                                text: $stepsText,
                                placeholder: "步骤一：...\n步骤二：...",
                                minHeight: 112
                            )
                        }
                    }

                    TactileActionButton(
                        code: "SAVE",
                        title: "保存到维保模板库",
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

    private func submit() async {
        codeError = nil
        titleError = nil
        let trimmedCode = code.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmedCode.isEmpty {
            codeError = "请输入模板编码"
            sensory.emit(.warning)
            return
        }
        if trimmedTitle.isEmpty {
            titleError = "请输入模板名称"
            sensory.emit(.warning)
            return
        }

        let now = viewModel.container.clock.now()
        let draft = MaintenanceTemplateEntity(
            id: editingTemplate?.id ?? viewModel.container.idGenerator.nextID(),
            code: trimmedCode.uppercased(),
            title: trimmedTitle,
            category: category,
            defaultRecurrenceRule: MaintenanceRecurrenceRule(unit: unit, interval: interval),
            estimatedDurationMinutes: durationMinutes,
            reminderLeadDays: leadDays,
            guidanceNote: guidanceNote.trimmingCharacters(in: .whitespacesAndNewlines),
            requiredToolsAndConsumables: MaintenanceValidator.parseLines(from: toolsText, splitCommas: true),
            checklistSteps: MaintenanceValidator.parseLines(from: stepsText, splitCommas: false),
            suggestedAssetCategories: editingTemplate?.suggestedAssetCategories ?? [],
            isBuiltIn: editingTemplate?.isBuiltIn ?? false,
            isEnabled: isEnabled,
            createdAt: editingTemplate?.createdAt ?? now,
            updatedAt: now
        )

        isSubmitting = true
        defer { isSubmitting = false }

        if await viewModel.saveTemplate(draft, previous: editingTemplate) {
            dismiss()
        }
    }
}
