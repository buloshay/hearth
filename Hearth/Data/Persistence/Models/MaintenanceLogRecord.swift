import Foundation
import SwiftData

/// 【职责说明】：维保打卡历史日志的 SwiftData 持久化记录。
/// 【设计模式】：数据映射器模式 (Data Mapper) 的存储记录载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
@Model
public final class MaintenanceLogRecord {
    /// 日志唯一标识。
    public var id: UUID = UUID()
    /// 所属任务标识冗余字段。
    public var taskID: UUID = UUID()
    /// 完成打卡时间。
    public var completedAt: Date = Date()
    /// 费用最小单位（分），可选。
    public var costMinorUnits: Int64?
    /// 费用币种代码。
    public var costCurrencyCode: String = "CNY"
    /// 作业备注。
    public var performerNote: String = ""
    /// JSON 序列化的关联附件 ID 字符串数组。
    public var attachmentDocumentIDsJSON: String = "[]"
    /// 实耗耗材说明。
    public var consumablesUsed: String = ""
    /// JSON 序列化的现场打卡照片引用数组。
    public var photosJSON: String = "[]"
    /// 记录动作类型原始值。
    public var logKindRaw: String = MaintenanceLogKind.completed.rawValue
    /// 本次实际花费耗时（分钟）。
    public var durationMinutes: Int?

    /// 所属维保任务关系。
    public var task: MaintenanceTaskRecord?

    /// 【业务意图】：构造默认维保打卡日志持久化记录。
    /// 【边界条件】：所有非可选属性均具默认值。
    /// 【副作用说明】：无副作用。
    public init(
        id: UUID = UUID(),
        taskID: UUID = UUID(),
        completedAt: Date = Date(),
        costMinorUnits: Int64? = nil,
        costCurrencyCode: String = "CNY",
        performerNote: String = "",
        attachmentDocumentIDsJSON: String = "[]",
        consumablesUsed: String = "",
        photosJSON: String = "[]",
        logKindRaw: String = MaintenanceLogKind.completed.rawValue,
        durationMinutes: Int? = nil
    ) {
        self.id = id
        self.taskID = taskID
        self.completedAt = completedAt
        self.costMinorUnits = costMinorUnits
        self.costCurrencyCode = costCurrencyCode
        self.performerNote = performerNote
        self.attachmentDocumentIDsJSON = attachmentDocumentIDsJSON
        self.consumablesUsed = consumablesUsed
        self.photosJSON = photosJSON
        self.logKindRaw = logKindRaw
        self.durationMinutes = durationMinutes
    }
}
