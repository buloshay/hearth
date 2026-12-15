import SwiftUI

/// 【职责说明】：单条维保计划全维度详情页，展示倒计时/逾期状态、提醒提前量（1/3/7天）快速调节、打卡/补录/跳过/改期/暂停闭环以及执行历史时间轴。
/// 【设计模式】：响应式详情视图 (Reactive Detail View) + 命令消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，始终通过 `taskID` 从 `MaintenanceViewModel` 读取最新状态。
public struct MaintenanceTaskDetailView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let taskID: UUID
    private let viewModel: MaintenanceViewModel

    @State private var checkInMode: MaintenanceCheckInSheetView.Mode?
    @State private var isShowingReschedule: Bool = false
    @State private var isShowingEditSheet: Bool = false
    @State private var isShowingSkipDialog: Bool = false
    @State private var skipReason: String = ""
    @State private var deleteDialog: BlueprintDialogSpec?
    @State private var previewPhoto: AssetPhotoReference?
    @State private var documentVaultViewModel: DocumentVaultViewModel
    @State private var archivingLogTarget: MaintenanceLogEntity?
    @State private var selectedDocumentID: UUID?

    /// 【业务意图】：构造维保计划详情页。
    /// 【边界条件】：当任务被删除或撤销移除时展示返回提示页。
    /// 【副作用说明】：所有变更均通过 `MaintenanceViewModel` 的命令调度器执行。
    public init(taskID: UUID, viewModel: MaintenanceViewModel) {
        self.taskID = taskID
        self.viewModel = viewModel
        self._documentVaultViewModel = State(initialValue: DocumentVaultViewModel(container: viewModel.container))
    }

    /// 【业务意图】：渲染自定义导航头、排期仪表卡、主操作条、提醒开关、清单指南与打卡日志时间轴。
    /// 【边界条件】：隐藏系统导航条并保留底部悬浮安全距离。
    /// 【副作用说明】：无直接写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        Group {
            if let task = viewModel.task(byID: taskID) {
                detailContent(task: task, colors: colors, typo: typo, spacing: spacing)
            } else {
                VStack(spacing: spacing.md) {
                    topBar(task: nil, colors: colors, spacing: spacing)
                    Spacer()
                    BlueprintEmptyStateView(
                        figureCode: "MNT-GONE",
                        systemImage: HearthSymbolCatalog.Action.alert,
                        title: "该维保计划已移除",
                        message: "该计划可能已被删除或撤销，你可以返回维保中心查看其他排期。",
                        primaryActionTitle: "返回维保中心",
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
        .blueprintDialog(item: $deleteDialog)
        .sheet(isPresented: Binding(
            get: { checkInMode != nil },
            set: { if !$0 { checkInMode = nil } }
        )) {
            if let task = viewModel.task(byID: taskID), let mode = checkInMode {
                MaintenanceCheckInSheetView(
                    task: task,
                    assetName: viewModel.assetName(for: task.assetID),
                    mode: mode,
                    viewModel: viewModel
                )
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: viewModel.container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
            }
        }
        .sheet(isPresented: $isShowingReschedule) {
            if let task = viewModel.task(byID: taskID) {
                MaintenanceRescheduleSheetView(task: task, viewModel: viewModel)
                    .decorated(by: theme.makeCanvasGridDecorator())
                    .blueprintToastHost(center: viewModel.container.toastCenter)
                    .hearthTheme(theme)
                    .hearthSensory(sensory)
                    .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
            }
        }
        .sheet(isPresented: $isShowingEditSheet) {
            if let task = viewModel.task(byID: taskID) {
                MaintenancePlanEditorSheetView(viewModel: viewModel, editingTask: task)
                    .decorated(by: theme.makeCanvasGridDecorator())
                    .blueprintToastHost(center: viewModel.container.toastCenter)
                    .hearthTheme(theme)
                    .hearthSensory(sensory)
                    .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
            }
        }
        .sheet(isPresented: $isShowingSkipDialog) {
            if let task = viewModel.task(byID: taskID) {
                skipPromptSheet(task: task, colors: colors, spacing: spacing)
                    .decorated(by: theme.makeCanvasGridDecorator())
                    .blueprintToastHost(center: viewModel.container.toastCenter)
                    .hearthTheme(theme)
                    .hearthSensory(sensory)
                    .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
            }
        }
        .sheet(item: $previewPhoto) { photo in
            CheckInPhotoLightboxView(photo: photo, viewModel: viewModel)
                .decorated(by: theme.makeCanvasGridDecorator())
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(item: $archivingLogTarget) { targetLog in
            let activeTask = viewModel.task(byID: taskID)
            DocumentEditorSheetView(
                viewModel: documentVaultViewModel,
                preselectedAssetID: activeTask?.assetID,
                preselectedMaintenanceLogID: targetLog.id,
                preselectedKind: .invoice,
                preselectedTitle: "\(activeTask?.title ?? "维保记录") 发票工单",
                preselectedNotes: targetLog.performerNote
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
        .navigationDestination(item: $selectedDocumentID) { docID in
            DocumentDetailView(documentID: docID, viewModel: documentVaultViewModel)
        }
        .task(id: viewModel.container.experienceState.dataRevision) {
            await documentVaultViewModel.reload(showToast: false)
        }
    }

    @ViewBuilder
    private func detailContent(
        task: MaintenanceTaskEntity,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let assetName = viewModel.assetName(for: task.assetID)
        let roomLabel = viewModel.roomName(for: task.roomID) ?? "全屋通用"
        let taskLogs = viewModel.logs(forTaskID: task.id)
        let stateDisplay = HearthSymbolCatalog.display(for: task.state)
        let remainingDays = viewModel.daysUntilDue(for: task)
        let totalCostMinor = taskLogs.reduce(into: Int64(0)) { $0 += ($1.cost?.minorUnits ?? 0) }

        ScrollView {
            VStack(alignment: .leading, spacing: spacing.md) {
                topBar(task: task, colors: colors, spacing: spacing)

                BlueprintPageHeader(
                    sheetCode: "PLAN // \(task.templateCode ?? task.category.shortCode)",
                    title: task.title,
                    subtitle: "\(assetName) · \(roomLabel) · \(task.recurrenceRule.displayText)",
                    statusCode: stateDisplay.label,
                    statusTone: badgeTone(for: task.state)
                ) {
                    TechnicalBadge(task.category.displayName, tone: .copper)
                }

                // 01 排期与提醒控制台
                BlueprintCard(
                    figureCode: "SCH-01",
                    title: "周期状态与提醒调度",
                    badgeText: task.recurrenceRule.displayText,
                    badgeTone: badgeTone(for: task.state)
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        HStack(spacing: spacing.sm) {
                            MetricReadout(
                                code: "DUE",
                                label: "下次计划截止",
                                value: HouseholdSnapshotProjector.formatShortDate(task.nextDueDate),
                                accentCopper: task.state == .dueSoon,
                                tone: task.state == .overdue ? .alert : (task.state == .dueSoon ? .copper : .patina)
                            )

                            MetricReadout(
                                code: "COUNT",
                                label: remainingDaysLabel(remainingDays, state: task.state),
                                value: remainingDaysValue(remainingDays, state: task.state),
                                unit: "DAYS",
                                tone: task.state == .overdue ? .alert : .patina
                            )
                        }

                        HStack(spacing: spacing.sm) {
                            MetricReadout(
                                code: "LAST",
                                label: "上次完成打卡",
                                value: HouseholdSnapshotProjector.formatShortDate(task.lastCompletedAt)
                            )
                            MetricReadout(
                                code: "SPEND",
                                label: "历史累计花费",
                                value: MonetaryAmount(minorUnits: totalCostMinor).formattedDisplay
                            )
                        }

                        BlueprintToggleSwitch(
                            code: "NTF",
                            title: task.isReminderEnabled ? "本地通知提醒已开启（\(String(format: "%02d:%02d", task.reminderHour, task.reminderMinute))）" : "本地通知提醒已静音",
                            subtitle: "提前 \(task.reminderLeadDays) 天与到期日当天发送提醒",
                            isOn: Binding(
                                get: { task.isReminderEnabled },
                                set: { newValue in
                                    var updated = task
                                    updated.isReminderEnabled = newValue
                                    Task { @MainActor in
                                        _ = await viewModel.updateTask(before: task, after: updated)
                                    }
                                }
                            )
                        )

                        if task.isReminderEnabled {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("QUICK LEAD // 临期提前提醒窗口")
                                    .font(typo.microStamp)
                                    .foregroundStyle(colors.hearthCopper)
                                HStack(spacing: spacing.xs) {
                                    ForEach([1, 3, 7], id: \.self) { lead in
                                        BlueprintTagChip(
                                            code: "D-\(lead)",
                                            title: "提前 \(lead) 天",
                                            isSelected: task.reminderLeadDays == lead
                                        ) {
                                            guard task.reminderLeadDays != lead else { return }
                                            var updated = task
                                            updated.reminderLeadDays = lead
                                            Task { @MainActor in
                                                _ = await viewModel.updateTask(before: task, after: updated)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // 02 执行与排期动作组
                BlueprintCard(figureCode: "OPS-01", title: "打卡执行与排期调整") {
                    VStack(spacing: spacing.xs) {
                        TactileActionButton(
                            code: "DONE",
                            title: "完成本次维保打卡",
                            systemImage: HearthSymbolCatalog.Action.check,
                            variant: .primaryCopper,
                            size: .large
                        ) {
                            checkInMode = .checkIn
                        }
                        .accessibilityIdentifier("maintenanceDetail.checkInButton")

                        HStack(spacing: spacing.xs) {
                            TactileActionButton(
                                code: "SKIP",
                                title: "跳过一次（顺延）",
                                systemImage: "forward.end",
                                variant: .blueprintOutline,
                                size: .compact
                            ) {
                                skipReason = ""
                                isShowingSkipDialog = true
                            }
                            .accessibilityIdentifier("maintenanceDetail.skipButton")

                            TactileActionButton(
                                code: "MOVE",
                                title: "改期",
                                systemImage: "calendar.badge.clock",
                                variant: .blueprintOutline,
                                size: .compact
                            ) {
                                isShowingReschedule = true
                            }
                            .accessibilityIdentifier("maintenanceDetail.rescheduleButton")
                        }

                        HStack(spacing: spacing.xs) {
                            TactileActionButton(
                                code: "BACK",
                                title: "补录历史记录",
                                systemImage: "clock.arrow.circlepath",
                                variant: .ghostInk,
                                size: .compact
                            ) {
                                checkInMode = .backfill
                            }
                            .accessibilityIdentifier("maintenanceDetail.backfillButton")

                            TactileActionButton(
                                code: task.state == .paused ? "PLAY" : "HOLD",
                                title: task.state == .paused ? "恢复排期" : "暂停计划",
                                systemImage: task.state == .paused ? "play.circle" : "pause.circle",
                                variant: .ghostInk,
                                size: .compact
                            ) {
                                Task { @MainActor in
                                    _ = await viewModel.togglePause(task)
                                }
                            }
                        }
                    }
                }

                // 03 作业清单、所需工具耗材与提示文案
                BlueprintCard(
                    figureCode: "SOP-01",
                    title: "作业指南与耗材准备",
                    badgeText: "约 \(task.estimatedDurationMinutes) 分钟",
                    badgeTone: .neutral
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        if !task.guidanceNote.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("GUIDANCE // 操作与安全要点")
                                    .font(typo.microStamp)
                                    .foregroundStyle(colors.hearthCopper)
                                Text(task.guidanceNote)
                                    .font(typo.bodyText)
                                    .foregroundStyle(colors.blueprintInk)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        if !task.requiredToolsAndConsumables.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("TOOLS & CONSUMABLES // 所需工具耗材")
                                    .font(typo.microStamp)
                                    .foregroundStyle(colors.hearthCopper)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        ForEach(task.requiredToolsAndConsumables, id: \.self) { item in
                                            TechnicalBadge(item, tone: .brass)
                                        }
                                    }
                                }
                            }
                        }

                        if !task.checklistSteps.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("CHECKLIST // 标准作业步骤")
                                    .font(typo.microStamp)
                                    .foregroundStyle(colors.hearthCopper)
                                ForEach(0..<task.checklistSteps.count, id: \.self) { idx in
                                    let step = task.checklistSteps[idx]
                                    HStack(alignment: .top, spacing: spacing.xs) {
                                        Text(String(format: "%02d", idx + 1))
                                            .font(typo.technicalCode)
                                            .foregroundStyle(colors.hearthCopper)
                                            .padding(.horizontal, 5)
                                            .padding(.vertical, 2)
                                            .background(colors.hearthCopperWash)
                                            .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))
                                        Text(step)
                                            .font(typo.bodyText)
                                            .foregroundStyle(colors.blueprintInk)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Spacer(minLength: 0)
                                    }
                                }
                            }
                        }

                        if !task.notes.isEmpty {
                            Text("备注：\(task.notes)")
                                .font(typo.captionText)
                                .foregroundStyle(colors.mutedInk)
                        }
                    }
                }

                // 04 执行与变更历史时间轴
                BlueprintCard(
                    figureCode: "LOG-HIST",
                    title: "维保执行历史时间轴",
                    badgeText: "\(taskLogs.count) 条",
                    badgeTone: taskLogs.isEmpty ? .neutral : .patina
                ) {
                    if taskLogs.isEmpty {
                        Text("暂无历史打卡记录，完成一次维保或点击「补录历史记录」建立追踪档案。")
                            .font(typo.captionText)
                            .foregroundStyle(colors.mutedInk)
                    } else {
                        VStack(spacing: spacing.sm) {
                            ForEach(Array(taskLogs.enumerated()), id: \.element.id) { idx, log in
                                logRow(log, isLast: idx == taskLogs.count - 1, colors: colors, typo: typo, spacing: spacing)
                            }
                        }
                    }
                }

                // 05 删除计划
                TactileActionButton(
                    code: "DEL",
                    title: "删除此维保计划",
                    systemImage: HearthSymbolCatalog.Action.clear,
                    variant: .destructiveAlert,
                    size: .regular
                ) {
                    confirmDelete(task: task)
                }
            }
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.sm)
            .padding(.bottom, 108)
        }
        .scrollIndicators(.hidden)
    }

    private func logRow(
        _ log: MaintenanceLogEntity,
        isLast: Bool,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: spacing.xs) {
                TechnicalBadge(
                    log.logKind.displayName,
                    tone: log.logKind == .skipped ? .neutral : (log.logKind == .rescheduled ? .brass : .patina)
                )
                Text(HouseholdSnapshotProjector.formatShortDate(log.completedAt))
                    .font(typo.technicalCode)
                    .foregroundStyle(colors.blueprintInk)
                Spacer()
                if let cost = log.cost, cost.minorUnits > 0 {
                    Text(cost.formattedDisplay)
                        .font(typo.monoBody)
                        .fontWeight(.semibold)
                        .foregroundStyle(colors.hearthCopper)
                }
            }

            if !log.consumablesUsed.isEmpty {
                Text("耗材：\(log.consumablesUsed)")
                    .font(typo.captionText)
                    .foregroundStyle(colors.blueprintInk)
            }

            if !log.performerNote.isEmpty {
                Text(log.performerNote)
                    .font(typo.captionText)
                    .foregroundStyle(colors.mutedInk)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let duration = log.durationMinutes {
                Text("实际耗时 \(duration) 分钟")
                    .font(typo.microStamp)
                    .foregroundStyle(colors.mutedInk)
            }

            if !log.photos.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: spacing.xs) {
                        ForEach(log.photos) { photo in
                            DetailLogPhotoThumb(photo: photo, viewModel: viewModel) {
                                sensory.emit(.buttonTap)
                                previewPhoto = photo
                            }
                        }
                    }
                }
            }

            let attachedDocs = viewModel.attachedDocuments(for: log)
            if !attachedDocs.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("DOCS // 已关联归档凭证（点击预览原件）")
                        .font(typo.microStamp)
                        .foregroundStyle(colors.patinaGreen)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: spacing.xs) {
                            ForEach(attachedDocs) { doc in
                                BlueprintTagChip(
                                    code: doc.isPDF ? "PDF" : doc.documentType.shortCode,
                                    title: doc.title,
                                    systemImage: HearthSymbolCatalog.symbol(for: doc.documentType),
                                    isSelected: false
                                ) {
                                    selectedDocumentID = doc.id
                                }
                                .accessibilityIdentifier("maintenanceDetail.previewLogDoc.\(doc.id.uuidString)")
                            }
                        }
                    }
                }
            }

            Button {
                sensory.emit(.sheetOpen)
                archivingLogTarget = log
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "doc.badge.plus")
                        .font(.system(size: 11, weight: .semibold))
                    Text("归档本次发票 / 工单 PDF")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(colors.hearthCopper)
                .padding(.horizontal, 10)
                .frame(minHeight: 30)
                .background(colors.hearthCopperWash)
                .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
            }
            .buttonStyle(MechanicalPressButtonStyle())
            .accessibilityIdentifier("maintenanceDetail.archiveLogDocButton")

            if !isLast {
                Rectangle()
                    .fill(colors.hairlineBorder)
                    .frame(height: spacing.hairlineWidth)
                    .padding(.top, 4)
            }
        }
    }

    private func topBar(
        task: MaintenanceTaskEntity?,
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
                    Text("返回维保")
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
            .accessibilityIdentifier("maintenanceDetail.backButton")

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
                .accessibilityIdentifier("maintenanceDetail.undoButton")
            }

            if task != nil {
                Button {
                    sensory.emit(.buttonTap)
                    isShowingEditSheet = true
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
                .accessibilityIdentifier("maintenanceDetail.editButton")
            }
        }
    }

    private func skipPromptSheet(
        task: MaintenanceTaskEntity,
        colors: BlueprintColorTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: "MNT-SKIP",
                title: "跳过本次维保周期",
                subtitle: "计划将自动顺延一个周期（\(task.recurrenceRule.displayText)）",
                primaryActionTitle: "确认跳过",
                primaryAccessibilityID: "maintenanceSkip.confirmButton",
                onDismiss: { isShowingSkipDialog = false },
                onPrimaryAction: {
                    Task { @MainActor in
                        if await viewModel.skipOccurrence(task, reason: skipReason) {
                            isShowingSkipDialog = false
                        }
                    }
                }
            )
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.md)

            ScrollView {
                VStack(alignment: .leading, spacing: spacing.md) {
                    BlueprintTextEditor(
                        code: "REASON",
                        title: "跳过原因备注（可选）",
                        text: $skipReason,
                        placeholder: "例如：近期外出出差设备未运行，顺延至下一周期执行"
                    )

                    TactileActionButton(
                        code: "SKIP",
                        title: "跳过本次并顺延下个周期",
                        systemImage: "forward.end",
                        variant: .primaryCopper,
                        size: .large
                    ) {
                        Task { @MainActor in
                            if await viewModel.skipOccurrence(task, reason: skipReason) {
                                isShowingSkipDialog = false
                            }
                        }
                    }
                }
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.md)
            }
        }
    }

    private func confirmDelete(task: MaintenanceTaskEntity) {
        deleteDialog = BlueprintDialogSpec(
            code: "DEL-MNT",
            title: "删除维保计划「\(task.title)」？",
            message: "将移除该周期排期、关联打卡日志及待触发通知；误删可在列表顶栏点击「撤销」恢复。",
            confirmTitle: "确认删除",
            confirmCode: "DEL",
            isDestructive: true
        ) {
            Task { @MainActor in
                if await viewModel.deleteTask(task) {
                    dismiss()
                }
            }
        }
    }

    private func remainingDaysLabel(_ days: Int?, state: MaintenanceTaskState) -> String {
        if state == .paused { return "当前处于暂停" }
        guard let days else { return "排期倒计时" }
        if days < 0 { return "已逾期天数" }
        if days == 0 { return "今日到期" }
        return "距离到期还有"
    }

    private func remainingDaysValue(_ days: Int?, state: MaintenanceTaskState) -> String {
        if state == .paused { return "HOLD" }
        guard let days else { return "—" }
        return String(format: "%02d", abs(days))
    }

    private func badgeTone(for state: MaintenanceTaskState) -> TechnicalBadge.Tone {
        switch state {
        case .overdue: return .alert
        case .dueSoon: return .copper
        case .scheduled, .completed: return .patina
        case .paused: return .neutral
        }
    }
}

private struct DetailLogPhotoThumb: View {
    @Environment(\.hearthTheme) private var theme
    let photo: AssetPhotoReference
    let viewModel: MaintenanceViewModel
    let onTap: () -> Void
    @State private var data: Data?

    var body: some View {
        let colors = theme.makeColors()
        let spacing = theme.makeSpacing()

        Button(action: onTap) {
            Group {
                if let data, let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        colors.recessedSurface
                        Image(systemName: HearthSymbolCatalog.Action.photo)
                            .foregroundStyle(colors.mutedInk)
                    }
                }
            }
            .frame(width: 72, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                    .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
            )
        }
        .buttonStyle(MechanicalPressButtonStyle())
        .task(id: photo.id) {
            data = await viewModel.loadThumbnail(for: photo)
        }
    }
}

private struct CheckInPhotoLightboxView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.dismiss) private var dismiss
    let photo: AssetPhotoReference
    let viewModel: MaintenanceViewModel
    @State private var fullData: Data?

    var body: some View {
        let colors = theme.makeColors()
        let spacing = theme.makeSpacing()

        VStack(spacing: spacing.md) {
            BlueprintModalHeader(
                sheetCode: "PHOTO",
                title: photo.caption.isEmpty ? "现场打卡照片" : photo.caption,
                onDismiss: { dismiss() }
            )
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.md)

            Spacer()
            if let fullData, let uiImage = UIImage(data: fullData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous))
                    .padding(.horizontal, spacing.md)
            } else {
                ProgressView().tint(colors.hearthCopper)
            }
            Spacer()
        }
        .task(id: photo.id) {
            fullData = await viewModel.loadFullImageData(for: photo)
        }
    }
}
