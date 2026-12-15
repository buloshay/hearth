import SwiftUI

/// 【职责说明】：「03 维保」主导航 Tab 根视图，全面落地今日/本周待办、工程日历、资产/房间/品类/状态多维筛选、模板库管理、通知引导与可撤销命令闭环。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 外观消费端 + 依赖注入消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，业务操作全部委托 `MaintenanceViewModel`。
public struct MaintenanceRootView: View {
    private struct PlanEditorTarget: Identifiable {
        let id = UUID()
        let editingTask: MaintenanceTaskEntity?
        let initialTemplate: MaintenanceTemplateEntity?
    }

    private struct TemplateEditorTarget: Identifiable {
        let id = UUID()
        let editingTemplate: MaintenanceTemplateEntity?
    }

    private struct WarrantyEditorTarget: Identifiable {
        let id = UUID()
        let editingWarranty: WarrantyRecordEntity?
        let preselectedAsset: AssetEntity?
    }

    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let sheetCode: String
    @State private var viewModel: MaintenanceViewModel
    @State private var warrantyViewModel: WarrantyViewModel
    @State private var selectedTaskID: UUID?
    @State private var selectedWarrantyID: UUID?
    @State private var quickCheckInTask: MaintenanceTaskEntity?
    @State private var planEditorTarget: PlanEditorTarget?
    @State private var templateEditorTarget: TemplateEditorTarget?
    @State private var warrantyEditorTarget: WarrantyEditorTarget?
    @State private var isShowingWarrantyBatchSheet: Bool = false
    @State private var isShowingWarrantyRuleManager: Bool = false
    @State private var deleteTemplateDialog: BlueprintDialogSpec?

    /// 【业务意图】：构造「维保计划与保修追踪」主根视图。
    /// 【边界条件】：维保状态由 `MaintenanceViewModel` 托管，保修状态由 `WarrantyViewModel` 托管。
    /// 【副作用说明】：首次挂载与全局 `dataRevision` 变更时刷新数据并同步提醒队列。
    public init(sheetCode: String, container: AppDependencyContainer) {
        self.sheetCode = sheetCode
        self._viewModel = State(initialValue: MaintenanceViewModel(container: container))
        self._warrantyViewModel = State(initialValue: WarrantyViewModel(container: container))
    }

    /// 【业务意图】：渲染页眉、通知权限引导条、4 段式工作台切换、多视图内容与各类模态抽屉。
    /// 【边界条件】：隐藏系统导航条并保证底部 108pt 安全留白避开 `BlueprintTabBar`。
    /// 【副作用说明】：无直接持久化副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let spacing = theme.makeSpacing()
        let summary = viewModel.metricsSummary
        let warrantySummary = warrantyViewModel.metricsSummary
        let isWarrantyMode = viewModel.workspaceMode == .warranty

        NavigationStack {
            BlueprintPullToRefreshScrollView(onRefresh: {
                await viewModel.reload(showToast: true)
                await warrantyViewModel.reload(showToast: false)
            }) {
                BlueprintPageHeader(
                    sheetCode: sheetCode,
                    title: isWarrantyMode ? "设备保修与售后追踪" : "维保计划与提醒",
                    subtitle: isWarrantyMode
                        ? "起保推算 · 30天临期预警 · 延保管理 · 售后报修时间轴"
                        : "模板下发 · 今日/本周待办 · 月历巡检 · 本地通知直达",
                    statusCode: isWarrantyMode
                        ? (warrantySummary.expiringSoonCount > 0 ? "\(warrantySummary.expiringSoonCount) EXPIRING" : "\(warrantySummary.coveredCount) COVERED")
                        : (summary.overdueCount > 0 ? "\(summary.overdueCount) OVERDUE" : "\(summary.activePlanCount) PLANS"),
                    statusTone: isWarrantyMode
                        ? (warrantySummary.expiringSoonCount > 0 ? .brass : .patina)
                        : (summary.overdueCount > 0 ? .alert : .patina)
                ) {
                    headerToolbar(colors: colors, spacing: spacing)
                }

                if !isWarrantyMode {
                    MaintenanceNotificationBannerCard(
                        authStatus: viewModel.notificationAuthStatus,
                        pendingReminderCount: viewModel.pendingReminderCount,
                        onRequestPermission: {
                            Task { @MainActor in
                                await viewModel.requestNotificationPermission()
                            }
                        },
                        onOpenSettings: {
                            viewModel.openSystemNotificationSettings()
                        }
                    )
                }

                BlueprintSegmentedControl(
                    options: [
                        BlueprintSegmentOption(value: MaintenanceWorkspaceMode.todo, title: "待办"),
                        BlueprintSegmentOption(value: MaintenanceWorkspaceMode.calendar, title: "日历"),
                        BlueprintSegmentOption(value: MaintenanceWorkspaceMode.allPlans, title: "全部"),
                        BlueprintSegmentOption(value: MaintenanceWorkspaceMode.templates, title: "模板库"),
                        BlueprintSegmentOption(value: MaintenanceWorkspaceMode.warranty, title: "保修")
                    ],
                    selection: $viewModel.workspaceMode
                )

                if !isWarrantyMode && viewModel.isLoading && viewModel.tasks.isEmpty && viewModel.templates.isEmpty {
                    BlueprintSkeletonList(cardCount: 3)
                } else {
                    switch viewModel.workspaceMode {
                    case .todo:
                        todoWorkspaceView(summary: summary, colors: colors, spacing: spacing)
                    case .calendar:
                        calendarWorkspaceView(colors: colors, spacing: spacing)
                    case .allPlans:
                        allPlansWorkspaceView(colors: colors, spacing: spacing)
                    case .templates:
                        MaintenanceTemplateLibrarySection(
                            viewModel: viewModel,
                            onDeployTemplate: { template in
                                planEditorTarget = PlanEditorTarget(editingTask: nil, initialTemplate: template)
                            },
                            onCreateTemplate: {
                                templateEditorTarget = TemplateEditorTarget(editingTemplate: nil)
                            },
                            onEditTemplate: { template in
                                templateEditorTarget = TemplateEditorTarget(editingTemplate: template)
                            },
                            onRequestDeleteTemplate: { template in
                                confirmDeleteTemplate(template)
                            }
                        )
                    case .warranty:
                        WarrantyOverviewSectionView(
                            viewModel: warrantyViewModel,
                            onSelectWarranty: { warrantyID in
                                selectedWarrantyID = warrantyID
                            },
                            onCreateWarranty: { asset in
                                warrantyEditorTarget = WarrantyEditorTarget(
                                    editingWarranty: nil,
                                    preselectedAsset: asset
                                )
                            },
                            onBatchRegister: {
                                isShowingWarrantyBatchSheet = true
                            },
                            onManageRules: {
                                isShowingWarrantyRuleManager = true
                            }
                        )
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $selectedTaskID) { taskID in
                MaintenanceTaskDetailView(taskID: taskID, viewModel: viewModel)
            }
            .navigationDestination(item: $selectedWarrantyID) { warrantyID in
                WarrantyDetailView(warrantyID: warrantyID, viewModel: warrantyViewModel)
            }
        }
        .blueprintDialog(item: $deleteTemplateDialog)
        .sheet(item: $quickCheckInTask) { task in
            MaintenanceCheckInSheetView(
                task: task,
                assetName: viewModel.assetName(for: task.assetID),
                mode: .checkIn,
                viewModel: viewModel
            )
            .decorated(by: theme.makeCanvasGridDecorator())
            .blueprintToastHost(center: viewModel.container.toastCenter)
            .hearthTheme(theme)
            .hearthSensory(sensory)
            .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(item: $planEditorTarget) { target in
            MaintenancePlanEditorSheetView(
                viewModel: viewModel,
                editingTask: target.editingTask,
                initialTemplate: target.initialTemplate
            )
            .decorated(by: theme.makeCanvasGridDecorator())
            .blueprintToastHost(center: viewModel.container.toastCenter)
            .hearthTheme(theme)
            .hearthSensory(sensory)
            .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(item: $templateEditorTarget) { target in
            MaintenanceTemplateEditorSheetView(
                viewModel: viewModel,
                editingTemplate: target.editingTemplate
            )
            .decorated(by: theme.makeCanvasGridDecorator())
            .blueprintToastHost(center: viewModel.container.toastCenter)
            .hearthTheme(theme)
            .hearthSensory(sensory)
            .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(item: $warrantyEditorTarget) { target in
            WarrantyEditorSheetView(
                viewModel: warrantyViewModel,
                editingWarranty: target.editingWarranty,
                preselectedAsset: target.preselectedAsset
            )
            .decorated(by: theme.makeCanvasGridDecorator())
            .blueprintToastHost(center: viewModel.container.toastCenter)
            .hearthTheme(theme)
            .hearthSensory(sensory)
            .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(isPresented: $isShowingWarrantyBatchSheet) {
            WarrantyBatchRegisterSheetView(viewModel: warrantyViewModel)
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: viewModel.container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(isPresented: $isShowingWarrantyRuleManager) {
            WarrantyRuleManagerSheetView(viewModel: warrantyViewModel)
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: viewModel.container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .task(id: viewModel.container.experienceState.dataRevision) {
            await viewModel.reload(showToast: false)
            await warrantyViewModel.reload(showToast: false)
            consumePendingDeepLinkIfPresent()
        }
        .onChange(of: viewModel.container.experienceState.pendingMaintenanceTaskID) { _, newValue in
            if newValue != nil {
                consumePendingDeepLinkIfPresent()
            }
        }
        .onChange(of: viewModel.container.experienceState.pendingWarrantyID) { _, newValue in
            if newValue != nil {
                consumePendingDeepLinkIfPresent()
            }
        }
    }

    private func consumePendingDeepLinkIfPresent() {
        if let pendingTaskID = viewModel.container.experienceState.pendingMaintenanceTaskID {
            viewModel.container.experienceState.pendingMaintenanceTaskID = nil
            if viewModel.workspaceMode == .warranty {
                viewModel.workspaceMode = .todo
            }
            selectedTaskID = pendingTaskID
        }
        if let pendingWarrantyID = viewModel.container.experienceState.pendingWarrantyID {
            viewModel.container.experienceState.pendingWarrantyID = nil
            viewModel.workspaceMode = .warranty
            selectedWarrantyID = pendingWarrantyID
        }
    }

    // MARK: - 顶栏工具钮

    private func headerToolbar(colors: BlueprintColorTokens, spacing: BlueprintSpacingTokens) -> some View {
        let canUndoAny = viewModel.canUndo || warrantyViewModel.canUndo

        return HStack(spacing: spacing.xs) {
            if canUndoAny {
                Button {
                    sensory.emit(.buttonTap)
                    Task { @MainActor in
                        if viewModel.workspaceMode == .warranty {
                            _ = await warrantyViewModel.undoLastCommand()
                        } else {
                            _ = await viewModel.undoLastCommand()
                        }
                        await viewModel.reload(showToast: false)
                        await warrantyViewModel.reload(showToast: false)
                    }
                } label: {
                    Image(systemName: HearthSymbolCatalog.Action.undo)
                        .font(.system(size: BlueprintIconScale.compact.rawValue, weight: .semibold))
                        .foregroundStyle(colors.hearthCopper)
                        .frame(width: 38, height: 38)
                        .background(colors.hearthCopperWash)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                .strokeBorder(colors.hearthCopper.opacity(0.45), lineWidth: spacing.hairlineWidth)
                        )
                }
                .buttonStyle(MechanicalPressButtonStyle())
                .accessibilityIdentifier("maintenance.undoButton")
                .accessibilityLabel("撤销上一步操作")
            }

            Button {
                sensory.emit(.buttonTap)
                viewModel.container.experienceState.isShowingGlobalSearch = true
            } label: {
                Image(systemName: HearthSymbolCatalog.Action.search)
                    .font(.system(size: BlueprintIconScale.standard.rawValue, weight: .semibold))
                    .foregroundStyle(colors.blueprintInk)
                    .frame(width: 38, height: 38)
                    .background(colors.vellumSurface)
                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                            .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                    )
            }
            .buttonStyle(MechanicalPressButtonStyle())
            .accessibilityLabel("全局搜索维保")

            Button {
                sensory.emit(.buttonTap)
                if viewModel.workspaceMode == .warranty {
                    warrantyEditorTarget = WarrantyEditorTarget(editingWarranty: nil, preselectedAsset: nil)
                } else {
                    planEditorTarget = PlanEditorTarget(editingTask: nil, initialTemplate: nil)
                }
            } label: {
                Image(systemName: HearthSymbolCatalog.Action.add)
                    .font(.system(size: BlueprintIconScale.standard.rawValue, weight: .semibold))
                    .foregroundStyle(colors.inverseInk)
                    .frame(width: 38, height: 38)
                    .background(colors.hearthCopper)
                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
            }
            .buttonStyle(MechanicalPressButtonStyle())
            .accessibilityIdentifier("maintenance.addButton")
            .accessibilityLabel(viewModel.workspaceMode == .warranty ? "新建保修单" : "新建维保计划")
        }
    }

    // MARK: - 1. 今日/本周待办视图

    @ViewBuilder
    private func todoWorkspaceView(
        summary: MaintenanceMetricsSummary,
        colors: BlueprintColorTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let buckets = viewModel.todoBuckets

        if viewModel.tasks.isEmpty {
            emptyMaintenanceView(spacing: spacing)
        } else {
            BlueprintCard(
                figureCode: "SLA-01",
                title: "全屋维保履约态势",
                badgeText: summary.overdueCount > 0 ? "\(summary.overdueCount) OVERDUE" : "ON TRACK",
                badgeTone: summary.overdueCount > 0 ? .alert : .patina
            ) {
                HStack(spacing: spacing.md) {
                    BlueprintProgressRing(
                        progress: summary.complianceRatio,
                        code: "SLA",
                        valueText: "\(Int((summary.complianceRatio * 100).rounded()))%",
                        label: "按期履约率",
                        tone: summary.overdueCount > 0 ? .brass : .patina,
                        diameter: 102
                    )

                    VStack(spacing: spacing.xs) {
                        HStack(spacing: spacing.xs) {
                            MetricReadout(
                                code: "OVR",
                                label: "已逾期",
                                value: String(format: "%02d", buckets.overdueTasks.count),
                                tone: buckets.overdueTasks.isEmpty ? .patina : .alert
                            )
                            MetricReadout(
                                code: "7D",
                                label: "近7天",
                                value: String(format: "%02d", buckets.todayTasks.count + buckets.thisWeekTasks.count),
                                accentCopper: true
                            )
                        }

                        MetricReadout(
                            code: "MONTH",
                            label: "本月已完成打卡 · 累计耗材费用 \(summary.totalMaintenanceSpend.formattedDisplay)",
                            value: String(format: "%02d", summary.monthlyCheckInCount),
                            unit: "LOGS",
                            tone: .patina
                        )
                    }
                }
            }

            if !buckets.overdueTasks.isEmpty {
                taskBucketCard(
                    figureCode: "DUE-OVR",
                    title: "已逾期需立即处理",
                    tasks: buckets.overdueTasks,
                    tone: .alert,
                    colors: colors,
                    spacing: spacing
                )
            }

            if !buckets.todayTasks.isEmpty {
                taskBucketCard(
                    figureCode: "DUE-TDY",
                    title: "今日到期维保",
                    tasks: buckets.todayTasks,
                    tone: .copper,
                    colors: colors,
                    spacing: spacing
                )
            }

            if !buckets.thisWeekTasks.isEmpty {
                taskBucketCard(
                    figureCode: "DUE-WK",
                    title: "本周内待办（未来 7 天）",
                    tasks: buckets.thisWeekTasks,
                    tone: .brass,
                    colors: colors,
                    spacing: spacing
                )
            }

            if !buckets.upcomingTasks.isEmpty {
                taskBucketCard(
                    figureCode: "DUE-FUT",
                    title: "后续周期排期",
                    tasks: buckets.upcomingTasks,
                    tone: .patina,
                    colors: colors,
                    spacing: spacing
                )
            }

            if buckets.actionableCount == 0 && buckets.upcomingTasks.isEmpty && !buckets.pausedTasks.isEmpty {
                BlueprintCard(figureCode: "HOLD", title: "当前仅有已暂停计划", badgeText: "\(buckets.pausedTasks.count)", badgeTone: .neutral) {
                    taskListStack(buckets.pausedTasks, colors: colors, spacing: spacing)
                }
            }
        }
    }

    private func taskBucketCard(
        figureCode: String,
        title: String,
        tasks: [MaintenanceTaskEntity],
        tone: TechnicalBadge.Tone,
        colors: BlueprintColorTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        BlueprintCard(
            figureCode: figureCode,
            title: title,
            badgeText: "\(tasks.count) 项",
            badgeTone: tone
        ) {
            taskListStack(tasks, colors: colors, spacing: spacing)
        }
    }

    // MARK: - 2. 工程日历视图

    @ViewBuilder
    private func calendarWorkspaceView(colors: BlueprintColorTokens, spacing: BlueprintSpacingTokens) -> some View {
        let projection = viewModel.calendarProjection
        let selectedCell = viewModel.selectedCalendarCell

        MaintenanceBlueprintCalendarCard(
            projection: projection,
            selectedDate: viewModel.selectedCalendarDate,
            onSelectDate: { date in
                viewModel.selectedCalendarDate = date
            },
            onPreviousMonth: {
                viewModel.shiftDisplayedMonth(by: -1)
            },
            onNextMonth: {
                viewModel.shiftDisplayedMonth(by: 1)
            },
            onJumpToday: {
                viewModel.jumpCalendarToToday()
            }
        )

        BlueprintCard(
            figureCode: "DAY-DETAIL",
            title: "\(HouseholdSnapshotProjector.formatShortDate(viewModel.selectedCalendarDate)) 排期与日志",
            badgeText: "\((selectedCell?.dueTasks.count ?? 0) + (selectedCell?.logs.count ?? 0)) 条",
            badgeTone: .copper
        ) {
            let dueTasks = selectedCell?.dueTasks ?? []
            let dayLogs = selectedCell?.logs ?? []

            if dueTasks.isEmpty && dayLogs.isEmpty {
                Text("当日暂无到期维保计划或打卡记录，可点击日期格切换查看或右上角「+」新建计划。")
                    .font(theme.makeTypography().captionText)
                    .foregroundStyle(colors.mutedInk)
            } else {
                VStack(alignment: .leading, spacing: spacing.sm) {
                    if !dueTasks.isEmpty {
                        taskListStack(dueTasks, colors: colors, spacing: spacing)
                    }

                    if !dayLogs.isEmpty {
                        VStack(alignment: .leading, spacing: spacing.xs) {
                            Text("COMPLETED ON THIS DAY // 当日执行记录")
                                .font(theme.makeTypography().microStamp)
                                .foregroundStyle(colors.patinaGreen)
                            ForEach(dayLogs) { log in
                                let taskTitle = viewModel.task(byID: log.taskID)?.title ?? "历史维保记录"
                                BlueprintListCell(
                                    indexCode: log.logKind.shortCode,
                                    title: taskTitle,
                                    subtitle: log.performerNote.isEmpty ? log.consumablesUsed : log.performerNote,
                                    trailingValue: log.cost?.formattedDisplay,
                                    badgeText: log.logKind.displayName,
                                    badgeTone: .patina,
                                    showsChevron: true,
                                    showsDivider: log.id != dayLogs.last?.id
                                ) {
                                    selectedTaskID = log.taskID
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - 3. 全部计划与多维筛选视图

    @ViewBuilder
    private func allPlansWorkspaceView(colors: BlueprintColorTokens, spacing: BlueprintSpacingTokens) -> some View {
        let filtered = viewModel.filteredTasks

        if viewModel.tasks.isEmpty {
            emptyMaintenanceView(spacing: spacing)
        } else {
            BlueprintCard(
                figureCode: "FILTER",
                title: "检索与多维筛选",
                badgeText: "\(filtered.count)/\(viewModel.tasks.count)",
                badgeTone: .neutral
            ) {
                VStack(alignment: .leading, spacing: spacing.sm) {
                    BlueprintSearchBar(
                        text: $viewModel.criteria.searchText,
                        code: "MNT",
                        placeholder: "搜索计划、资产名称、房间或所需耗材..."
                    )

                    // 状态筛选芯片
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: spacing.xs) {
                            BlueprintTagChip(
                                code: "ALL",
                                title: "全部状态",
                                isSelected: viewModel.criteria.state == nil
                            ) {
                                viewModel.criteria.state = nil
                            }
                            ForEach([MaintenanceTaskState.overdue, .dueSoon, .scheduled, .paused], id: \.rawValue) { st in
                                let disp = HearthSymbolCatalog.display(for: st)
                                BlueprintTagChip(
                                    code: disp.code,
                                    title: disp.label,
                                    isSelected: viewModel.criteria.state == st
                                ) {
                                    viewModel.criteria.state = (viewModel.criteria.state == st) ? nil : st
                                }
                            }
                        }
                    }

                    // 品类筛选芯片
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: spacing.xs) {
                            BlueprintTagChip(
                                code: "CAT",
                                title: "全部分类",
                                isSelected: viewModel.criteria.category == nil
                            ) {
                                viewModel.criteria.category = nil
                            }
                            ForEach(MaintenanceCategory.allCases) { cat in
                                BlueprintTagChip(
                                    code: cat.shortCode,
                                    title: cat.displayName,
                                    systemImage: cat.symbolName,
                                    isSelected: viewModel.criteria.category == cat
                                ) {
                                    viewModel.criteria.category = (viewModel.criteria.category == cat) ? nil : cat
                                }
                            }
                        }
                    }

                    // 空间筛选芯片
                    if !viewModel.rooms.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: spacing.xs) {
                                BlueprintTagChip(
                                    code: "RM",
                                    title: "全部空间",
                                    isSelected: viewModel.criteria.roomID == nil
                                ) {
                                    viewModel.criteria.roomID = nil
                                }
                                ForEach(viewModel.rooms) { room in
                                    BlueprintTagChip(
                                        code: room.floorLabel,
                                        title: room.name,
                                        isSelected: viewModel.criteria.roomID == room.id
                                    ) {
                                        viewModel.criteria.roomID = (viewModel.criteria.roomID == room.id) ? nil : room.id
                                    }
                                }
                            }
                        }
                    }

                    // 资产筛选芯片
                    if !viewModel.assets.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: spacing.xs) {
                                BlueprintTagChip(
                                    code: "AST",
                                    title: "全部设备",
                                    isSelected: viewModel.criteria.assetID == nil
                                ) {
                                    viewModel.criteria.assetID = nil
                                }
                                ForEach(viewModel.assets) { asset in
                                    BlueprintTagChip(
                                        code: "EQP",
                                        title: asset.name,
                                        isSelected: viewModel.criteria.assetID == asset.id
                                    ) {
                                        viewModel.criteria.assetID = (viewModel.criteria.assetID == asset.id) ? nil : asset.id
                                    }
                                }
                            }
                        }
                    }

                    BlueprintToggleSwitch(
                        code: "HOLD",
                        title: "在列表中显示已暂停计划",
                        isOn: $viewModel.criteria.includePaused
                    )
                }
            }

            BlueprintCard(
                figureCode: "PLAN-LIST",
                title: "维保计划总览清单",
                badgeText: "\(filtered.count) ITEMS",
                badgeTone: .copper
            ) {
                if filtered.isEmpty {
                    BlueprintEmptyStateView(
                        figureCode: "MNT-0",
                        systemImage: "checklist",
                        title: "没有符合条件的维保计划",
                        message: "尝试放宽空间、资产或状态筛选条件。",
                        primaryActionTitle: "重置筛选条件",
                        primaryActionCode: "RST",
                        primaryActionSymbol: HearthSymbolCatalog.Action.refresh
                    ) {
                        viewModel.criteria = MaintenanceFilterCriteria()
                    }
                } else {
                    taskListStack(filtered, colors: colors, spacing: spacing)
                }
            }
        }
    }

    // MARK: - 通用列表单元与空状态

    private func taskListStack(
        _ tasks: [MaintenanceTaskEntity],
        colors: BlueprintColorTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(tasks.enumerated()), id: \.element.id) { idx, task in
                let assetName = viewModel.assetName(for: task.assetID)
                let stateDisplay = HearthSymbolCatalog.display(for: task.state)
                let dueStr = HouseholdSnapshotProjector.formatShortDate(task.nextDueDate)
                let days = viewModel.daysUntilDue(for: task)
                let trailing: String = {
                    if task.state == .paused { return "已暂停" }
                    guard let days else { return dueStr }
                    if days < 0 { return "逾期 \(abs(days))天" }
                    if days == 0 { return "今日到期" }
                    return "余 \(days)天"
                }()

                VStack(spacing: 0) {
                    HStack(alignment: .center, spacing: spacing.xs) {
                        BlueprintListCell(
                            indexCode: String(format: "%02d", idx + 1),
                            title: task.title,
                            subtitle: "\(assetName) · 截止 \(dueStr)",
                            metaCode: "\(task.recurrenceRule.displayText) · 提前 \(task.reminderLeadDays) 天",
                            trailingValue: trailing,
                            badgeText: stateDisplay.label,
                            badgeTone: badgeTone(for: task.state),
                            showsChevron: true,
                            showsDivider: false
                        ) {
                            selectedTaskID = task.id
                        }

                        if task.state != .paused {
                            Button {
                                sensory.emit(.primaryAction)
                                quickCheckInTask = task
                            } label: {
                                Text("打卡")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(colors.inverseInk)
                                    .padding(.horizontal, 10)
                                    .frame(minHeight: 32)
                                    .background(colors.hearthCopper)
                                    .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
                            }
                            .buttonStyle(MechanicalPressButtonStyle())
                            .accessibilityIdentifier("maintenance.quickCheckIn.\(task.id.uuidString)")
                            .accessibilityLabel("快速打卡 \(task.title)")
                        }
                    }

                    if idx < tasks.count - 1 {
                        Rectangle()
                            .fill(colors.hairlineBorder.opacity(0.6))
                            .frame(height: spacing.hairlineWidth)
                    }
                }
            }
        }
    }

    private func emptyMaintenanceView(spacing: BlueprintSpacingTokens) -> some View {
        VStack(spacing: spacing.md) {
            BlueprintEmptyStateView(
                figureCode: "SHEET C-00",
                systemImage: "wrench.and.screwdriver",
                title: "暂未建立家庭维保计划",
                message: "把「想起来才做」变成「系统记得做」。可一键装载示范家庭数据，或直接从 26 套标准模板库快速下发。",
                primaryActionTitle: "一键装载家庭示例数据",
                primaryActionCode: "SEED",
                primaryActionSymbol: "tray.and.arrow.down",
                onPrimaryAction: {
                    Task { @MainActor in
                        await viewModel.loadSampleData()
                    }
                }
            )

            TactileActionButton(
                code: "TPL",
                title: "浏览 26 套内置标准模板并下发",
                systemImage: "square.grid.2x2",
                variant: .blueprintOutline,
                size: .regular
            ) {
                viewModel.workspaceMode = .templates
            }
        }
    }

    private func confirmDeleteTemplate(_ template: MaintenanceTemplateEntity) {
        deleteTemplateDialog = BlueprintDialogSpec(
            code: "DEL-TPL",
            title: "删除模板「\(template.title)」？",
            message: template.isBuiltIn
                ? "这是内置标准模板，删除后仍可通过「恢复内置模板」或顶栏「撤销」恢复，不影响已下发的计划。"
                : "删除后可在顶栏点击「撤销」恢复该自定义模板。",
            confirmTitle: "确认删除",
            confirmCode: "DEL",
            isDestructive: true
        ) {
            Task { @MainActor in
                _ = await viewModel.deleteTemplate(template)
            }
        }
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
