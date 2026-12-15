import Foundation

/// 【职责说明】：维保中心组合筛选条件值对象，支持按关键字、资产、空间、品类、状态及是否含已暂停联合检索。
/// 【设计模式】：查询条件值对象 (Query Criteria Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenanceFilterCriteria: Equatable, Sendable {
    /// 搜索关键字（匹配标题、模板编码、耗材工具、关联资产与房间名）。
    public var searchText: String
    /// 按指定资产筛选（可选）。
    public var assetID: UUID?
    /// 按指定房间筛选（可选）。
    public var roomID: UUID?
    /// 按维保品类筛选（可选）。
    public var category: MaintenanceCategory?
    /// 按任务状态筛选（可选）。
    public var state: MaintenanceTaskState?
    /// 是否包含已暂停任务。
    public var includePaused: Bool

    /// 【业务意图】：构造默认筛选条件（全部展示，包含已暂停）。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        searchText: String = "",
        assetID: UUID? = nil,
        roomID: UUID? = nil,
        category: MaintenanceCategory? = nil,
        state: MaintenanceTaskState? = nil,
        includePaused: Bool = true
    ) {
        self.searchText = searchText
        self.assetID = assetID
        self.roomID = roomID
        self.category = category
        self.state = state
        self.includePaused = includePaused
    }

    /// 是否激活了除关键字以外的窄化条件。
    public var hasActiveStructuredFilter: Bool {
        assetID != nil || roomID != nil || category != nil || state != nil || !includePaused
    }
}

/// 【职责说明】：今日/本周/逾期/后续待办时间分桶投影结果。
/// 【设计模式】：读模型投影 DTO (Read-Model Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenanceTodoBuckets: Equatable, Sendable {
    /// 已逾期任务（按到期日升序，越早逾期越靠前）。
    public let overdueTasks: [MaintenanceTaskEntity]
    /// 今日到期任务。
    public let todayTasks: [MaintenanceTaskEntity]
    /// 本周内待办任务（不含今日，截至参考周最后一天或未来 7 天内）。
    public let thisWeekTasks: [MaintenanceTaskEntity]
    /// 更晚排期任务。
    public let upcomingTasks: [MaintenanceTaskEntity]
    /// 已暂停任务。
    public let pausedTasks: [MaintenanceTaskEntity]

    /// 今日与本周（含逾期）需重点关注的待办总数。
    public var actionableCount: Int {
        overdueTasks.count + todayTasks.count + thisWeekTasks.count
    }
}

/// 【职责说明】：维保日历单日单元格状态标尺等级。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum MaintenanceCalendarDaySeverity: String, Sendable, Equatable {
    /// 当日存在已逾期未处理任务。
    case overdue
    /// 当日存在临期或今日待办任务。
    case dueSoon
    /// 当日存在正常未来排期任务。
    case scheduled
    /// 当日仅有已完成打卡记录。
    case completedOnly
    /// 当日无排期亦无打卡记录。
    case none
}

/// 【职责说明】：维保月历中的单日网格单元投影。
/// 【设计模式】：读模型投影 DTO (Read-Model Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenanceCalendarDayCell: Identifiable, Equatable, Sendable {
    /// 单元格唯一键（`yyyy-MM-dd`）。
    public let id: String
    /// 该日 00:00:00 日期。
    public let date: Date
    /// 阳历日号（1...31）。
    public let dayNumber: Int
    /// 是否属于当前展示月份（非首尾补位格）。
    public let isInCurrentMonth: Bool
    /// 是否为参考当日。
    public let isToday: Bool
    /// 当日到期的计划任务列表。
    public let dueTasks: [MaintenanceTaskEntity]
    /// 当日发生的打卡/补录/跳过/改期历史日志。
    public let logs: [MaintenanceLogEntity]
    /// 单元格综合提醒级别。
    public let severity: MaintenanceCalendarDaySeverity
}

/// 【职责说明】：维保月历整月投影结果，固定为 7 列周对齐网格。
/// 【设计模式】：读模型投影 DTO (Read-Model Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenanceCalendarMonthProjection: Equatable, Sendable {
    /// 年份。
    public let year: Int
    /// 月份（1...12）。
    public let month: Int
    /// 中文年月标牌（例如 `2026年12月`）。
    public let monthTitle: String
    /// 7 列网格所有日期单元（长度总是 7 的倍数，通常 35 或 42 格）。
    public let cells: [MaintenanceCalendarDayCell]
}

/// 【职责说明】：维保中心履约率与花费统计指标看板汇总。
/// 【设计模式】：读模型投影 DTO (Read-Model Projection)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenanceMetricsSummary: Equatable, Sendable {
    /// 活跃计划总数（不含已暂停）。
    public let activePlanCount: Int
    /// 已逾期数量。
    public let overdueCount: Int
    /// 临期数量。
    public let dueSoonCount: Int
    /// 按期履约率（`0.0...1.0`）。
    public let complianceRatio: Double
    /// 本月累计完成打卡与补录次数。
    public let monthlyCheckInCount: Int
    /// 累计维保实耗总金额。
    public let totalMaintenanceSpend: MonetaryAmount
}

/// 【职责说明】：纯内存维保查询、待办分桶、日历投影与统计汇总引擎，支持在零 UI 依赖下完整单元测试。
/// 【设计模式】：无状态查询策略 (Stateless Query Engine)。
/// 【设计原则】：遵循单一职责原则(SRP)与纯领域隔离原则。
public struct MaintenanceQueryEngine: Sendable {
    private let calendar: Calendar

    /// 【业务意图】：构造查询投影引擎。
    /// 【边界条件】：默认使用公历且周一作为每周首日（符合中国家庭日历阅读习惯）。
    /// 【副作用说明】：无副作用。
    public init(calendar: Calendar? = nil) {
        if let calendar {
            self.calendar = calendar
        } else {
            var gregorian = Calendar(identifier: .gregorian)
            gregorian.firstWeekday = 2
            self.calendar = gregorian
        }
    }

    /// 【业务意图】：应用组合筛选条件过滤并按紧急度与截止日排序维保计划列表。
    /// 【边界条件】：`includePaused == false` 且未显式指定 `state == .paused` 时排除已暂停项。
    /// 【副作用说明】：纯计算过滤，无副作用。
    public func filterTasks(
        _ tasks: [MaintenanceTaskEntity],
        criteria: MaintenanceFilterCriteria,
        assets: [AssetEntity],
        rooms: [RoomEntity]
    ) -> [MaintenanceTaskEntity] {
        let assetMap = Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0) })
        let roomMap = Dictionary(uniqueKeysWithValues: rooms.map { ($0.id, $0) })
        let query = criteria.searchText.trimmingCharacters(in: .whitespacesAndNewlines)

        return tasks.filter { task in
            if let filterAssetID = criteria.assetID, task.assetID != filterAssetID {
                return false
            }
            if let filterRoomID = criteria.roomID {
                let effectiveRoomID = task.roomID ?? task.assetID.flatMap { assetMap[$0]?.roomID }
                if effectiveRoomID != filterRoomID {
                    return false
                }
            }
            if let filterCategory = criteria.category, task.category != filterCategory {
                return false
            }
            if let filterState = criteria.state {
                if task.state != filterState {
                    return false
                }
            } else if !criteria.includePaused && task.state == .paused {
                return false
            }

            if !query.isEmpty {
                let assetName = task.assetID.flatMap { assetMap[$0]?.name } ?? ""
                let roomName = (task.roomID ?? task.assetID.flatMap { assetMap[$0]?.roomID })
                    .flatMap { roomMap[$0]?.name } ?? ""
                let candidates = [
                    task.title,
                    task.templateCode ?? "",
                    task.guidanceNote,
                    task.notes,
                    assetName,
                    roomName
                ] + task.requiredToolsAndConsumables + task.checklistSteps
                let matched = candidates.contains { $0.localizedCaseInsensitiveContains(query) }
                if !matched {
                    return false
                }
            }
            return true
        }
        .sorted { lhs, rhs in
            let p1 = statePriority(lhs.state)
            let p2 = statePriority(rhs.state)
            if p1 != p2 { return p1 < p2 }
            switch (lhs.nextDueDate, rhs.nextDueDate) {
            case (.some(let d1), .some(let d2)):
                if d1 != d2 { return d1 < d2 }
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            case (.none, .none):
                break
            }
            return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        }
    }

    /// 【业务意图】：将维保任务按「已逾期 / 今日待办 / 本周待办 / 后续排期 / 已暂停」分桶。
    /// 【边界条件】：本周范围定义为今日起至未来 7 天（含自然周末，至少覆盖未来 7 天工作周），确保跨周末时仍清晰直观。
    /// 【副作用说明】：纯计算投影，无副作用。
    public func buildTodoBuckets(
        from tasks: [MaintenanceTaskEntity],
        asOf now: Date
    ) -> MaintenanceTodoBuckets {
        let startToday = calendar.startOfDay(for: now)
        let weekHorizon = calendar.date(byAdding: .day, value: 7, to: startToday) ?? startToday

        var overdue: [MaintenanceTaskEntity] = []
        var today: [MaintenanceTaskEntity] = []
        var thisWeek: [MaintenanceTaskEntity] = []
        var upcoming: [MaintenanceTaskEntity] = []
        var paused: [MaintenanceTaskEntity] = []

        for task in tasks {
            if task.state == .paused {
                paused.append(task)
                continue
            }
            guard let dueDate = task.nextDueDate else {
                upcoming.append(task)
                continue
            }
            let dueStart = calendar.startOfDay(for: dueDate)
            if dueStart < startToday || task.state == .overdue {
                overdue.append(task)
            } else if dueStart == startToday {
                today.append(task)
            } else if dueStart <= weekHorizon {
                thisWeek.append(task)
            } else {
                upcoming.append(task)
            }
        }

        let byDueDate: (MaintenanceTaskEntity, MaintenanceTaskEntity) -> Bool = { lhs, rhs in
            let d1 = lhs.nextDueDate ?? .distantFuture
            let d2 = rhs.nextDueDate ?? .distantFuture
            if d1 != d2 { return d1 < d2 }
            return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        }

        return MaintenanceTodoBuckets(
            overdueTasks: overdue.sorted(by: byDueDate),
            todayTasks: today.sorted(by: byDueDate),
            thisWeekTasks: thisWeek.sorted(by: byDueDate),
            upcomingTasks: upcoming.sorted(by: byDueDate),
            pausedTasks: paused.sorted(by: byDueDate)
        )
    }

    /// 【业务意图】：生成指定月份的 7 列对齐维保日历网格（关联当日到期任务与历史执行日志）。
    /// 【边界条件】：支持任意年月切换，自动补全月初前置格与月末后置格为 7 的整数倍。
    /// 【副作用说明】：纯计算投影，无副作用。
    public func buildCalendarMonth(
        for monthAnchor: Date,
        tasks: [MaintenanceTaskEntity],
        logs: [MaintenanceLogEntity],
        asOf now: Date
    ) -> MaintenanceCalendarMonthProjection {
        let anchorComps = calendar.dateComponents([.year, .month], from: monthAnchor)
        let year = anchorComps.year ?? 2026
        let month = anchorComps.month ?? 1

        var firstComps = DateComponents()
        firstComps.calendar = calendar
        firstComps.timeZone = calendar.timeZone
        firstComps.year = year
        firstComps.month = month
        firstComps.day = 1
        let firstOfMonth = calendar.date(from: firstComps) ?? calendar.startOfDay(for: monthAnchor)
        let daysInMonth = calendar.range(of: .day, in: .month, for: firstOfMonth)?.count ?? 30

        let firstWeekday = calendar.component(.weekday, from: firstOfMonth)
        let leadingDays = ((firstWeekday - calendar.firstWeekday) + 7) % 7
        let totalRawCells = leadingDays + daysInMonth
        let trailingDays = (7 - (totalRawCells % 7)) % 7
        let totalCells = totalRawCells + trailingDays

        let gridStart = calendar.date(byAdding: .day, value: -leadingDays, to: firstOfMonth) ?? firstOfMonth
        let todayStart = calendar.startOfDay(for: now)

        // 建立按 `startOfDay` 索引的映射，时间复杂度 O(N + M)
        var tasksByDay: [Date: [MaintenanceTaskEntity]] = [:]
        for task in tasks where task.state != .paused {
            if let due = task.nextDueDate {
                let dayKey = calendar.startOfDay(for: due)
                tasksByDay[dayKey, default: []].append(task)
            }
        }

        var logsByDay: [Date: [MaintenanceLogEntity]] = [:]
        for log in logs {
            let dayKey = calendar.startOfDay(for: log.completedAt)
            logsByDay[dayKey, default: []].append(log)
        }

        var cells: [MaintenanceCalendarDayCell] = []
        cells.reserveCapacity(totalCells)

        for offset in 0..<totalCells {
            let cellDate = calendar.date(byAdding: .day, value: offset, to: gridStart) ?? gridStart
            let dayStart = calendar.startOfDay(for: cellDate)
            let cellComps = calendar.dateComponents([.year, .month, .day], from: dayStart)
            let inCurrentMonth = (cellComps.year == year && cellComps.month == month)
            let dayTasks = (tasksByDay[dayStart] ?? []).sorted { $0.title < $1.title }
            let dayLogs = (logsByDay[dayStart] ?? []).sorted { $0.completedAt > $1.completedAt }

            let severity: MaintenanceCalendarDaySeverity = {
                if dayTasks.contains(where: { $0.state == .overdue || dayStart < todayStart }) {
                    return .overdue
                }
                if dayTasks.contains(where: { $0.state == .dueSoon || dayStart == todayStart }) {
                    return .dueSoon
                }
                if !dayTasks.isEmpty {
                    return .scheduled
                }
                if !dayLogs.isEmpty {
                    return .completedOnly
                }
                return .none
            }()

            let key = String(
                format: "%04d-%02d-%02d",
                cellComps.year ?? year,
                cellComps.month ?? month,
                cellComps.day ?? 1
            )

            cells.append(
                MaintenanceCalendarDayCell(
                    id: key,
                    date: dayStart,
                    dayNumber: cellComps.day ?? 1,
                    isInCurrentMonth: inCurrentMonth,
                    isToday: dayStart == todayStart,
                    dueTasks: dayTasks,
                    logs: dayLogs,
                    severity: severity
                )
            )
        }

        return MaintenanceCalendarMonthProjection(
            year: year,
            month: month,
            monthTitle: "\(year) 年 \(String(format: "%02d", month)) 月",
            cells: cells
        )
    }

    /// 【业务意图】：汇总全屋或筛选后维保任务履约率、本月打卡次数与累计实耗金额。
    /// 【边界条件】：无活跃计划时履约率默认为 `1.0`。
    /// 【副作用说明】：纯计算，无副作用。
    public func summarizeMetrics(
        tasks: [MaintenanceTaskEntity],
        logs: [MaintenanceLogEntity],
        asOf now: Date
    ) -> MaintenanceMetricsSummary {
        let activeTasks = tasks.filter { $0.state != .paused }
        let overdueCount = activeTasks.filter { $0.state == .overdue }.count
        let dueSoonCount = activeTasks.filter { $0.state == .dueSoon }.count
        let onTrackCount = max(0, activeTasks.count - overdueCount)
        let compliance = activeTasks.isEmpty ? 1.0 : Double(onTrackCount) / Double(activeTasks.count)

        let nowComps = calendar.dateComponents([.year, .month], from: now)
        let monthlyCheckIns = logs.filter { log in
            guard log.logKind == .completed || log.logKind == .backfilled else { return false }
            let comps = calendar.dateComponents([.year, .month], from: log.completedAt)
            return comps.year == nowComps.year && comps.month == nowComps.month
        }.count

        let totalSpendMinor = logs.reduce(into: Int64(0)) { partial, log in
            partial += (log.cost?.minorUnits ?? 0)
        }

        return MaintenanceMetricsSummary(
            activePlanCount: activeTasks.count,
            overdueCount: overdueCount,
            dueSoonCount: dueSoonCount,
            complianceRatio: compliance,
            monthlyCheckInCount: monthlyCheckIns,
            totalMaintenanceSpend: MonetaryAmount(minorUnits: totalSpendMinor)
        )
    }

    private func statePriority(_ state: MaintenanceTaskState) -> Int {
        switch state {
        case .overdue: return 0
        case .dueSoon: return 1
        case .scheduled: return 2
        case .completed: return 3
        case .paused: return 4
        }
    }
}
