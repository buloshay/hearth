import Foundation

/// 【职责说明】：本地提醒触发时刻投影值对象，区分提前预警提醒与到期当天提醒。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenanceReminderTriggerDates: Equatable, Sendable {
    /// 提前 `reminderLeadDays` 天的预警通知触发时刻（当 `reminderLeadDays == 0` 或已过时可能为 `nil`）。
    public let leadFireDate: Date?
    /// 到期日当天提醒触发时刻（当已过期且非当日则可能为 `nil`）。
    public let dueFireDate: Date?

    /// 【业务意图】：构造提醒触发时刻组合。
    /// 【边界条件】：二者均允许为 `nil`。
    /// 【副作用说明】：无副作用。
    public init(leadFireDate: Date?, dueFireDate: Date?) {
        self.leadFireDate = leadFireDate
        self.dueFireDate = dueFireDate
    }
}

/// 【职责说明】：维保任务排期推算、状态机流转评估与提醒时间计算纯领域引擎。
/// 【设计模式】：领域服务 (Domain Service) + 状态机流转协调器 + 策略模式消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，全纯函数可测，零 UI/持久化依赖。
public struct MaintenanceScheduleEngine: Sendable {
    private let recurrenceStrategy: any IMaintenanceRecurrenceStrategy
    private let calendar: Calendar

    /// 【业务意图】：注入周期推算策略与公历构造调度引擎。
    /// 【边界条件】：默认采用 `FixedIntervalRecurrenceStrategy` 与 `.gregorian` 公历。
    /// 【副作用说明】：无副作用。
    public init(
        recurrenceStrategy: any IMaintenanceRecurrenceStrategy = FixedIntervalRecurrenceStrategy(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) {
        self.recurrenceStrategy = recurrenceStrategy
        self.calendar = calendar
    }

    /// 【业务意图】：计算参考时间点距离任务下次截止日的天数差（按自然日 `startOfDay` 比较）。
    /// 【边界条件】：`nextDueDate == nil` 返回 `nil`；负数代表已逾期天数，0 代表今日到期。
    /// 【副作用说明】：纯计算函数，无副作用。
    public func daysUntilDue(for task: MaintenanceTaskEntity, asOf now: Date) -> Int? {
        guard let dueDate = task.nextDueDate else { return nil }
        let startToday = calendar.startOfDay(for: now)
        let startDue = calendar.startOfDay(for: dueDate)
        return calendar.dateComponents([.day], from: startToday, to: startDue).day
    }

    /// 【业务意图】：依据截止日、提前提醒天数与当前时间，推导任务在给定时刻应处于的目标状态。
    /// 【边界条件】：已暂停(`.paused`)的任务维持 `.paused` 不自动唤醒；缺少截止日默认 `.scheduled`。
    /// 【副作用说明】：纯计算函数，无副作用。
    public func evaluateState(for task: MaintenanceTaskEntity, asOf now: Date) -> MaintenanceTaskState {
        if task.state == .paused {
            return .paused
        }
        guard let remainingDays = daysUntilDue(for: task, asOf: now) else {
            return .scheduled
        }
        if remainingDays < 0 {
            return .overdue
        }
        if remainingDays <= max(0, task.reminderLeadDays) {
            return .dueSoon
        }
        return .scheduled
    }

    /// 【业务意图】：通过 `MaintenanceTaskState` 有限状态机执行受控状态跃迁，确保所有状态变化经过 `canTransition` 校验。
    /// 【边界条件】：若原状态为 `.paused` 且目标为 `.overdue` 或 `.dueSoon`，经由 `.scheduled` 完成合规两步流转。
    /// 【副作用说明】：若违反状态机规则则抛出 `HearthError.invalidStateTransition`。
    public func applyValidatedTransition(
        from currentState: MaintenanceTaskState,
        to targetState: MaintenanceTaskState
    ) throws -> MaintenanceTaskState {
        if currentState == targetState {
            return currentState
        }
        if currentState == .paused && (targetState == .overdue || targetState == .dueSoon) {
            let resumed = try currentState.transition(to: .scheduled)
            return try resumed.transition(to: targetState)
        }
        return try currentState.transition(to: targetState)
    }

    /// 【业务意图】：根据当前状态与目标评估态返回同步后的新任务快照（自动校正状态机合法性）。
    /// 【边界条件】：状态无变化时直接返回原任务；若变化则刷新 `state` 并记录 `updatedAt = now`。
    /// 【副作用说明】：纯值变换，无持久化副作用。
    public func synchronizedTask(_ task: MaintenanceTaskEntity, asOf now: Date) throws -> MaintenanceTaskEntity {
        let desiredState = evaluateState(for: task, asOf: now)
        guard desiredState != task.state else {
            return task
        }
        var updated = task
        updated.state = try applyValidatedTransition(from: task.state, to: desiredState)
        updated.updatedAt = now
        return updated
    }

    /// 【业务意图】：计算完成打卡后的下一轮截止日期及新状态（严格经过 `.completed` 状态流转后再进入下一周期）。
    /// 【边界条件】：以 `completedAt` 为基准推算下轮计划日期，并保留任务的 `anchorDayOfMonth` 或自动提取。
    /// 【副作用说明】：纯值变换，无副作用。
    public func computeNextCycleAfterCompletion(
        task: MaintenanceTaskEntity,
        completedAt: Date,
        evaluatedAsOf now: Date
    ) throws -> MaintenanceTaskEntity {
        let completedState = try applyValidatedTransition(from: task.state, to: .completed)
        let effectiveAnchor = task.anchorDayOfMonth ?? task.nextDueDate.flatMap {
            calendar.component(.day, from: $0)
        }
        let nextDue = recurrenceStrategy.nextDueDate(
            from: completedAt,
            rule: task.recurrenceRule,
            anchorDayOfMonth: effectiveAnchor
        )

        var draft = task
        draft.lastCompletedAt = completedAt
        draft.nextDueDate = nextDue
        draft.updatedAt = now
        draft.state = completedState

        let desiredAfterCycle = evaluateState(for: draft, asOf: now)
        draft.state = try applyValidatedTransition(from: completedState, to: desiredAfterCycle)
        return draft
    }

    /// 【业务意图】：计算「跳过一次（顺延）」后的新截止日期与目标状态。
    /// 【边界条件】：优先从原 `nextDueDate`（若未逾期或刚逾期则确保顺延后不早于参考日）向后推进一个周期。
    /// 【副作用说明】：纯值变换，无副作用。
    public func computeNextCycleAfterSkip(
        task: MaintenanceTaskEntity,
        asOf now: Date
    ) throws -> MaintenanceTaskEntity {
        let baseDate = task.nextDueDate ?? now
        let effectiveAnchor = task.anchorDayOfMonth ?? calendar.component(.day, from: baseDate)
        var candidateDue = recurrenceStrategy.nextDueDate(
            from: baseDate,
            rule: task.recurrenceRule,
            anchorDayOfMonth: effectiveAnchor
        )
        // 若长期逾期导致推进 1 周期仍早于今日，则以今日为基准再推进以确保顺延真正生效到未来
        let todayStart = calendar.startOfDay(for: now)
        if calendar.startOfDay(for: candidateDue) < todayStart {
            candidateDue = recurrenceStrategy.nextDueDate(
                from: now,
                rule: task.recurrenceRule,
                anchorDayOfMonth: effectiveAnchor
            )
        }

        var draft = task
        draft.nextDueDate = candidateDue
        draft.updatedAt = now
        let desiredState = evaluateState(for: draft, asOf: now)
        if draft.state != .paused {
            draft.state = try applyValidatedTransition(from: task.state, to: desiredState)
        }
        return draft
    }

    /// 【业务意图】：计算手动改期后的新任务实体及重算后的 FSM 状态。
    /// 【边界条件】：若 `updateAnchor` 为真且新日期具备有效日号，更新 `anchorDayOfMonth`。
    /// 【副作用说明】：纯值变换，无副作用。
    public func computeRescheduledTask(
        task: MaintenanceTaskEntity,
        newDueDate: Date,
        updateAnchor: Bool,
        asOf now: Date
    ) throws -> MaintenanceTaskEntity {
        var draft = task
        draft.nextDueDate = newDueDate
        if updateAnchor {
            draft.anchorDayOfMonth = calendar.component(.day, from: newDueDate)
        }
        draft.updatedAt = now
        if draft.state != .paused {
            let desired = evaluateState(for: draft, asOf: now)
            draft.state = try applyValidatedTransition(from: task.state, to: desired)
        }
        return draft
    }

    /// 【业务意图】：计算单条维保任务的本地通知触发时刻（提前 `reminderLeadDays` 天 + 到期当天）。
    /// 【边界条件】：已暂停、关闭提醒或已过期的触发时刻自动返回 `nil`；时间锚定到任务设定的 `reminderHour:reminderMinute`。
    /// 【副作用说明】：纯计算函数，无系统通知 API 调用。
    public func computeReminderFireDates(
        for task: MaintenanceTaskEntity,
        asOf now: Date
    ) -> MaintenanceReminderTriggerDates {
        guard task.isReminderEnabled,
              task.state != .paused,
              let dueDate = task.nextDueDate else {
            return MaintenanceReminderTriggerDates(leadFireDate: nil, dueFireDate: nil)
        }

        let dueFireDate = combineDate(dueDate, hour: task.reminderHour, minute: task.reminderMinute)
        let validDueFire = dueFireDate > now ? dueFireDate : nil

        let leadFireDate: Date?
        if task.reminderLeadDays > 0,
           let leadDay = calendar.date(byAdding: .day, value: -task.reminderLeadDays, to: dueDate) {
            let candidateLead = combineDate(leadDay, hour: task.reminderHour, minute: task.reminderMinute)
            leadFireDate = candidateLead > now ? candidateLead : nil
        } else {
            leadFireDate = nil
        }

        return MaintenanceReminderTriggerDates(leadFireDate: leadFireDate, dueFireDate: validDueFire)
    }

    /// 将指定日期的年月日与目标时分组合。
    private func combineDate(_ date: Date, hour: Int, minute: Int) -> Date {
        var comps = calendar.dateComponents([.year, .month, .day], from: date)
        comps.hour = min(max(0, hour), 23)
        comps.minute = min(max(0, minute), 59)
        comps.second = 0
        return calendar.date(from: comps) ?? date
    }
}
