import SwiftUI

/// 【职责说明】：堆叠柱状图布局样式枚举，区分按时间序列展示的纵向柱图与按品类/房间展示的横向堆叠条。
/// 【设计模式】：策略键枚举 (Layout Mode Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum BlueprintBarChartStyle: String, CaseIterable, Sendable {
    /// 纵向多段堆叠柱状图（适合月度/年度支出时间序列）。
    case verticalStacked
    /// 横向排序堆叠分摊条（适合品类/房间对比聚合）。
    case horizontalStacked
}

/// 【职责说明】：纯自建 `Canvas` 堆叠柱状图与横向分摊对比图组件，用于家庭全周期支出洞察与多维成本对比。
/// 【设计模式】：复合视图组件模式 (Composite Component) + Canvas 矢量绘制。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，零第三方图表依赖。
public struct BlueprintStackedBarChart: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let groups: [BlueprintBarGroup]
    private let style: BlueprintBarChartStyle
    private let emptyMessage: String
    private let chartHeight: CGFloat
    private let onSelectGroup: ((BlueprintBarGroup) -> Void)?

    @State private var selectedGroupID: String?

    /// 【业务意图】：构造堆叠柱状图组件。
    /// 【边界条件】：当 `groups` 为空或所有组总值为 0 时显示工程空态说明而不出现除零或 NaN。
    /// 【副作用说明】：点击柱体或分组条时触发 `.dialStep` 并回调 `onSelectGroup`。
    public init(
        groups: [BlueprintBarGroup],
        style: BlueprintBarChartStyle = .verticalStacked,
        emptyMessage: String = "暂无支出记录，录入资产购入价、维保耗材或报修费用后自动生成分布。",
        chartHeight: CGFloat = 164,
        onSelectGroup: ((BlueprintBarGroup) -> Void)? = nil
    ) {
        self.groups = groups
        self.style = style
        self.emptyMessage = emptyMessage
        self.chartHeight = max(120, chartHeight)
        self.onSelectGroup = onSelectGroup
    }

    /// 【业务意图】：渲染图例、选中分组读数条以及纵向或横向堆叠矢量画布。
    /// 【边界条件】：自适应亮暗主题，长列表在横向模式自动限制合理密度且可逐项点击。
    /// 【副作用说明】：更新内部 `selectedGroupID`。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let hasPositiveValue = groups.contains { $0.totalValue > 0 }

        VStack(alignment: .leading, spacing: spacing.xs) {
            if groups.isEmpty || !hasPositiveValue {
                HStack(spacing: spacing.sm) {
                    Image(systemName: "chart.bar.xaxis")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(colors.mutedInk)
                    Text(emptyMessage)
                        .font(typo.captionText)
                        .foregroundStyle(colors.mutedInk)
                }
                .padding(spacing.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(colors.draftingCanvas)
                .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                        .strokeBorder(colors.hairlineBorder, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                )
            } else {
                // 选中详情读数条
                if let active = resolvedActiveGroup() {
                    selectedGroupReadout(group: active, colors: colors, typo: typo, spacing: spacing)
                }

                switch style {
                case .verticalStacked:
                    verticalStackedBody(colors: colors, typo: typo, spacing: spacing)
                case .horizontalStacked:
                    horizontalStackedBody(colors: colors, typo: typo, spacing: spacing)
                }

                // 统一图例（按出现顺序去重）
                legendStrip(colors: colors, typo: typo, spacing: spacing)
            }
        }
    }

    @ViewBuilder
    private func selectedGroupReadout(
        group: BlueprintBarGroup,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: spacing.xs) {
                TechnicalBadge(group.code, tone: .copper, showsDot: true)
                Text(group.label)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(colors.blueprintInk)
                    .lineLimit(1)
                Spacer()
                Text(group.totalDisplay)
                    .font(typo.monoBody)
                    .fontWeight(.bold)
                    .foregroundStyle(colors.hearthCopper)
                    .monospacedDigit()
            }

            if !group.segments.isEmpty {
                HStack(spacing: spacing.sm) {
                    ForEach(group.segments.filter { $0.value > 0 }) { seg in
                        HStack(spacing: 4) {
                            Circle()
                                .fill(seg.tone.resolveColor(in: colors))
                                .frame(width: 6, height: 6)
                            Text("\(seg.label) \(seg.displayValue)")
                                .font(typo.microStamp)
                                .foregroundStyle(colors.mutedInk)
                                .lineLimit(1)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, spacing.xs)
        .padding(.vertical, 6)
        .background(colors.recessedSurface.opacity(0.65))
        .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
    }

    private func verticalStackedBody(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let maxVal = max(1.0, groups.map(\.totalValue).max() ?? 1.0)
        let activeID = resolvedActiveGroup()?.id

        return VStack(spacing: 4) {
            GeometryReader { proxy in
                let insets = EdgeInsets(top: 12, leading: 10, bottom: 10, trailing: 10)

                Canvas { context, size in
                    let plotW = max(1, size.width - insets.leading - insets.trailing)
                    let plotH = max(1, size.height - insets.top - insets.bottom)

                    for step in 0...3 {
                        let y = insets.top + plotH * CGFloat(step) / 3.0
                        var line = Path()
                        line.move(to: CGPoint(x: insets.leading, y: y))
                        line.addLine(to: CGPoint(x: size.width - insets.trailing, y: y))
                        context.stroke(
                            line,
                            with: .color(colors.blueprintInk.opacity(0.10)),
                            style: StrokeStyle(lineWidth: 0.75, dash: [3, 3])
                        )
                    }

                    let count = max(1, groups.count)
                    let slotW = plotW / CGFloat(count)
                    let barW = min(26.0, max(8.0, slotW * 0.56))

                    for (idx, group) in groups.enumerated() {
                        let centerX = insets.leading + slotW * (CGFloat(idx) + 0.5)
                        let barX = centerX - barW * 0.5
                        let isSelected = (group.id == activeID)

                        if isSelected {
                            let bgRect = CGRect(
                                x: barX - 3,
                                y: insets.top,
                                width: barW + 6,
                                height: plotH
                            )
                            context.fill(
                                Path(roundedRect: bgRect, cornerRadius: 3),
                                with: .color(colors.hearthCopperWash.opacity(0.7))
                            )
                        }

                        var cursorY = insets.top + plotH
                        for seg in group.segments where seg.value > 0 {
                            let segH = max(2.0, CGFloat(seg.value / maxVal) * plotH)
                            let topY = max(insets.top, cursorY - segH)
                            let actualH = max(1.0, cursorY - topY)
                            let rect = CGRect(x: barX, y: topY, width: barW, height: actualH)
                            context.fill(
                                Path(roundedRect: rect, cornerRadius: 2),
                                with: .color(seg.tone.resolveColor(in: colors))
                            )
                            cursorY = topY
                        }
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    SpatialTapGesture()
                        .onEnded { value in
                            let plotW = max(1, proxy.size.width - insets.leading - insets.trailing)
                            let slotW = plotW / CGFloat(max(1, groups.count))
                            let rawIdx = Int(((value.location.x - insets.leading) / slotW).rounded(.down))
                            let clampedIdx = min(max(0, rawIdx), groups.count - 1)
                            let picked = groups[clampedIdx]
                            selectedGroupID = picked.id
                            sensory.emit(.dialStep)
                            onSelectGroup?(picked)
                        }
                )
            }
            .frame(height: chartHeight)
            .background(colors.draftingCanvas)
            .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
            )

            // X 轴短码标尺
            HStack(spacing: 0) {
                ForEach(groups) { group in
                    let isSelected = group.id == activeID
                    Text(group.code)
                        .font(typo.microStamp)
                        .foregroundStyle(isSelected ? colors.hearthCopper : colors.mutedInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func horizontalStackedBody(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let maxVal = max(1.0, groups.map(\.totalValue).max() ?? 1.0)
        let activeID = resolvedActiveGroup()?.id

        return VStack(spacing: spacing.xs) {
            ForEach(groups) { group in
                let isSelected = group.id == activeID
                Button {
                    selectedGroupID = group.id
                    sensory.emit(.dialStep)
                    onSelectGroup?(group)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: spacing.xs) {
                            Text(group.code)
                                .font(typo.microStamp)
                                .foregroundStyle(isSelected ? colors.hearthCopper : colors.mutedInk)
                                .frame(width: 44, alignment: .leading)
                            Text(group.label)
                                .font(.system(size: 12.5, weight: isSelected ? .bold : .medium))
                                .foregroundStyle(colors.blueprintInk)
                                .lineLimit(1)
                            Spacer()
                            Text(group.totalDisplay)
                                .font(typo.technicalCode)
                                .foregroundStyle(colors.blueprintInk)
                                .monospacedDigit()
                        }

                        Canvas { context, size in
                            let bgPath = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 3)
                            context.fill(bgPath, with: .color(colors.recessedSurface))

                            var cursorX: CGFloat = 0
                            for seg in group.segments where seg.value > 0 {
                                let w = max(2.0, CGFloat(seg.value / maxVal) * size.width)
                                let segRect = CGRect(
                                    x: cursorX,
                                    y: 0,
                                    width: min(w, max(0, size.width - cursorX)),
                                    height: size.height
                                )
                                context.fill(
                                    Path(roundedRect: segRect, cornerRadius: 2),
                                    with: .color(seg.tone.resolveColor(in: colors))
                                )
                                cursorX += w
                            }
                        }
                        .frame(height: 10)
                    }
                    .padding(.horizontal, spacing.xs)
                    .padding(.vertical, 6)
                    .background(isSelected ? colors.hearthCopperWash.opacity(0.45) : colors.draftingCanvas)
                    .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                            .strokeBorder(
                                isSelected ? colors.hearthCopper.opacity(0.6) : colors.hairlineBorder,
                                lineWidth: spacing.hairlineWidth
                            )
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func legendStrip(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let uniqueSegments = collectUniqueLegendSegments()
        return HStack(spacing: spacing.md) {
            ForEach(uniqueSegments, id: \.code) { item in
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(item.tone.resolveColor(in: colors))
                        .frame(width: 8, height: 8)
                    Text(item.label)
                        .font(typo.microStamp)
                        .foregroundStyle(colors.mutedInk)
                }
            }
            Spacer()
        }
    }

    private func resolvedActiveGroup() -> BlueprintBarGroup? {
        if let selectedGroupID,
           let matched = groups.first(where: { $0.id == selectedGroupID }) {
            return matched
        }
        return groups.max(by: { $0.totalValue < $1.totalValue }) ?? groups.first
    }

    private func collectUniqueLegendSegments() -> [(code: String, label: String, tone: BlueprintChartTone)] {
        var seen = Set<String>()
        var result: [(code: String, label: String, tone: BlueprintChartTone)] = []
        for group in groups {
            for seg in group.segments where !seen.contains(seg.code) {
                seen.insert(seg.code)
                result.append((seg.code, seg.label, seg.tone))
            }
        }
        return result
    }
}
