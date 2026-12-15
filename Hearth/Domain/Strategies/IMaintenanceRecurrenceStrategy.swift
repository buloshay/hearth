import Foundation

/// 【职责说明】：维保任务周期日期推算策略抽象接口，支持固定日历步长与锚定日月末钳位推算。
/// 【设计模式】：策略模式 (Strategy)。
/// 【设计原则】：遵循开闭原则(OCP)与依赖倒置原则(DIP)。
public protocol IMaintenanceRecurrenceStrategy: Sendable {
    /// 【业务意图】：根据基准完成日期与循环规则推算下一次维保截止日期。
    /// 【边界条件】：始终使用公历（Gregorian）计算自然日历增量，失败时安全回退基准日期。
    /// 【副作用说明】：纯计算方法，无状态副作用。
    func nextDueDate(from referenceDate: Date, rule: MaintenanceRecurrenceRule) -> Date

    /// 【业务意图】：带可选月末锚定日的周期日期推算，确保 1 月 31 日按月顺延到 2 月 28/29 日后，在 3 月能恢复 31 日。
    /// 【边界条件】：`anchorDayOfMonth` 为 `nil` 时退化为基准日期当月天数。
    /// 【副作用说明】：纯计算方法，无副作用。
    func nextDueDate(
        from referenceDate: Date,
        rule: MaintenanceRecurrenceRule,
        anchorDayOfMonth: Int?
    ) -> Date
}

public extension IMaintenanceRecurrenceStrategy {
    /// 【业务意图】：默认委托给无锚定日重载，兼容只实现基础方法的自定义策略。
    /// 【边界条件】：忽略 `anchorDayOfMonth`。
    /// 【副作用说明】：无副作用。
    func nextDueDate(
        from referenceDate: Date,
        rule: MaintenanceRecurrenceRule,
        anchorDayOfMonth: Int?
    ) -> Date {
        nextDueDate(from: referenceDate, rule: rule)
    }
}

/// 【职责说明】：基于公历固定日历步长（天/周/月/季度/年）与锚定日边界保护的维保周期推算策略。
/// 【设计模式】：策略模式 (Strategy) 的具体实现。
/// 【设计原则】：遵循单一职责原则(SRP)与里氏替换原则(LSP)。
public struct FixedIntervalRecurrenceStrategy: IMaintenanceRecurrenceStrategy {
    private let calendar: Calendar

    /// 【业务意图】：初始化固定周期推算策略，默认使用公历避免区域日历差异。
    /// 【边界条件】：传入 `Calendar` 需满足 `Sendable`。
    /// 【副作用说明】：无副作用。
    public init(calendar: Calendar = Calendar(identifier: .gregorian)) {
        self.calendar = calendar
    }

    /// 【业务意图】：依据 `MaintenanceRecurrenceRule` 的单位与步长向后推进日期。
    /// 【边界条件】：跨月、跨年、平闰年 2 月 29 日按目标月份最大天数安全钳位，保留参考时刻的时分秒。
    /// 【副作用说明】：纯函数，无副作用。
    public func nextDueDate(from referenceDate: Date, rule: MaintenanceRecurrenceRule) -> Date {
        nextDueDate(from: referenceDate, rule: rule, anchorDayOfMonth: nil)
    }

    /// 【业务意图】：依据 `MaintenanceRecurrenceRule` 与可选锚定日向后精确推算下次维保截止日期。
    /// 【边界条件】：
    /// - `.days` / `.weeks` 按精确自然日（`interval` / `interval * 7` 天）递增；
    /// - `.months` / `.quarters`（`interval * 3` 月） / `.years`（`interval * 12` 月）按公历年月增量后钳位到目标月份实际最大天数（28/29/30/31）。
    /// 【副作用说明】：纯函数，无副作用。
    public func nextDueDate(
        from referenceDate: Date,
        rule: MaintenanceRecurrenceRule,
        anchorDayOfMonth: Int?
    ) -> Date {
        let step = max(1, rule.interval)
        switch rule.unit {
        case .days:
            return calendar.date(byAdding: .day, value: step, to: referenceDate) ?? referenceDate
        case .weeks:
            return calendar.date(byAdding: .day, value: step * 7, to: referenceDate) ?? referenceDate
        case .months:
            return addCalendarMonths(step, to: referenceDate, anchorDayOfMonth: anchorDayOfMonth)
        case .quarters:
            return addCalendarMonths(step * 3, to: referenceDate, anchorDayOfMonth: anchorDayOfMonth)
        case .years:
            return addCalendarMonths(step * 12, to: referenceDate, anchorDayOfMonth: anchorDayOfMonth)
        }
    }

    /// 精确公历月份增量，妥善处理跨年、大小月末及 2 月 29 日闰年边界。
    private func addCalendarMonths(
        _ monthsToAdd: Int,
        to referenceDate: Date,
        anchorDayOfMonth: Int?
    ) -> Date {
        let source = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second, .nanosecond],
            from: referenceDate
        )
        guard let sourceYear = source.year,
              let sourceMonth = source.month,
              let sourceDay = source.day else {
            return calendar.date(byAdding: .month, value: monthsToAdd, to: referenceDate) ?? referenceDate
        }

        let zeroBasedTotalMonths = (sourceYear * 12 + (sourceMonth - 1)) + monthsToAdd
        let targetYear = zeroBasedTotalMonths >= 0
            ? zeroBasedTotalMonths / 12
            : (zeroBasedTotalMonths - 11) / 12
        let targetMonth = ((zeroBasedTotalMonths % 12) + 12) % 12 + 1

        var firstOfTargetMonthComps = DateComponents()
        firstOfTargetMonthComps.calendar = calendar
        firstOfTargetMonthComps.timeZone = calendar.timeZone
        firstOfTargetMonthComps.year = targetYear
        firstOfTargetMonthComps.month = targetMonth
        firstOfTargetMonthComps.day = 1

        guard let firstOfTargetMonth = calendar.date(from: firstOfTargetMonthComps),
              let dayRange = calendar.range(of: .day, in: .month, for: firstOfTargetMonth) else {
            return calendar.date(byAdding: .month, value: monthsToAdd, to: referenceDate) ?? referenceDate
        }

        let preferredDay = anchorDayOfMonth.map { min(max(1, $0), 31) } ?? sourceDay
        let clampedDay = min(preferredDay, dayRange.count)

        var targetComps = DateComponents()
        targetComps.calendar = calendar
        targetComps.timeZone = calendar.timeZone
        targetComps.year = targetYear
        targetComps.month = targetMonth
        targetComps.day = clampedDay
        targetComps.hour = source.hour
        targetComps.minute = source.minute
        targetComps.second = source.second
        targetComps.nanosecond = source.nanosecond

        return calendar.date(from: targetComps) ?? referenceDate
    }
}
