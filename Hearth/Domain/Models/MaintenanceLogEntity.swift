import Foundation

/// 【职责说明】：维保历史记录动作类型枚举，区分正常打卡、补录历史、跳过顺延与计划改期。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum MaintenanceLogKind: String, CaseIterable, Codable, Sendable {
    /// 正常周期完成打卡。
    case completed
    /// 补录过往未记录的历史保养。
    case backfilled
    /// 跳过本次周期并顺延下次计划。
    case skipped
    /// 手动调整计划到期日期。
    case rescheduled

    /// 【业务意图】：返回用于时间轴标签展示的中文说明。
    /// 【边界条件】：覆盖全部分支。
    /// 【副作用说明】：无副作用。
    public var displayName: String {
        switch self {
        case .completed: return "完成打卡"
        case .backfilled: return "补录历史"
        case .skipped: return "跳过顺延"
        case .rescheduled: return "计划改期"
        }
    }

    /// 【业务意图】：返回用于工程角标的短码。
    /// 【边界条件】：全大写短码。
    /// 【副作用说明】：无副作用。
    public var shortCode: String {
        switch self {
        case .completed: return "DONE"
        case .backfilled: return "BACK"
        case .skipped: return "SKIP"
        case .rescheduled: return "MOVE"
        }
    }
}

/// 【职责说明】：单次维保完成打卡历史记录实体，记录作业日期、耗材/人工费用、实耗物料与现场凭证照片附件。
/// 【设计模式】：领域实体 (Domain Entity)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenanceLogEntity: Identifiable, Hashable, Codable, Sendable {
    /// 打卡日志唯一标识。
    public let id: UUID
    /// 所属维保任务标识。
    public let taskID: UUID
    /// 完成打卡或记录事件时间。
    public let completedAt: Date
    /// 本次维保实际费用（耗材或上门费），可选。
    public var cost: MonetaryAmount?
    /// 作业人员/自我操作备注。
    public var performerNote: String
    /// 关联的文档或照片附件 ID 列表。
    public var attachmentDocumentIDs: [UUID]
    /// 本次实际消耗的耗材或备件描述。
    public var consumablesUsed: String
    /// 现场打卡照片引用列表（复用沙盒实物照片存储）。
    public var photos: [AssetPhotoReference]
    /// 记录动作类型（正常打卡/补录/跳过/改期）。
    public var logKind: MaintenanceLogKind
    /// 本次实际花费时长（分钟，可选）。
    public var durationMinutes: Int?

    /// 【业务意图】：构建一条不可篡改时间锚点的维保执行记录，扩展字段置于末尾带默认值保证向后兼容。
    /// 【边界条件】：`taskID` 必须指向有效的维保任务；`durationMinutes` 若非空则至少为 1。
    /// 【副作用说明】：纯内存构造，无副作用。
    public init(
        id: UUID,
        taskID: UUID,
        completedAt: Date,
        cost: MonetaryAmount? = nil,
        performerNote: String = "",
        attachmentDocumentIDs: [UUID] = [],
        consumablesUsed: String = "",
        photos: [AssetPhotoReference] = [],
        logKind: MaintenanceLogKind = .completed,
        durationMinutes: Int? = nil
    ) {
        self.id = id
        self.taskID = taskID
        self.completedAt = completedAt
        self.cost = cost
        self.performerNote = performerNote
        self.attachmentDocumentIDs = attachmentDocumentIDs
        self.consumablesUsed = consumablesUsed
        self.photos = photos.sorted { $0.sortOrder < $1.sortOrder }
        self.logKind = logKind
        self.durationMinutes = durationMinutes.map { max(1, $0) }
    }
}
