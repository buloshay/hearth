import SwiftUI

/// 【职责说明】：全局搜索框架页视图，基于纯原创 `BlueprintSearchBar`、作用域分段控制与热词芯片提供全屋跨实体即时检索。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 查询投影模式。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，检索规则委托 `GlobalSearchEngine` 纯领域查询完成。
public struct GlobalSearchFrameworkView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let container: AppDependencyContainer
    private let searchEngine = GlobalSearchEngine()
    private let hotKeywords = ["净水器", "滤芯", "大金", "保修", "发票", "厨房"]

    @State private var query: String = ""
    @State private var scope: GlobalSearchScope = .all
    @State private var snapshot: SampleHouseholdSnapshot?
    @State private var isLoading: Bool = true
    @State private var selectedPreviewSheet: BlueprintActionSheetSpec?

    /// 【业务意图】：构造全屏蓝图全局搜索框架页。
    /// 【边界条件】：当前展示框架与本地示例数据实时检索结果；正式跳转编辑页面将在后续业务步骤接入。
    /// 【副作用说明】：视图首次挂载时异步读取当前仓储快照。
    public init(container: AppDependencyContainer) {
        self.container = container
    }

    /// 【业务意图】：渲染顶部搜索框、范围分段条、常用检索芯片及结果列表。
    /// 【边界条件】：无结果或空库均展示明确的工程缺省视图。
    /// 【副作用说明】：无写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        let results: [GlobalSearchResultItem] = {
            guard let snapshot else { return [] }
            return searchEngine.search(query: query, scope: scope, in: snapshot)
        }()

        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                HStack {
                    TechnicalBadge("SEARCH // GLOBAL INDEX", tone: .copper, showsDot: true)
                    Spacer()
                    Button {
                        sensory.emit(.buttonTap)
                        dismiss()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: HearthSymbolCatalog.Action.close)
                                .font(.system(size: 12, weight: .semibold))
                            Text("关闭")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundStyle(colors.blueprintInk)
                        .padding(.horizontal, spacing.sm)
                        .frame(minHeight: 34)
                        .background(colors.vellumSurface)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                        )
                    }
                    .buttonStyle(MechanicalPressButtonStyle())
                }

                BlueprintSearchBar(
                    text: $query,
                    code: "IDX",
                    placeholder: "搜房间、设备型号、序列号、维保单或发票..."
                )

                BlueprintSegmentedControl(
                    options: GlobalSearchScope.allCases.map {
                        BlueprintSegmentOption(value: $0, title: $0.title)
                    },
                    selection: $scope
                )
            }
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.sm)
            .padding(.bottom, spacing.xs)

            ScrollView {
                VStack(alignment: .leading, spacing: spacing.md) {
                    if query.isEmpty {
                        VStack(alignment: .leading, spacing: spacing.xs) {
                            Text("常用检索关键词")
                                .font(typo.technicalCode)
                                .foregroundStyle(colors.mutedInk)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: spacing.xs) {
                                    ForEach(hotKeywords, id: \.self) { keyword in
                                        BlueprintTagChip(
                                            code: "#",
                                            title: keyword,
                                            isSelected: query == keyword
                                        ) {
                                            query = keyword
                                        }
                                    }
                                }
                            }
                        }
                    }

                    if isLoading && snapshot == nil {
                        BlueprintSkeletonList(cardCount: 2)
                    } else if let snapshot, snapshot.isEmpty {
                        BlueprintEmptyStateView(
                            figureCode: "IDX-EMPTY",
                            systemImage: HearthSymbolCatalog.Action.search,
                            title: "本地索引库尚无记录",
                            message: "当前还没有任何家庭空间或设备台账。你可以先装载示范档案以体验全屋跨模块搜索。",
                            primaryActionTitle: "立即装载示例数据",
                            primaryActionCode: "SEED",
                            primaryActionSymbol: "tray.and.arrow.down",
                            onPrimaryAction: {
                                Task { @MainActor in
                                    _ = try? await container.sampleDataSeeder.loadSampleData()
                                    container.experienceState.markDataChanged()
                                    await loadSnapshot()
                                }
                            }
                        )
                    } else if results.isEmpty {
                        BlueprintEmptyStateView(
                            figureCode: "NO-HIT",
                            systemImage: "doc.text.magnifyingglass",
                            title: "未找到与「\(query)」相关的档案",
                            message: "尝试切换为「全部」范围或改用设备品牌、房间名称关键词检索。",
                            primaryActionTitle: "清空检索词",
                            primaryActionCode: "CLR",
                            primaryActionSymbol: HearthSymbolCatalog.Action.refresh
                        ) {
                            query = ""
                            scope = .all
                        }
                    } else {
                        BlueprintCard(
                            figureCode: "HIT-\(results.count)",
                            title: query.isEmpty ? "全屋档案索引预览" : "命中结果清单",
                            badgeText: "\(results.count) MATCHES",
                            badgeTone: .patina
                        ) {
                            VStack(spacing: 0) {
                                ForEach(Array(results.enumerated()), id: \.element.id) { idx, item in
                                    BlueprintListCell(
                                        indexCode: item.code,
                                        title: item.title,
                                        subtitle: item.subtitle,
                                        trailingValue: item.trailingDetail,
                                        showsChevron: true,
                                        showsDivider: idx < results.count - 1
                                    ) {
                                        handleSearchItemTap(item)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.xs)
                .padding(.bottom, spacing.xl)
            }
            .scrollIndicators(.hidden)
        }
        .blueprintActionSheet(item: $selectedPreviewSheet)
        .task {
            await loadSnapshot()
        }
    }

    private func loadSnapshot() async {
        do {
            snapshot = try await container.sampleDataSeeder.fetchCurrentSnapshot()
            isLoading = false
        } catch {
            isLoading = false
            container.toastCenter.show(code: "ERR", message: error.localizedDescription, tone: .error)
        }
    }

    private func handleSearchItemTap(_ item: GlobalSearchResultItem) {
        switch item.kind {
        case .maintenance:
            container.experienceState.openMaintenanceTask(id: item.entityID)
            dismiss()
        case .warranty:
            container.experienceState.openWarranty(id: item.entityID)
            dismiss()
        case .asset:
            container.experienceState.openAsset(id: item.entityID)
            dismiss()
        case .room:
            container.experienceState.isShowingGlobalSearch = false
            container.experienceState.selectedTab = .assets
            dismiss()
        case .document:
            container.experienceState.openDocument(id: item.entityID)
            dismiss()
        }
    }
}
