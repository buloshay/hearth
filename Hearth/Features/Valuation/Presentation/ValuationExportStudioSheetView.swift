import PDFKit
import SwiftUI
import UniformTypeIdentifiers

/// 【职责说明】：家庭资产清单与保险估值报告「预览 → 进度生成 → 系统分享 / 存至文件」全流程导出工作台模态页，可从资产 Tab 与文档库双向唤起。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 向导流程视图。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，所有计算和写盘委托给 `ValuationExportStudioViewModel`。
public struct ValuationExportStudioSheetView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    @State private var viewModel: ValuationExportStudioViewModel
    @State private var isShowingFileExporter: Bool = false
    @State private var activeFileDocument: BlueprintExportFileDocument?
    @State private var activeFileContentType: UTType = .pdf
    @State private var activeSuggestedName: String = "Hearth-Report"

    /// 【业务意图】：使用容器与初始报告类型构建导出工作室弹窗。
    /// 【边界条件】：默认自动加载全屋最新台账与凭证数据。
    /// 【副作用说明】：挂载时执行异步预览加载。
    public init(
        container: AppDependencyContainer,
        initialKind: ValuationExportReportKind = .insuranceValuationReport,
        initialOptions: ValuationExportOptions = ValuationExportOptions()
    ) {
        self._viewModel = State(
            initialValue: ValuationExportStudioViewModel(
                container: container,
                initialKind: initialKind,
                initialOptions: initialOptions
            )
        )
    }

    /// 【业务意图】：渲染配置与实时口径预览阶段、生成进度条阶段与 PDF/CSV 成品预览分享落盘阶段。
    /// 【边界条件】：无外部资产或字体依赖，支持「系统分享」与「存至“文件”App」双出口。
    /// 【副作用说明】：点击导出生成临时分享文件，点击存至文件调起原生 `fileExporter`。
    public var body: some View {
        let colors = theme.makeColors()
        let spacing = theme.makeSpacing()

        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: viewModel.selectedKind.shortCode,
                title: "资产估值与报告导出工作室",
                subtitle: "实时口径预览 · 工业蓝图 PDF / UTF-8 CSV · 分享与文件落盘",
                onDismiss: { dismiss() }
            )
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.md)
            .padding(.bottom, spacing.xs)
            .accessibilityIdentifier("exportStudio.header")

            if case .completed(let artifact) = viewModel.phase {
                completedArtifactView(artifact: artifact, colors: colors, spacing: spacing)
            } else {
                configurationAndProgressView(colors: colors, spacing: spacing)
            }
        }
        .task {
            await viewModel.reloadPreview()
        }
        .fileExporter(
            isPresented: $isShowingFileExporter,
            document: activeFileDocument,
            contentType: activeFileContentType,
            defaultFilename: activeSuggestedName
        ) { result in
            switch result {
            case .success:
                sensory.emit(.taskComplete)
                viewModel.container.toastCenter.show(
                    code: "FILES",
                    message: "已保存至「文件」App",
                    tone: .success
                )
            case .failure(let error):
                viewModel.container.toastCenter.show(
                    code: "ERR",
                    message: "写入文件失败：\(error.localizedDescription)",
                    tone: .error
                )
            }
        }
    }

    // MARK: - 配置与实时口径预览阶段

    @ViewBuilder
    private func configurationAndProgressView(
        colors: BlueprintColorTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let report = viewModel.previewReport

        ScrollView {
            VStack(alignment: .leading, spacing: spacing.md) {
                // 1. 导出报告类型切换
                BlueprintCard(
                    figureCode: "STEP-01",
                    title: "选择导出报告类型与格式",
                    badgeText: viewModel.selectedKind.fileFormat.fileExtension.uppercased(),
                    badgeTone: .copper
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        BlueprintSegmentedControl(
                            options: ValuationExportReportKind.studioPrimaryKinds.map { kind in
                                BlueprintSegmentOption(value: kind, title: shortTitle(for: kind))
                            },
                            selection: Binding(
                                get: { viewModel.selectedKind },
                                set: { viewModel.selectedKind = $0 }
                            )
                        )
                        .accessibilityIdentifier("exportStudio.kindSegmentedControl")

                        Text(kindDescription(viewModel.selectedKind))
                            .font(theme.makeTypography().captionText)
                            .foregroundStyle(colors.mutedInk)
                    }
                }

                // 2. 实时多口径预览摘要
                BlueprintCard(
                    figureCode: "PREVIEW",
                    title: "实时多口径估算预览（\(report.reportCode)）",
                    subtitle: "按当前台账、折旧曲线与凭证索引即时核算",
                    badgeText: "\(report.includedAssetCount) ITEMS",
                    badgeTone: .patina
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        HStack(spacing: spacing.xs) {
                            MetricReadout(
                                code: "ACQ",
                                label: "取得成本",
                                value: report.totalOriginalValue.formattedDisplay
                            )
                            MetricReadout(
                                code: "RES",
                                label: "当前残值",
                                value: report.totalResidualValue.formattedDisplay,
                                tone: .patina
                            )
                        }
                        HStack(spacing: spacing.xs) {
                            MetricReadout(
                                code: "REP",
                                label: "重置成本",
                                value: report.totalReplacementCost.formattedDisplay
                            )
                            MetricReadout(
                                code: "INS",
                                label: "建议投保总额",
                                value: report.recommendedInsuredTotal.formattedDisplay,
                                accentCopper: true
                            )
                        }

                        if report.zeroPricedAssetCount > 0 || !report.unsupportedCurrencyCodes.isEmpty {
                            HStack(spacing: spacing.xs) {
                                if report.zeroPricedAssetCount > 0 {
                                    TechnicalBadge("零价/赠品 \(report.zeroPricedAssetCount) 件", tone: .brass)
                                }
                                if !report.unsupportedCurrencyCodes.isEmpty {
                                    TechnicalBadge("未识别外币: \(report.unsupportedCurrencyCodes.joined(separator: ","))", tone: .copper)
                                }
                            }
                        }
                    }
                }

                // 3. 估值口径与附加参数配置
                BlueprintCard(
                    figureCode: "STEP-02",
                    title: "核算口径与文档附录配置",
                    badgeText: viewModel.options.baseCurrencyCode,
                    badgeTone: .neutral
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        BlueprintTextField(
                            code: "HOME",
                            title: "家庭 / 档案抬头名称",
                            text: Binding(
                                get: { viewModel.options.householdName },
                                set: { viewModel.options.householdName = $0 }
                            ),
                            placeholder: "如：Hearth 家庭"
                        )

                        Text("结算基准币种")
                            .font(theme.makeTypography().microStamp)
                            .foregroundStyle(colors.mutedInk)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: spacing.xs) {
                                ForEach(viewModel.availableCurrencies.prefix(6)) { entry in
                                    BlueprintTagChip(
                                        code: entry.currencyCode,
                                        title: entry.displayName,
                                        isSelected: viewModel.options.baseCurrencyCode == entry.currencyCode
                                    ) {
                                        viewModel.options.baseCurrencyCode = entry.currencyCode
                                    }
                                }
                            }
                        }

                        Text("投保估值档位")
                            .font(theme.makeTypography().microStamp)
                            .foregroundStyle(colors.mutedInk)

                        BlueprintSegmentedControl(
                            options: InsuranceCoverageTier.allCases.map {
                                BlueprintSegmentOption(value: $0, title: $0.displayName)
                            },
                            selection: Binding(
                                get: { viewModel.options.insuranceTier },
                                set: { viewModel.options.insuranceTier = $0 }
                            )
                        )

                        BlueprintToggleSwitch(
                            code: "ARC",
                            title: "纳入已归档历史资产",
                            subtitle: "包含 \(report.excludedArchivedCount) 件已退隐资产",
                            isOn: Binding(
                                get: { viewModel.options.includeArchived },
                                set: { viewModel.options.includeArchived = $0 }
                            )
                        )

                        if viewModel.selectedKind == .insuranceValuationReport {
                            BlueprintToggleSwitch(
                                code: "ATT",
                                title: "附带独立凭证附件引用页",
                                subtitle: "在报告末尾独立成页列出 \(report.documentReferences.count) 份凭证指纹与高值缺发票预警",
                                isOn: Binding(
                                    get: { viewModel.options.includeDocumentAppendix },
                                    set: { viewModel.options.includeDocumentAppendix = $0 }
                                )
                            )
                        }

                        BlueprintToggleSwitch(
                            code: "SNAP",
                            title: "生成报告时同步定格估值快照",
                            subtitle: "留存历史趋势节点，支持撤销",
                            isOn: Binding(
                                get: { viewModel.alsoCaptureSnapshot },
                                set: { viewModel.alsoCaptureSnapshot = $0 }
                            )
                        )
                    }
                }

                // 4. 实时进度反馈卡片
                if viewModel.phase != .idle {
                    BlueprintCard(
                        figureCode: "PROG",
                        title: "报告生成流水线",
                        badgeText: "\(Int((viewModel.phase.progressValue * 100).rounded()))%",
                        badgeTone: viewModel.phase.isRunning ? .copper : .alert
                    ) {
                        BlueprintLinearGauge(
                            code: "EXPORT",
                            title: viewModel.phase.statusDescription,
                            valueText: "\(Int((viewModel.phase.progressValue * 100).rounded()))%",
                            progress: viewModel.phase.progressValue,
                            tone: .copper
                        )
                    }
                    .accessibilityIdentifier("exportStudio.progressCard")
                }

                TactileActionButton(
                    code: viewModel.selectedKind.shortCode,
                    title: viewModel.phase.isRunning ? "正在生成导出文件..." : "生成并进入预览 / 分享",
                    systemImage: viewModel.selectedKind.fileFormat == .csv ? "tablecells.badge.ellipsis" : "doc.richtext",
                    variant: .primaryCopper,
                    size: .large,
                    isDisabled: viewModel.phase.isRunning || viewModel.isLoadingData
                ) {
                    Task { @MainActor in
                        await viewModel.generateSelectedArtifact()
                    }
                }
                .accessibilityIdentifier("exportStudio.generateButton")
            }
            .padding(.horizontal, spacing.md)
            .padding(.vertical, spacing.sm)
        }
    }

    // MARK: - 成品预览与系统分享 / 文件落盘阶段

    @ViewBuilder
    private func completedArtifactView(
        artifact: ExportedValuationArtifact,
        colors: BlueprintColorTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let sizeText = ByteCountFormatter.string(fromByteCount: Int64(artifact.data.count), countStyle: .file)

        VStack(spacing: 0) {
            HStack(spacing: spacing.xs) {
                TechnicalBadge(artifact.figureCode, tone: .patina, showsDot: true)
                if let pages = artifact.pageCount {
                    TechnicalBadge("\(pages) 页 · \(sizeText)", tone: .neutral)
                } else if let rows = artifact.rowCount {
                    TechnicalBadge("\(rows) 行 · \(sizeText)", tone: .neutral)
                }
                Spacer()
            }
            .padding(.horizontal, spacing.md)
            .padding(.vertical, spacing.xs)

            HStack(spacing: spacing.xs) {
                ShareLink(item: artifact.fileURL) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 13, weight: .semibold))
                        Text("系统分享")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(colors.inverseInk)
                    .frame(maxWidth: .infinity, minHeight: 38)
                    .background(colors.hearthCopper)
                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                }
                .simultaneousGesture(TapGesture().onEnded {
                    sensory.emit(.primaryAction)
                })
                .accessibilityIdentifier("exportStudio.shareButton")

                Button {
                    sensory.emit(.buttonTap)
                    let payload = viewModel.makeFileExportPayload(for: artifact)
                    activeFileDocument = payload.document
                    activeFileContentType = payload.contentType
                    activeSuggestedName = artifact.suggestedFileName
                    isShowingFileExporter = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "folder.badge.plus")
                            .font(.system(size: 13, weight: .semibold))
                        Text("存至「文件」")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(colors.blueprintInk)
                    .frame(maxWidth: .infinity, minHeight: 38)
                    .background(colors.vellumSurface)
                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                            .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                    )
                }
                .buttonStyle(MechanicalPressButtonStyle())
                .accessibilityIdentifier("exportStudio.saveToFilesButton")
            }
            .padding(.horizontal, spacing.md)
            .padding(.bottom, spacing.xs)

            Rectangle()
                .fill(colors.hairlineBorder)
                .frame(height: spacing.hairlineWidth)

            Group {
                if artifact.format == .pdf {
                    BlueprintPDFKitView(
                        pdfData: artifact.data,
                        backgroundColor: UIColor(colors.draftingCanvas)
                    )
                    .accessibilityIdentifier("exportStudio.pdfPreviewCanvas")
                } else {
                    BlueprintCSVPreviewView(csvData: artifact.data)
                        .accessibilityIdentifier("exportStudio.csvPreviewTable")
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous)
                    .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
            )
            .padding(spacing.sm)

            HStack(spacing: spacing.sm) {
                Button {
                    sensory.emit(.buttonTap)
                    viewModel.resetToConfiguration()
                } label: {
                    Text("重设口径生成")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(colors.hearthCopper)
                        .padding(.horizontal, spacing.md)
                        .frame(minHeight: 36)
                        .background(colors.hearthCopperWash)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                }
                .buttonStyle(MechanicalPressButtonStyle())
                .accessibilityIdentifier("exportStudio.reconfigureButton")

                Spacer()

                Button {
                    sensory.emit(.buttonTap)
                    dismiss()
                } label: {
                    Text("完成关闭")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(colors.blueprintInk)
                        .padding(.horizontal, spacing.md)
                        .frame(minHeight: 36)
                        .background(colors.vellumSurface)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                        )
                }
                .buttonStyle(MechanicalPressButtonStyle())
                .accessibilityIdentifier("exportStudio.closeButton")
            }
            .padding(.horizontal, spacing.md)
            .padding(.bottom, spacing.md)
        }
    }

    private func shortTitle(for kind: ValuationExportReportKind) -> String {
        switch kind {
        case .assetInventory: return "资产清单 PDF"
        case .assetInventoryCSV: return "资产清单 CSV"
        case .insuranceValuationReport: return "保险估值 PDF"
        case .insuranceTCO: return "保险 TCO PDF"
        }
    }

    private func kindDescription(_ kind: ValuationExportReportKind) -> String {
        switch kind {
        case .assetInventory:
            return "生成工业蓝图 A4 多页「家庭资产清册与估值清单」，含空间分布、品类概要与逐件名称/房间/品类/购入价/残值/保修/文档引用。"
        case .assetInventoryCSV:
            return "生成 UTF-8 BOM 标准 RFC 4180 电子表格（23 列明细），适配 Excel、WPS 与 Numbers，便于搬家整理、二手挂牌或自定义透视。"
        case .insuranceValuationReport:
            return "生成面向投保的「家庭财产保险估值报告」，含建议投保总额、分项估值明细、保修/维保风险画像及独立凭证附件引用页。"
        case .insuranceTCO:
            return "生成全生命周期总持有成本 TCO 核算报告。"
        }
    }
}
