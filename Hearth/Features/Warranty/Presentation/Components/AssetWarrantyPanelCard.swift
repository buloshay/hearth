import SwiftUI

/// 【职责说明】：资产详情页实装「保修期限与保障状态」面板，呈现主保修状态卡、截止日倒计时、内嵌报修时间线与规则自动登记入口。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 外观消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)。
public struct AssetWarrantyPanelCard: View {
    @Environment(\.hearthTheme) private var theme

    private let asset: AssetEntity
    private let evaluatedWarranties: [WarrantyEvaluatedItem]
    private let recommendedRule: WarrantyRuleResolution?
    private let onSelectWarranty: (UUID) -> Void
    private let onAddWarranty: () -> Void
    private let onAddClaim: ((WarrantyRecordEntity) -> Void)?
    private let onOpenWarrantyHub: () -> Void

    /// 【业务意图】：构造资产详情页保修追踪面板。
    /// 【边界条件】：保留图号 `WRT-01` 与标题 `"保修期限与保障状态"` 保证 UI 契约一致；`recommendedRule` 与 `onAddClaim` 可选向后兼容。
    /// 【副作用说明】：交互动作通过回调派发给外层视图协调。
    public init(
        asset: AssetEntity,
        evaluatedWarranties: [WarrantyEvaluatedItem],
        recommendedRule: WarrantyRuleResolution? = nil,
        onSelectWarranty: @escaping (UUID) -> Void,
        onAddWarranty: @escaping () -> Void,
        onAddClaim: ((WarrantyRecordEntity) -> Void)? = nil,
        onOpenWarrantyHub: @escaping () -> Void
    ) {
        self.asset = asset
        self.evaluatedWarranties = evaluatedWarranties
        self.recommendedRule = recommendedRule
        self.onSelectWarranty = onSelectWarranty
        self.onAddWarranty = onAddWarranty
        self.onAddClaim = onAddClaim
        self.onOpenWarrantyHub = onOpenWarrantyHub
    }

    /// 【业务意图】：渲染保修状态卡、截止日倒计时读数、报修记录时间线与快捷操作入口。
    /// 【边界条件】：无保修记录时展示「无保修」状态与基于品类/品牌规则引擎的推荐保修期预览。
    /// 【副作用说明】：无直接写入副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        let primary = evaluatedWarranties.first
        let badgeInfo: (String, TechnicalBadge.Tone) = {
            guard let primary else {
                return ("无保修", .neutral)
            }
            let disp = HearthSymbolCatalog.display(for: primary.evaluation.coverageState)
            return ("\(evaluatedWarranties.count) 份 · \(disp.label)", badgeTone(for: primary.evaluation.coverageState))
        }()

        let aggregatedClaims = evaluatedWarranties
            .flatMap { item in
                item.record.claims.map { (warranty: item.record, claim: $0) }
            }
            .sorted { $0.claim.reportedAt > $1.claim.reportedAt }
        let totalRepairSpendMinor = evaluatedWarranties.reduce(into: Int64(0)) {
            $0 += $1.record.totalClaimCost.minorUnits
        }

        BlueprintCard(
            figureCode: "WRT-01",
            title: "保修期限与保障状态",
            badgeText: badgeInfo.0,
            badgeTone: badgeInfo.1
        ) {
            VStack(alignment: .leading, spacing: spacing.sm) {
                if let primary {
                    let eval = primary.evaluation
                    let countdownTitle: String = {
                        switch eval.coverageState {
                        case .noWarranty: return "无保修期"
                        case .expired: return "已过期 \(abs(eval.remainingDays)) 天"
                        default: return eval.remainingDays == 0 ? "今日到期" : "剩余 \(eval.remainingDays) 天"
                        }
                    }()

                    // 主保修状态卡 + 倒计时仪表
                    HStack(spacing: spacing.md) {
                        BlueprintProgressRing(
                            progress: eval.elapsedProgress,
                            code: HearthSymbolCatalog.display(for: eval.coverageState).code,
                            valueText: eval.coverageState == .noWarranty
                                ? "0M"
                                : "\(max(0, eval.remainingDays))d",
                            label: eval.coverageState == .expired ? "已过期" : "距到期",
                            tone: ringTone(for: eval.coverageState),
                            diameter: 86
                        )

                        VStack(spacing: spacing.xs) {
                            MetricReadout(
                                code: "DUE",
                                label: "保修截止日期（共 \(primary.record.totalDurationMonths) 月）",
                                value: eval.coverageState == .noWarranty
                                    ? "无原厂保修"
                                    : HouseholdSnapshotProjector.formatShortDate(eval.expirationDate),
                                accentCopper: eval.coverageState == .expiringSoon,
                                footnote: "\(countdownTitle) · \(primary.record.providerName)",
                                tone: eval.coverageState == .expired ? .alert : .patina
                            )
                        }
                    }

                    // 全部保修记录列表
                    VStack(spacing: 0) {
                        ForEach(Array(evaluatedWarranties.enumerated()), id: \.element.id) { idx, item in
                            let itemEval = item.evaluation
                            let disp = HearthSymbolCatalog.display(for: itemEval.coverageState)
                            let countdownText: String = {
                                if itemEval.coverageState == .noWarranty { return "无保修" }
                                if itemEval.remainingDays < 0 { return "过期 \(abs(itemEval.remainingDays)) 天" }
                                if itemEval.remainingDays == 0 { return "今日到期" }
                                return "余 \(itemEval.remainingDays) 天"
                            }()
                            let claimsSuffix = item.record.claims.isEmpty ? "" : " · \(item.record.claims.count) 次报修"

                            BlueprintListCell(
                                indexCode: "WRT",
                                title: item.record.providerName,
                                subtitle: "\(HearthSymbolCatalog.label(for: item.record.coverageType)) · 至 \(HouseholdSnapshotProjector.formatShortDate(itemEval.expirationDate))\(claimsSuffix)",
                                metaCode: item.record.appliedRuleCode.isEmpty ? nil : item.record.appliedRuleCode,
                                trailingValue: countdownText,
                                badgeText: disp.label,
                                badgeTone: badgeTone(for: itemEval.coverageState),
                                showsChevron: true,
                                showsDivider: idx < evaluatedWarranties.count - 1
                            ) {
                                onSelectWarranty(item.record.id)
                            }
                        }
                    }

                    // 内嵌报修时间线摘要
                    if !aggregatedClaims.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("REPAIR TIMELINE // 报修与维修记录")
                                    .font(typo.microStamp)
                                    .foregroundStyle(colors.patinaGreen)
                                Spacer()
                                Text("累计费用 \(MonetaryAmount(minorUnits: totalRepairSpendMinor).formattedDisplay)")
                                    .font(typo.microStamp)
                                    .foregroundStyle(colors.hearthCopper)
                            }

                            ForEach(aggregatedClaims.prefix(3), id: \.claim.id) { entry in
                                let claim = entry.claim
                                HStack(spacing: spacing.xs) {
                                    TechnicalBadge(claim.status.displayName, tone: claim.status == .resolved ? .patina : .copper)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text("\(HouseholdSnapshotProjector.formatShortDate(claim.reportedAt)) · \(claim.issueDescription)")
                                            .font(typo.captionText)
                                            .foregroundStyle(colors.blueprintInk)
                                            .lineLimit(1)
                                        let vendorAndParts = [
                                            claim.repairVendor.isEmpty ? nil : claim.repairVendor,
                                            claim.replacedParts.isEmpty ? nil : "换件：\(claim.replacedParts.joined(separator: "、"))"
                                        ].compactMap { $0 }.joined(separator: " · ")
                                        if !vendorAndParts.isEmpty {
                                            Text(vendorAndParts)
                                                .font(typo.microStamp)
                                                .foregroundStyle(colors.mutedInk)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                    if let cost = claim.cost, cost.minorUnits > 0 {
                                        Text(cost.formattedDisplay)
                                            .font(typo.technicalCode)
                                            .foregroundStyle(colors.hearthCopper)
                                    }
                                }
                            }
                        }
                        .padding(spacing.xs)
                        .background(
                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                .fill(colors.recessedSurface.opacity(0.65))
                        )
                    }
                } else {
                    if let recommendedRule {
                        let rule = recommendedRule.matchedRule
                        let ruleText = rule.statutoryMonths > 0
                            ? "按规则「\(rule.code)」推算建议质保 \(rule.statutoryMonths) 个月（预计至 \(HouseholdSnapshotProjector.formatShortDate(recommendedRule.finalExpirationDate))）。"
                            : "当前品类常规为「无保修」，如有额外延保单可手工登记。"
                        Text(ruleText)
                            .font(typo.bodyStrong)
                            .foregroundStyle(colors.blueprintInk)
                    } else if let inferredExp = asset.inferredWarrantyExpirationDate() {
                        Text("按购置参数推算参考质保至 \(HouseholdSnapshotProjector.formatShortDate(inferredExp))。")
                            .font(typo.bodyStrong)
                            .foregroundStyle(colors.blueprintInk)
                    } else {
                        Text("当前处于「无保修」状态（暂未登记保单）")
                            .font(typo.bodyStrong)
                            .foregroundStyle(colors.blueprintInk)
                    }
                    Text("点击下方「登记保修单」自动应用品类/品牌规则引擎，一键带出购入或凭证起保日与官方售后信息。")
                        .font(typo.captionText)
                        .foregroundStyle(colors.mutedInk)
                }

                HStack(spacing: spacing.xs) {
                    TactileActionButton(
                        code: "WRT+",
                        title: "登记保修单",
                        systemImage: HearthSymbolCatalog.Action.add,
                        variant: .primaryCopper,
                        size: .compact
                    ) {
                        onAddWarranty()
                    }
                    .accessibilityIdentifier("assetDetail.addWarrantyButton")

                    if let primary, let onAddClaim {
                        TactileActionButton(
                            code: "LOG+",
                            title: "记报修",
                            systemImage: "wrench.and.screwdriver",
                            variant: .blueprintOutline,
                            size: .compact
                        ) {
                            onAddClaim(primary.record)
                        }
                        .accessibilityIdentifier("assetDetail.addRepairClaimButton")
                    }

                    TactileActionButton(
                        code: "HUB",
                        title: "保修总览",
                        systemImage: "shield.checkered",
                        variant: .blueprintOutline,
                        size: .compact
                    ) {
                        onOpenWarrantyHub()
                    }
                    .accessibilityIdentifier("assetDetail.openWarrantyOverviewButton")
                }
            }
        }
    }

    private func badgeTone(for state: WarrantyCoverageState) -> TechnicalBadge.Tone {
        switch state {
        case .active: return .patina
        case .expiringSoon: return .brass
        case .expired: return .alert
        case .extended: return .copper
        case .noWarranty: return .neutral
        }
    }

    private func ringTone(for state: WarrantyCoverageState) -> TechnicalBadge.Tone {
        switch state {
        case .active: return .patina
        case .expiringSoon: return .brass
        case .expired: return .alert
        case .extended: return .copper
        case .noWarranty: return .copper
        }
    }
}
