import SwiftUI

/// 【职责说明】：维保计划快捷改期蓝图抽屉，提供 +1天 / +3天 / +7天 / +1月 快捷顺延芯片、精准日期选择器及锚定日同步选项。
/// 【设计模式】：复合表单视图模式 (Composite Form View) + 命令消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct MaintenanceRescheduleSheetView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let task: MaintenanceTaskEntity
    private let viewModel: MaintenanceViewModel

    @State private var targetDate: Date
    @State private var updateAnchor: Bool = true
    @State private var noteText: String = ""
    @State private var isSubmitting: Bool = false

    /// 【业务意图】：构造快捷改期表单。
    /// 【边界条件】：默认预填原截止日期向后顺延 3 天（若无截止日则以今日 +3 天）。
    /// 【副作用说明】：提交时通过 `MaintenanceViewModel` 调度 `RescheduleMaintenanceTaskCommand`。
    public init(task: MaintenanceTaskEntity, viewModel: MaintenanceViewModel) {
        self.task = task
        self.viewModel = viewModel
        let base = max(task.nextDueDate ?? viewModel.container.clock.now(), viewModel.container.clock.now())
        let suggested = Calendar(identifier: .gregorian).date(byAdding: .day, value: 3, to: base) ?? base
        _targetDate = State(initialValue: suggested)
    }

    /// 【业务意图】：渲染快捷偏移芯片、日历选择、锚定开关与改期备注。
    /// 【边界条件】：自适应明暗主题。
    /// 【副作用说明】：无直接持久化副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: "MNT-MOVE",
                title: "调整计划执行日期",
                subtitle: task.title,
                primaryActionTitle: "确认改期",
                primaryAccessibilityID: "maintenanceReschedule.submitButton",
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
                    BlueprintCard(figureCode: "OFFSET", title: "快捷顺延预设") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: spacing.xs) {
                                    offsetChip(title: "+1 天", unit: .day, value: 1)
                                    offsetChip(title: "+3 天", unit: .day, value: 3)
                                    offsetChip(title: "+7 天", unit: .day, value: 7)
                                    offsetChip(title: "+14 天", unit: .day, value: 14)
                                    offsetChip(title: "+1 个月", unit: .month, value: 1)
                                }
                            }

                            HStack {
                                Text("新的计划到期日")
                                    .font(typo.bodyStrong)
                                    .foregroundStyle(colors.blueprintInk)
                                Spacer()
                                DatePicker(
                                    "目标到期日",
                                    selection: $targetDate,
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
                                code: "ANCHOR",
                                title: "同步调整每月固定锚定日",
                                subtitle: "开启后，未来按月/季/年顺延将优先对齐新日期对应的日号。",
                                isOn: $updateAnchor
                            )
                        }
                    }

                    BlueprintTextEditor(
                        code: "REASON",
                        title: "改期说明（可选）",
                        text: $noteText,
                        placeholder: "例如：网购滤芯物流延迟，预计周末收货后更换"
                    )

                    TactileActionButton(
                        code: "SAVE",
                        title: "保存改期并更新提醒",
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

    private func offsetChip(title: String, unit: Calendar.Component, value: Int) -> some View {
        BlueprintTagChip(code: "SHIFT", title: title, isSelected: false) {
            let base = viewModel.container.clock.now()
            targetDate = Calendar(identifier: .gregorian).date(byAdding: unit, value: value, to: base) ?? base
        }
    }

    private func submit() async {
        isSubmitting = true
        defer { isSubmitting = false }
        let ok = await viewModel.rescheduleTask(
            task,
            to: targetDate,
            updateAnchor: updateAnchor,
            note: noteText
        )
        if ok {
            dismiss()
        }
    }
}
