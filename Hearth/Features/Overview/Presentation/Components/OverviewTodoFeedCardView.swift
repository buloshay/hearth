import SwiftUI

/// 【职责说明】：总览统一待办流卡片（`FIG.A2`），聚合维保临期与逾期、保修临期与文档临期/过期事项，支持时间窗与来源过滤并点击深链直达详情页。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 路由消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)。
public struct OverviewTodoFeedCardView: View {
    @Environment(\.hearthTheme) private var theme

    private let summary: OverviewTodoSummary
    @Binding private var selectedHorizon: OverviewTodoHorizonFilter
    @Binding private var selectedSource: OverviewTodoSource?
    @Binding private var isShowingAll: Bool
    private let onSelectTodo: (OverviewTodoItem) -> Void

    /// 【业务意图】：构造统一待办流卡片。
    /// 【边界条件】：默认展示前 5 条高优待办并提供一键展开全部开关；无命中条目时展示清晰安全提示。
    /// 【副作用说明】：筛选切换更新外部绑定；点击待办触发深链跳转回调。
    public init(
        summary: OverviewTodoSummary,
        selectedHorizon: Binding<OverviewTodoHorizonFilter>,
        selectedSource: Binding<OverviewTodoSource?>,
        isShowingAll: Binding<Bool>,
        onSelectTodo: @escaping (OverviewTodoItem) -> Void
    ) {
        self.summary = summary
        self._selectedHorizon = selectedHorizon
        self._selectedSource = selectedSource
        self._isShowingAll = isShowingAll
        self.onSelectTodo = onSelectTodo
    }

    /// 【业务意图】：渲染时间窗过滤芯片、三模块来源分段器与可直达详情页的统一待办清单。
    /// 【边界条件】：列表项附带 `overview.todoItem.<index>` 与来源/ID 无障碍标识便于自动化核验。
    /// 【副作用说明】：无持久化写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        let filtered = summary.filtered(horizon: selectedHorizon, source: selectedSource)
        let displayed = isShowingAll ? filtered : Array(filtered.prefix(5))

        BlueprintCard(
            figureCode: "FIG.A2",
            title: "今日 / 本周统一待办",
            subtitle: "维保 \(summary.maintenanceCount) · 保修 \(summary.warrantyCount) · 文档 \(summary.documentCount)",
            badgeText: summary.totalCount == 0 ? "CLEAR" : "\(summary.totalCount) TODO",
            badgeTone: summary.overdueCount > 0 ? .alert : (summary.totalCount > 0 ? .copper : .patina)
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                // 来源分段控制器（全部 / 维保 / 保修 / 文档）
                BlueprintSegmentedControl(
                    options: [
                        BlueprintSegmentOption(
                            value: Optional<OverviewTodoSource>.none,
                            code: "ALL",
                            title: "全部(\(summary.totalCount))",
                            accessibilityID: "overview.todoSource.all"
                        ),
                        BlueprintSegmentOption(
                            value: Optional<OverviewTodoSource>.some(.maintenance),
                            code: "MNT",
                            title: "维保(\(summary.maintenanceCount))",
                            accessibilityID: "overview.todoSource.maintenance"
                        ),
                        BlueprintSegmentOption(
                            value: Optional<OverviewTodoSource>.some(.warranty),
                            code: "WRT",
                            title: "保修(\(summary.warrantyCount))",
                            accessibilityID: "overview.todoSource.warranty"
                        ),
                        BlueprintSegmentOption(
                            value: Optional<OverviewTodoSource>.some(.document),
                            code: "DOC",
                            title: "文档(\(summary.documentCount))",
                            accessibilityID: "overview.todoSource.document"
                        )
                    ],
                    selection: $selectedSource
                )

                // 时间窗芯片条
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: spacing.xs) {
                        ForEach(OverviewTodoHorizonFilter.allCases) { horizon in
                            BlueprintTagChip(
                                code: horizon.shortCode,
                                title: horizon.title,
                                isSelected: selectedHorizon == horizon
                            ) {
                                selectedHorizon = horizon
                            }
                        }
                    }
                }

                // 待办条目列表
                if displayed.isEmpty {
                    HStack(spacing: spacing.sm) {
                        Image(systemName: "checkmark.seal")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(colors.patinaGreen)
                        Text("当前筛选条件下暂无逾期、临期或待处理事项。")
                            .font(typo.captionText)
                            .foregroundStyle(colors.mutedInk)
                    }
                    .padding(spacing.sm)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(colors.draftingCanvas)
                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(displayed.enumerated()), id: \.element.id) { idx, item in
                            BlueprintListCell(
                                indexCode: item.source.shortCode,
                                systemImage: iconName(for: item.source),
                                title: item.title,
                                subtitle: item.subtitle,
                                badgeText: item.badgeText,
                                badgeTone: tone(for: item.urgency),
                                showsChevron: true,
                                showsDivider: idx < displayed.count - 1
                            ) {
                                onSelectTodo(item)
                            }
                            .accessibilityIdentifier("overview.todoItem.\(item.source.rawValue).\(idx)")
                        }
                    }

                    if filtered.count > 5 {
                        TactileActionButton(
                            code: isShowingAll ? "FOLD" : "MORE",
                            title: isShowingAll ? "收起部分待办" : "展开全部 \(filtered.count) 项待办",
                            systemImage: isShowingAll ? "chevron.up" : "chevron.down",
                            variant: .ghostInk,
                            size: .compact
                        ) {
                            isShowingAll.toggle()
                        }
                    }
                }
            }
        }
    }

    private func iconName(for source: OverviewTodoSource) -> String {
        switch source {
        case .maintenance: return "wrench.and.screwdriver"
        case .warranty: return "shield.checkered"
        case .document: return "doc.text.magnifyingglass"
        }
    }

    private func tone(for urgency: OverviewTodoUrgency) -> TechnicalBadge.Tone {
        switch urgency {
        case .overdue: return .alert
        case .today: return .copper
        case .thisWeek: return .brass
        case .expiringSoon: return .neutral
        }
    }
}
