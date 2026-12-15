import SwiftUI

/// 【职责说明】：独立保修总览工作台页面，供「02 资产」与「01 总览」Tab 直接推进浏览五态保修健康度、按品类/到期日排序清单、批量建保与规则配置。
/// 【设计模式】：复合视图组件模式 (Composite Page View) + 外观消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct WarrantyOverviewPageView: View {
    private struct EditorTarget: Identifiable {
        let id = UUID()
        let preselectedAsset: AssetEntity?
    }

    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    @State private var viewModel: WarrantyViewModel
    @State private var selectedWarrantyID: UUID?
    @State private var editorTarget: EditorTarget?
    @State private var isShowingBatchSheet: Bool = false
    @State private var isShowingRuleManager: Bool = false

    /// 【业务意图】：注入全局依赖容器构造独立保修总览页面。
    /// 【边界条件】：隐藏系统导航条，内部完整托管状态与深层详情推送。
    /// 【副作用说明】：`.task` 刷新保修状态与本地通知队列。
    public init(container: AppDependencyContainer) {
        self._viewModel = State(initialValue: WarrantyViewModel(container: container))
    }

    /// 【业务意图】：渲染固定顶栏、全家庭保修总览内容与编辑器/批量/规则抽屉。
    /// 【边界条件】：底部留足安全距离避开 `BlueprintTabBar`。
    /// 【副作用说明】：无直接写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let spacing = theme.makeSpacing()
        let summary = viewModel.metricsSummary

        VStack(spacing: 0) {
            topBar(colors: colors, spacing: spacing)
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.xs)
                .padding(.bottom, spacing.xs)

            Rectangle()
                .fill(colors.hairlineBorder)
                .frame(height: spacing.hairlineWidth)

            BlueprintPullToRefreshScrollView(onRefresh: {
                await viewModel.reload(showToast: true)
            }) {
                BlueprintPageHeader(
                    sheetCode: "SHEET W-05",
                    title: "家庭保修总览台账",
                    subtitle: "规则推算 · 五态健康度 · 临期预警 · 报修成本留痕",
                    statusCode: summary.expiringSoonCount > 0 ? "\(summary.expiringSoonCount) EXPIRING" : "\(summary.coveredCount) COVERED",
                    statusTone: summary.expiringSoonCount > 0 ? .brass : .patina
                )

                WarrantyOverviewSectionView(
                    viewModel: viewModel,
                    onSelectWarranty: { warrantyID in
                        selectedWarrantyID = warrantyID
                    },
                    onCreateWarranty: { asset in
                        editorTarget = EditorTarget(preselectedAsset: asset)
                    },
                    onBatchRegister: {
                        isShowingBatchSheet = true
                    },
                    onManageRules: {
                        isShowingRuleManager = true
                    }
                )
            }
        }
        .decorated(by: theme.makeCanvasGridDecorator())
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(item: $selectedWarrantyID) { warrantyID in
            WarrantyDetailView(warrantyID: warrantyID, viewModel: viewModel)
        }
        .sheet(item: $editorTarget) { target in
            WarrantyEditorSheetView(
                viewModel: viewModel,
                editingWarranty: nil,
                preselectedAsset: target.preselectedAsset
            )
            .decorated(by: theme.makeCanvasGridDecorator())
            .blueprintToastHost(center: viewModel.container.toastCenter)
            .hearthTheme(theme)
            .hearthSensory(sensory)
            .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(isPresented: $isShowingBatchSheet) {
            WarrantyBatchRegisterSheetView(viewModel: viewModel)
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: viewModel.container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(isPresented: $isShowingRuleManager) {
            WarrantyRuleManagerSheetView(viewModel: viewModel)
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: viewModel.container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .task(id: viewModel.container.experienceState.dataRevision) {
            await viewModel.reload(showToast: false)
        }
    }

    private func topBar(colors: BlueprintColorTokens, spacing: BlueprintSpacingTokens) -> some View {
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
            .accessibilityIdentifier("warrantyOverview.backButton")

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
                .accessibilityIdentifier("warrantyOverview.undoButton")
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
                .accessibilityIdentifier("warrantyOverview.redoButton")
            }

            Button {
                sensory.emit(.sheetOpen)
                editorTarget = EditorTarget(preselectedAsset: nil)
            } label: {
                Image(systemName: HearthSymbolCatalog.Action.add)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(colors.inverseInk)
                    .frame(width: 36, height: 36)
                    .background(colors.hearthCopper)
                    .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
            }
            .buttonStyle(MechanicalPressButtonStyle())
            .accessibilityIdentifier("warrantyOverview.addButton")
        }
    }
}
