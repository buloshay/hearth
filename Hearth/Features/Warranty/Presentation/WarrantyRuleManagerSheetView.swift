import SwiftUI

/// 【职责说明】：保修规则引擎目录与自定义覆盖管理抽屉，支持浏览内置法定三包/品牌标准并新增或重置自定义品类/品牌规则。
/// 【设计模式】：表单视图 + 规则目录消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public struct WarrantyRuleManagerSheetView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let viewModel: WarrantyViewModel

    @State private var selectedCategory: AssetCategory = .appliance
    @State private var brandPattern: String = ""
    @State private var statutoryMonths: Int = 24
    @State private var defaultExtendedMonths: Int = 0
    @State private var providerName: String = ""
    @State private var supportContact: String = ""
    @State private var summaryText: String = ""

    /// 【业务意图】：构造保修规则引擎管理视图。
    /// 【边界条件】：所有规则实时来自 `WarrantyViewModel.rules`。
    /// 【副作用说明】：保存/删除规则时实时持久化到规则目录。
    public init(viewModel: WarrantyViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let customRules = viewModel.rules.filter { !$0.isBuiltIn }
        let builtInRules = viewModel.rules.filter { $0.isBuiltIn }

        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: "RULE-LIB",
                title: "保修规则引擎配置",
                subtitle: "内置法定三包与品牌标准，支持按品类或品牌自定义覆盖",
                primaryActionTitle: "完成",
                onDismiss: { dismiss() },
                onPrimaryAction: { dismiss() }
            )
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.md)
            .padding(.bottom, spacing.xs)

            Rectangle()
                .fill(colors.hairlineBorder)
                .frame(height: spacing.hairlineWidth)

            ScrollView {
                VStack(alignment: .leading, spacing: spacing.md) {
                    BlueprintCard(figureCode: "RULE+", title: "新增或覆盖自定义保修规则") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            Text("CATEGORY // 目标资产品类")
                                .font(typo.microStamp)
                                .foregroundStyle(colors.hearthCopper)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: spacing.xs) {
                                    ForEach(AssetCategory.allCases, id: \.rawValue) { cat in
                                        BlueprintTagChip(
                                            title: HearthSymbolCatalog.label(for: cat),
                                            systemImage: HearthSymbolCatalog.symbol(for: cat),
                                            isSelected: selectedCategory == cat
                                        ) {
                                            selectedCategory = cat
                                        }
                                    }
                                }
                            }

                            BlueprintTextField(
                                code: "BRD",
                                title: "品牌关键字（留空表示覆盖该品类法定基线）",
                                text: $brandPattern,
                                placeholder: "例如：西门子 / Apple / 留空覆盖全品类"
                            )

                            BlueprintStepperField(
                                code: "STAT",
                                title: "法定/原厂标准保修月数",
                                value: $statutoryMonths,
                                in: 0...WarrantyValidator.maxDurationMonths,
                                step: 6,
                                unitLabel: "月"
                            )

                            BlueprintStepperField(
                                code: "EXT",
                                title: "默认附加延保月数",
                                value: $defaultExtendedMonths,
                                in: 0...240,
                                step: 6,
                                unitLabel: "月"
                            )

                            BlueprintTextField(
                                code: "ORG",
                                title: "默认承保方名称",
                                text: $providerName,
                                placeholder: "例如：京东全保修延保"
                            )

                            BlueprintTextField(
                                code: "TEL",
                                title: "默认客服热线",
                                text: $supportContact,
                                placeholder: "例如：400-889-9999",
                                keyboardType: .phonePad
                            )

                            BlueprintTextField(
                                code: "NOTE",
                                title: "条款摘要",
                                text: $summaryText,
                                placeholder: "例如：自定义覆盖为整机保修 3 年 + 延保 2 年"
                            )

                            TactileActionButton(
                                code: "SAVE",
                                title: "保存自定义覆盖规则",
                                systemImage: HearthSymbolCatalog.Action.check,
                                variant: .primaryCopper,
                                size: .regular
                            ) {
                                saveRule()
                            }
                            .accessibilityIdentifier("warrantyRules.saveCustomRuleButton")
                        }
                    }

                    if !customRules.isEmpty {
                        BlueprintCard(
                            figureCode: "OVR",
                            title: "已生效的自定义覆盖规则",
                            badgeText: "\(customRules.count) 条",
                            badgeTone: .copper
                        ) {
                            VStack(spacing: spacing.xs) {
                                ForEach(customRules) { rule in
                                    HStack {
                                        BlueprintListCell(
                                            indexCode: "USR",
                                            title: "\(HearthSymbolCatalog.label(for: rule.category))\(rule.brandPattern.isEmpty ? "（全品类）" : " · \(rule.brandPattern)")",
                                            subtitle: "原厂 \(rule.statutoryMonths)M + 延保 \(rule.defaultExtendedMonths)M · \(rule.defaultProviderName)",
                                            showsChevron: false,
                                            showsDivider: false
                                        )
                                        Button {
                                            viewModel.deleteCustomRule(id: rule.id)
                                        } label: {
                                            Image(systemName: HearthSymbolCatalog.Action.clear)
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundStyle(colors.redPencilAlert)
                                                .frame(width: 32, height: 32)
                                        }
                                        .buttonStyle(MechanicalPressButtonStyle())
                                    }
                                }

                                TactileActionButton(
                                    code: "RST",
                                    title: "恢复全部内置默认规则",
                                    systemImage: HearthSymbolCatalog.Action.refresh,
                                    variant: .destructiveAlert,
                                    size: .compact
                                ) {
                                    viewModel.resetCustomRules()
                                }
                            }
                        }
                    }

                    BlueprintCard(
                        figureCode: "STD",
                        title: "内置法定三包与品牌规则库",
                        badgeText: "\(builtInRules.count) 条",
                        badgeTone: .patina
                    ) {
                        VStack(spacing: 0) {
                            ForEach(Array(builtInRules.enumerated()), id: \.element.id) { idx, rule in
                                BlueprintListCell(
                                    indexCode: rule.brandPattern.isEmpty ? "LAW" : "BRD",
                                    title: rule.brandPattern.isEmpty
                                        ? "\(HearthSymbolCatalog.label(for: rule.category))（法定基准）"
                                        : "\(rule.brandPattern) · \(HearthSymbolCatalog.label(for: rule.category))",
                                    subtitle: rule.coverageSummary,
                                    metaCode: rule.code,
                                    trailingValue: rule.statutoryMonths == 0 ? "无保修" : "\(rule.statutoryMonths)M",
                                    showsChevron: false,
                                    showsDivider: idx < builtInRules.count - 1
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

    private func saveRule() {
        let trimmedBrand = brandPattern.trimmingCharacters(in: .whitespacesAndNewlines)
        let suffix = trimmedBrand.isEmpty ? selectedCategory.rawValue.uppercased() : trimmedBrand.uppercased()
        let code = "RULE-USR-\(suffix)"
        let rule = WarrantyRule(
            id: viewModel.container.idGenerator.nextID(),
            code: code,
            category: selectedCategory,
            brandPattern: trimmedBrand,
            statutoryMonths: statutoryMonths,
            coreComponentMonths: statutoryMonths,
            defaultExtendedMonths: defaultExtendedMonths,
            defaultProviderName: providerName.isEmpty ? "\(trimmedBrand.isEmpty ? HearthSymbolCatalog.label(for: selectedCategory) : trimmedBrand)官方售后" : providerName,
            defaultSupportContact: supportContact,
            coverageSummary: summaryText.isEmpty ? "用户自定义规则：基础 \(statutoryMonths) 个月，延保 \(defaultExtendedMonths) 个月。" : summaryText,
            isBuiltIn: false
        )
        if viewModel.saveCustomRule(rule) {
            brandPattern = ""
            providerName = ""
            supportContact = ""
            summaryText = ""
        }
    }
}
