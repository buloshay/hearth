import Foundation

/// 【职责说明】：币种汇率表条目值对象，记录源币种相对基准币种（CNY）的折算参考汇率与中文标签。
/// 【设计模式】：值对象模式 (Value Object DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct CurrencyRateTableEntry: Identifiable, Hashable, Codable, Sendable {
    /// 币种代码（大写 ISO 4217）。
    public var id: String { currencyCode }
    /// ISO 4217 币种代码（如 `"CNY"`、`"USD"`）。
    public let currencyCode: String
    /// 中文展示名称（如 `"人民币"`、`"美元"`）。
    public let displayName: String
    /// 相对人民币（CNY）的参考折算汇率（1 单位外币 = N 元人民币）。
    public let rateToCNY: Double

    /// 【业务意图】：构造币种汇率表条目。
    /// 【边界条件】：`rateToCNY` 钳位为正数；币种代码统一规范为大写。
    /// 【副作用说明】：无副作用。
    public init(currencyCode: String, displayName: String, rateToCNY: Double) {
        self.currencyCode = currencyCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.displayName = displayName
        self.rateToCNY = max(0.0001, rateToCNY)
    }
}

/// 【职责说明】：多币种估值折算策略抽象接口，负责将不同购入币种金额精确折算为统一家庭基准结算币种。
/// 【设计模式】：策略模式 (Strategy)。
/// 【设计原则】：遵循开闭原则(OCP)与依赖倒置原则(DIP)，新增汇率来源或动态汇率提供器无需修改估值引擎。
public protocol ICurrencyNormalizationStrategy: Sendable {
    /// 【业务意图】：返回当前策略内置或支持的常用基准结算币种列表。
    /// 【边界条件】：至少包含 `"CNY"`。
    /// 【副作用说明】：纯只读查询。
    var supportedEntries: [CurrencyRateTableEntry] { get }

    /// 【业务意图】：查询从源币种折算到目标币种的参考汇率及是否命中已知币种字典。
    /// 【边界条件】：同币种恒定返回 `(1.0, true)`；未知币种安全回退 `(1.0, false)`。
    /// 【副作用说明】：纯计算函数，无网络副作用。
    func rate(from sourceCurrency: String, to targetCurrency: String) -> (rate: Double, isRecognized: Bool)

    /// 【业务意图】：将指定货币金额按整数“分”精度折算为目标结算币种，并返回实际采用汇率与识别状态。
    /// 【边界条件】：同币种直接返回原分值，杜绝浮点往返舍入偏差；负值/零值保持原符号与零值。
    /// 【副作用说明】：纯数学计算，无外部副作用。
    func convert(
        _ amount: MonetaryAmount,
        to targetCurrency: String
    ) -> (converted: MonetaryAmount, appliedRate: Double, isRecognized: Bool)
}

/// 【职责说明】：内置静态本地参考汇率折算策略，支持 10 种常见家庭购置币种全离线零网络交叉折算。
/// 【设计模式】：策略模式 (Strategy) 的具体实现。
/// 【设计原则】：遵循单一职责原则(SRP)与里氏替换原则(LSP)。
public struct StaticCurrencyNormalizationStrategy: ICurrencyNormalizationStrategy {
    /// 内置 10 种主流消费币种相对 CNY 的离线参考汇率表。
    public static let defaultEntries: [CurrencyRateTableEntry] = [
        CurrencyRateTableEntry(currencyCode: "CNY", displayName: "人民币", rateToCNY: 1.0),
        CurrencyRateTableEntry(currencyCode: "USD", displayName: "美元", rateToCNY: 7.25),
        CurrencyRateTableEntry(currencyCode: "EUR", displayName: "欧元", rateToCNY: 7.85),
        CurrencyRateTableEntry(currencyCode: "GBP", displayName: "英镑", rateToCNY: 9.15),
        CurrencyRateTableEntry(currencyCode: "HKD", displayName: "港币", rateToCNY: 0.93),
        CurrencyRateTableEntry(currencyCode: "JPY", displayName: "日元", rateToCNY: 0.048),
        CurrencyRateTableEntry(currencyCode: "AUD", displayName: "澳元", rateToCNY: 4.75),
        CurrencyRateTableEntry(currencyCode: "CAD", displayName: "加元", rateToCNY: 5.25),
        CurrencyRateTableEntry(currencyCode: "SGD", displayName: "新加坡元", rateToCNY: 5.40),
        CurrencyRateTableEntry(currencyCode: "TWD", displayName: "新台币", rateToCNY: 0.225)
    ]

    public let supportedEntries: [CurrencyRateTableEntry]
    private let rateTable: [String: Double]

    /// 【业务意图】：构造本地多币种折算策略，允许测试或扩展方注入自定义汇率表。
    /// 【边界条件】：自动以大写规范化币种键，重复键保留后者。
    /// 【副作用说明】：无副作用。
    public init(entries: [CurrencyRateTableEntry] = StaticCurrencyNormalizationStrategy.defaultEntries) {
        self.supportedEntries = entries
        var map: [String: Double] = [:]
        for entry in entries {
            map[entry.currencyCode] = entry.rateToCNY
        }
        self.rateTable = map
    }

    /// 【业务意图】：计算任意两种货币之间的交叉参考汇率。
    /// 【边界条件】：任一币种不在汇率表中且二者不同，回退 `(1.0, false)` 并由上层报告披露未识别币种。
    /// 【副作用说明】：纯只读查询。
    public func rate(from sourceCurrency: String, to targetCurrency: String) -> (rate: Double, isRecognized: Bool) {
        let src = sourceCurrency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let dst = targetCurrency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !src.isEmpty, !dst.isEmpty else {
            return (1.0, false)
        }
        if src == dst {
            return (1.0, rateTable[src] != nil)
        }
        guard let srcToCNY = rateTable[src], let dstToCNY = rateTable[dst], dstToCNY > 0 else {
            return (1.0, false)
        }
        return (srcToCNY / dstToCNY, true)
    }

    /// 【业务意图】：将源币种金额精确换算到目标币种“分”整数。
    /// 【边界条件】：同币种直接保留 `amount.minorUnits`；零元直接返回零元。
    /// 【副作用说明】：纯数学计算，无副作用。
    public func convert(
        _ amount: MonetaryAmount,
        to targetCurrency: String
    ) -> (converted: MonetaryAmount, appliedRate: Double, isRecognized: Bool) {
        let src = amount.currencyCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let dst = targetCurrency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let resolvedDst = dst.isEmpty ? "CNY" : dst

        if src == resolvedDst {
            let recognized = rateTable[src] != nil
            return (MonetaryAmount(minorUnits: amount.minorUnits, currencyCode: resolvedDst), 1.0, recognized)
        }

        let (appliedRate, isRecognized) = rate(from: src, to: resolvedDst)
        if amount.minorUnits == 0 {
            return (MonetaryAmount(minorUnits: 0, currencyCode: resolvedDst), appliedRate, isRecognized)
        }
        let convertedMinor = Int64((Double(amount.minorUnits) * appliedRate).rounded())
        return (MonetaryAmount(minorUnits: convertedMinor, currencyCode: resolvedDst), appliedRate, isRecognized)
    }
}

/// 【职责说明】：资产当前重置成本（Replacement Cost）估算策略抽象接口，用于测算重新购置同类新品的当前预算。
/// 【设计模式】：策略模式 (Strategy)。
/// 【设计原则】：遵循开闭原则(OCP)与依赖倒置原则(DIP)。
public protocol IReplacementCostStrategy: Sendable {
    /// 【业务意图】：依据资产类别、已折算取得成本与持有年限估算基准日的重置购置成本。
    /// 【边界条件】：零价或赠品（`normalizedOriginal.minorUnits <= 0`）应返回 0 金额。
    /// 【副作用说明】：纯计算方法，无外部副作用。
    func estimateReplacementCost(
        for asset: AssetEntity,
        normalizedOriginal: MonetaryAmount,
        asOf valuationDate: Date
    ) -> MonetaryAmount
}

/// 【职责说明】：基于资产品类年度价格通胀/迭代趋势的重置成本估算策略。
/// 【设计模式】：策略模式 (Strategy) 的具体实现。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public struct CategoryInflationReplacementStrategy: IReplacementCostStrategy {
    private let annualAdjustmentRates: [AssetCategory: Double]
    private let factorBounds: ClosedRange<Double>

    /// 默认品类年化重置价格调整系数：数码负通胀（算力迭代降价），家电家居与系统温和正通胀。
    public static let defaultAnnualRates: [AssetCategory: Double] = [
        .appliance: 0.02,
        .homeSystem: 0.03,
        .electronics: -0.05,
        .furniture: 0.025,
        .vehicle: 0.0,
        .botanical: 0.01,
        .tool: 0.02,
        .other: 0.02
    ]

    /// 【业务意图】：注入品类年化重置调整率映射与系数钳位范围构造重置成本策略。
    /// 【边界条件】：默认重置因子钳位在 `0.70...1.80`，防止极端长年限失真。
    /// 【副作用说明】：无副作用。
    public init(
        annualAdjustmentRates: [AssetCategory: Double] = CategoryInflationReplacementStrategy.defaultAnnualRates,
        factorBounds: ClosedRange<Double> = 0.70...1.80
    ) {
        self.annualAdjustmentRates = annualAdjustmentRates
        self.factorBounds = factorBounds
    }

    /// 【业务意图】：计算资产在指定估值基准日的重购替代成本。
    /// 【边界条件】：无购入价、零价赠品返回零元；无购入日或购入日未到基准日则重置因子为 `1.0`。
    /// 【副作用说明】：纯数学运算，无外部副作用。
    public func estimateReplacementCost(
        for asset: AssetEntity,
        normalizedOriginal: MonetaryAmount,
        asOf valuationDate: Date
    ) -> MonetaryAmount {
        guard normalizedOriginal.minorUnits > 0 else {
            return MonetaryAmount(minorUnits: 0, currencyCode: normalizedOriginal.currencyCode)
        }
        guard let purchaseDate = asset.purchaseDate, valuationDate > purchaseDate else {
            return normalizedOriginal
        }
        let elapsedMonths = StraightLineDepreciationStrategy.monthsBetween(start: purchaseDate, end: valuationDate)
        guard elapsedMonths > 0 else {
            return normalizedOriginal
        }
        let annualRate = annualAdjustmentRates[asset.category] ?? 0.02
        let elapsedYears = Double(elapsedMonths) / 12.0
        let rawFactor = pow(1.0 + annualRate, elapsedYears)
        let clampedFactor = min(max(rawFactor, factorBounds.lowerBound), factorBounds.upperBound)
        let replacementMinor = Int64((Double(normalizedOriginal.minorUnits) * clampedFactor).rounded())
        return MonetaryAmount(
            minorUnits: max(0, replacementMinor),
            currencyCode: normalizedOriginal.currencyCode
        )
    }
}

/// 【职责说明】：家庭财产保险投保估值档位枚举，支持用户与保险顾问在基础现值、推荐重置与充裕保障三档间切换。
/// 【设计模式】：策略选择键枚举 (Strategy Key Enum)。
/// 【设计原则】：遵循开闭原则(OCP)与单一职责原则(SRP)。
public enum InsuranceCoverageTier: String, CaseIterable, Codable, Sendable, Identifiable {
    /// 基础现值档：严格按当前折旧残值 100% 投保。
    case residualBaseline
    /// 推荐重置档：结合重置成本与品类承保特性核算（默认推荐）。
    case recommendedReplacement
    /// 充裕保障档：在推荐重置额基础上增加 10% 物价与理赔缓冲余量。
    case enhancedBuffer

    /// 唯一标识。
    public var id: String { rawValue }

    /// 【业务意图】：返回中文保险档位名称。
    /// 【边界条件】：覆盖全部分支。
    /// 【副作用说明】：无副作用。
    public var displayName: String {
        switch self {
        case .residualBaseline: return "基础现值档"
        case .recommendedReplacement: return "推荐重置档"
        case .enhancedBuffer: return "充裕保障档"
        }
    }

    /// 【业务意图】：返回工程图号短码。
    /// 【边界条件】：全大写 ASCII 短码。
    /// 【副作用说明】：无副作用。
    public var shortCode: String {
        switch self {
        case .residualBaseline: return "RES-100"
        case .recommendedReplacement: return "REC-STD"
        case .enhancedBuffer: return "ENH-110"
        }
    }

    /// 【业务意图】：返回档位对应的投保口径说明摘要。
    /// 【边界条件】：覆盖全部分支。
    /// 【副作用说明】：无副作用。
    public var summaryNote: String {
        switch self {
        case .residualBaseline:
            return "按当前折旧残值足额覆盖现值"
        case .recommendedReplacement:
            return "按重置新购成本与品类风险系数核定（推荐投保）"
        case .enhancedBuffer:
            return "在推荐重置额上附加 10% 通胀与理赔缓冲余量"
        }
    }
}

/// 【职责说明】：单件资产建议投保金额测算策略抽象接口，负责综合残值、重置成本与投保档位输出建议保额。
/// 【设计模式】：策略模式 (Strategy)。
/// 【设计原则】：遵循开闭原则(OCP)与依赖倒置原则(DIP)。
public protocol IInsuranceValuationStrategy: Sendable {
    /// 【业务意图】：计算单件资产在给定投保档位下的建议保额。
    /// 【边界条件】：零价或无原价资产统一返回 0。
    /// 【副作用说明】：纯数学计算，无外部副作用。
    func recommendInsuredValue(
        for asset: AssetEntity,
        residual: MonetaryAmount,
        replacement: MonetaryAmount,
        tier: InsuranceCoverageTier
    ) -> MonetaryAmount
}

/// 【职责说明】：标准家庭财产险建议投保额核算策略。
/// 【设计模式】：策略模式 (Strategy) 的具体实现。
/// 【设计原则】：遵循单一职责原则(SRP)与里氏替换原则(LSP)。
public struct StandardInsuranceValuationStrategy: IInsuranceValuationStrategy {
    /// 充裕保障档缓冲乘数（110%）。
    public let enhancedBufferMultiplier: Double

    /// 【业务意图】：构造标准家财险估值策略。
    /// 【边界条件】：缓冲乘数默认 `1.10`，钳位在 `1.0...1.5`。
    /// 【副作用说明】：无副作用。
    public init(enhancedBufferMultiplier: Double = 1.10) {
        self.enhancedBufferMultiplier = min(max(1.0, enhancedBufferMultiplier), 1.5)
    }

    /// 【业务意图】：依据资产类别特性与所选投保档位输出单件建议保额。
    /// 【边界条件】：
    /// - 零价/未录入购入价返回 0；
    /// - 车辆类资产家财险通常仅作残值参考，因此 `.recommendedReplacement` 亦按残值核算；
    /// - 数码电子迭代快，取 `max(residual, 0.85 * replacement)`；大家电/水暖/家具按 100% 重置成本。
    /// 【副作用说明】：纯计算函数，无外部副作用。
    public func recommendInsuredValue(
        for asset: AssetEntity,
        residual: MonetaryAmount,
        replacement: MonetaryAmount,
        tier: InsuranceCoverageTier
    ) -> MonetaryAmount {
        let currency = replacement.currencyCode
        guard asset.purchasePrice != nil,
              (asset.purchasePrice?.minorUnits ?? 0) > 0,
              (residual.minorUnits > 0 || replacement.minorUnits > 0) else {
            return MonetaryAmount(minorUnits: 0, currencyCode: currency)
        }

        let baseRecommendedMinor: Int64
        switch asset.category {
        case .appliance, .homeSystem, .furniture:
            baseRecommendedMinor = max(residual.minorUnits, replacement.minorUnits)
        case .electronics:
            let weighted = Int64((Double(replacement.minorUnits) * 0.85).rounded())
            baseRecommendedMinor = max(residual.minorUnits, weighted)
        case .vehicle:
            baseRecommendedMinor = residual.minorUnits
        case .botanical, .tool, .other:
            let weighted = Int64((Double(replacement.minorUnits) * 0.90).rounded())
            baseRecommendedMinor = max(residual.minorUnits, weighted)
        }

        switch tier {
        case .residualBaseline:
            return MonetaryAmount(minorUnits: max(0, residual.minorUnits), currencyCode: currency)
        case .recommendedReplacement:
            return MonetaryAmount(minorUnits: max(0, baseRecommendedMinor), currencyCode: currency)
        case .enhancedBuffer:
            let buffered = Int64((Double(baseRecommendedMinor) * enhancedBufferMultiplier).rounded())
            return MonetaryAmount(minorUnits: max(0, buffered), currencyCode: currency)
        }
    }
}
