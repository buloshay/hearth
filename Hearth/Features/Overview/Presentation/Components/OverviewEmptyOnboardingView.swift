import SwiftUI

/// 【职责说明】：总览空数据与首次使用工程引导面板（`SHEET A-00`），在零数据态下提供示例模式一键装载与真实建档路线引导。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)。
public struct OverviewEmptyOnboardingView: View {
    @Environment(\.hearthTheme) private var theme

    private let onLoadSampleData: () -> Void
    private let onJumpToAssets: () -> Void

    /// 【业务意图】：构造总览空状态引导视图。
    /// 【边界条件】：无数据态时呈现完整建档步骤指引。
    /// 【副作用说明】：点击按钮触发外部装载示例或跳转资产台账。
    public init(
        onLoadSampleData: @escaping () -> Void,
        onJumpToAssets: @escaping () -> Void
    ) {
        self.onLoadSampleData = onLoadSampleData
        self.onJumpToAssets = onJumpToAssets
    }

    /// 【业务意图】：渲染标准蓝图空状态插画、三步冷启动指南与「装载示例数据 / 录入首件资产」双动作入口。
    /// 【边界条件】：支持小屏安全滚动显示。
    /// 【副作用说明】：无持久化写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        VStack(spacing: spacing.md) {
            BlueprintEmptyStateView(
                figureCode: "SHEET A-00",
                systemImage: "house.and.flag",
                title: "全屋蓝图尚未建立档案",
                message: "完成空间与首件家庭资产录入后，此处将自动汇聚总估值、今日待办、健康度三环及统计洞察图表。",
                primaryActionTitle: "装载家庭示例数据",
                primaryActionCode: "SEED",
                primaryActionSymbol: "tray.and.arrow.down",
                onPrimaryAction: onLoadSampleData,
                secondaryActionTitle: "前往录入首件资产",
                onSecondaryAction: onJumpToAssets
            )
            .accessibilityIdentifier("overview.emptyOnboardingCard")

            BlueprintCard(
                figureCode: "GUIDE-01",
                title: "三步点亮家庭驾驶舱",
                subtitle: "推荐建档工作流",
                badgeText: "3 STEPS",
                badgeTone: .patina
            ) {
                VStack(spacing: spacing.xs) {
                    guideRow(
                        step: "01",
                        title: "建立房间与核心设备台账",
                        detail: "录入购入价、品牌与折旧方式，激活估值引擎与分布图。",
                        colors: colors,
                        typo: typo,
                        spacing: spacing
                    )
                    guideRow(
                        step: "02",
                        title: "下发滤芯 / 空调等周期维保与保修",
                        detail: "自动计算临期提醒，驱动总览待办流与健康度评分。",
                        colors: colors,
                        typo: typo,
                        spacing: spacing
                    )
                    guideRow(
                        step: "03",
                        title: "归档发票保单并定格首个估值快照",
                        detail: "解锁趋势折线图与一键导出保险估值报告 PDF。",
                        colors: colors,
                        typo: typo,
                        spacing: spacing
                    )
                }
            }

            HStack(spacing: spacing.xs) {
                TactileActionButton(
                    code: "DEMO",
                    title: "立即装载示例蓝图",
                    systemImage: "sparkles",
                    variant: .primaryCopper,
                    size: .compact,
                    action: onLoadSampleData
                )
                .accessibilityIdentifier("overview.loadSampleDataButton")

                TactileActionButton(
                    code: "NEW",
                    title: "去添加首件资产",
                    systemImage: "plus.square",
                    variant: .blueprintOutline,
                    size: .compact,
                    action: onJumpToAssets
                )
                .accessibilityIdentifier("overview.jumpToAssetsButton")
            }
        }
    }

    private func guideRow(
        step: String,
        title: String,
        detail: String,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        HStack(alignment: .top, spacing: spacing.xs) {
            Text(step)
                .font(typo.technicalCode)
                .foregroundStyle(colors.hearthCopper)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(colors.hearthCopperWash)
                .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(colors.blueprintInk)
                Text(detail)
                    .font(typo.captionText)
                    .foregroundStyle(colors.mutedInk)
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }
}
