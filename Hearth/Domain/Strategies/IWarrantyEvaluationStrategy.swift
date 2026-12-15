import Foundation

/// 【职责说明】：公历保修期截止日精确计算器，严格处理闰日（2月29日）、大小月末锚定、跨年与跨时区自然日对齐。
/// 【设计模式】：无状态领域计算工具 (Stateless Calculator)。
/// 【设计原则】：遵循单一职责原则(SRP)与纯函数无副作用原则。
public enum WarrantyExpirationCalculator {
    /// 【业务意图】：依据起保锚点日期、保障总月数与指定公历时区，精确推算保修截止日期。
    /// 【边界条件】：
    /// - `totalMonths <= 0` 时直接返回 `anchorDate`；
    /// - 闰日 `2024-02-29 + 12M` 钳位至 `2025-02-28`，`+ 48M` 精确落回 `2028-02-29`；
    /// - 月末 `01-31 + 1M` 钳位至 `02-28`（闰年为 `02-29`），`03-31 + 1M -> 04-30`；
    /// - 跨年（如 `2025-11-30 + 3M -> 2026-02-28`）严格在指定 `calendar.timeZone` 下保持时分秒一致。
    /// 【副作用说明】：纯日历推算，无外部副作用。
    public static func calculateExpirationDate(
        from anchorDate: Date,
        totalMonths: Int,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> Date {
        guard totalMonths > 0 else { return anchorDate }
        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: anchorDate)
        guard let baseYear = comps.year, let baseMonth = comps.month, let baseDay = comps.day else {
            return calendar.date(byAdding: .month, value: totalMonths, to: anchorDate) ?? anchorDate
        }

        let zeroBasedMonth = (baseMonth - 1) + totalMonths
        let targetYear = baseYear + (zeroBasedMonth / 12)
        let targetMonth = (zeroBasedMonth % 12) + 1

        var firstOfTarget = DateComponents()
        firstOfTarget.calendar = calendar
        firstOfTarget.timeZone = calendar.timeZone
        firstOfTarget.year = targetYear
        firstOfTarget.month = targetMonth
        firstOfTarget.day = 1
        firstOfTarget.hour = comps.hour ?? 0
        firstOfTarget.minute = comps.minute ?? 0
        firstOfTarget.second = comps.second ?? 0

        guard let targetMonthStart = calendar.date(from: firstOfTarget),
              let dayRange = calendar.range(of: .day, in: .month, for: targetMonthStart) else {
            return calendar.date(byAdding: .month, value: totalMonths, to: anchorDate) ?? anchorDate
        }

        var targetComps = firstOfTarget
        targetComps.day = min(baseDay, dayRange.count)
        return calendar.date(from: targetComps) ?? targetMonthStart
    }

    /// 【业务意图】：在给定公历与时区下，以自然日起点（`startOfDay`）计算参考日期距离保修到期日的剩余整天数。
    /// 【边界条件】：到期当天返回 `0`；已过保返回负整数；跨时区调用取决于传入 `calendar.timeZone`。
    /// 【副作用说明】：纯计算函数，无副作用。
    public static func remainingDays(
        from referenceDate: Date,
        to expirationDate: Date,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> Int {
        let startOfRef = calendar.startOfDay(for: referenceDate)
        let startOfExp = calendar.startOfDay(for: expirationDate)
        return calendar.dateComponents([.day], from: startOfRef, to: startOfExp).day ?? 0
    }
}

/// 【职责说明】：保修评估结果值对象，汇总推算出的截止日期、法定基础截止日期、剩余天数、总保障月数、消耗进度与保障状态。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyEvaluationResult: Hashable, Sendable {
    /// 推算得到的保修最终到期日（含延保）。
    public let expirationDate: Date
    /// 距离到期日的剩余整天数（已过保时为负值）。
    public let remainingDays: Int
    /// 评估出的保修状态（五态之一）。
    public let coverageState: WarrantyCoverageState
    /// 总保障月数（基础月数 + 延保追加月数）。
    public let totalDurationMonths: Int
    /// 保修期已消耗时间比例（`0.0...1.0`）。
    public let elapsedProgress: Double
    /// 实际参与推算的起保基准日（凭证日期优先，否则购入/起保日）。
    public let effectiveStartDate: Date?
    /// 基础法定/原厂保修到期日（不含延保叠加）。
    public let statutoryExpirationDate: Date?

    /// 【业务意图】：构造保修评估输出快照（新增字段置末并带默认值以保持旧版测试与调用方兼容）。
    /// 【边界条件】：`elapsedProgress` 钳位在 `0.0...1.0`。
    /// 【副作用说明】：无副作用。
    public init(
        expirationDate: Date,
        remainingDays: Int,
        coverageState: WarrantyCoverageState,
        totalDurationMonths: Int = 0,
        elapsedProgress: Double = 0,
        effectiveStartDate: Date? = nil,
        statutoryExpirationDate: Date? = nil
    ) {
        self.expirationDate = expirationDate
        self.remainingDays = remainingDays
        self.coverageState = coverageState
        self.totalDurationMonths = max(0, totalDurationMonths)
        self.elapsedProgress = min(max(0.0, elapsedProgress), 1.0)
        self.effectiveStartDate = effectiveStartDate
        self.statutoryExpirationDate = statutoryExpirationDate
    }
}

/// 【职责说明】：保修期限与到期预警评估策略抽象接口。
/// 【设计模式】：策略模式 (Strategy)。
/// 【设计原则】：遵循开闭原则(OCP)与依赖倒置原则(DIP)。
public protocol IWarrantyEvaluationStrategy: Sendable {
    /// 【业务意图】：依据保修记录与当前评估日期，推算到期日与实时五态保障状态。
    /// 【边界条件】：支持 0 个月无保修、凭证日期覆盖起保日、延保叠加与自定义临期预警天数。
    /// 【副作用说明】：纯只读计算，无副作用。
    func evaluate(record: WarrantyRecordEntity, asOf referenceDate: Date) -> WarrantyEvaluationResult
}

/// 【职责说明】：标准公历保修期评估策略实现，严格处理 0 月无保修、30 天默认临期预警与延保状态判定。
/// 【设计模式】：策略模式 (Strategy) 的具体实现。
/// 【设计原则】：遵循单一职责原则(SRP)与里氏替换原则(LSP)。
public struct StandardWarrantyEvaluationStrategy: IWarrantyEvaluationStrategy {
    /// 触发 `expiringSoon` 的默认预警天数阈值（默认 30 天）。
    public let expiringSoonThresholdDays: Int
    private let calendar: Calendar

    /// 【业务意图】：初始化标准保修评估策略。
    /// 【边界条件】：`expiringSoonThresholdDays` 钳位为非负整数。
    /// 【副作用说明】：无副作用。
    public init(
        expiringSoonThresholdDays: Int = 30,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) {
        self.expiringSoonThresholdDays = max(0, expiringSoonThresholdDays)
        self.calendar = calendar
    }

    /// 【业务意图】：按有效起保锚点（凭证日期优先于购入日）加上总保障月数推算截止日，并输出五态保修状态。
    /// 【边界条件】：
    /// - 总保障月数 `== 0` 时直接判定为 `.noWarranty`；
    /// - 剩余天数 `< 0` 判定为 `.expired`；
    /// - 剩余天数处于 `0...threshold` 判定为 `.expiringSoon`（支持记录级自定义提前预警天数）；
    /// - 若属于 `.extendedPlan` 或已叠加延保月数（`extendedMonths > 0`），判定为 `.extended`；
    /// - 其余正常有效期内判定为 `.active`。
    /// 【副作用说明】：纯计算函数，无外部副作用。
    public func evaluate(record: WarrantyRecordEntity, asOf referenceDate: Date) -> WarrantyEvaluationResult {
        let effectiveStart = record.effectiveStartDate
        let totalMonths = record.totalDurationMonths

        if totalMonths == 0 {
            return WarrantyEvaluationResult(
                expirationDate: effectiveStart,
                remainingDays: 0,
                coverageState: .noWarranty,
                totalDurationMonths: 0,
                elapsedProgress: 1.0,
                effectiveStartDate: effectiveStart,
                statutoryExpirationDate: effectiveStart
            )
        }

        let statutoryExpiration = WarrantyExpirationCalculator.calculateExpirationDate(
            from: effectiveStart,
            totalMonths: record.durationMonths,
            calendar: calendar
        )
        let expirationDate = WarrantyExpirationCalculator.calculateExpirationDate(
            from: effectiveStart,
            totalMonths: totalMonths,
            calendar: calendar
        )

        let startOfStart = calendar.startOfDay(for: effectiveStart)
        let startOfRef = calendar.startOfDay(for: referenceDate)
        let startOfExp = calendar.startOfDay(for: expirationDate)
        let remainingDays = WarrantyExpirationCalculator.remainingDays(
            from: referenceDate,
            to: expirationDate,
            calendar: calendar
        )
        let totalSpanDays = max(1, calendar.dateComponents([.day], from: startOfStart, to: startOfExp).day ?? 1)
        let elapsedDays = max(0, calendar.dateComponents([.day], from: startOfStart, to: startOfRef).day ?? 0)
        let progress = min(max(0.0, Double(elapsedDays) / Double(totalSpanDays)), 1.0)

        let threshold = record.reminderLeadDays > 0 ? record.reminderLeadDays : expiringSoonThresholdDays

        let state: WarrantyCoverageState
        if remainingDays < 0 {
            state = .expired
        } else if remainingDays <= threshold {
            state = .expiringSoon
        } else if record.coverageType == .extendedPlan || record.extendedMonths > 0 {
            state = .extended
        } else {
            state = .active
        }

        return WarrantyEvaluationResult(
            expirationDate: expirationDate,
            remainingDays: remainingDays,
            coverageState: state,
            totalDurationMonths: totalMonths,
            elapsedProgress: progress,
            effectiveStartDate: effectiveStart,
            statutoryExpirationDate: statutoryExpiration
        )
    }
}
