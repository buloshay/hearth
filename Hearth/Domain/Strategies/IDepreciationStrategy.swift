import Foundation

/// 【职责说明】：折旧曲线上的单个时间采样点值对象，用于详情页和编辑预览的折旧趋势可视化。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct DepreciationCurvePoint: Identifiable, Hashable, Codable, Sendable {
    /// 采样点序数标识（对应 `monthOffset`）。
    public var id: Int { monthOffset }
    /// 距离购入日期的月数偏移。
    public let monthOffset: Int
    /// 对应采样日期。
    public let date: Date
    /// 该时间点的估算残值。
    public let residualValue: MonetaryAmount
    /// 残值占购入原值的保留比例（`0.0...1.0`）。
    public let retentionRatio: Double

    /// 【业务意图】：构造折旧曲线采样点。
    /// 【边界条件】：`retentionRatio` 钳位在 `0.0...1.0`。
    /// 【副作用说明】：无副作用。
    public init(
        monthOffset: Int,
        date: Date,
        residualValue: MonetaryAmount,
        retentionRatio: Double
    ) {
        self.monthOffset = max(0, monthOffset)
        self.date = date
        self.residualValue = residualValue
        self.retentionRatio = min(max(0.0, retentionRatio), 1.0)
    }
}

/// 【职责说明】：单件资产在特定基准日与折旧策略下的完整折旧分析报告。
/// 【设计模式】：分析投影值对象 (Analytical Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct AssetDepreciationReport: Hashable, Sendable {
    /// 购入原值。
    public let originalValue: MonetaryAmount
    /// 基准日当前估算残值。
    public let currentResidualValue: MonetaryAmount
    /// 累计已折旧金额（`original - residual`）。
    public let accumulatedDepreciation: MonetaryAmount
    /// 当前残值保留率（`0.0...1.0`）。
    public let retentionRatio: Double
    /// 累计折旧率（`1 - retentionRatio`）。
    public let depreciatedRatio: Double
    /// 已服役整月数。
    public let elapsedMonths: Int
    /// 剩余预期寿命月数。
    public let remainingMonths: Int
    /// 平均每月折旧估算额。
    public let monthlyDepreciationEstimate: MonetaryAmount
    /// 本次报告使用的折旧策略键。
    public let methodKind: DepreciationMethodKind
    /// 净残值底线比例。
    public let salvageRate: Double
    /// 全寿命周期采样折旧曲线点集。
    public let curvePoints: [DepreciationCurvePoint]

    /// 【业务意图】：构造单件资产的折旧分析报告。
    /// 【边界条件】：所有比率钳位在 `[0, 1]`。
    /// 【副作用说明】：无副作用。
    public init(
        originalValue: MonetaryAmount,
        currentResidualValue: MonetaryAmount,
        accumulatedDepreciation: MonetaryAmount,
        retentionRatio: Double,
        depreciatedRatio: Double,
        elapsedMonths: Int,
        remainingMonths: Int,
        monthlyDepreciationEstimate: MonetaryAmount,
        methodKind: DepreciationMethodKind,
        salvageRate: Double,
        curvePoints: [DepreciationCurvePoint]
    ) {
        self.originalValue = originalValue
        self.currentResidualValue = currentResidualValue
        self.accumulatedDepreciation = accumulatedDepreciation
        self.retentionRatio = min(max(0.0, retentionRatio), 1.0)
        self.depreciatedRatio = min(max(0.0, depreciatedRatio), 1.0)
        self.elapsedMonths = max(0, elapsedMonths)
        self.remainingMonths = max(0, remainingMonths)
        self.monthlyDepreciationEstimate = monthlyDepreciationEstimate
        self.methodKind = methodKind
        self.salvageRate = min(max(0.0, salvageRate), 0.5)
        self.curvePoints = curvePoints
    }
}

/// 【职责说明】：资产折旧与残值估算策略抽象接口，支持不同品类采用差异化折旧算法与自定义残值底线。
/// 【设计模式】：策略模式 (Strategy)。
/// 【设计原则】：遵循开闭原则(OCP)与依赖倒置原则(DIP)，新增折旧算法无需修改资产实体或总览逻辑。
public protocol IDepreciationStrategy: Sendable {
    /// 策略对应的折旧类型键。
    var methodKind: DepreciationMethodKind { get }

    /// 【业务意图】：根据购入价、购入时间、预期寿命与评估基准时间计算当前估算残值。
    /// 【边界条件】：
    /// 1. 若未设置购入价，返回 `nil`；
    /// 2. 评估日早于购入日时，返回完整购入原价；
    /// 3. 残值下限不得低于 0。
    /// 【副作用说明】：纯计算方法，无任何副作用。
    func estimateResidualValue(
        purchasePrice: MonetaryAmount?,
        purchaseDate: Date?,
        expectedLifespanMonths: Int,
        asOf valuationDate: Date
    ) -> MonetaryAmount?

    /// 【业务意图】：支持由单件资产传入自定义净残值比例 `salvageRatioOverride` 计算当前估算残值。
    /// 【边界条件】：`salvageRatioOverride` 为 `nil` 时沿用策略自身默认底线。
    /// 【副作用说明】：纯计算方法，无外部副作用。
    func estimateResidualValue(
        purchasePrice: MonetaryAmount?,
        purchaseDate: Date?,
        expectedLifespanMonths: Int,
        salvageRatioOverride: Double?,
        asOf valuationDate: Date
    ) -> MonetaryAmount?

    /// 【业务意图】：沿资产预期寿命周期生成均匀分布的折旧曲线采样点集，供图表可视化渲染。
    /// 【边界条件】：缺少购入价返回空数组；`sampleCount` 至少为 2。
    /// 【副作用说明】：纯计算方法，无外部副作用。
    func generateCurvePoints(
        purchasePrice: MonetaryAmount?,
        purchaseDate: Date?,
        expectedLifespanMonths: Int,
        salvageRatioOverride: Double?,
        sampleCount: Int
    ) -> [DepreciationCurvePoint]
}

public extension IDepreciationStrategy {
    /// 默认透传至基础四参数 `estimateResidualValue` 签名，确保外部自定义策略零破坏性兼容。
    func estimateResidualValue(
        purchasePrice: MonetaryAmount?,
        purchaseDate: Date?,
        expectedLifespanMonths: Int,
        salvageRatioOverride: Double?,
        asOf valuationDate: Date
    ) -> MonetaryAmount? {
        estimateResidualValue(
            purchasePrice: purchasePrice,
            purchaseDate: purchaseDate,
            expectedLifespanMonths: expectedLifespanMonths,
            asOf: valuationDate
        )
    }

    /// 默认沿 `0...expectedLifespanMonths` 采样生成折旧趋势曲线点集。
    func generateCurvePoints(
        purchasePrice: MonetaryAmount?,
        purchaseDate: Date?,
        expectedLifespanMonths: Int,
        salvageRatioOverride: Double?,
        sampleCount: Int = 13
    ) -> [DepreciationCurvePoint] {
        guard let purchasePrice else { return [] }
        let baseDate = purchaseDate ?? Date()
        let spanMonths = max(1, expectedLifespanMonths)
        let count = max(2, sampleCount)
        let calendar = Calendar(identifier: .gregorian)

        var offsets: [Int] = []
        for index in 0..<count {
            let progress = Double(index) / Double(count - 1)
            let monthOffset = Int((Double(spanMonths) * progress).rounded())
            if offsets.last != monthOffset {
                offsets.append(monthOffset)
            }
        }
        if offsets.last != spanMonths {
            offsets.append(spanMonths)
        }

        let originalMinor = max(1, purchasePrice.minorUnits)
        return offsets.map { monthOffset in
            let sampleDate = calendar.date(byAdding: .month, value: monthOffset, to: baseDate) ?? baseDate
            let residual = estimateResidualValue(
                purchasePrice: purchasePrice,
                purchaseDate: baseDate,
                expectedLifespanMonths: spanMonths,
                salvageRatioOverride: salvageRatioOverride,
                asOf: sampleDate
            ) ?? purchasePrice
            let ratio = Double(residual.minorUnits) / Double(originalMinor)
            return DepreciationCurvePoint(
                monthOffset: monthOffset,
                date: sampleDate,
                residualValue: residual,
                retentionRatio: ratio
            )
        }
    }
}

/// 【职责说明】：直线平均折旧策略实现（默认保留 5% 净残值率，适用于大家电与家居耐用品）。
/// 【设计模式】：策略模式 (Strategy) 的具体实现。
/// 【设计原则】：遵循单一职责原则(SRP)与里氏替换原则(LSP)。
public struct StraightLineDepreciationStrategy: IDepreciationStrategy {
    /// 策略类型标识。
    public let methodKind: DepreciationMethodKind = .straightLine
    /// 最低残值保留比例（默认 5%）。
    public let salvageRatio: Double

    /// 【业务意图】：构造直线折旧策略实例。
    /// 【边界条件】：`salvageRatio` 会被钳位在 `0.0...0.5` 合理区间内。
    /// 【副作用说明】：无副作用。
    public init(salvageRatio: Double = 0.05) {
        self.salvageRatio = min(max(0.0, salvageRatio), 0.5)
    }

    /// 【业务意图】：按已使用月数占总寿命月数的比例线性扣减可折旧价值。
    /// 【边界条件】：`expectedLifespanMonths <= 0` 时直接返回原价。
    /// 【副作用说明】：纯数学运算，无外部副作用。
    public func estimateResidualValue(
        purchasePrice: MonetaryAmount?,
        purchaseDate: Date?,
        expectedLifespanMonths: Int,
        asOf valuationDate: Date
    ) -> MonetaryAmount? {
        estimateResidualValue(
            purchasePrice: purchasePrice,
            purchaseDate: purchaseDate,
            expectedLifespanMonths: expectedLifespanMonths,
            salvageRatioOverride: nil,
            asOf: valuationDate
        )
    }

    /// 【业务意图】：使用指定或默认的净残值率执行直线平均折旧计算。
    /// 【边界条件】：`salvageRatioOverride` 会被钳位在 `0.0...0.5`。
    /// 【副作用说明】：纯数学运算，无外部副作用。
    public func estimateResidualValue(
        purchasePrice: MonetaryAmount?,
        purchaseDate: Date?,
        expectedLifespanMonths: Int,
        salvageRatioOverride: Double?,
        asOf valuationDate: Date
    ) -> MonetaryAmount? {
        guard let purchasePrice else { return nil }
        guard let purchaseDate, expectedLifespanMonths > 0 else {
            return purchasePrice
        }

        let elapsedMonths = Self.monthsBetween(start: purchaseDate, end: valuationDate)
        guard elapsedMonths > 0 else { return purchasePrice }

        let effectiveSalvage = min(max(0.0, salvageRatioOverride ?? salvageRatio), 0.5)
        let progress = min(1.0, Double(elapsedMonths) / Double(expectedLifespanMonths))
        let totalMinor = Double(purchasePrice.minorUnits)
        let salvageMinor = totalMinor * effectiveSalvage
        let residualMinor = max(salvageMinor, totalMinor - (totalMinor - salvageMinor) * progress)

        return MonetaryAmount(
            minorUnits: Int64(residualMinor.rounded()),
            currencyCode: purchasePrice.currencyCode
        )
    }

    /// 【业务意图】：按公历月差计算已服役整数月数。
    /// 【边界条件】：使用 `Calendar(identifier: .gregorian)` 保证跨地区一致性。
    /// 【副作用说明】：无副作用。
    static func monthsBetween(start: Date, end: Date) -> Int {
        guard end > start else { return 0 }
        let calendar = Calendar(identifier: .gregorian)
        let components = calendar.dateComponents([.month], from: start, to: end)
        return max(0, components.month ?? 0)
    }
}

/// 【职责说明】：定率递减折旧策略实现（按月度固定几何衰减率从原值平稳递减至目标残值底线，贴合真实耐用品二手市场行情）。
/// 【设计模式】：策略模式 (Strategy) 的具体实现。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public struct FixedRateDecliningDepreciationStrategy: IDepreciationStrategy {
    /// 策略类型标识。
    public let methodKind: DepreciationMethodKind = .decliningBalance
    /// 默认最低残值保护比例（默认 5%）。
    public let salvageRatio: Double

    /// 【业务意图】：构造定率递减折旧策略实例。
    /// 【边界条件】：`salvageRatio` 钳位在 `0.0...0.5`。
    /// 【副作用说明】：无副作用。
    public init(salvageRatio: Double = 0.05) {
        self.salvageRatio = min(max(0.0, salvageRatio), 0.5)
    }

    /// 【业务意图】：按固定月度递减率估算任意基准日的资产残值。
    /// 【边界条件】：`expectedLifespanMonths <= 0` 或未到购入日期时返回原价。
    /// 【副作用说明】：纯数学计算，无外部副作用。
    public func estimateResidualValue(
        purchasePrice: MonetaryAmount?,
        purchaseDate: Date?,
        expectedLifespanMonths: Int,
        asOf valuationDate: Date
    ) -> MonetaryAmount? {
        estimateResidualValue(
            purchasePrice: purchasePrice,
            purchaseDate: purchaseDate,
            expectedLifespanMonths: expectedLifespanMonths,
            salvageRatioOverride: nil,
            asOf: valuationDate
        )
    }

    /// 【业务意图】：结合自定义残值底线，按几何定率公式 `V(t) = V0 * (1 - r)^t` 计算平滑递减残值。
    /// 【边界条件】：
    /// - 当 `effectiveSalvage > 0` 时，月递减率 `r = 1 - pow(effectiveSalvage, 1 / N)`，确保第 N 月精确收敛至净残值；
    /// - 当 `effectiveSalvage == 0` 时，采用 `min(0.95, 1.5 / N)` 作为定率因子并在底线 0 处钳位。
    /// 【副作用说明】：纯数学运算，无外部副作用。
    public func estimateResidualValue(
        purchasePrice: MonetaryAmount?,
        purchaseDate: Date?,
        expectedLifespanMonths: Int,
        salvageRatioOverride: Double?,
        asOf valuationDate: Date
    ) -> MonetaryAmount? {
        guard let purchasePrice else { return nil }
        guard let purchaseDate, expectedLifespanMonths > 0 else {
            return purchasePrice
        }

        let elapsedMonths = StraightLineDepreciationStrategy.monthsBetween(start: purchaseDate, end: valuationDate)
        guard elapsedMonths > 0 else { return purchasePrice }

        let effectiveSalvage = min(max(0.0, salvageRatioOverride ?? salvageRatio), 0.5)
        let totalMinor = Double(purchasePrice.minorUnits)
        let floorMinor = totalMinor * effectiveSalvage

        let retentionFactor: Double
        if effectiveSalvage > 0.0001 {
            retentionFactor = pow(effectiveSalvage, 1.0 / Double(expectedLifespanMonths))
        } else {
            let monthlyRate = min(0.95, 1.5 / Double(expectedLifespanMonths))
            retentionFactor = 1.0 - monthlyRate
        }

        let decayedMinor = totalMinor * pow(retentionFactor, Double(elapsedMonths))
        let finalMinor = max(floorMinor, decayedMinor)

        return MonetaryAmount(
            minorUnits: Int64(finalMinor.rounded()),
            currencyCode: purchasePrice.currencyCode
        )
    }
}

/// 【职责说明】：双倍余额递减加速折旧策略实现（适用于高迭代消费电子与家用车辆）。
/// 【设计模式】：策略模式 (Strategy) 的具体实现。
/// 【设计原则】：遵循单一职责原则(SRP)与里氏替换原则(LSP)。
public struct DoubleDecliningDepreciationStrategy: IDepreciationStrategy {
    /// 策略类型标识。
    public let methodKind: DepreciationMethodKind = .doubleDeclining
    /// 最低残值保护比例（默认 5%）。
    public let salvageFloorRatio: Double

    /// 【业务意图】：构造双倍余额递减折旧策略。
    /// 【边界条件】：`salvageFloorRatio` 钳位在 `0.0...0.5`。
    /// 【副作用说明】：无副作用。
    public init(salvageFloorRatio: Double = 0.05) {
        self.salvageFloorRatio = min(max(0.0, salvageFloorRatio), 0.5)
    }

    /// 【业务意图】：按月复利递减公式估算前高后低的加速折旧残值。
    /// 【边界条件】：使用 `2.0 / Double(expectedLifespanMonths)` 作为月折旧率并限制上限不超过 `0.95`，避免除零与负值。
    /// 【副作用说明】：纯计算函数，无外部副作用。
    public func estimateResidualValue(
        purchasePrice: MonetaryAmount?,
        purchaseDate: Date?,
        expectedLifespanMonths: Int,
        asOf valuationDate: Date
    ) -> MonetaryAmount? {
        estimateResidualValue(
            purchasePrice: purchasePrice,
            purchaseDate: purchaseDate,
            expectedLifespanMonths: expectedLifespanMonths,
            salvageRatioOverride: nil,
            asOf: valuationDate
        )
    }

    /// 【业务意图】：支持自定义残值保护比例的双倍余额递减加速折旧计算。
    /// 【边界条件】：残值底线钳位在 `0.0...0.5`。
    /// 【副作用说明】：纯计算函数，无外部副作用。
    public func estimateResidualValue(
        purchasePrice: MonetaryAmount?,
        purchaseDate: Date?,
        expectedLifespanMonths: Int,
        salvageRatioOverride: Double?,
        asOf valuationDate: Date
    ) -> MonetaryAmount? {
        guard let purchasePrice else { return nil }
        guard let purchaseDate, expectedLifespanMonths > 0 else {
            return purchasePrice
        }

        let elapsedMonths = StraightLineDepreciationStrategy.monthsBetween(start: purchaseDate, end: valuationDate)
        guard elapsedMonths > 0 else { return purchasePrice }

        let effectiveFloor = min(max(0.0, salvageRatioOverride ?? salvageFloorRatio), 0.5)
        let monthlyRate = min(0.95, 2.0 / Double(expectedLifespanMonths))
        let totalMinor = Double(purchasePrice.minorUnits)
        let floorMinor = totalMinor * effectiveFloor
        let decayedMinor = totalMinor * pow(1.0 - monthlyRate, Double(elapsedMonths))
        let finalMinor = max(floorMinor, decayedMinor)

        return MonetaryAmount(
            minorUnits: Int64(finalMinor.rounded()),
            currencyCode: purchasePrice.currencyCode
        )
    }
}

/// 【职责说明】：零折旧保值策略实现，直接返回购入原值。
/// 【设计模式】：策略模式 (Strategy) 的空折旧变体。
/// 【设计原则】：遵循里氏替换原则(LSP)。
public struct NoDepreciationStrategy: IDepreciationStrategy {
    /// 策略类型标识。
    public let methodKind: DepreciationMethodKind = .none

    /// 【业务意图】：构造零折旧策略实例。
    /// 【边界条件】：无前置条件。
    /// 【副作用说明】：无副作用。
    public init() {}

    /// 【业务意图】：原样保留购入金额作为当前估值。
    /// 【边界条件】：若购入价为空则返回 `nil`。
    /// 【副作用说明】：无副作用。
    public func estimateResidualValue(
        purchasePrice: MonetaryAmount?,
        purchaseDate: Date?,
        expectedLifespanMonths: Int,
        asOf valuationDate: Date
    ) -> MonetaryAmount? {
        purchasePrice
    }

    /// 【业务意图】：覆盖残值参数接口并保持原值返回。
    /// 【边界条件】：若购入价为空则返回 `nil`。
    /// 【副作用说明】：无副作用。
    public func estimateResidualValue(
        purchasePrice: MonetaryAmount?,
        purchaseDate: Date?,
        expectedLifespanMonths: Int,
        salvageRatioOverride: Double?,
        asOf valuationDate: Date
    ) -> MonetaryAmount? {
        purchasePrice
    }
}
