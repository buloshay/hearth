import SwiftUI

/// 【职责说明】：带机械开关控制的可选日期录入组件，未启用时自动置为 `nil`，开启后呈现蓝图框体日期选择器与常用快捷年份预设。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintOptionalDateField: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let code: String
    private let title: String
    private let subtitle: String?
    @Binding private var date: Date?
    private let fallbackReferenceDate: Date

    /// 【业务意图】：构造可选日期选择控件。
    /// 【边界条件】：当 `date` 从 `nil` 开启时默认赋予 `fallbackReferenceDate`。
    /// 【副作用说明】：开关与日期调整会更新绑定并发出感官反馈。
    public init(
        code: String,
        title: String,
        subtitle: String? = nil,
        date: Binding<Date?>,
        fallbackReferenceDate: Date = Date()
    ) {
        self.code = code
        self.title = title
        self.subtitle = subtitle
        self._date = date
        self.fallbackReferenceDate = fallbackReferenceDate
    }

    /// 【业务意图】：渲染机械启用开关、已选日期短码、原生日期轮盘与快捷预设标签。
    /// 【边界条件】：隐藏系统外框并以硫酸纸卡片底色包裹。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()

        let enabledBinding = Binding<Bool>(
            get: { date != nil },
            set: { newValue in
                withAnimation(motion.mechanicalSnap.animation(reduceMotion: reduceMotion)) {
                    date = newValue ? (date ?? fallbackReferenceDate) : nil
                }
            }
        )

        let valueBinding = Binding<Date>(
            get: { date ?? fallbackReferenceDate },
            set: { date = $0 }
        )

        VStack(alignment: .leading, spacing: spacing.xs) {
            BlueprintToggleSwitch(
                code: code,
                title: title,
                subtitle: subtitle,
                isOn: enabledBinding
            )

            if let selected = date {
                VStack(alignment: .leading, spacing: spacing.xs) {
                    HStack {
                        Text("已选基准日期")
                            .font(typo.captionText)
                            .foregroundStyle(colors.mutedInk)
                        Spacer()
                        DatePicker(
                            title,
                            selection: valueBinding,
                            in: ...fallbackReferenceDate,
                            displayedComponents: .date
                        )
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .tint(colors.hearthCopper)
                    }

                    HStack(spacing: spacing.xs) {
                        presetChip(title: "今天", offsetMonths: 0)
                        presetChip(title: "1年前", offsetMonths: -12)
                        presetChip(title: "2年前", offsetMonths: -24)
                        presetChip(title: "3年前", offsetMonths: -36)
                    }

                    Text("当前记录：\(HouseholdSnapshotProjector.formatShortDate(selected))")
                        .font(typo.microStamp)
                        .foregroundStyle(colors.mutedInk)
                }
                .padding(spacing.sm)
                .background(
                    RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                        .fill(colors.recessedSurface.opacity(0.68))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                        .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func presetChip(title: String, offsetMonths: Int) -> some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        return Button {
            sensory.emit(.buttonTap)
            let calendar = Calendar(identifier: .gregorian)
            date = calendar.date(byAdding: .month, value: offsetMonths, to: fallbackReferenceDate) ?? fallbackReferenceDate
        } label: {
            Text(title)
                .font(typo.technicalCode)
                .foregroundStyle(colors.blueprintInk)
                .padding(.horizontal, spacing.xs)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                        .fill(colors.vellumSurface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                        .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                )
        }
        .buttonStyle(MechanicalPressButtonStyle())
    }
}

/// 【职责说明】：全应用统一的蓝图模态抽屉/表单顶栏组件，替代系统默认导航栏，提供图号标牌、衬线标题、关闭与可选确认按钮。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintModalHeader: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let sheetCode: String
    private let title: String
    private let subtitle: String?
    private let primaryActionTitle: String?
    private let primaryAccessibilityID: String?
    private let isPrimaryDisabled: Bool
    private let onDismiss: () -> Void
    private let onPrimaryAction: (() -> Void)?

    /// 【业务意图】：构造模态工程表单页眉栏。
    /// 【边界条件】：`primaryActionTitle` 与 `onPrimaryAction` 均非空时渲染右侧暖铜确认胶囊按钮。
    /// 【副作用说明】：点击关闭或主按钮触发相应感官反馈与回调。
    public init(
        sheetCode: String,
        title: String,
        subtitle: String? = nil,
        primaryActionTitle: String? = nil,
        primaryAccessibilityID: String? = nil,
        isPrimaryDisabled: Bool = false,
        onDismiss: @escaping () -> Void,
        onPrimaryAction: (() -> Void)? = nil
    ) {
        self.sheetCode = sheetCode
        self.title = title
        self.subtitle = subtitle
        self.primaryActionTitle = primaryActionTitle
        self.primaryAccessibilityID = primaryAccessibilityID
        self.isPrimaryDisabled = isPrimaryDisabled
        self.onDismiss = onDismiss
        self.onPrimaryAction = onPrimaryAction
    }

    /// 【业务意图】：渲染居中或左对齐的蓝图模态抬头及底部结构标线。
    /// 【边界条件】：自适应明暗主题色板。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        VStack(alignment: .leading, spacing: spacing.xs) {
            HStack(spacing: spacing.xs) {
                Button {
                    sensory.emit(.buttonTap)
                    onDismiss()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: HearthSymbolCatalog.Action.close)
                            .font(.system(size: 12, weight: .semibold))
                        Text("取消")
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

                Spacer()

                TechnicalBadge(sheetCode, tone: .copper, showsDot: true)

                Spacer()

                if let primaryActionTitle, let onPrimaryAction {
                    let confirmBtn = Button {
                        guard !isPrimaryDisabled else { return }
                        sensory.emit(.primaryAction)
                        onPrimaryAction()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: HearthSymbolCatalog.Action.check)
                                .font(.system(size: 12, weight: .semibold))
                            Text(primaryActionTitle)
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundStyle(colors.inverseInk)
                        .padding(.horizontal, spacing.sm)
                        .frame(minHeight: 34)
                        .background(colors.hearthCopper)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                        .opacity(isPrimaryDisabled ? 0.45 : 1.0)
                    }
                    .buttonStyle(MechanicalPressButtonStyle())
                    .disabled(isPrimaryDisabled)

                    if let primaryAccessibilityID {
                        confirmBtn.accessibilityIdentifier(primaryAccessibilityID)
                    } else {
                        confirmBtn
                    }
                } else {
                    Color.clear
                        .frame(width: 64, height: 34)
                }
            }

            Text(title)
                .font(typo.sheetTitle)
                .foregroundStyle(colors.blueprintInk)

            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(typo.captionText)
                    .foregroundStyle(colors.mutedInk)
            }

            Rectangle()
                .fill(colors.hairlineBorder)
                .frame(height: spacing.hairlineWidth)
        }
    }
}
