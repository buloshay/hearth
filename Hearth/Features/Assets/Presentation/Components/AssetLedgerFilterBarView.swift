import SwiftUI

/// 【职责说明】：资产台账多维检索、房间/分类过滤芯片、分组模式分段器及排序/状态筛选控制条。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct AssetLedgerFilterBarView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    @Binding private var criteria: AssetLedgerFilterCriteria
    @Binding private var browseMode: AssetBrowseMode
    private let hierarchyNodes: [RoomHierarchyNode]
    private let unassignedCount: Int
    private let onOpenRoomManager: () -> Void
    private let onOpenSortSheet: () -> Void
    private let onOpenStateSheet: () -> Void
    private let onResetFilters: () -> Void

    /// 【业务意图】：构造资产台账顶部搜索、筛选与视图切换控制条。
    /// 【边界条件】：所有状态变更通过双向绑定或回调向上传递。
    /// 【副作用说明】：芯片点击自动触发触觉与声音反馈。
    public init(
        criteria: Binding<AssetLedgerFilterCriteria>,
        browseMode: Binding<AssetBrowseMode>,
        hierarchyNodes: [RoomHierarchyNode],
        unassignedCount: Int,
        onOpenRoomManager: @escaping () -> Void,
        onOpenSortSheet: @escaping () -> Void,
        onOpenStateSheet: @escaping () -> Void,
        onResetFilters: @escaping () -> Void
    ) {
        self._criteria = criteria
        self._browseMode = browseMode
        self.hierarchyNodes = hierarchyNodes
        self.unassignedCount = unassignedCount
        self.onOpenRoomManager = onOpenRoomManager
        self.onOpenSortSheet = onOpenSortSheet
        self.onOpenStateSheet = onOpenStateSheet
        self.onResetFilters = onResetFilters
    }

    /// 【业务意图】：渲染搜索框、空间芯片带、分类芯片带、分组分段器及排序/状态操作条。
    /// 【边界条件】：紧凑布局避免在窄屏上垂直溢出。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        VStack(alignment: .leading, spacing: spacing.sm) {
            BlueprintSearchBar(
                text: $criteria.searchQuery,
                code: "IDX",
                placeholder: "搜名称、品牌、型号、S/N、标签或房间..."
            )

            // 空间筛选带
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: spacing.xs) {
                    BlueprintTagChip(
                        code: "ALL",
                        title: "全部空间",
                        isSelected: criteria.roomFilter == .all
                    ) {
                        criteria.roomFilter = .all
                    }

                    ForEach(hierarchyNodes) { node in
                        let room = node.room
                        let isSelected = criteria.roomFilter == .room(room.id)
                        let accent = colors.resolveRoomAccent(room.accentTone)
                        BlueprintTagChip(
                            code: node.depth > 0 ? "L\(node.depth + 1)·\(room.floorLabel)" : room.floorLabel,
                            title: room.name,
                            systemImage: room.resolvedIconSystemName,
                            isSelected: isSelected
                        ) {
                            criteria.roomFilter = isSelected ? .all : .room(room.id)
                        }
                        .overlay(alignment: .topTrailing) {
                            if !isSelected {
                                Circle()
                                    .fill(accent.solid)
                                    .frame(width: 6, height: 6)
                                    .padding(4)
                            }
                        }
                    }

                    if unassignedCount > 0 || criteria.roomFilter == .unassigned {
                        BlueprintTagChip(
                            code: "NONE",
                            title: "未分配 (\(unassignedCount))",
                            systemImage: "tray",
                            isSelected: criteria.roomFilter == .unassigned
                        ) {
                            criteria.roomFilter = (criteria.roomFilter == .unassigned) ? .all : .unassigned
                        }
                    }

                    Button {
                        sensory.emit(.buttonTap)
                        onOpenRoomManager()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: HearthSymbolCatalog.Action.roomManage)
                                .font(.system(size: 11, weight: .semibold))
                            Text("管理空间")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(colors.hearthCopper)
                        .padding(.horizontal, spacing.sm)
                        .frame(minHeight: 34)
                        .background(colors.hearthCopperWash)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                                .strokeBorder(colors.hearthCopper.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                        )
                    }
                    .buttonStyle(MechanicalPressButtonStyle())
                }
            }

            // 品类筛选带
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: spacing.xs) {
                    BlueprintTagChip(
                        code: "CAT",
                        title: "全部分类",
                        isSelected: criteria.category == nil
                    ) {
                        criteria.category = nil
                    }

                    ForEach(AssetCategory.allCases, id: \.self) { cat in
                        let isSelected = criteria.category == cat
                        BlueprintTagChip(
                            title: HearthSymbolCatalog.label(for: cat),
                            systemImage: HearthSymbolCatalog.symbol(for: cat),
                            isSelected: isSelected
                        ) {
                            criteria.category = isSelected ? nil : cat
                        }
                    }
                }
            }

            // 分组模式切换
            BlueprintSegmentedControl(
                options: AssetBrowseMode.allCases.map {
                    BlueprintSegmentOption(value: $0, code: $0.code, title: $0.title)
                },
                selection: $browseMode
            )

            // 排序、生命周期状态与归档过滤工具条
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: spacing.xs) {
                    toolTriggerButton(
                        code: criteria.sortOption.shortCode,
                        title: "排序: \(criteria.sortOption.title)",
                        systemImage: HearthSymbolCatalog.Action.sort,
                        isHighlighted: criteria.sortOption != .updatedAtDesc,
                        action: onOpenSortSheet
                    )

                    let stateTitle = criteria.lifecycleState.map { HearthSymbolCatalog.label(for: $0) } ?? "全部状态"
                    toolTriggerButton(
                        code: "STS",
                        title: "状态: \(stateTitle)",
                        systemImage: HearthSymbolCatalog.Action.filter,
                        isHighlighted: criteria.lifecycleState != nil,
                        action: onOpenStateSheet
                    )

                    toolTriggerButton(
                        code: "ARC",
                        title: criteria.includeArchived ? "含已归档" : "隐藏归档",
                        systemImage: HearthSymbolCatalog.Action.archive,
                        isHighlighted: criteria.includeArchived
                    ) {
                        criteria.includeArchived.toggle()
                    }

                    if criteria.hasNarrowingFilters {
                        Button {
                            sensory.emit(.buttonTap)
                            onResetFilters()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: HearthSymbolCatalog.Action.refresh)
                                    .font(.system(size: 11, weight: .semibold))
                                Text("重置")
                                    .font(typo.technicalCode)
                            }
                            .foregroundStyle(colors.redPencilAlert)
                            .padding(.horizontal, spacing.xs)
                            .frame(minHeight: 30)
                            .background(colors.redPencilWash)
                            .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
                        }
                        .buttonStyle(MechanicalPressButtonStyle())
                    }
                }
            }
        }
    }

    private func toolTriggerButton(
        code: String,
        title: String,
        systemImage: String,
        isHighlighted: Bool,
        action: @escaping () -> Void
    ) -> some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        return Button {
            sensory.emit(.buttonTap)
            action()
        } label: {
            HStack(spacing: 5) {
                Text(code)
                    .font(typo.microStamp)
                    .foregroundStyle(isHighlighted ? colors.hearthCopper : colors.mutedInk)
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(isHighlighted ? colors.hearthCopper : colors.blueprintInk)
            .padding(.horizontal, spacing.xs + 2)
            .frame(minHeight: 30)
            .background(
                RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                    .fill(isHighlighted ? colors.hearthCopperWash : colors.vellumSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                    .strokeBorder(isHighlighted ? colors.hearthCopper.opacity(0.6) : colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
            )
        }
        .buttonStyle(MechanicalPressButtonStyle())
    }
}
