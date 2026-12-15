import SwiftUI

/// 【职责说明】：全屋家庭空间与房间管理抽屉页，支持空间层级树预览、物品数量与残值汇总、排序微调及增删改调度入口。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 外观消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct RoomManagerSheetView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let viewModel: AssetsLedgerViewModel
    @State private var isCreatingRoom: Bool = false
    @State private var editingRoom: RoomEntity?
    @State private var deleteDialog: BlueprintDialogSpec?

    /// 【业务意图】：构造房间管理抽屉页。
    /// 【边界条件】：实时响应 `viewModel.snapshot.rooms` 与 `hierarchyNodes` 变更。
    /// 【副作用说明】：点击排序、新建或删除将调度持久化变更。
    public init(viewModel: AssetsLedgerViewModel) {
        self.viewModel = viewModel
    }

    /// 【业务意图】：渲染模态抬头、新增空间主按钮及房间层级清单卡片。
    /// 【边界条件】：空空间库时展示缺省引导。
    /// 【副作用说明】：无直接写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        let nodes = viewModel.hierarchyNodes

        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: "ROOM-MGR",
                title: "家庭空间管理",
                subtitle: "支持自定义图标、色标、最多 3 级空间树及展示顺序调整",
                primaryActionTitle: "完成",
                onDismiss: { dismiss() },
                onPrimaryAction: { dismiss() }
            )
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.sm)

            ScrollView {
                VStack(alignment: .leading, spacing: spacing.md) {

                TactileActionButton(
                    code: "NEW",
                    title: "新增家庭房间 / 分区",
                    systemImage: HearthSymbolCatalog.Action.add,
                    variant: .primaryCopper,
                    size: .regular
                ) {
                    isCreatingRoom = true
                }

                if nodes.isEmpty {
                    BlueprintEmptyStateView(
                        figureCode: "RM-EMPTY",
                        systemImage: "square.grid.2x2",
                        title: "尚未创建任何家庭空间",
                        message: "按房间（如客厅、主卧、厨房、阳台）规划空间后，设备与维保任务将更有条理。",
                        primaryActionTitle: "立即创建首个房间",
                        primaryActionCode: "ADD",
                        primaryActionSymbol: HearthSymbolCatalog.Action.add
                    ) {
                        isCreatingRoom = true
                    }
                } else {
                    BlueprintCard(
                        figureCode: "TREE-\(nodes.count)",
                        title: "全屋空间层级清单",
                        badgeText: "\(nodes.count) SPACES",
                        badgeTone: .patina
                    ) {
                        VStack(spacing: spacing.xs) {
                            ForEach(Array(nodes.enumerated()), id: \.element.id) { idx, node in
                                roomRow(node: node, index: idx, total: nodes.count, allNodes: nodes)
                            }
                        }
                    }

                    Text("提示：删除空间时，旗下所有已登记资产会自动保留并转为「未分配空间」，同时支持一键撤销恢复。")
                        .font(typo.captionText)
                        .foregroundStyle(colors.mutedInk)
                }
                }
                .padding(.horizontal, spacing.md)
                .padding(.top, spacing.sm)
                .padding(.bottom, spacing.xl)
            }
            .scrollIndicators(.hidden)
        }
        .blueprintDialog(item: $deleteDialog)
        .sheet(isPresented: $isCreatingRoom) {
            RoomEditorSheetView(viewModel: viewModel)
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: viewModel.container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(item: $editingRoom) { room in
            RoomEditorSheetView(viewModel: viewModel, editingRoom: room)
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: viewModel.container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensory)
                .preferredColorScheme(viewModel.container.themeStore.appearanceMode.preferredColorScheme)
        }
    }

    private func roomRow(
        node: RoomHierarchyNode,
        index: Int,
        total: Int,
        allNodes: [RoomHierarchyNode]
    ) -> some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let room = node.room
        let accent = colors.resolveRoomAccent(room.accentTone)
        let roomAssets = viewModel.snapshot.assets.filter { $0.roomID == room.id }
        let roomResidual = viewModel.container.valuationSummaryService.summarize(
            assets: roomAssets,
            includeArchived: false,
            asOf: viewModel.container.clock.now()
        ).totalResidual

        return VStack(spacing: spacing.xs) {
            HStack(spacing: spacing.sm) {
                if node.depth > 0 {
                    Rectangle()
                        .fill(accent.solid.opacity(0.45))
                        .frame(width: 2, height: 34)
                        .padding(.leading, CGFloat(node.depth - 1) * 10)
                }

                ZStack {
                    RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                        .fill(accent.wash)
                    RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                        .strokeBorder(accent.solid.opacity(0.55), lineWidth: spacing.hairlineWidth)
                    Image(systemName: room.resolvedIconSystemName)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(accent.solid)
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(room.floorLabel)
                            .font(typo.microStamp)
                            .foregroundStyle(accent.solid)
                        Text(room.name)
                            .font(typo.bodyStrong)
                            .foregroundStyle(colors.blueprintInk)
                            .lineLimit(1)
                    }

                    Text("\(roomAssets.count) 件资产 · 残值 \(roomResidual.formattedDisplay)" + (node.parentName.map { " · 隶属 \($0)" } ?? ""))
                        .font(typo.captionText)
                        .foregroundStyle(colors.mutedInk)
                        .lineLimit(1)
                }

                Spacer()

                HStack(spacing: 4) {
                    if total > 1 {
                        Button {
                            sensory.emit(.buttonTap)
                            moveRoom(at: index, direction: -1, nodes: allNodes)
                        } label: {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(index == 0 ? colors.mutedInk.opacity(0.35) : colors.blueprintInk)
                                .frame(width: 28, height: 28)
                                .background(colors.recessedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(index == 0)

                        Button {
                            sensory.emit(.buttonTap)
                            moveRoom(at: index, direction: 1, nodes: allNodes)
                        } label: {
                            Image(systemName: "arrow.down")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(index == total - 1 ? colors.mutedInk.opacity(0.35) : colors.blueprintInk)
                                .frame(width: 28, height: 28)
                                .background(colors.recessedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(index == total - 1)
                    }

                    Button {
                        sensory.emit(.buttonTap)
                        editingRoom = room
                    } label: {
                        Image(systemName: HearthSymbolCatalog.Action.edit)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(colors.blueprintInk)
                            .frame(width: 28, height: 28)
                            .background(colors.recessedSurface)
                            .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        sensory.emit(.warning)
                        deleteDialog = BlueprintDialogSpec(
                            code: "DEL-RM",
                            title: "确认删除「\(room.name)」？",
                            message: roomAssets.isEmpty
                                ? "删除后子级空间会自动提升层级，支持随时撤销恢复。"
                                : "旗下 \(roomAssets.count) 件资产将安全转为「未分配空间」，绝不丢失任何物品记录。",
                            confirmTitle: "确认删除",
                            confirmCode: "DEL",
                            isDestructive: true
                        ) {
                            Task { @MainActor in
                                _ = await viewModel.deleteRoom(room)
                            }
                        }
                    } label: {
                        Image(systemName: HearthSymbolCatalog.Action.clear)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(colors.redPencilAlert)
                            .frame(width: 28, height: 28)
                            .background(colors.redPencilWash)
                            .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, spacing.xs)

            if index < total - 1 {
                Rectangle()
                    .fill(colors.hairlineBorder)
                    .frame(height: spacing.hairlineWidth)
            }
        }
    }

    private func moveRoom(at index: Int, direction: Int, nodes: [RoomHierarchyNode]) {
        let targetIndex = index + direction
        guard targetIndex >= 0, targetIndex < nodes.count else { return }
        var ids = nodes.map(\.room.id)
        ids.swapAt(index, targetIndex)
        Task { @MainActor in
            await viewModel.reorderRooms(orderedIDs: ids)
        }
    }
}
