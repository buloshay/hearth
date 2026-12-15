import SwiftUI
import UIKit

/// 【职责说明】：单份保修档案全维度详情页，展示五态保障状态、倒计时进度环、命中规则、凭证照片、延保办理与含维修商/更换零件/照片的售后报修时间轴。
/// 【设计模式】：响应式详情视图 (Reactive Detail View) + 命令消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，始终通过 `warrantyID` 从 `WarrantyViewModel` 读取最新状态。
public struct WarrantyDetailView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let warrantyID: UUID
    private let viewModel: WarrantyViewModel

    @State private var isEditingWarranty: Bool = false
    @State private var isShowingClaimCreator: Bool = false
    @State private var editingClaimTarget: WarrantyClaimRecordEntity?
    @State private var isShowingExtendSheet: Bool = false
    @State private var extendMonths: Int = 12
    @State private var extendTermsNote: String = ""
    @State private var lightboxPhoto: AssetPhotoReference?
    @State private var deleteWarrantyDialog: BlueprintDialogSpec?
    @State private var deleteClaimTarget: WarrantyClaimRecordEntity?
    @State private var documentVaultViewModel: DocumentVaultViewModel
    @State private var isPresentingDocumentEditor: Bool = false
    @State private var selectedDocumentID: UUID?

    /// 【业务意图】：构造保修档案详情页。
    /// 【边界条件】：当保修记录被删除或撤销移除时展示温和空态并允许返回。
    /// 【副作用说明】：全部修改操作通过 `WarrantyViewModel` 的命令调度器执行。
    public init(warrantyID: UUID, viewModel: WarrantyViewModel) {
        self.warrantyID = warrantyID
        self.viewModel = viewModel
        self._documentVaultViewModel = State(initialValue: DocumentVaultViewModel(container: viewModel.container))
    }

    /// 【业务意图】：渲染固定顶栏、周期仪表、命中规则与凭证照片、通知开关、报修时间轴与延保/删除操作。
    /// 【边界条件】：隐藏系统导航条并保证底部安全留白避开 `BlueprintTabBar`。
    /// 【副作用说明】：无直接写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        Group {
            if let item = viewModel.evaluatedWarranty(byID: warrantyID) {
                detailContent(item: item, colors: colors, typo: typo, spacing: spacing)
            } else {
                VStack(spacing: spacing.md) {
                    topBar(item: nil, colors: colors, spacing: spacing)
                        .padding(.horizontal, spacing.md)
                        .padding(.top, spacing.xs)
                    Spacer()
                    BlueprintEmptyStateView(
                        figureCode: "WRT-GONE",
                        systemImage: HearthSymbolCatalog.Action.alert,
                        title: "该保修档案已移除",
                        message: "该记录可能已被删除或撤销，你可以返回保修列表查看其他档案。",
                        primaryActionTitle: "返回列表",
                        primaryActionCode: "BACK",
                        primaryActionSymbol: "arrow.left"
                    ) {
                        dismiss()
                    }
                    Spacer()
                }
            }
        }
        .decorated(by: theme.makeCanvasGridDecorator())
        .toolbar(.hidden, for: .navigationBar)
        .blueprintDialog(item: $deleteWarrantyDialog)
        .blueprintDialog(
            item: Binding(
                get: {
                    guard let claim = deleteClaimTarget else { return nil }
                    return BlueprintDialogSpec(
                        code: "DEL-CLM",
                        title: "删除维修记录？",
                        message: "将移除「\(claim.issueDescription)」，误删后可在顶栏点击「撤销」恢复。",
                        confirmTitle: "确认删除",
                        confirmCode: "DEL",
                        isDestructive: true
                    ) {
                        guard let item = viewModel.evaluatedWarranty(byID: warrantyID) else { return }
                        Task { @MainActor in
                            _ = await viewModel.deleteClaim(claim, from: item.record)
                            deleteClaimTarget = nil
                        }
                    }
                },
                set: { if $0 == nil { deleteClaimTarget = nil } }
            )
        )
        .sheet(isPresented: $isEditingWarranty) {
            if let item = viewModel.evaluatedWarranty(byID: warrantyID) {
                WarrantyEditorSheetView(viewModel: viewModel, editingWarranty: item.record)
                    .decorated(by: theme.makeCanvasGridDecorator())
                    .blueprintToastHost(center: viewModel.container.toastCenter)
                    .hearthTheme(theme)
                    .hearthSensory(sensory)
                    .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
            }
        }
        .sheet(isPresented: $isShowingClaimCreator) {
            if let item = viewModel.evaluatedWarranty(byID: warrantyID) {
                WarrantyClaimEditorSheetView(warranty: item.record, editingClaim: nil, viewModel: viewModel)
                    .decorated(by: theme.makeCanvasGridDecorator())
                    .blueprintToastHost(center: viewModel.container.toastCenter)
                    .hearthTheme(theme)
                    .hearthSensory(sensory)
                    .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
            }
        }
        .sheet(item: $editingClaimTarget) { claim in
            if let item = viewModel.evaluatedWarranty(byID: warrantyID) {
                WarrantyClaimEditorSheetView(warranty: item.record, editingClaim: claim, viewModel: viewModel)
                    .decorated(by: theme.makeCanvasGridDecorator())
                    .blueprintToastHost(center: viewModel.container.toastCenter)
                    .hearthTheme(theme)
                    .hearthSensory(sensory)
                    .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
            }
        }
        .sheet(isPresented: $isShowingExtendSheet) {
            if let item = viewModel.evaluatedWarranty(byID: warrantyID) {
                extendSheet(for: item, colors: colors, spacing: spacing)
                    .decorated(by: theme.makeCanvasGridDecorator())
                    .blueprintToastHost(center: viewModel.container.toastCenter)
                    .hearthTheme(theme)
                    .hearthSensory(sensory)
                    .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
            }
        }
        .sheet(item: $lightboxPhoto) { photo in
            WarrantyPhotoLightboxView(photo: photo, title: "保修凭证", viewModel: viewModel)
                .decorated(by: theme.makeCanvasGridDecorator())
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(isPresented: $isPresentingDocumentEditor) {
            if let item = viewModel.evaluatedWarranty(byID: warrantyID) {
                DocumentEditorSheetView(
                    viewModel: documentVaultViewModel,
                    preselectedAssetID: item.record.assetID,
                    preselectedWarrantyID: item.record.id,
                    preselectedKind: .warrantyPolicy,
                    preselectedTitle: "\(item.assetName) 保修凭证"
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
        .navigationDestination(item: $selectedDocumentID) { docID in
            DocumentDetailView(documentID: docID, viewModel: documentVaultViewModel)
        }
        .task(id: viewModel.container.experienceState.dataRevision) {
            await viewModel.reload(showToast: false)
            await documentVaultViewModel.reload(showToast: false)
        }
    }

    @ViewBuilder
    private func detailContent(
        item: WarrantyEvaluatedItem,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let record = item.record
        let eval = item.evaluation
        let disp = HearthSymbolCatalog.display(for: eval.coverageState)
        let linkedDocs = viewModel.linkedDocuments(for: record)
        let claims = record.orderedClaims
        let proofPhotos = record.orderedProofPhotos

        VStack(spacing: 0) {
            topBar(item: item, colors: colors, spacing: spacing)
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.xs)
                .padding(.bottom, spacing.xs)

            Rectangle()
                .fill(colors.hairlineBorder)
                .frame(height: spacing.hairlineWidth)

            ScrollView {
                VStack(alignment: .leading, spacing: spacing.md) {
                    BlueprintPageHeader(
                        sheetCode: "WRT // \(record.policyNumber.isEmpty ? "RECORD" : record.policyNumber)",
                        title: item.assetName,
                        subtitle: [
                            record.providerName,
                            HearthSymbolCatalog.label(for: record.coverageType),
                            item.roomName.map { "空间：\($0)" }
                        ].compactMap { $0 }.joined(separator: " · "),
                        statusCode: disp.label,
                        statusTone: badgeTone(for: eval.coverageState)
                    ) {
                        TechnicalBadge("\(record.totalDurationMonths)M", tone: .copper)
                    }

                    // 01 保修周期与倒计时仪表卡
                    let countdownBadge: String = {
                        if eval.coverageState == .noWarranty { return "无保修" }
                        return eval.remainingDays >= 0 ? "余 \(eval.remainingDays) 天" : "已过期 \(abs(eval.remainingDays)) 天"
                    }()
                    BlueprintCard(
                        figureCode: "TERM-01",
                        title: "保修周期与到期倒计时",
                        badgeText: countdownBadge,
                        badgeTone: badgeTone(for: eval.coverageState)
                    ) {
                        VStack(alignment: .leading, spacing: spacing.md) {
                            HStack(spacing: spacing.md) {
                                BlueprintProgressRing(
                                    progress: eval.elapsedProgress,
                                    code: "USED",
                                    valueText: "\(Int((eval.elapsedProgress * 100).rounded()))%",
                                    label: "已消耗周期",
                                    tone: ringTone(for: eval.coverageState),
                                    diameter: 102
                                )

                                VStack(spacing: spacing.xs) {
                                    MetricReadout(
                                        code: record.receiptDate != nil ? "RCPT" : "START",
                                        label: record.receiptDate != nil ? "凭证起保基准日" : "购入起保基准日",
                                        value: HouseholdSnapshotProjector.formatShortDate(record.effectiveStartDate)
                                    )
                                    MetricReadout(
                                        code: "END",
                                        label: "推算到期日（共 \(record.totalDurationMonths) 月）",
                                        value: eval.coverageState == .noWarranty
                                            ? "无原厂质保"
                                            : HouseholdSnapshotProjector.formatShortDate(eval.expirationDate),
                                        accentCopper: eval.coverageState == .expiringSoon,
                                        tone: eval.coverageState == .expired ? .alert : .patina
                                    )
                                }
                            }

                            if !record.appliedRuleCode.isEmpty {
                                HStack(spacing: spacing.xs) {
                                    TechnicalBadge(record.appliedRuleCode, tone: .copper)
                                    Text(record.isCustomDurationOverride ? "已自定义覆盖法定规则月数" : "已应用品类/品牌自动规则推算")
                                        .font(typo.captionText)
                                        .foregroundStyle(colors.mutedInk)
                                }
                            }

                            if record.extendedMonths > 0 {
                                let statEnd = eval.statutoryExpirationDate.map { HouseholdSnapshotProjector.formatShortDate($0) } ?? "—"
                                BlueprintBanner(
                                    code: "EXTENDED",
                                    title: "已叠加延保 +\(record.extendedMonths) 个月",
                                    message: "基础法定质保至 \(statEnd)（\(record.durationMonths) 个月）+ 延保 \(record.extendedMonths) 个月 = 总计 \(record.totalDurationMonths) 个月。",
                                    tone: .copper
                                )
                            } else if eval.coverageState == .expiringSoon {
                                BlueprintBanner(
                                    code: "30D WARN",
                                    title: "保修即将于 \(eval.remainingDays) 天后到期",
                                    message: "建议提前排查设备工况并在过保前联系「\(record.providerName)」报修或办理延保。",
                                    tone: .brass
                                )
                            }
                        }
                    }

                    // 02 快捷业务动作（登记报修 / 办理延保）
                    BlueprintCard(figureCode: "OPS-01", title: "保修服务与延保动作") {
                        HStack(spacing: spacing.xs) {
                            TactileActionButton(
                                code: "CLAIM+",
                                title: "登记维修日志",
                                systemImage: "wrench.and.screwdriver",
                                variant: .primaryCopper,
                                size: .compact
                            ) {
                                isShowingClaimCreator = true
                            }
                            .accessibilityIdentifier("warrantyDetail.addClaimButton")

                            TactileActionButton(
                                code: "EXT+",
                                title: "办理延保",
                                systemImage: "plus.circle",
                                variant: .blueprintOutline,
                                size: .compact
                            ) {
                                extendMonths = 12
                                extendTermsNote = ""
                                isShowingExtendSheet = true
                            }
                            .accessibilityIdentifier("warrantyDetail.extendButton")
                        }
                    }

                    // 03 承保档案、渠道、订单号、序列号与条款
                    BlueprintCard(figureCode: "SPEC-01", title: "保单凭证与保障条款") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            VStack(spacing: 0) {
                                BlueprintListCell(
                                    indexCode: "TEL",
                                    title: record.supportContact.isEmpty ? "未登记客服热线" : record.supportContact,
                                    subtitle: "承保方：\(record.providerName)",
                                    trailingValue: record.supportContact.isEmpty ? nil : "复制",
                                    showsChevron: false
                                ) {
                                    guard !record.supportContact.isEmpty else { return }
                                    UIPasteboard.general.string = record.supportContact
                                    viewModel.container.toastCenter.show(
                                        code: "COPY",
                                        message: "已复制客服热线：\(record.supportContact)",
                                        tone: .success
                                    )
                                }

                                BlueprintListCell(
                                    indexCode: "S/N",
                                    title: record.serialNumber.isEmpty ? "未录入出厂序列号" : record.serialNumber,
                                    subtitle: [
                                        record.purchaseChannel.isEmpty ? nil : "渠道：\(record.purchaseChannel)",
                                        record.orderNumber.isEmpty ? nil : "订单：\(record.orderNumber)"
                                    ].compactMap { $0 }.joined(separator: " · "),
                                    trailingValue: record.serialNumber.isEmpty ? nil : "复制",
                                    showsChevron: false,
                                    showsDivider: false
                                ) {
                                    guard !record.serialNumber.isEmpty else { return }
                                    UIPasteboard.general.string = record.serialNumber
                                    viewModel.container.toastCenter.show(
                                        code: "COPY",
                                        message: "已复制序列号：\(record.serialNumber)",
                                        tone: .success
                                    )
                                }
                            }

                            if !record.coverageScopeAndTerms.isEmpty {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("TERMS // 保障范围与条款")
                                        .font(typo.microStamp)
                                        .foregroundStyle(colors.hearthCopper)
                                    Text(record.coverageScopeAndTerms)
                                        .font(typo.bodyText)
                                        .foregroundStyle(colors.blueprintInk)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }

                            if !record.serviceClaimNotes.isEmpty {
                                Text("备忘：\(record.serviceClaimNotes)")
                                    .font(typo.captionText)
                                    .foregroundStyle(colors.mutedInk)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            if !proofPhotos.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("PROOF // 发票与订单凭证截图（\(proofPhotos.count) 张）")
                                        .font(typo.microStamp)
                                        .foregroundStyle(colors.patinaGreen)
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: spacing.xs) {
                                            ForEach(proofPhotos) { photo in
                                                WarrantyProofPhotoPlateView(
                                                    photo: photo,
                                                    viewModel: viewModel
                                                ) {
                                                    sensory.emit(.buttonTap)
                                                    lightboxPhoto = photo
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 04 临期预警通知控制台
                    BlueprintCard(figureCode: "NTF-01", title: "保修到期预警提醒") {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            BlueprintToggleSwitch(
                                code: "NTF",
                                title: record.isReminderEnabled ? "到期提醒已启用（\(String(format: "%02d:%02d", record.reminderHour, record.reminderMinute))）" : "到期提醒已静音",
                                subtitle: "提前 \(record.reminderLeadDays) 天与到期日当日发送本地通知",
                                isOn: Binding(
                                    get: { record.isReminderEnabled },
                                    set: { newValue in
                                        var updated = record
                                        updated.isReminderEnabled = newValue
                                        Task { @MainActor in
                                            _ = await viewModel.updateWarranty(before: record, after: updated)
                                        }
                                    }
                                )
                            )

                            if record.isReminderEnabled {
                                HStack(spacing: spacing.xs) {
                                    ForEach([7, 15, 30, 60], id: \.self) { lead in
                                        BlueprintTagChip(
                                            code: "D-\(lead)",
                                            title: "提前 \(lead) 天",
                                            isSelected: record.reminderLeadDays == lead
                                        ) {
                                            guard record.reminderLeadDays != lead else { return }
                                            var updated = record
                                            updated.reminderLeadDays = lead
                                            Task { @MainActor in
                                                _ = await viewModel.updateWarranty(before: record, after: updated)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 05 售后报修与维修记录时间轴
                    BlueprintCard(
                        figureCode: "CLAIM-LOG",
                        title: "报修与维修记录时间线",
                        badgeText: "\(claims.count) 次",
                        badgeTone: claims.isEmpty ? .neutral : .copper
                    ) {
                        if claims.isEmpty {
                            VStack(alignment: .leading, spacing: spacing.xs) {
                                Text("暂无售后报修与维修日志")
                                    .font(typo.bodyStrong)
                                    .foregroundStyle(colors.blueprintInk)
                                Text("发生官方检测、更换零件或付费维修时可点击「登记维修日志」留痕，费用自动计入设备持有成本。")
                                    .font(typo.captionText)
                                    .foregroundStyle(colors.mutedInk)
                            }
                        } else {
                            VStack(alignment: .leading, spacing: spacing.sm) {
                                HStack {
                                    Text("REPAIR TIMELINE // 维修留痕")
                                        .font(typo.microStamp)
                                        .foregroundStyle(colors.patinaGreen)
                                    Spacer()
                                    Text("计入持有成本 \(record.totalClaimCost.formattedDisplay)")
                                        .font(typo.microStamp)
                                        .foregroundStyle(colors.hearthCopper)
                                }

                                ForEach(Array(claims.enumerated()), id: \.element.id) { idx, claim in
                                    claimTimelineRow(
                                        claim: claim,
                                        isLast: idx == claims.count - 1,
                                        colors: colors,
                                        typo: typo,
                                        spacing: spacing
                                    )
                                }
                            }
                        }
                    }

                    // 06 关联电子保单与购置发票（实装接入家庭文档库）
                    BlueprintCard(
                        figureCode: "DOC-01",
                        title: "关联电子保单与购置发票",
                        badgeText: linkedDocs.isEmpty ? "EMPTY" : "\(linkedDocs.count) 份",
                        badgeTone: linkedDocs.isEmpty ? .neutral : .patina
                    ) {
                        VStack(alignment: .leading, spacing: spacing.sm) {
                            if linkedDocs.isEmpty {
                                Text("暂未挂载电子发票或 PDF 保修卡，可点击下方按钮直接归档并关联本保修单。")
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
                                title: "归档保单 / 发票原件",
                                systemImage: "doc.badge.plus",
                                variant: .blueprintOutline,
                                size: .compact
                            ) {
                                isPresentingDocumentEditor = true
                            }
                            .accessibilityIdentifier("warrantyDetail.archiveDocumentButton")
                        }
                    }

                    // 07 删除保修档案
                    TactileActionButton(
                        code: "DEL",
                        title: "删除此保修档案",
                        systemImage: HearthSymbolCatalog.Action.clear,
                        variant: .destructiveAlert,
                        size: .regular
                    ) {
                        confirmDelete(warranty: record)
                    }
                }
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.sm)
                .padding(.bottom, 108)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func claimTimelineRow(
        claim: WarrantyClaimRecordEntity,
        isLast: Bool,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: spacing.xs) {
                TechnicalBadge(
                    claim.status.displayName,
                    tone: claim.status == .resolved ? .patina : (claim.status == .rejected ? .alert : .copper)
                )
                Text(HouseholdSnapshotProjector.formatShortDate(claim.reportedAt))
                    .font(typo.technicalCode)
                    .foregroundStyle(colors.blueprintInk)
                if !claim.serviceOrderNumber.isEmpty {
                    Text("#\(claim.serviceOrderNumber)")
                        .font(typo.microStamp)
                        .foregroundStyle(colors.mutedInk)
                }
                Spacer()
                if let cost = claim.cost, cost.minorUnits > 0 {
                    Text(cost.formattedDisplay)
                        .font(typo.monoBody)
                        .fontWeight(.semibold)
                        .foregroundStyle(colors.hearthCopper)
                } else {
                    Text("保内免费")
                        .font(typo.microStamp)
                        .foregroundStyle(colors.patinaGreen)
                }
            }

            Text(claim.issueDescription)
                .font(typo.bodyStrong)
                .foregroundStyle(colors.blueprintInk)
                .fixedSize(horizontal: false, vertical: true)

            if !claim.repairVendor.isEmpty {
                Text("维修商：\(claim.repairVendor)")
                    .font(typo.captionText)
                    .foregroundStyle(colors.mutedInk)
            }

            if !claim.resolution.isEmpty {
                Text("处理结果：\(claim.resolution)")
                    .font(typo.captionText)
                    .foregroundStyle(colors.mutedInk)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !claim.replacedParts.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(claim.replacedParts, id: \.self) { part in
                            TechnicalBadge("换件: \(part)", tone: .brass)
                        }
                    }
                }
            }

            if !claim.photos.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: spacing.xs) {
                        ForEach(claim.photos) { photo in
                            WarrantyProofPhotoPlateView(
                                photo: photo,
                                viewModel: viewModel,
                                width: 88,
                                height: 64
                            ) {
                                sensory.emit(.buttonTap)
                                lightboxPhoto = photo
                            }
                        }
                    }
                }
            }

            HStack(spacing: spacing.xs) {
                Button {
                    sensory.emit(.buttonTap)
                    editingClaimTarget = claim
                } label: {
                    Text("编辑/更新进度")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(colors.hearthCopper)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(colors.hearthCopperWash)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))
                }
                .buttonStyle(MechanicalPressButtonStyle())

                Button {
                    sensory.emit(.warning)
                    deleteClaimTarget = claim
                } label: {
                    Text("移除")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(colors.redPencilAlert)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(colors.recessedSurface)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))
                }
                .buttonStyle(MechanicalPressButtonStyle())
            }

            if !isLast {
                Rectangle()
                    .fill(colors.hairlineBorder)
                    .frame(height: spacing.hairlineWidth)
                    .padding(.top, 4)
            }
        }
    }

    private func topBar(
        item: WarrantyEvaluatedItem?,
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
                    Text("返回")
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
            .accessibilityIdentifier("warrantyDetail.backButton")

            Spacer()

            if viewModel.canUndo {
                Button {
                    sensory.emit(.buttonTap)
                    Task { @MainActor in
                        await viewModel.undoLastCommand()
                    }
                } label: {
                    Image(systemName: HearthSymbolCatalog.Action.undo)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(colors.hearthCopper)
                        .frame(width: 36, height: 36)
                        .background(colors.hearthCopperWash)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                }
                .buttonStyle(MechanicalPressButtonStyle())
                .accessibilityIdentifier("warrantyDetail.undoButton")
            }

            if viewModel.canRedo {
                Button {
                    sensory.emit(.buttonTap)
                    Task { @MainActor in
                        await viewModel.redoLastCommand()
                    }
                } label: {
                    Image(systemName: "arrow.uturn.forward")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(colors.blueprintInk)
                        .frame(width: 36, height: 36)
                        .background(colors.vellumSurface)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                }
                .buttonStyle(MechanicalPressButtonStyle())
                .accessibilityIdentifier("warrantyDetail.redoButton")
            }

            if item != nil {
                Button {
                    sensory.emit(.buttonTap)
                    isEditingWarranty = true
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
                .accessibilityIdentifier("warrantyDetail.editButton")
            }
        }
    }

    private func extendSheet(
        for item: WarrantyEvaluatedItem,
        colors: BlueprintColorTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: "WRT-EXT",
                title: "办理保修延保",
                subtitle: "为「\(item.assetName)」追加保障月数",
                primaryActionTitle: "确认延保",
                primaryAccessibilityID: "warrantyExtend.confirmButton",
                onDismiss: { isShowingExtendSheet = false },
                onPrimaryAction: {
                    Task { @MainActor in
                        if await viewModel.extendWarranty(item.record, additionalMonths: extendMonths, termsNote: extendTermsNote) {
                            isShowingExtendSheet = false
                        }
                    }
                }
            )
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.md)
            .padding(.bottom, spacing.xs)

            Rectangle()
                .fill(colors.hairlineBorder)
                .frame(height: spacing.hairlineWidth)

            ScrollView {
                VStack(alignment: .leading, spacing: spacing.md) {
                    BlueprintStepperField(
                        code: "EXT",
                        title: "追加延保月数",
                        value: $extendMonths,
                        in: 1...240,
                        step: 6,
                        unitLabel: "月"
                    )

                    HStack(spacing: spacing.xs) {
                        ForEach([6, 12, 24, 36], id: \.self) { m in
                            BlueprintTagChip(
                                code: "+\(m)M",
                                title: m >= 12 ? "+\(m / 12) 年" : "+\(m) 月",
                                isSelected: extendMonths == m
                            ) {
                                extendMonths = m
                            }
                        }
                    }

                    BlueprintTextEditor(
                        code: "TERMS",
                        title: "延保补充条款或凭证说明（可选）",
                        text: $extendTermsNote,
                        placeholder: "例如：京东全保修服务延保两年，含上门拆装"
                    )

                    TactileActionButton(
                        code: "EXT+",
                        title: "追加 \(extendMonths) 个月保障并更新状态",
                        systemImage: HearthSymbolCatalog.Action.check,
                        variant: .primaryCopper,
                        size: .large
                    ) {
                        Task { @MainActor in
                            if await viewModel.extendWarranty(item.record, additionalMonths: extendMonths, termsNote: extendTermsNote) {
                                isShowingExtendSheet = false
                            }
                        }
                    }
                }
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.md)
            }
        }
    }

    private func confirmDelete(warranty: WarrantyRecordEntity) {
        deleteWarrantyDialog = BlueprintDialogSpec(
            code: "DEL-WRT",
            title: "删除「\(warranty.providerName)」保修单？",
            message: "将移除该保修档案、报修记录及待触发临期提醒；误删可在列表顶栏点击「撤销」恢复。",
            confirmTitle: "确认删除",
            confirmCode: "DEL",
            isDestructive: true
        ) {
            Task { @MainActor in
                if await viewModel.deleteWarranty(warranty) {
                    dismiss()
                }
            }
        }
    }

    private func badgeTone(for state: WarrantyCoverageState) -> TechnicalBadge.Tone {
        switch state {
        case .active: return .patina
        case .expiringSoon: return .brass
        case .expired: return .alert
        case .extended: return .copper
        case .noWarranty: return .neutral
        }
    }

    private func ringTone(for state: WarrantyCoverageState) -> TechnicalBadge.Tone {
        switch state {
        case .active: return .patina
        case .expiringSoon: return .brass
        case .expired: return .alert
        case .extended: return .copper
        case .noWarranty: return .copper
        }
    }
}
