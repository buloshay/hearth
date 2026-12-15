import SwiftUI

/// 【职责说明】：空间维度分组卡片组件，展现房间自定义图标、色标、楼层面积、层级归属、实时残值小计与旗下资产列表，支持快捷编辑房间与直达添加物品。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct RoomSectionCardView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let section: AssetRoomSection
    private let viewModel: AssetsLedgerViewModel
    private let onSelectAsset: (UUID) -> Void
    private let onEditRoom: ((RoomEntity) -> Void)?
    private let onAddAssetInRoom: ((UUID?) -> Void)?

    /// 【业务意图】：构造单个空间分组蓝图卡片。
    /// 【边界条件】：当 `section.room == nil` 时以「未分配空间」样式呈现。
    /// 【副作用说明】：纯展示组件，动作通过回调派发。
    public init(
        section: AssetRoomSection,
        viewModel: AssetsLedgerViewModel,
        onSelectAsset: @escaping (UUID) -> Void,
        onEditRoom: ((RoomEntity) -> Void)? = nil,
        onAddAssetInRoom: ((UUID?) -> Void)? = nil
    ) {
        self.section = section
        self.viewModel = viewModel
        self.onSelectAsset = onSelectAsset
        self.onEditRoom = onEditRoom
        self.onAddAssetInRoom = onAddAssetInRoom
    }

    /// 【业务意图】：渲染空间抬头文件头、空间工具条与资产清单行（或空空间提示框）。
    /// 【边界条件】：支持最多 3 级空间缩进标识与房间色标高亮。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        let room = section.room
        let node = section.hierarchyNode
        let accent: (solid: Color, wash: Color) = room.map { colors.resolveRoomAccent($0.accentTone) }
            ?? (solid: colors.mutedInk, wash: colors.recessedSurface)

        let figureCode: String = {
            if let room, let node {
                return node.depth > 0 ? "L\(node.depth + 1) · \(room.floorLabel)" : room.floorLabel
            }
            return "UNASSIGNED"
        }()

        let titleText = room?.name ?? "未分配空间"
        let subtitleText: String? = {
            guard let room else { return "暂无所属房间的移动物品或待归位设备" }
            var parts: [String] = []
            if let parentName = node?.parentName {
                parts.append("隶属 \(parentName)")
            } else {
                parts.append(HearthSymbolCatalog.label(for: room.category))
            }
            if let area = room.areaSquareMeters {
                parts.append(String(format: "%.1f㎡", area))
            }
            if !room.notes.isEmpty {
                parts.append(room.notes)
            }
            return parts.joined(separator: " · ")
        }()

        BlueprintCard(
            figureCode: figureCode,
            title: titleText,
            subtitle: subtitleText,
            badgeText: "\(section.assets.count) 件",
            badgeTone: room == nil ? .neutral : .patina
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                // 空间专属识别徽标与快捷控制栏
                HStack(spacing: spacing.xs) {
                    ZStack {
                        RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                            .fill(accent.wash)
                        RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                            .strokeBorder(accent.solid.opacity(0.55), lineWidth: spacing.hairlineWidth)
                        Image(systemName: room?.resolvedIconSystemName ?? "tray")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(accent.solid)
                    }
                    .frame(width: 32, height: 32)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("空间估算残值")
                            .font(typo.microStamp)
                            .foregroundStyle(colors.mutedInk)
                        Text(section.residualTotal.formattedDisplay)
                            .font(typo.monoBody)
                            .fontWeight(.bold)
                            .foregroundStyle(colors.blueprintInk)
                    }

                    Spacer()

                    if let room, let onEditRoom {
                        Button {
                            sensory.emit(.buttonTap)
                            onEditRoom(room)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: HearthSymbolCatalog.Action.edit)
                                    .font(.system(size: 11, weight: .semibold))
                                Text("编辑空间")
                                    .font(typo.technicalCode)
                            }
                            .foregroundStyle(colors.blueprintInk)
                            .padding(.horizontal, spacing.xs)
                            .frame(minHeight: 30)
                            .background(colors.recessedSurface)
                            .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
                        }
                        .buttonStyle(MechanicalPressButtonStyle())
                    }

                    if let onAddAssetInRoom {
                        Button {
                            sensory.emit(.buttonTap)
                            onAddAssetInRoom(room?.id)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "plus")
                                    .font(.system(size: 11, weight: .bold))
                                Text("添物品")
                                    .font(typo.technicalCode)
                            }
                            .foregroundStyle(colors.hearthCopper)
                            .padding(.horizontal, spacing.xs)
                            .frame(minHeight: 30)
                            .background(colors.hearthCopperWash)
                            .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
                        }
                        .buttonStyle(MechanicalPressButtonStyle())
                    }
                }

                if section.assets.isEmpty {
                    HStack(spacing: spacing.xs) {
                        Image(systemName: "square.dashed")
                            .font(.system(size: 14))
                            .foregroundStyle(colors.mutedInk)
                        Text("该空间尚未登记任何物品，点击右上角「添物品」立即建档。")
                            .font(typo.captionText)
                            .foregroundStyle(colors.mutedInk)
                    }
                    .padding(spacing.sm)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                            .strokeBorder(colors.hairlineBorder, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    )
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(section.assets.enumerated()), id: \.element.id) { index, asset in
                            AssetLedgerRowView(
                                asset: asset,
                                roomName: nil,
                                viewModel: viewModel,
                                showsDivider: index < section.assets.count - 1
                            ) {
                                onSelectAsset(asset.id)
                            }
                        }
                    }
                }
            }
        }
        .padding(.leading, CGFloat(min(node?.depth ?? 0, 2)) * 10)
    }
}

/// 【职责说明】：统一的资产台账清单行组件，左侧展示缩略图相框或分类图标，中间呈现品牌型号/存放位/S/N，右侧展示实时残值与状态印章。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct AssetLedgerRowView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let asset: AssetEntity
    private let roomName: String?
    private let viewModel: AssetsLedgerViewModel
    private let showsDivider: Bool
    private let onTap: () -> Void

    /// 【业务意图】：构造单条资产清单交互行。
    /// 【边界条件】：在全量清单或分类清单模式下可传入 `roomName` 作为位置副标。
    /// 【副作用说明】：点击触发感官反馈并跳转详情页。
    public init(
        asset: AssetEntity,
        roomName: String?,
        viewModel: AssetsLedgerViewModel,
        showsDivider: Bool = true,
        onTap: @escaping () -> Void
    ) {
        self.asset = asset
        self.roomName = roomName
        self.viewModel = viewModel
        self.showsDivider = showsDivider
        self.onTap = onTap
    }

    /// 【业务意图】：渲染带封面图/图标、序列号、残值与状态标签的资产列表行。
    /// 【边界条件】：严格保持 48pt+ 触控高度。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()

        let residualText = viewModel.residualValue(for: asset)?.formattedDisplay ?? "—"
        let stateBadge = HearthSymbolCatalog.badgeInfo(for: asset.lifecycleState)
        let subtitleParts: [String] = {
            var list: [String] = []
            if !asset.brand.isEmpty || !asset.modelNumber.isEmpty {
                list.append([asset.brand, asset.modelNumber].filter { !$0.isEmpty }.joined(separator: " · "))
            }
            if let roomName, !roomName.isEmpty {
                list.append(roomName)
            }
            if !asset.storageLocation.isEmpty {
                list.append(asset.storageLocation)
            }
            return list
        }()

        let metaText: String = {
            var meta = "S/N: \(asset.serialNumber.isEmpty ? "未登记" : asset.serialNumber)"
            if asset.isArchived {
                meta += " · [已归档]"
            }
            return meta
        }()

        Button {
            sensory.emit(.buttonTap)
            onTap()
        } label: {
            VStack(spacing: 0) {
                HStack(alignment: .center, spacing: spacing.sm) {
                    if let cover = asset.coverPhoto {
                        AssetPhotoPlateView(
                            photo: cover,
                            viewModel: viewModel,
                            width: 44,
                            height: 44,
                            showsCaption: false
                        )
                    } else {
                        ZStack {
                            RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                                .fill(colors.recessedSurface.opacity(0.82))
                            RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                            Image(systemName: HearthSymbolCatalog.symbol(for: asset.category))
                                .font(.system(size: BlueprintIconScale.standard.rawValue, weight: .semibold))
                                .foregroundStyle(colors.blueprintInk)
                        }
                        .frame(width: 44, height: 44)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(asset.name)
                            .font(typo.bodyStrong)
                            .foregroundStyle(colors.blueprintInk)
                            .lineLimit(1)

                        if !subtitleParts.isEmpty {
                            Text(subtitleParts.joined(separator: " · "))
                                .font(typo.captionText)
                                .foregroundStyle(colors.mutedInk)
                                .lineLimit(1)
                        }

                        Text(metaText)
                            .font(typo.microStamp)
                            .foregroundStyle(colors.mutedInk.opacity(0.85))
                            .lineLimit(1)
                    }

                    Spacer(minLength: spacing.xs)

                    VStack(alignment: .trailing, spacing: 4) {
                        Text(residualText)
                            .font(typo.monoBody)
                            .fontWeight(.semibold)
                            .foregroundStyle(colors.blueprintInk)
                            .lineLimit(1)

                        TechnicalBadge(
                            stateBadge.label,
                            tone: asset.isArchived ? .neutral : stateBadge.tone
                        )
                    }

                    Image(systemName: HearthSymbolCatalog.Action.chevronRight)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(colors.mutedInk)
                }
                .padding(.vertical, spacing.sm)
                .frame(minHeight: 54)
                .contentShape(Rectangle())

                if showsDivider {
                    Canvas { context, size in
                        var path = Path()
                        path.move(to: CGPoint(x: 0, y: 0.5))
                        path.addLine(to: CGPoint(x: size.width, y: 0.5))
                        context.stroke(
                            path,
                            with: .color(colors.hairlineBorder),
                            style: StrokeStyle(lineWidth: spacing.hairlineWidth, dash: [4, 3])
                        )
                    }
                    .frame(height: 1)
                }
            }
        }
        .buttonStyle(
            MechanicalPressButtonStyle(
                springAnimation: motion.mechanicalSnap.animation(reduceMotion: reduceMotion)
            )
        )
    }
}
