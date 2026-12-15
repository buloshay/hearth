import Foundation
import SwiftData

/// 【职责说明】：维保任务 SwiftData 持久化记录，使用 JSON 字符串存储检查步骤数组以避免核心数据数组转换兼容性问题。
/// 【设计模式】：数据映射器模式 (Data Mapper) 的存储记录载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
@Model
public final class MaintenanceTaskRecord {
    /// 任务唯一标识。
    public var id: UUID = UUID()
    /// 关联资产标识冗余字段。
    public var assetID: UUID?
    /// 关联房间标识冗余字段。
    public var roomID: UUID?
    /// 任务标题。
    public var title: String = ""
    /// 模板编码。
    public var templateCode: String?
    /// 任务状态原始字符串。
    public var stateRaw: String = MaintenanceTaskState.scheduled.rawValue
    /// 循环单位原始字符串。
    public var recurrenceUnitRaw: String = RecurrenceUnit.months.rawValue
    /// 循环步长。
    public var recurrenceInterval: Int = 6
    /// 下次到期日期。
    public var nextDueDate: Date?
    /// 上次完成日期。
    public var lastCompletedAt: Date?
    /// 提前提醒天数。
    public var reminderLeadDays: Int = 7
    /// JSON 序列化后的作业检查步骤列表。
    public var checklistStepsJSON: String = "[]"
    /// 创建时间。
    public var createdAt: Date = Date()
    /// 更新时间。
    public var updatedAt: Date = Date()
    /// 维保品类原始字符串。
    public var categoryRaw: String = MaintenanceCategory.appliance.rawValue
    /// 预计单次工时（分钟）。
    public var estimatedDurationMinutes: Int = 20
    /// 维保提示文案。
    public var guidanceNote: String = ""
    /// JSON 序列化后的所需工具与耗材清单。
    public var requiredToolsJSON: String = "[]"
    /// 是否开启本地通知提醒。
    public var isReminderEnabled: Bool = true
    /// 本地通知提醒小时。
    public var reminderHour: Int = 9
    /// 本地通知提醒分钟。
    public var reminderMinute: Int = 0
    /// 按月/季/年循环的锚定日期（1...31）。
    public var anchorDayOfMonth: Int?
    /// 任务补充备注。
    public var notes: String = ""

    /// 所属资产对象关系。
    public var asset: AssetRecord?

    /// 下属打卡历史记录（任务删除时级联清理历史记录）。
    @Relationship(deleteRule: .cascade, inverse: \MaintenanceLogRecord.task)
    public var logs: [MaintenanceLogRecord]?

    /// 【业务意图】：构造默认维保任务持久化记录。
    /// 【边界条件】：非可选属性均提供合法默认值，满足 CloudKit 前瞻迁移要求。
    /// 【副作用说明】：无副作用。
    public init(
        id: UUID = UUID(),
        assetID: UUID? = nil,
        roomID: UUID? = nil,
        title: String = "",
        templateCode: String? = nil,
        stateRaw: String = MaintenanceTaskState.scheduled.rawValue,
        recurrenceUnitRaw: String = RecurrenceUnit.months.rawValue,
        recurrenceInterval: Int = 6,
        nextDueDate: Date? = nil,
        lastCompletedAt: Date? = nil,
        reminderLeadDays: Int = 7,
        checklistStepsJSON: String = "[]",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        categoryRaw: String = MaintenanceCategory.appliance.rawValue,
        estimatedDurationMinutes: Int = 20,
        guidanceNote: String = "",
        requiredToolsJSON: String = "[]",
        isReminderEnabled: Bool = true,
        reminderHour: Int = 9,
        reminderMinute: Int = 0,
        anchorDayOfMonth: Int? = nil,
        notes: String = ""
    ) {
        self.id = id
        self.assetID = assetID
        self.roomID = roomID
        self.title = title
        self.templateCode = templateCode
        self.stateRaw = stateRaw
        self.recurrenceUnitRaw = recurrenceUnitRaw
        self.recurrenceInterval = recurrenceInterval
        self.nextDueDate = nextDueDate
        self.lastCompletedAt = lastCompletedAt
        self.reminderLeadDays = reminderLeadDays
        self.checklistStepsJSON = checklistStepsJSON
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.categoryRaw = categoryRaw
        self.estimatedDurationMinutes = estimatedDurationMinutes
        self.guidanceNote = guidanceNote
        self.requiredToolsJSON = requiredToolsJSON
        self.isReminderEnabled = isReminderEnabled
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.anchorDayOfMonth = anchorDayOfMonth
        self.notes = notes
    }
}
