import SwiftUI
import UIKit

/// 【职责说明】：单件家庭资产全维度详情页，展示实物照片画廊、铭牌参数、实时折旧残值与交互曲线对比、保修状态、维保/文档后续接入点以及编辑删除操作。
/// 【设计模式】：响应式详情视图 (Reactive Detail View) + 命令消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，通过 `assetID` 从 `AssetsLedgerViewModel` 读取最新状态。
public struct AssetDetailView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let assetID: UUID
    private let viewModel: AssetsLedgerViewModel

    @State private var maintenanceViewModel: MaintenanceViewModel
    @State private var warrantyViewModel: WarrantyViewModel
    @State private var documentVaultViewModel: DocumentVaultViewModel
    @State private var previewCurveMethod: DepreciationMethodKind?
    @State private var isEditing: Bool = false
    @State private var isPresentingMaintenancePlanEditor: Bool = false
    @State private var isPresentingWarrantyEditor: Bool = false
    @State private var isPresentingDocumentEditor: Bool = false
    @State private var isShowingWarrantyOverview: Bool = false
    @State private var quickClaimTargetWarranty: WarrantyRecordEntity?
    @State private var selectedWarrantyID: UUID?
    @State private var selectedDocumentID: UUID?
    @State private var quickCheckInTask: MaintenanceTaskEntity?
    @State private var lightboxPhoto: AssetPhotoReference?
    @State private var actionSheetSpec: BlueprintActionSheetSpec?
    @State private var deleteDialog: BlueprintDialogSpec?

    /// 【业务意图】：构造响应式的资产规格详情页。
    /// 【边界条件】：若资产在外部被删除则呈现温和提示并允许一键返回。
    /// 【副作用说明】：无直接写入副作用，编辑与删除均通过命令调度器执行。
    public init(assetID: UUID, viewModel: AssetsLedgerViewModel) {
        self.assetID = assetID
        self.viewModel = viewModel
        self._maintenanceViewModel = State(initialValue: MaintenanceViewModel(container: viewModel.container))
        self._warrantyViewModel = State(initialValue: WarrantyViewModel(container: viewModel.container))
        self._documentVaultViewModel = State(initialValue: DocumentVaultViewModel(container: viewModel.container))
    }

    /// 【业务意图】：渲染自定义导航头、照片图库、实时折旧分析、保修评估、维保与文档接入点及操作入口。
    /// 【边界条件】：隐藏系统导航条，底栏留足安全距离。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        Group {
            if let asset = viewModel.asset(byID: assetID) {
                detailContent(asset: asset, colors: colors, typo: typo, spacing: spacing)
            } else {
                VStack(spacing: spacing.md) {
                    topBar(asset: nil, colors: colors, spacing: spacing)
                    Spacer()
                    BlueprintEmptyStateView(
                        figureCode: "AST-GONE",
                        systemImage: HearthSymbolCatalog.Action.alert,
                        title: "该资产档案已移除",
                        message: "该记录可能已被删除或撤销，你可以返回资产台账主列表。",
                        primaryActionTitle: "返回资产台账",
                        primaryActionCode: "BACK",
                        primaryActionSymbol: "arrow.left"
                    ) {
                        dismiss()
                    }
                    Spacer()
                }
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.sm)
            }
        }
        .decorated(by: theme.makeCanvasGridDecorator())
        .toolbar(.hidden, for: .navigationBar)
        .blueprintActionSheet(item: $actionSheetSpec)
        .blueprintDialog(item: $deleteDialog)
        .sheet(isPresented: $isEditing) {
            if let asset = viewModel.asset(byID: assetID) {
                AssetEditorSheetView(viewModel: viewModel, editingAsset: asset)
                    .decorated(by: theme.makeCanvasGridDecorator())
                    .blueprintToastHost(center: viewModel.container.toastCenter)
                    .hearthTheme(theme)
                    .hearthSensory(sensory)
                    .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
            }
        }
        .sheet(item: $lightboxPhoto) { photo in
            AssetPhotoLightboxView(
                photo: photo,
                assetTitle: viewModel.asset(byID: assetID)?.name ?? "实物照片",
                viewModel: viewModel
            )
            .decorated(by: theme.makeCanvasGridDecorator())
            .hearthTheme(theme)
            .hearthSensory(sensory)
            .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(isPresented: $isPresentingMaintenancePlanEditor) {
            if let asset = viewModel.asset(byID: assetID) {
                MaintenancePlanEditorSheetView(
                    viewModel: maintenanceViewModel,
                    editingTask: nil,
                    initialTemplate: nil,
                    preselectedAsset: asset
                ) { _ in
                    Task { @MainActor in
                        await viewModel.reload(showToast: false)
                    }
                }
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: viewModel.container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
            }
        }
        .sheet(isPresented: $isPresentingWarrantyEditor) {
            if let asset = viewModel.asset(byID: assetID) {
                WarrantyEditorSheetView(
                    viewModel: warrantyViewModel,
                    editingWarranty: nil,
                    preselectedAsset: asset
                ) { _ in
                    Task { @MainActor in
                        await viewModel.reload(showToast: false)
                        await warrantyViewModel.reload(showToast: false)
                    }
                }
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: viewModel.container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
            }
        }
        .navigationDestination(item: $selectedWarrantyID) { warrantyID in
            WarrantyDetailView(warrantyID: warrantyID, viewModel: warrantyViewModel)
        }
        .navigationDestination(item: $selectedDocumentID) { docID in
            DocumentDetailView(documentID: docID, viewModel: documentVaultViewModel)
        }
        .navigationDestination(isPresented: $isShowingWarrantyOverview) {
            WarrantyOverviewPageView(container: viewModel.container)
        }
        .sheet(isPresented: $isPresentingDocumentEditor) {
            if let asset = viewModel.asset(byID: assetID) {
                DocumentEditorSheetView(
                    viewModel: documentVaultViewModel,
                    preselectedAssetID: asset.id,
                    preselectedKind: .manual,
                    preselectedTitle: "\(asset.name) 说明书"
                ) { _ in
                    Task { @MainActor in
                        await viewModel.reload(showToast: false)
                        await documentVaultViewModel.reload(showToast: false)
                    }
                }
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: viewModel.container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
            }
        }
        .sheet(item: $quickClaimTargetWarranty) { targetWarranty in
            WarrantyClaimEditorSheetView(
                warranty: targetWarranty,
                editingClaim: nil,
                viewModel: warrantyViewModel
            )
            .decorated(by: theme.makeCanvasGridDecorator())
            .blueprintToastHost(center: viewModel.container.toastCenter)
            .hearthTheme(theme)
            .hearthSensory(sensory)
            .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(item: $quickCheckInTask) { task in
            MaintenanceCheckInSheetView(
                task: task,
                assetName: viewModel.asset(byID: assetID)?.name ?? "家庭设备",
                mode: .checkIn,
                viewModel: maintenanceViewModel
            )
            .decorated(by: theme.makeCanvasGridDecorator())
            .blueprintToastHost(center: viewModel.container.toastCenter)
            .hearthTheme(theme)
            .hearthSensory(sensory)
            .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .task(id: viewModel.container.experienceState.dataRevision) {
            await maintenanceViewModel.reload(showToast: false)
            await warrantyViewModel.reload(showToast: false)
            await documentVaultViewModel.reload(showToast: false)
        }
    }

    @ViewBuilder
    private func detailContent(
        asset: AssetEntity,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let room = viewModel.room(byID: asset.roomID)
        let roomLabel = room.map { "\($0.floorLabel) · \($0.name)" } ?? "未分配空间"
        let activeMethod = previewCurveMethod ?? asset.depreciationMethod
        let report = viewModel.depreciationReport(for: asset, overrideMethod: activeMethod)
        let lifeRatio = viewModel.lifespanProgress(for: asset)
        let evaluatedWarranties = warrantyViewModel.evaluatedWarranties(forAssetID: asset.id)
        let linkedTasks = viewModel.tasks(forAssetID: asset.id)
        let linkedDocs = viewModel.documents(forAssetID: asset.id)
        let stateInfo = HearthSymbolCatalog.badgeInfo(for: asset.lifecycleState)

        VStack(spacing: 0) {
            topBar(asset: asset, colors: colors, spacing: spacing)
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.xs)
                .padding(.bottom, spacing.xs)

            Rectangle()
                .fill(colors.hairlineBorder)
                .frame(height: spacing.hairlineWidth)

            ScrollView {
                VStack(alignment: .leading, spacing: spacing.md) {

                BlueprintPageHeader(
                    sheetCode: "SPEC // \(asset.modelNumber.isEmpty ? "ASSET" : asset.modelNumber)",
                    title: asset.name,
                    subtitle: [
                        asset.brand.isEmpty ? nil : asset.brand,
                        asset.subcategory.isEmpty ? nil : asset.subcategory,
                        "空间：\(roomLabel)"
                    ].compactMap { $0 }.joined(separator: " · "),
                    statusCode: stateInfo.label,
                    statusTone: stateInfo.tone
                ) {
                    TechnicalBadge(HearthSymbolCatalog.label(for: asset.category), tone: .copper)
                }

                // 01 实物照片图库
                BlueprintCard(
                    figureCode: "PHOTO-01",
                    title: "实物照片与铭牌档案",
                    badgeText: "\(asset.photos.count) 张",
                    badgeTone: asset.photos.isEmpty ? .neutral : .patina
                ) {
                    if asset.orderedPhotos.isEmpty {
                        HStack(spacing: spacing.sm) {
                            ZStack {
                                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                    .fill(colors.recessedSurface)
                                Image(systemName: HearthSymbolCatalog.Action.photo)
                                    .font(.system(size: 20, weight: .light))
                                    .foregroundStyle(colors.mutedInk)
                            }
                            .frame(width: 60, height: 52)

                            VStack(alignment: .leading, spacing: 4) {
                                Text("暂未上传实物或序列号照片")
                                    .font(typo.bodyStrong)
                                    .foregroundStyle(colors.blueprintInk)
                                Text("点击「编辑」可从相册导入机身照或生成测绘样图。")
                                    .font(typo.captionText)
                                    .foregroundStyle(colors.mutedInk)
                            }
                            Spacer()
                        }
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: spacing.sm) {
                                ForEach(asset.orderedPhotos) { photo in
                                    AssetPhotoPlateView(
                                        photo: photo,
                                        viewModel: viewModel,
                                        width: 124,
                                        height: 94
                                    ) {
                                        sensory.emit(.buttonTap)
                                        lightboxPhoto = photo
                                    }
                                }
                            }
                        }
                    }
                }

                // 02 铭牌参数与实时折旧分析
                BlueprintCard(
                    figureCode: "SPEC-01",
                    title: "设备铭牌与折旧估值分析",
                    badgeText: activeMethod.shortCode,
                    badgeTone: .brass
                ) {
                    VStack(alignment: .leading, spacing: spacing.md) {
                        HStack(spacing: spacing.md) {
                            BlueprintProgressRing(
                                progress: lifeRatio,
                                code: "LIFE",
                                valueText: "\(Int((lifeRatio * 100).rounded()))%",
                                label: "已服役周期",
                                tone: lifeRatio > 0.8 ? .alert : .copper,
                                diameter: 102
                            )

                            VStack(spacing: spacing.xs) {
                                MetricReadout(
                                    code: "ORG",
                                    label: "购入含税原值",
                                    value: asset.purchasePrice?.formattedDisplay ?? "—"
                                )
                                MetricReadout(
                                    code: "EST",
                                    label: "当前估算残值",
                                    value: report?.currentResidualValue.formattedDisplay ?? "—",
                                    accentCopper: true
                                )
                            }
                        }

                        if let report {
                            VStack(alignment: .leading, spacing: spacing.sm) {
                                BlueprintLinearGauge(
                                    code: "RET",
                                    title: "残值保留率 · 月均折旧 \(report.monthlyDepreciationEstimate.formattedDisplay)",
                                    valueText: "\(Int((report.retentionRatio * 100).rounded()))%",
                                    progress: report.retentionRatio,
                                    tone: report.retentionRatio >= 0.5 ? .patina : .brass
                                )

                                // 支持在详情页直接对比不同折旧曲线模型
                                BlueprintSegmentedControl(
                                    options: DepreciationMethodKind.allCases.map {
                                        BlueprintSegmentOption(value: $0, code: $0.shortCode, title: shortMethodTitle($0))
                                    },
                                    selection: Binding(
                                        get: { previewCurveMethod ?? asset.depreciationMethod },
                                        set: { previewCurveMethod = $0 }
                                    )
                                )

                                let baselineReport: AssetDepreciationReport? = (previewCurveMethod != nil && previewCurveMethod != asset.depreciationMethod)
                                    ? viewModel.depreciationReport(for: asset)
                                    : nil

                                BlueprintDepreciationChart(
                                    primaryPoints: report.curvePoints,
                                    comparisonPoints: baselineReport?.curvePoints ?? [],
                                    comparisonLabel: baselineReport != nil ? "当前方案(\(asset.depreciationMethod.shortCode))" : nil,
                                    elapsedMonths: report.elapsedMonths,
                                    salvageRate: report.salvageRate
                                )

                                if let holdingCost = viewModel.holdingCostSummary(forAssetID: asset.id) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text("TCO // 全生命周期持有成本（含维保与报修）")
                                            .font(typo.microStamp)
                                            .foregroundStyle(colors.patinaGreen)
                                        HStack(spacing: spacing.xs) {
                                            MetricReadout(
                                                code: "RPR",
                                                label: "报修维修费",
                                                value: holdingCost.repairSpend.formattedDisplay,
                                                tone: holdingCost.repairSpend.minorUnits > 0 ? .copper : .patina
                                            )
                                            MetricReadout(
                                                code: "TCO",
                                                label: "净持有总成本",
                                                value: holdingCost.totalHoldingCost.formattedDisplay,
                                                accentCopper: true,
                                                footnote: "维保 \(holdingCost.maintenanceSpend.formattedDisplay)"
                                            )
                                        }
                                    }
                                }
                            }
                        }

                        VStack(spacing: 0) {
                            BlueprintListCell(
                                indexCode: "S/N",
                                title: asset.serialNumber.isEmpty ? "尚未录入序列号" : asset.serialNumber,
                                subtitle: "点击复制序列号 · 购入日期 \(HouseholdSnapshotProjector.formatShortDate(asset.purchaseDate))",
                                trailingValue: asset.serialNumber.isEmpty ? nil : "复制",
                                showsChevron: false
                            ) {
                                guard !asset.serialNumber.isEmpty else { return }
                                UIPasteboard.general.string = asset.serialNumber
                                viewModel.container.toastCenter.show(
                                    code: "COPY",
                                    message: "已复制 S/N：\(asset.serialNumber)",
                                    tone: .success
                                )
                            }

                            BlueprintListCell(
                                indexCode: "LOC",
                                title: roomLabel,
                                subtitle: asset.storageLocation.isEmpty ? "未填写房间内具体位置" : "存放位：\(asset.storageLocation)",
                                trailingValue: "\(asset.expectedLifespanMonths) 个月寿命",
                                showsChevron: false
                            )

                            if !asset.purchaseChannel.isEmpty || !asset.orderNumber.isEmpty {
                                BlueprintListCell(
                                    indexCode: "ORD",
                                    title: asset.purchaseChannel.isEmpty ? "购入凭证信息" : asset.purchaseChannel,
                                    subtitle: asset.orderNumber.isEmpty ? nil : "订单/发票号：\(asset.orderNumber)",
                                    showsChevron: false,
                                    showsDivider: !asset.tags.isEmpty || !asset.notes.isEmpty
                                )
                            }
                        }

                        if !asset.tags.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: spacing.xs) {
                                    ForEach(asset.tags, id: \.self) { tag in
                                        TechnicalBadge("#\(tag)", tone: .neutral)
                                    }
                                }
                            }
                        }

                        if !asset.notes.isEmpty {
                            Text("维护备注：\(asset.notes)")
                                .font(typo.captionText)
                                .foregroundStyle(colors.mutedInk)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                // 03 保修状态与售后追踪面板（正式激活保修模块：规则推算/倒计时/临期/报修时间线/新增保修单）
                AssetWarrantyPanelCard(
                    asset: asset,
                    evaluatedWarranties: evaluatedWarranties,
                    recommendedRule: warrantyViewModel.resolveRule(forAsset: asset),
                    onSelectWarranty: { warrantyID in
                        selectedWarrantyID = warrantyID
                    },
                    onAddWarranty: {
                        isPresentingWarrantyEditor = true
                    },
                    onAddClaim: { targetWarranty in
                        quickClaimTargetWarranty = targetWarranty
                    },
                    onOpenWarrantyHub: {
                        isShowingWarrantyOverview = true
                    }
                )

                // 04 关联周期维保计划（实装：Upcoming 计划 + 历史日志 + 一键下发 + 直达维保中心）
                let assetMaintenanceLogs = viewModel.maintenanceLogs(forAssetID: asset.id)
                let assetMaintenanceSpend = viewModel.totalMaintenanceSpend(forAssetID: asset.id)

                BlueprintCard(
                    figureCode: "MNT-01",
                    title: "关联周期维保计划",
                    badgeText: linkedTasks.isEmpty ? "UNASSIGNED" : "\(linkedTasks.count) 项",
                    badgeTone: linkedTasks.contains(where: { $0.state == .overdue }) ? .alert : (linkedTasks.isEmpty ? .neutral : .copper)
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        if linkedTasks.isEmpty {
                            Text("暂未挂载周期性维保任务")
                                .font(typo.bodyStrong)
                                .foregroundStyle(colors.blueprintInk)
                            Text("可直接根据「\(HearthSymbolCatalog.label(for: asset.category))」推荐模板，为本设备下发滤芯更换、除垢或年度巡检计划。")
                                .font(typo.captionText)
                                .foregroundStyle(colors.mutedInk)
                        } else {
                            VStack(spacing: 0) {
                                ForEach(Array(linkedTasks.enumerated()), id: \.element.id) { idx, task in
                                    let disp = HearthSymbolCatalog.display(for: task.state)
                                    let tone: TechnicalBadge.Tone = {
                                        switch task.state {
                                        case .completed, .scheduled: return .patina
                                        case .dueSoon: return .brass
                                        case .overdue: return .alert
                                        case .paused: return .neutral
                                        }
                                    }()
                                    HStack(spacing: spacing.xs) {
                                        BlueprintListCell(
                                            indexCode: "MNT",
                                            title: task.title,
                                            subtitle: "\(task.recurrenceRule.displayText) · 下次 \(HouseholdSnapshotProjector.formatShortDate(task.nextDueDate))",
                                            badgeText: disp.label,
                                            badgeTone: tone,
                                            showsChevron: true,
                                            showsDivider: false
                                        ) {
                                            viewModel.container.experienceState.openMaintenanceTask(id: task.id)
                                        }

                                        if task.state != .paused {
                                            Button {
                                                sensory.emit(.primaryAction)
                                                quickCheckInTask = task
                                            } label: {
                                                Text("打卡")
                                                    .font(.system(size: 11, weight: .bold))
                                                    .foregroundStyle(colors.inverseInk)
                                                    .padding(.horizontal, 9)
                                                    .frame(minHeight: 30)
                                                    .background(colors.hearthCopper)
                                                    .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
                                            }
                                            .buttonStyle(MechanicalPressButtonStyle())
                                        }
                                    }

                                    if idx < linkedTasks.count - 1 {
                                        Rectangle()
                                            .fill(colors.hairlineBorder.opacity(0.6))
                                            .frame(height: spacing.hairlineWidth)
                                    }
                                }
                            }
                        }

                        if !assetMaintenanceLogs.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("RECENT HISTORY // 最近维保记录")
                                        .font(typo.microStamp)
                                        .foregroundStyle(colors.patinaGreen)
                                    Spacer()
                                    Text("累计维保投入 \(assetMaintenanceSpend.formattedDisplay)")
                                        .font(typo.microStamp)
                                        .foregroundStyle(colors.hearthCopper)
                                }

                                ForEach(assetMaintenanceLogs.prefix(3)) { log in
                                    let taskTitle = linkedTasks.first(where: { $0.id == log.taskID })?.title ?? "维保记录"
                                    HStack(spacing: spacing.xs) {
                                        TechnicalBadge(log.logKind.displayName, tone: .patina)
                                        Text("\(HouseholdSnapshotProjector.formatShortDate(log.completedAt)) · \(taskTitle)")
                                            .font(typo.captionText)
                                            .foregroundStyle(colors.blueprintInk)
                                            .lineLimit(1)
                                        Spacer()
                                        if let cost = log.cost, cost.minorUnits > 0 {
                                            Text(cost.formattedDisplay)
                                                .font(typo.technicalCode)
                                                .foregroundStyle(colors.hearthCopper)
                                        }
                                    }
                                }
                            }
                            .padding(spacing.xs)
                            .background(
                                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                    .fill(colors.recessedSurface.opacity(0.65))
                            )
                        }

                        HStack(spacing: spacing.xs) {
                            TactileActionButton(
                                code: "MNT+",
                                title: "为本设备下发维保计划",
                                systemImage: HearthSymbolCatalog.Action.add,
                                variant: .primaryCopper,
                                size: .compact
                            ) {
                                isPresentingMaintenancePlanEditor = true
                            }
                            .accessibilityIdentifier("assetDetail.dispatchMaintenanceButton")

                            if let firstTask = linkedTasks.first {
                                TactileActionButton(
                                    code: "OPEN",
                                    title: "去维保中心",
                                    systemImage: "arrow.up.right.square",
                                    variant: .blueprintOutline,
                                    size: .compact
                                ) {
                                    viewModel.container.experienceState.openMaintenanceTask(id: firstTask.id)
                                }
                            }
                        }
                    }
                }

                // 05 关联说明书、发票与保单凭证（实装接入家庭文档库）
                BlueprintCard(
                    figureCode: "DOC-01",
                    title: "关联说明书与发票凭证",
                    badgeText: linkedDocs.isEmpty ? "EMPTY" : "\(linkedDocs.count) 份",
                    badgeTone: linkedDocs.isEmpty ? .neutral : .patina
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        if linkedDocs.isEmpty {
                            Text("暂未归档关联发票、保单或电子说明书")
                                .font(typo.bodyStrong)
                                .foregroundStyle(colors.blueprintInk)
                            Text("点击下方按钮即可将 PDF 说明书或购置发票原件存入加密沙盒并自动关联至本设备。")
                                .font(typo.captionText)
                                .foregroundStyle(colors.mutedInk)
                        } else {
                            VStack(spacing: 0) {
                                ForEach(Array(linkedDocs.enumerated()), id: \.element.id) { idx, doc in
                                    BlueprintListCell(
                                        systemImage: HearthSymbolCatalog.symbol(for: doc.documentType),
                                        title: doc.title,
                                        subtitle: "\(doc.documentType.displayName) · \(HouseholdSnapshotProjector.formatShortDate(doc.archivedDate))",
                                        trailingValue: ByteCountFormatter.string(fromByteCount: doc.fileSizeBytes, countStyle: .file),
                                        badgeText: doc.isPDF ? "PDF" : "IMG",
                                        badgeTone: .patina,
                                        showsChevron: true,
                                        showsDivider: idx < linkedDocs.count - 1
                                    ) {
                                        selectedDocumentID = doc.id
                                    }
                                }
                            }
                        }

                        TactileActionButton(
                            code: "DOC+",
                            title: "归档设备说明书 / 发票原件",
                            systemImage: "doc.badge.plus",
                            variant: .blueprintOutline,
                            size: .compact
                        ) {
                            isPresentingDocumentEditor = true
                        }
                        .accessibilityIdentifier("assetDetail.archiveDocumentButton")
                    }
                }

                // 06 快捷操作入口卡
                BlueprintCard(figureCode: "ACT-01", title: "档案维护操作") {
                    VStack(spacing: spacing.xs) {
                        TactileActionButton(
                            code: "EDIT",
                            title: "编辑资产台账与照片",
                            systemImage: HearthSymbolCatalog.Action.edit,
                            variant: .primaryCopper,
                            size: .regular
                        ) {
                            isEditing = true
                        }

                        TactileActionButton(
                            code: "DEL",
                            title: "删除此资产档案",
                            systemImage: HearthSymbolCatalog.Action.clear,
                            variant: .destructiveAlert,
                            size: .regular
                        ) {
                            confirmDelete(asset: asset)
                        }
                    }
                }
                }
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.sm)
                .padding(.bottom, 108)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func topBar(
        asset: AssetEntity?,
        colors: BlueprintColorTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        HStack(spacing: spacing.xs) {
            Button {
                sensory.emit(.buttonTap)
                dismiss()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.left")
                        .font(.system(size: 13, weight: .semibold))
                    Text("返回台账")
                        .font(.system(size: 13, weight: .semibold))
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
            .buttonStyle(MechanicalPressButtonStyle())
            .accessibilityIdentifier("assetDetail.backButton")

            Spacer()

            if let asset {
                Button {
                    sensory.emit(.buttonTap)
                    isEditing = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: HearthSymbolCatalog.Action.edit)
                            .font(.system(size: 12, weight: .semibold))
                        Text("编辑")
                            .font(.system(size: 13, weight: .semibold))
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
                .buttonStyle(MechanicalPressButtonStyle())
                .accessibilityIdentifier("assetDetail.editButton")

                Button {
                    sensory.emit(.buttonTap)
                    presentMoreActions(for: asset)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(colors.blueprintInk)
                        .frame(width: 36, height: 36)
                        .background(colors.vellumSurface)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                        )
                }
                .buttonStyle(MechanicalPressButtonStyle())
            }
        }
    }

    private func presentMoreActions(for asset: AssetEntity) {
        var actions: [BlueprintSheetAction] = [
            BlueprintSheetAction(
                code: "EDIT",
                title: "编辑资产信息",
                subtitle: "修改名称、位置、价格、折旧参数或实物照片",
                systemImage: HearthSymbolCatalog.Action.edit,
                role: .primary
            ) {
                isEditing = true
            }
        ]

        for targetState in AssetLifecycleState.allCases where asset.lifecycleState.canTransition(to: targetState) {
            actions.append(
                BlueprintSheetAction(
                    code: "STS",
                    title: "转为「\(HearthSymbolCatalog.label(for: targetState))」",
                    subtitle: targetState == .retired ? "终态不可逆，保留历史折旧与档案" : nil,
                    systemImage: "arrow.triangle.2.circlepath",
                    role: targetState == .retired ? .destructive : .standard
                ) {
                    Task { @MainActor in
                        _ = await viewModel.transitionAssetState(asset, to: targetState)
                    }
                }
            )
        }

        actions.append(
            BlueprintSheetAction(
                code: "ARC",
                title: asset.isArchived ? "取消归档并恢复显示" : "归档此资产",
                subtitle: asset.isArchived ? "重新加入常规活跃台账列表" : "从日常视图收起但保留完整记录",
                systemImage: HearthSymbolCatalog.Action.archive,
                role: .standard
            ) {
                Task { @MainActor in
                    _ = await viewModel.toggleArchive(asset)
                }
            }
        )

        actions.append(
            BlueprintSheetAction(
                code: "DEL",
                title: "删除此资产档案",
                systemImage: HearthSymbolCatalog.Action.clear,
                role: .destructive
            ) {
                confirmDelete(asset: asset)
            }
        )

        actionSheetSpec = BlueprintActionSheetSpec(
            sheetCode: "AST-OPS",
            title: asset.name,
            message: "选择要执行的档案维护动作",
            actions: actions
        )
    }

    private func confirmDelete(asset: AssetEntity) {
        deleteDialog = BlueprintDialogSpec(
            code: "DEL-AST",
            title: "确认删除「\(asset.name)」？",
            message: "将移除该物品档案及专属关联记录；误删后可在主列表顶栏点击「撤销」恢复。",
            confirmTitle: "确认删除",
            confirmCode: "DEL",
            isDestructive: true
        ) {
            Task { @MainActor in
                if await viewModel.deleteAsset(asset) {
                    dismiss()
                }
            }
        }
    }

    private func shortMethodTitle(_ kind: DepreciationMethodKind) -> String {
        switch kind {
        case .straightLine: return "直线"
        case .decliningBalance: return "定率"
        case .doubleDeclining: return "加速"
        case .none: return "保值"
        }
    }
}
