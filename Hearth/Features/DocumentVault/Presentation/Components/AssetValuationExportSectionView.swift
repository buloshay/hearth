import SwiftUI

/// 【职责说明】：资产估值与保险报告工作台片段，全面呈现取得成本/当前残值/重置成本/建议投保额多口径汇总、历史快照走势图、PDF+CSV 双格式导出与五维分布分解视图。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 外观消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct AssetValuationExportSectionView: View {
    @Environment(\.hearthTheme) private var theme

    private let viewModel: DocumentVaultViewModel
    private let onExportInventory: () -> Void
    private let onExportInsuranceTCO: () -> Void
    private let onOpenExportStudio: (ValuationExportReportKind) -> Void

    /// 【业务意图】：构造完整实装的资产估值与报告导出工作台片段。
    /// 【边界条件】：`onOpenExportStudio` 支持传入预设报告类型（含 CSV、资产清单 PDF、保险估值报告 PDF）；不传时默认沿用保险估值报告。
    /// 【副作用说明】：无直接持久化写入副作用。
    public init(
        viewModel: DocumentVaultViewModel,
        onExportInventory: @escaping () -> Void,
        onExportInsuranceTCO: @escaping () -> Void,
        onOpenExportStudio: @escaping (ValuationExportReportKind) -> Void = { _ in }
    ) {
        self.viewModel = viewModel
        self.onExportInventory = onExportInventory
        self.onExportInsuranceTCO = onExportInsuranceTCO
        self.onOpenExportStudio = onOpenExportStudio
    }

    /// 【业务意图】：渲染多口径估值总览卡、快照趋势卡、PDF/CSV 导出控制面板与五维聚合分解视图。
    /// 【边界条件】：空台账时引导用户录入资产或装载示范数据。
    /// 【副作用说明】：无直接持久化写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let report = viewModel.valuationReport

        VStack(alignment: .leading, spacing: spacing.md) {
            // 卡 1：多口径家庭资产估值与投保基准仪表盘
            BlueprintCard(
                figureCode: "VAL-01",
                title: "全屋多口径估值与投保测算",
                subtitle: "取得成本 / 当前残值 / 重置成本 / 建议投保额（\(report.baseCurrencyCode)）",
                badgeText: report.reportCode,
                badgeTone: .copper
            ) {
                VStack(alignment: .leading, spacing: spacing.sm) {
                    HStack(spacing: spacing.xs) {
                        MetricReadout(
                            code: "ACQ",
                            label: "取得成本原值",
                            value: report.totalOriginalValue.formattedDisplay,
                            footnote: "在册 \(report.includedAssetCount) 件 · \(report.roomCount) 空间"
                        )
                        MetricReadout(
                            code: "RESIDUAL",
                            label: "当前折旧残值",
                            value: report.totalResidualValue.formattedDisplay,
                            footnote: "累计折旧 \(report.totalAccumulatedDepreciation.formattedDisplay)",
                            tone: .patina
                        )
                    }

                    HStack(spacing: spacing.xs) {
                        MetricReadout(
                            code: "REPLACE",
                            label: "当前重置成本",
                            value: report.totalReplacementCost.formattedDisplay,
                            footnote: "维保+报修 \(MonetaryAmount(minorUnits: report.totalMaintenanceSpend.minorUnits + report.totalRepairSpend.minorUnits, currencyCode: report.baseCurrencyCode).formattedDisplay)"
                        )
                        MetricReadout(
                            code: "INS-SUM",
                            label: "建议投保总额",
                            value: report.recommendedInsuredTotal.formattedDisplay,
                            accentCopper: true,
                            footnote: "\(report.insuranceTier.displayName) · 净 TCO \(report.totalTCO.formattedDisplay)"
                        )
                    }

                    BlueprintLinearGauge(
                        code: "RET-RATE",
                        title: "全屋资产净值保留率",
                        valueText: "\(Int((report.retentionRatio * 100).rounded()))%",
                        progress: report.retentionRatio,
                        warningThreshold: 0.35,
                        tone: report.retentionRatio >= 0.5 ? .patina : .brass
                    )

                    // 投保档位与币种快捷切换
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: spacing.xs) {
                            ForEach(InsuranceCoverageTier.allCases) { tier in
                                BlueprintTagChip(
                                    code: tier.shortCode,
                                    title: tier.displayName,
                                    isSelected: viewModel.valuationInsuranceTier == tier
                                ) {
                                    viewModel.valuationInsuranceTier = tier
                                }
                            }
                            ForEach(viewModel.availableValuationCurrencies.prefix(4)) { entry in
                                BlueprintTagChip(
                                    code: "FX",
                                    title: entry.currencyCode,
                                    isSelected: viewModel.valuationBaseCurrencyCode == entry.currencyCode
                                ) {
                                    viewModel.valuationBaseCurrencyCode = entry.currencyCode
                                }
                            }
                        }
                    }

                    if report.zeroPricedAssetCount > 0 || report.currencyBreakdowns.count > 1 {
                        HStack(spacing: spacing.xs) {
                            if report.zeroPricedAssetCount > 0 {
                                TechnicalBadge("零价/赠品 \(report.zeroPricedAssetCount) 件", tone: .brass)
                            }
                            if report.currencyBreakdowns.count > 1 {
                                TechnicalBadge("混合多币种自动折算", tone: .patina)
                            }
                        }
                    }

                    BlueprintToggleSwitch(
                        code: "ARC",
                        title: "将已归档退隐资产纳入估值统计",
                        subtitle: "当前共有 \(report.excludedArchivedCount) 件已归档资产未计入在役估值",
                        isOn: Binding(
                            get: { viewModel.includeArchivedInValuation },
                            set: { viewModel.includeArchivedInValuation = $0 }
                        )
                    )
                }
            }

            // 卡 2：历史估值快照与趋势折线图
            ValuationTrendChartCard(
                snapshots: viewModel.valuationSnapshots,
                trendSummary: viewModel.valuationTrendSummary,
                selectedRange: Binding(
                    get: { viewModel.valuationTrendRange },
                    set: { viewModel.valuationTrendRange = $0 }
                ),
                onCaptureSnapshot: {
                    Task { @MainActor in
                        await viewModel.captureValuationSnapshot()
                    }
                },
                onDeleteSnapshot: { snap in
                    Task { @MainActor in
                        await viewModel.deleteValuationSnapshot(snap)
                    }
                }
            )

            // 卡 3：家庭资产清单（PDF/CSV）与保险估值报告导出入口
            BlueprintCard(
                figureCode: "EXP-HUB",
                title: "清单与保险估值报告导出",
                subtitle: "预览口径 → 分阶段生成 → 系统分享与「文件」App 落盘",
                badgeText: "PDF + CSV",
                badgeTone: .patina
            ) {
                VStack(spacing: spacing.xs) {
                    if viewModel.valuationExportPhase.isRunning {
                        BlueprintLinearGauge(
                            code: "BUSY",
                            title: viewModel.valuationExportPhase.statusDescription,
                            valueText: "\(Int((viewModel.valuationExportPhase.progressValue * 100).rounded()))%",
                            progress: viewModel.valuationExportPhase.progressValue,
                            tone: .copper
                        )
                    }

                    TactileActionButton(
                        code: "STUDIO",
                        title: "打开预览与自定义导出工作室",
                        systemImage: "slider.horizontal.below.rectangle",
                        variant: .primaryCopper,
                        size: .large
                    ) {
                        onOpenExportStudio(.insuranceValuationReport)
                    }
                    .accessibilityIdentifier("valuation.openExportStudioButton")

                    HStack(spacing: spacing.xs) {
                        TactileActionButton(
                            code: "INV-PDF",
                            title: "资产清单 PDF",
                            systemImage: "list.bullet.rectangle.portrait",
                            variant: .blueprintOutline,
                            size: .compact
                        ) {
                            onExportInventory()
                        }
                        .accessibilityIdentifier("valuation.exportInventoryButton")

                        TactileActionButton(
                            code: "INV-CSV",
                            title: "资产清单 CSV",
                            systemImage: "tablecells",
                            variant: .blueprintOutline,
                            size: .compact
                        ) {
                            onOpenExportStudio(.assetInventoryCSV)
                        }
                        .accessibilityIdentifier("valuation.exportCSVButton")
                    }

                    TactileActionButton(
                        code: "INS-PDF",
                        title: "生成保险估值报告（含凭证附件引用页）",
                        systemImage: "doc.richtext",
                        variant: .blueprintOutline,
                        size: .regular
                    ) {
                        onExportInsuranceTCO()
                    }
                    .accessibilityIdentifier("valuation.exportTCOReportButton")
                }
            }

            if report.includedAssetCount == 0 {
                BlueprintEmptyStateView(
                    figureCode: "VAL-00",
                    systemImage: "chart.bar.doc.horizontal",
                    title: "暂无可核算的家庭资产",
                    message: "请先在「02 资产」录入物品购入价与折旧方案，或一键装载示范家庭蓝图体验全屋估值与保险报告。",
                    primaryActionTitle: "装载家庭示例数据",
                    primaryActionCode: "SEED",
                    primaryActionSymbol: "tray.and.arrow.down"
                ) {
                    Task { @MainActor in
                        await viewModel.loadSampleData()
                    }
                }
            } else {
                // 卡 4：五维分解视图（按房间 / 按品类 / 按保修 / 按维保 / 逐件明细）
                let scopeBinding = Binding<ValuationBreakdownScope>(
                    get: { viewModel.valuationScope },
                    set: { viewModel.valuationScope = $0 }
                )

                BlueprintSegmentedControl(
                    options: ValuationBreakdownScope.allCases.map {
                        BlueprintSegmentOption(
                            value: $0,
                            title: $0.title,
                            accessibilityID: "valuation.scope.\($0.rawValue)"
                        )
                    },
                    selection: scopeBinding
                )
                .accessibilityIdentifier("valuation.breakdownScopeControl")

                breakdownContentCard(report: report, colors: colors, typo: typo, spacing: spacing)
            }
        }
    }

    @ViewBuilder
    private func breakdownContentCard(
        report: HouseholdInsuranceValuationReport,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        switch viewModel.valuationScope {
        case .byRoom:
            BlueprintCard(
                figureCode: "VAL-RM",
                title: "按房间汇总资产估值与投保额",
                badgeText: "\(report.roomBreakdowns.count) 空间",
                badgeTone: .patina
            ) {
                VStack(spacing: 0) {
                    ForEach(Array(report.roomBreakdowns.enumerated()), id: \.element.id) { idx, room in
                        BlueprintListCell(
                            indexCode: String(format: "R%02d", idx + 1),
                            title: "\(room.roomName)（\(room.assetCount) 件）",
                            subtitle: "原值 \(room.originalTotal.formattedDisplay) · 残值 \(room.residualTotal.formattedDisplay) · 重置 \(room.replacementTotal.formattedDisplay)",
                            trailingValue: "保额 \(room.recommendedInsuredTotal.formattedDisplay)",
                            badgeText: "\(Int((room.retentionRatio * 100).rounded()))% 留存",
                            badgeTone: room.retentionRatio >= 0.5 ? .patina : .brass,
                            showsChevron: false,
                            showsDivider: idx < report.roomBreakdowns.count - 1
                        )
                    }
                }
            }

        case .byCategory:
            BlueprintCard(
                figureCode: "VAL-CAT",
                title: "按资产品类聚合估值与投保额",
                badgeText: "\(report.categoryBreakdowns.count) 品类",
                badgeTone: .copper
            ) {
                VStack(spacing: 0) {
                    ForEach(Array(report.categoryBreakdowns.enumerated()), id: \.element.id) { idx, cat in
                        BlueprintListCell(
                            indexCode: String(format: "C%02d", idx + 1),
                            title: "\(HearthSymbolCatalog.label(for: cat.category))（\(cat.assetCount) 件）",
                            subtitle: "原值 \(cat.originalTotal.formattedDisplay) · 残值 \(cat.residualTotal.formattedDisplay) · 重置 \(cat.replacementTotal.formattedDisplay)",
                            trailingValue: "保额 \(cat.recommendedInsuredTotal.formattedDisplay)",
                            badgeText: "\(Int((cat.retentionRatio * 100).rounded()))% 留存",
                            badgeTone: cat.retentionRatio >= 0.5 ? .patina : .brass,
                            showsChevron: false,
                            showsDivider: idx < report.categoryBreakdowns.count - 1
                        )
                    }
                }
            }

        case .byWarranty:
            BlueprintCard(
                figureCode: "VAL-WRT",
                title: "按保修保障状态聚合估值",
                badgeText: "\(report.warrantyStatusBreakdowns.count) 状态",
                badgeTone: .patina
            ) {
                VStack(spacing: 0) {
                    ForEach(Array(report.warrantyStatusBreakdowns.enumerated()), id: \.element.id) { idx, row in
                        let label = warrantyStateLabel(row.state)
                        let tone: TechnicalBadge.Tone = (row.state == .active || row.state == .extended)
                            ? .patina
                            : (row.state == .expiringSoon ? .brass : .neutral)
                        BlueprintListCell(
                            indexCode: String(format: "W%02d", idx + 1),
                            title: "\(label)（\(row.assetCount) 件）",
                            subtitle: "取得成本 \(row.originalTotal.formattedDisplay) · 残值 \(row.residualTotal.formattedDisplay) · 重置 \(row.replacementTotal.formattedDisplay)",
                            trailingValue: "保额 \(row.recommendedInsuredTotal.formattedDisplay)",
                            badgeText: label,
                            badgeTone: tone,
                            showsChevron: false,
                            showsDivider: idx < report.warrantyStatusBreakdowns.count - 1
                        )
                    }
                }
            }

        case .byMaintenanceHealth:
            BlueprintCard(
                figureCode: "VAL-MNT",
                title: "按维保健康度聚合资产风险",
                badgeText: "\(report.maintenanceHealthBreakdowns.count) 档",
                badgeTone: .brass
            ) {
                VStack(spacing: 0) {
                    ForEach(Array(report.maintenanceHealthBreakdowns.enumerated()), id: \.element.id) { idx, row in
                        let tone: TechnicalBadge.Tone = row.tier == .healthy
                            ? .patina
                            : (row.tier == .overdue ? .alert : (row.tier == .attention ? .brass : .neutral))
                        BlueprintListCell(
                            indexCode: row.tier.shortCode,
                            title: "\(row.tier.displayName)（\(row.assetCount) 件）",
                            subtitle: "取得成本 \(row.originalTotal.formattedDisplay) · 残值 \(row.residualTotal.formattedDisplay) · 重置 \(row.replacementTotal.formattedDisplay)",
                            trailingValue: "保额 \(row.recommendedInsuredTotal.formattedDisplay)",
                            badgeText: "\(row.assetCount) 件",
                            badgeTone: tone,
                            showsChevron: false,
                            showsDivider: idx < report.maintenanceHealthBreakdowns.count - 1
                        )
                    }
                }
            }

        case .byAsset:
            let assetItems = viewModel.sortedValuationAssets
            BlueprintCard(
                figureCode: "VAL-AST",
                title: "逐件资产多口径与 TCO 明细",
                badgeText: viewModel.valuationAssetSort.shortCode,
                badgeTone: .copper
            ) {
                VStack(alignment: .leading, spacing: spacing.sm) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: spacing.xs) {
                            Text("排序")
                                .font(typo.microStamp)
                                .foregroundStyle(colors.mutedInk)
                            ForEach(ValuationAssetSortOption.allCases, id: \.rawValue) { sort in
                                BlueprintTagChip(
                                    code: sort.shortCode,
                                    title: sort.title,
                                    isSelected: viewModel.valuationAssetSort == sort
                                ) {
                                    viewModel.valuationAssetSort = sort
                                }
                            }
                        }
                    }

                    VStack(spacing: 0) {
                        ForEach(Array(assetItems.enumerated()), id: \.element.id) { idx, item in
                            let docSummary = item.attachedDocumentCount > 0 ? "\(item.attachedDocumentCount)份凭证" : "无凭证"
                            BlueprintListCell(
                                indexCode: String(format: "%02d", idx + 1),
                                title: item.asset.name,
                                subtitle: "\(item.roomName) · 残值 \(item.residualValue.formattedDisplay) · 重置 \(item.replacementCost.formattedDisplay) · \(docSummary)",
                                trailingValue: "保额 \(item.recommendedInsuredValue.formattedDisplay)",
                                badgeText: item.isUnderActiveWarranty ? "在保" : "过保/无",
                                badgeTone: item.isUnderActiveWarranty ? .patina : .neutral,
                                showsChevron: false,
                                showsDivider: idx < assetItems.count - 1
                            )
                        }
                    }
                }
            }
        }
    }

    private func warrantyStateLabel(_ state: WarrantyCoverageState) -> String {
        switch state {
        case .active: return "在保中"
        case .expiringSoon: return "临期预警"
        case .expired: return "已过期"
        case .extended: return "延保中"
        case .noWarranty: return "无保修"
        }
    }
}
