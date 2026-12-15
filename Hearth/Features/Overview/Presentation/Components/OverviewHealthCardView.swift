import SwiftUI

/// 【职责说明】：家庭健康度三环仪表盘卡片（`FIG.A3`），集成维保履约率、保修覆盖率、文档齐备率同心环形图与对应模块深链快捷入口。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 设计系统图表消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)，仅消费领域投影数据而不执行本地重算。
public struct OverviewHealthCardView: View {
    @Environment(\.hearthTheme) private var theme

    private let metrics: HouseholdHealthMetrics
    private let insuredCoveredValue: MonetaryAmount
    private let expiringWarrantyCount: Int
    private let onNavigate: (HearthDeepLink) -> Void

    /// 【业务意图】：构造家庭健康度卡片。
    /// 【边界条件】：保留 `overview.openWarrantyOverviewButton` 无障碍标识以兼容保修总览导航回归测试。
    /// 【副作用说明】：点击分项或入口按钮通过 `onNavigate` 路由跳转。
    public init(
        metrics: HouseholdHealthMetrics,
        insuredCoveredValue: MonetaryAmount,
        expiringWarrantyCount: Int,
        onNavigate: @escaping (HearthDeepLink) -> Void
    ) {
        self.metrics = metrics
        self.insuredCoveredValue = insuredCoveredValue
        self.expiringWarrantyCount = max(0, expiringWarrantyCount)
        self.onNavigate = onNavigate
    }

    /// 【业务意图】：渲染三重同心圆环仪表、三大模块可点击指标行与保修台账快捷直达按钮。
    /// 【边界条件】：自适应亮暗蓝图主题。
    /// 【副作用说明】：无持久化写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        let rings: [BlueprintHealthRingItem] = [
            BlueprintHealthRingItem(
                id: "maintenance",
                code: "MNT",
                label: "维保履约率",
                progress: metrics.maintenanceComplianceRatio,
                valueText: "\(Int((metrics.maintenanceComplianceRatio * 100).rounded()))%",
                detailText: "\(metrics.onTrackMaintenanceCount)/\(metrics.activeMaintenanceCount) 按期",
                tone: .copper
            ),
            BlueprintHealthRingItem(
                id: "warranty",
                code: "WRT",
                label: "保修覆盖率",
                progress: metrics.warrantyCoverageRatio,
                valueText: "\(Int((metrics.warrantyCoverageRatio * 100).rounded()))%",
                detailText: "\(metrics.insuredAssetCount)/\(metrics.totalAssetCount) 在保",
                tone: .patina
            ),
            BlueprintHealthRingItem(
                id: "document",
                code: "DOC",
                label: "文档齐备率",
                progress: metrics.documentCompletenessRatio,
                valueText: "\(Int((metrics.documentCompletenessRatio * 100).rounded()))%",
                detailText: "\(metrics.documentedAssetCount)/\(metrics.totalAssetCount) 有凭证",
                tone: .brass
            )
        ]

        BlueprintCard(
            figureCode: "FIG.A3",
            title: "家庭系统健康度",
            subtitle: "维保按期 / 保修覆盖 / 凭证齐备加权诊断",
            badgeText: "\(metrics.overallScore) PTS",
            badgeTone: metrics.overallScore >= 80 ? .patina : (metrics.overallScore >= 55 ? .brass : .alert)
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                HStack(alignment: .center, spacing: spacing.md) {
                    BlueprintConcentricHealthRings(
                        rings: rings,
                        centerCode: "SYS-IDX",
                        centerScoreText: "\(metrics.overallScore)",
                        centerLabel: "综合分",
                        diameter: 144
                    )

                    VStack(spacing: spacing.xs) {
                        healthModuleRow(
                            code: "MNT",
                            title: "维保按期",
                            valueText: rings[0].valueText,
                            detailText: rings[0].detailText,
                            toneColor: colors.hearthCopper,
                            colors: colors,
                            typo: typo,
                            spacing: spacing
                        ) {
                            onNavigate(.maintenanceTab)
                        }
                        .accessibilityIdentifier("overview.health.maintenanceLink")

                        healthModuleRow(
                            code: "WRT",
                            title: "保修覆盖",
                            valueText: rings[1].valueText,
                            detailText: rings[1].detailText,
                            toneColor: colors.patinaGreen,
                            colors: colors,
                            typo: typo,
                            spacing: spacing
                        ) {
                            onNavigate(.warrantyOverview)
                        }
                        .accessibilityIdentifier("overview.health.warrantyLink")

                        healthModuleRow(
                            code: "DOC",
                            title: "文档齐备",
                            valueText: rings[2].valueText,
                            detailText: "\(rings[2].detailText) · 共\(metrics.totalDocumentCount)份",
                            toneColor: colors.agedBrass,
                            colors: colors,
                            typo: typo,
                            spacing: spacing
                        ) {
                            onNavigate(.documentVaultTab)
                        }
                        .accessibilityIdentifier("overview.health.documentLink")
                    }
                    .frame(maxWidth: .infinity)
                }

                // 保修保障价值快报与风险计数
                HStack(spacing: spacing.xs) {
                    MetricReadout(
                        code: "INSURED",
                        label: "在保资产总保障价值",
                        value: insuredCoveredValue.formattedDisplay,
                        accentCopper: true,
                        footnote: "在保 \(metrics.insuredAssetCount) 件 · 无保修 \(metrics.uninsuredAssetCount) 项"
                    )
                    MetricReadout(
                        code: "RISK",
                        label: "临期 / 逾期",
                        value: String(format: "%02d", expiringWarrantyCount + metrics.overdueAssetCount),
                        footnote: "临期保修 \(expiringWarrantyCount) · 文档预警 \(metrics.attentionDocumentCount)",
                        tone: (expiringWarrantyCount + metrics.overdueAssetCount) > 0 ? .brass : .patina
                    )
                }

                TactileActionButton(
                    code: "WRT",
                    title: "打开保修总览与规则台账",
                    systemImage: "shield.checkered",
                    variant: .primaryCopper,
                    size: .compact
                ) {
                    onNavigate(.warrantyOverview)
                }
                .accessibilityIdentifier("overview.openWarrantyOverviewButton")
            }
        }
    }

    private func healthModuleRow(
        code: String,
        title: String,
        valueText: String,
        detailText: String,
        toneColor: Color,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            action()
        } label: {
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(toneColor)
                    .frame(width: 4, height: 24)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(code)
                            .font(typo.microStamp)
                            .foregroundStyle(colors.mutedInk)
                        Text(title)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(colors.blueprintInk)
                    }
                    Text(detailText)
                        .font(.system(size: 10.5))
                        .foregroundStyle(colors.mutedInk)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(valueText)
                    .font(typo.technicalCode)
                    .foregroundStyle(toneColor)
                    .monospacedDigit()
                Image(systemName: HearthSymbolCatalog.Action.chevronRight)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(colors.mutedInk)
            }
            .padding(.horizontal, spacing.xs)
            .padding(.vertical, 5)
            .background(colors.draftingCanvas)
            .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                    .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
            )
        }
        .buttonStyle(MechanicalPressButtonStyle())
    }
}
