import Foundation

/// 【职责说明】：周期性维保任务状态机，管理排期、临期预警、逾期、完成打卡及暂停之间的流转约束。
/// 【设计模式】：状态模式 (State)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public enum MaintenanceTaskState: String, CaseIterable, IFiniteState {
    /// 已排期，距离下次执行尚有充足时间。
    case scheduled
    /// 已进入提前提醒窗口，等待执行。
    case dueSoon
    /// 已超过预定截止日仍未打卡。
    case overdue
    /// 当期已完成打卡（通常紧随周期策略重算后进入下一轮 `scheduled`）。
    case completed
    /// 已被用户手动暂停（例如设备季节性停用）。
    case paused

    /// 状态域中文名称。
    public static let stateDomainName = "维保任务"

    /// 【业务意图】：返回当前任务状态可流转的目标状态集合。
    /// 【边界条件】：已暂停任务须先恢复为排期态再由调度器评估是否逾期，禁止直接跃迁至逾期态。
    /// 【副作用说明】：纯计算属性，无副作用。
    public var allowedNextStates: Set<MaintenanceTaskState> {
        switch self {
        case .scheduled:
            return [.dueSoon, .overdue, .completed, .paused]
        case .dueSoon:
            return [.overdue, .completed, .paused, .scheduled]
        case .overdue:
            return [.completed, .paused, .scheduled, .dueSoon]
        case .completed:
            return [.scheduled, .dueSoon, .paused]
        case .paused:
            return [.scheduled, .completed]
        }
    }
}
