import SwiftUI

/// 【职责说明】：维保方案模板库浏览与管理分区视图，支持按品类/关键词浏览 26+ 模板、启停开关、一键下发计划及新建/编辑/删除模板。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 原型模板目录消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct MaintenanceTemplateLibrarySection: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    @Bindable private var viewModel: MaintenanceViewModel
    private let onDeployTemplate: (MaintenanceTemplateEntity) -> Void
    private let onCreateTemplate: () -> Void
    private let onEditTemplate: (MaintenanceTemplateEntity) -> Void
    private let onRequestDeleteTemplate: (MaintenanceTemplateEntity) -> Void

    /// 【业务意图】：构造模板库浏览管理分区。
    /// 【边界条件】：支持内置模板停用/恢复与自定义模板全生命周期。
    /// 【副作用说明】：操作均通过 `MaintenanceViewModel` 经 `CommandDispatcher` 执行。
    public init(
        viewModel: MaintenanceViewModel,
        onDeployTemplate: @escaping (MaintenanceTemplateEntity) -> Void,
        onCreateTemplate: @escaping () -> Void,
        onEditTemplate: @escaping (MaintenanceTemplateEntity) -> Void,
        onRequestDeleteTemplate: @escaping (MaintenanceTemplateEntity) -> Void
    ) {
        self.viewModel = viewModel
        self.onDeployTemplate = onDeployTemplate
        self.onCreateTemplate = onCreateTemplate
        self.onEditTemplate = onEditTemplate
        self.onRequestDeleteTemplate = onRequestDeleteTemplate
    }

    /// 【业务意图】：渲染模板库搜索框、品类芯片栏、内置恢复入口及全部模板卡片列表。
    /// 【边界条件】：无匹配结果时显示友好提示。
    /// 【副作用说明】：无直接写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let filtered = viewModel.filteredTemplates
        let enabledCount = viewModel.templates.filter(\.isEnabled).count

        VStack(alignment: .leading, spacing: spacing.md) {
            BlueprintCard(
                figureCode: "TPL-LIB",
                title: "维保方案模板库",
                badgeText: "\(enabledCount)/\(viewModel.templates.count) 启用",
                badgeTone: .patina
            ) {
                VStack(alignment: .leading, spacing: spacing.sm) {
                    BlueprintSearchBar(
                        text: $viewModel.templateSearchText,
                        code: "TPL",
                        placeholder: "搜索滤芯、油烟机、车辆、绿植或耗材..."
                    )

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: spacing.xs) {
                            BlueprintTagChip(
                                code: "ALL",
                                title: "全部(\(viewModel.templates.count))",
                                isSelected: viewModel.selectedTemplateCategory == nil
                            ) {
                                viewModel.selectedTemplateCategory = nil
                            }
                            ForEach(MaintenanceCategory.allCases) { cat in
                                let count = viewModel.templates.filter { $0.category == cat }.count
                                if count > 0 {
                                    BlueprintTagChip(
                                        code: cat.shortCode,
                                        title: "\(cat.displayName)(\(count))",
                                        systemImage: cat.symbolName,
                                        isSelected: viewModel.selectedTemplateCategory == cat
                                    ) {
                                        viewModel.selectedTemplateCategory = (viewModel.selectedTemplateCategory == cat) ? nil : cat
                                    }
                                }
                            }
                        }
                    }

                    HStack(spacing: spacing.xs) {
                        TactileActionButton(
                            code: "NEW",
                            title: "新建自定义模板",
                            systemImage: HearthSymbolCatalog.Action.add,
                            variant: .primaryCopper,
                            size: .compact
                        ) {
                            onCreateTemplate()
                        }
                        .accessibilityIdentifier("maintenance.template.addButton")

                        TactileActionButton(
                            code: "RST",
                            title: "恢复内置模板",
                            systemImage: HearthSymbolCatalog.Action.refresh,
                            variant: .blueprintOutline,
                            size: .compact
                        ) {
                            Task { @MainActor in
                                await viewModel.restoreBuiltInTemplates()
                            }
                        }
                    }
                }
            }

            if filtered.isEmpty {
                BlueprintEmptyStateView(
                    figureCode: "TPL-0",
                    systemImage: "square.grid.2x2",
                    title: "没有匹配的维保模板",
                    message: "尝试清除检索关键字或切换到其他维保品类。"
                )
            } else {
                VStack(spacing: spacing.sm) {
                    ForEach(filtered) { template in
                        templateCard(template, colors: colors, typo: typo, spacing: spacing)
                    }
                }
            }
        }
    }

    private func templateCard(
        _ template: MaintenanceTemplateEntity,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        BlueprintCard(
            figureCode: template.code,
            title: template.title,
            badgeText: template.isBuiltIn ? "内置 · \(template.category.displayName)" : "自定义 · \(template.category.displayName)",
            badgeTone: template.isEnabled ? (template.isBuiltIn ? .copper : .patina) : .neutral
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                HStack(spacing: spacing.xs) {
                    TechnicalBadge("周期：\(template.defaultRecurrenceRule.displayText)", tone: .brass)
                    TechnicalBadge("约 \(template.estimatedDurationMinutes) 分钟", tone: .neutral)
                    TechnicalBadge("提前 \(template.reminderLeadDays) 天", tone: .neutral)
                }

                if !template.guidanceNote.isEmpty {
                    Text(template.guidanceNote)
                        .font(typo.captionText)
                        .foregroundStyle(colors.mutedInk)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !template.requiredToolsAndConsumables.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(template.requiredToolsAndConsumables, id: \.self) { tool in
                                Text("耗材/工具：\(tool)")
                                    .font(typo.microStamp)
                                    .foregroundStyle(colors.blueprintInk)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(colors.recessedSurface)
                                    .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))
                            }
                        }
                    }
                }

                BlueprintToggleSwitch(
                    code: "USE",
                    title: template.isEnabled ? "已启用（可在推荐中一键下发）" : "已停用（保留模板定义）",
                    isOn: Binding(
                        get: { template.isEnabled },
                        set: { _ in
                            Task { @MainActor in
                                _ = await viewModel.toggleTemplateEnabled(template)
                            }
                        }
                    )
                )

                HStack(spacing: spacing.xs) {
                    TactileActionButton(
                        code: "ISSUE",
                        title: "一键下发为计划",
                        systemImage: "paperplane",
                        variant: .primaryCopper,
                        size: .compact,
                        isDisabled: !template.isEnabled
                    ) {
                        onDeployTemplate(template)
                    }
                    .accessibilityIdentifier("maintenance.template.deploy.\(template.code)")

                    Button {
                        sensory.emit(.buttonTap)
                        onEditTemplate(template)
                    } label: {
                        Image(systemName: HearthSymbolCatalog.Action.edit)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(colors.blueprintInk)
                            .frame(width: 36, height: 36)
                            .background(colors.recessedSurface)
                            .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                    }
                    .buttonStyle(MechanicalPressButtonStyle())
                    .accessibilityLabel("编辑模板 \(template.title)")

                    Button {
                        sensory.emit(.warning)
                        onRequestDeleteTemplate(template)
                    } label: {
                        Image(systemName: HearthSymbolCatalog.Action.clear)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(colors.redPencilAlert)
                            .frame(width: 36, height: 36)
                            .background(colors.redPencilWash)
                            .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                    }
                    .buttonStyle(MechanicalPressButtonStyle())
                    .accessibilityLabel("删除模板 \(template.title)")
                }
            }
            .opacity(template.isEnabled ? 1.0 : 0.72)
        }
    }
}
