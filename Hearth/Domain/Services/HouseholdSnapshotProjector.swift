import Foundation

/// 【职责说明】：家庭资产与维保的实时计算派生辅助结构体，供四个框架级 Tab 页将真实领域快照投影为只读看板指标。
/// 【设计模式】：投影视图模型辅助器 (Read-Model Projector)。
/// 【设计原则】：遵循单一职责原则(SRP)，复用领域层 `IDepreciationStrategy` 与 `IWarrantyEvaluationStrategy` 而非重复造轮子。
public struct HouseholdSnapshotProjector: Sendable {
    private let depreciationStrategies: [DepreciationMethodKind: any IDepreciationStrategy]
    private let warrantyEvaluationStrategy: any IWarrantyEvaluationStrategy
    private let referenceDate: Date

    /// 【业务意图】：注入领域折旧与保修评估策略构造投影计算器。
    /// 【边界条件】：未命中算法的资产安全回退原购置价。
    /// 【副作用说明】：无持久化副作用。
    public init(
        depreciationStrategies: [DepreciationMethodKind: any IDepreciationStrategy],
        warrantyEvaluationStrategy: any IWarrantyEvaluationStrategy,
        referenceDate: Date
    ) {
        self.depreciationStrategies = depreciationStrategies
        self.warrantyEvaluationStrategy = warrantyEvaluationStrategy
        self.referenceDate = referenceDate
    }

    /// 【业务意图】：计算所有资产的原始购入总额与当前动态折旧总残值（均以“分”整数精度累加）。
    /// 【边界条件】：缺少购入价的资产计为 0。
    /// 【副作用说明】：纯计算函数。
    public func computeValuationTotals(assets: [AssetEntity]) -> (original: MonetaryAmount, residual: MonetaryAmount, retentionRatio: Double) {
        var originalMinor: Int64 = 0
        var residualMinor: Int64 = 0

        for asset in assets {
            guard let price = asset.purchasePrice else { continue }
            originalMinor += price.minorUnits
            let estimated = residualValue(for: asset) ?? price
            residualMinor += estimated.minorUnits
        }

        let ratio = originalMinor > 0 ? Double(residualMinor) / Double(originalMinor) : 0.0
        return (
            MonetaryAmount(minorUnits: originalMinor),
            MonetaryAmount(minorUnits: residualMinor),
            min(max(0.0, ratio), 1.0)
        )
    }

    /// 【业务意图】：计算单件资产在基准日的折旧残值估值。
    /// 【边界条件】：若缺少购入日期或价格则安全返回原价格或 `nil`。
    /// 【副作用说明】：纯计算函数。
    public func residualValue(for asset: AssetEntity) -> MonetaryAmount? {
        guard let price = asset.purchasePrice else { return nil }
        guard let purchaseDate = asset.purchaseDate,
              let strategy = depreciationStrategies[asset.depreciationMethod] else {
            return price
        }
        return strategy.estimateResidualValue(
            purchasePrice: price,
            purchaseDate: purchaseDate,
            expectedLifespanMonths: asset.expectedLifespanMonths,
            salvageRatioOverride: asset.salvageRate,
            asOf: referenceDate
        ) ?? price
    }

    /// 【业务意图】：计算资产已使用寿命比例（`0.0...1.0`）。
    /// 【边界条件】：总寿命大于 0 且存在购入日期。
    /// 【副作用说明】：纯计算函数。
    public func lifespanProgress(for asset: AssetEntity) -> Double {
        guard let purchaseDate = asset.purchaseDate, asset.expectedLifespanMonths > 0 else {
            return 0
        }
        let elapsedSeconds = max(0, referenceDate.timeIntervalSince(purchaseDate))
        let totalSeconds = Double(asset.expectedLifespanMonths) * 30.4375 * 86_400.0
        guard totalSeconds > 0 else { return 0 }
        return min(max(0, elapsedSeconds / totalSeconds), 1.0)
    }

    /// 【业务意图】：评估单条保修记录当前状态与剩余天数。
    /// 【边界条件】：透传给领域层 `IWarrantyEvaluationStrategy`。
    /// 【副作用说明】：纯计算函数。
    public func evaluateWarranty(_ record: WarrantyRecordEntity) -> WarrantyEvaluationResult {
        warrantyEvaluationStrategy.evaluate(record: record, asOf: referenceDate)
    }

    /// 【业务意图】：综合逾期/临期维保与临期保修数量计算全屋系统健康度评分（`0.0...1.0`）。
    /// 【边界条件】：空资产集返回 1.0；存在逾期扣分较多。
    /// 【副作用说明】：纯计算函数。
    public func computeSystemHealthRatio(
        assets: [AssetEntity],
        tasks: [MaintenanceTaskEntity],
        warranties: [WarrantyRecordEntity]
    ) -> Double {
        guard !assets.isEmpty || !tasks.isEmpty else { return 1.0 }
        let overdueCount = tasks.filter { $0.state == .overdue }.count
        let dueSoonCount = tasks.filter { $0.state == .dueSoon }.count
        let expiringWarranties = warranties.filter { evaluateWarranty($0).coverageState == .expiringSoon }.count

        let penalty = Double(overdueCount) * 0.14 + Double(dueSoonCount) * 0.05 + Double(expiringWarranties) * 0.04
        return min(max(0.25, 1.0 - penalty), 1.0)
    }

    /// 【业务意图】：格式化短日期展示字符串（`yyyy-MM-dd`）。
    /// 【边界条件】：固定本地公历格式。
    /// 【副作用说明】：无副作用。
    public static func formatShortDate(_ date: Date?) -> String {
        guard let date else { return "—" }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
