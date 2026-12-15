import SwiftUI

/// 【职责说明】：纯原创「工业蓝图 × 温暖家居」维保月历组件，呈现 7 列周对齐方格、逾期/临期/排期/已完成色点标尺与选日明细联动。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，零系统日历控件依赖。
public struct MaintenanceBlueprintCalendarCard: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let projection: MaintenanceCalendarMonthProjection
    private let selectedDate: Date
    private let onSelectDate: (Date) -> Void
    private let onPreviousMonth: () -> Void
    private let onNextMonth: () -> Void
    private let onJumpToday: () -> Void

    private let weekdayHeaders = ["一", "二", "三", "四", "五", "六", "日"]

    /// 【业务意图】：构造工程维保月历卡片视图。
    /// 【边界条件】：`projection.cells` 必须按 7 列周对齐生成。
    /// 【副作用说明】：点击日期与翻页按钮发出感官反馈并回调外部视图模型。
    public init(
        projection: MaintenanceCalendarMonthProjection,
        selectedDate: Date,
        onSelectDate: @escaping (Date) -> Void,
        onPreviousMonth: @escaping () -> Void,
        onNextMonth: @escaping () -> Void,
        onJumpToday: @escaping () -> Void
    ) {
        self.projection = projection
        self.selectedDate = selectedDate
        self.onSelectDate = onSelectDate
        self.onPreviousMonth = onPreviousMonth
        self.onNextMonth = onNextMonth
        self.onJumpToday = onJumpToday
    }

    /// 【业务意图】：渲染月份导航头、星期栏、网格日期单元与图例标尺。
    /// 【边界条件】：自适应明暗双主题与紧致竖屏宽度。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let selectedStart = Calendar(identifier: .gregorian).startOfDay(for: selectedDate)

        BlueprintCard(
            figureCode: "CAL-\(String(format: "%02d", projection.month))",
            title: projection.monthTitle,
            badgeText: "WEEK MON-SUN",
            badgeTone: .neutral
        ) {
            VStack(spacing: spacing.sm) {
                HStack(spacing: spacing.xs) {
                    monthNavButton(symbol: "chevron.left", label: "上个月", colors: colors, spacing: spacing) {
                        onPreviousMonth()
                    }
                    Button {
                        sensory.emit(.buttonTap)
                        onJumpToday()
                    } label: {
                        Text("回到今日")
                            .font(typo.technicalCode)
                            .foregroundStyle(colors.hearthCopper)
                            .padding(.horizontal, spacing.sm)
                            .frame(minHeight: 32)
                            .background(colors.hearthCopperWash)
                            .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
                    }
                    .buttonStyle(MechanicalPressButtonStyle())

                    Spacer()

                    monthNavButton(symbol: "chevron.right", label: "下个月", colors: colors, spacing: spacing) {
                        onNextMonth()
                    }
                }

                // 星期标尺行
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                    ForEach(weekdayHeaders, id: \.self) { label in
                        Text(label)
                            .font(typo.microStamp)
                            .foregroundStyle(colors.mutedInk)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 2)
                    }
                }

                // 日期方格网格
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 5) {
                    ForEach(projection.cells) { cell in
                        let isSelected = cell.date == selectedStart
                        dayButton(
                            cell: cell,
                            isSelected: isSelected,
                            colors: colors,
                            typo: typo,
                            spacing: spacing
                        )
                    }
                }

                // 工程图例标尺
                HStack(spacing: spacing.sm) {
                    legendDot(title: "逾期", color: colors.redPencilAlert, typo: typo, colors: colors)
                    legendDot(title: "临期/今日", color: colors.hearthCopper, typo: typo, colors: colors)
                    legendDot(title: "排期", color: colors.agedBrass, typo: typo, colors: colors)
                    legendDot(title: "已打卡", color: colors.patinaGreen, typo: typo, colors: colors)
                    Spacer()
                }
                .padding(.top, 2)
            }
        }
    }

    private func dayButton(
        cell: MaintenanceCalendarDayCell,
        isSelected: Bool,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let dotColor = resolveSeverityColor(cell.severity, colors: colors)
        let borderColor: Color = {
            if isSelected { return colors.hearthCopper }
            if cell.isToday { return colors.blueprintInk.opacity(0.6) }
            return colors.hairlineBorder.opacity(cell.isInCurrentMonth ? 0.85 : 0.35)
        }()

        return Button {
            sensory.emit(.dialStep)
            onSelectDate(cell.date)
        } label: {
            VStack(spacing: 3) {
                Text("\(cell.dayNumber)")
                    .font(.system(size: 13, weight: (isSelected || cell.isToday) ? .bold : .medium, design: .monospaced))
                    .foregroundStyle(
                        isSelected
                            ? colors.inverseInk
                            : (cell.isInCurrentMonth ? colors.blueprintInk : colors.mutedInk.opacity(0.45))
                    )

                if let dotColor {
                    Circle()
                        .fill(isSelected ? colors.inverseInk : dotColor)
                        .frame(width: 5, height: 5)
                } else {
                    Color.clear.frame(width: 5, height: 5)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(
                RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                    .fill(
                        isSelected
                            ? colors.hearthCopper
                            : (cell.isToday ? colors.hearthCopperWash : (cell.isInCurrentMonth ? colors.recessedSurface.opacity(0.45) : Color.clear))
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: isSelected ? 1.5 : spacing.hairlineWidth)
            )
        }
        .buttonStyle(MechanicalPressButtonStyle())
        .accessibilityLabel("\(cell.id)")
    }

    private func monthNavButton(
        symbol: String,
        label: String,
        colors: BlueprintColorTokens,
        spacing: BlueprintSpacingTokens,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            sensory.emit(.buttonTap)
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(colors.blueprintInk)
                .frame(width: 34, height: 32)
                .background(colors.recessedSurface)
                .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                        .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                )
        }
        .buttonStyle(MechanicalPressButtonStyle())
        .accessibilityLabel(label)
    }

    private func legendDot(
        title: String,
        color: Color,
        typo: BlueprintTypographyTokens,
        colors: BlueprintColorTokens
    ) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(title)
                .font(typo.microStamp)
                .foregroundStyle(colors.mutedInk)
        }
    }

    private func resolveSeverityColor(_ severity: MaintenanceCalendarDaySeverity, colors: BlueprintColorTokens) -> Color? {
        switch severity {
        case .overdue: return colors.redPencilAlert
        case .dueSoon: return colors.hearthCopper
        case .scheduled: return colors.agedBrass
        case .completedOnly: return colors.patinaGreen
        case .none: return nil
        }
    }
}
