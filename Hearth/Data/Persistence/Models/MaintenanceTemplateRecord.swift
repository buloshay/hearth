import Foundation
import SwiftData

/// 【职责说明】：维保模板库 SwiftData 持久化记录，全部非可选列均提供默认值并避免 `@Attribute(.unique)` 以满足 CloudKit 前瞻迁移约束。
/// 【设计模式】：数据映射器模式 (Data Mapper) 的存储记录载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
@Model
public final class MaintenanceTemplateRecord {
    /// 模板唯一标识。
    public var id: UUID = UUID()
    /// 模板工程编码。
    public var code: String = ""
    /// 模板名称。
    public var title: String = ""
    /// 维保品类原始字符串。
    public var categoryRaw: String = MaintenanceCategory.appliance.rawValue
    /// 默认循环周期单位原始值。
    public var recurrenceUnitRaw: String = RecurrenceUnit.months.rawValue
    /// 默认循环周期步长。
    public var recurrenceInterval: Int = 6
    /// 预计单次工时（分钟）。
    public var estimatedDurationMinutes: Int = 20
    /// 默认提前提醒天数。
    public var reminderLeadDays: Int = 7
    /// 维保操作要点提示文案。
    public var guidanceNote: String = ""
    /// JSON 序列化的工具与耗材说明列表。
    public var requiredToolsJSON: String = "[]"
    /// JSON 序列化的标准化作业步骤清单。
    public var checklistStepsJSON: String = "[]"
    /// JSON 序列化的推荐匹配资产大类原始值列表。
    public var suggestedAssetCategoriesJSON: String = "[]"
    /// 是否内置模板。
    public var isBuiltIn: Bool = false
    /// 是否启用。
    public var isEnabled: Bool = true
    /// 创建时间。
    public var createdAt: Date = Date()
    /// 更新时间。
    public var updatedAt: Date = Date()

    /// 【业务意图】：构造默认维保模板持久化记录。
    /// 【边界条件】：所有非可选属性均提供合法默认值。
    /// 【副作用说明】：无副作用。
    public init(
        id: UUID = UUID(),
        code: String = "",
        title: String = "",
        categoryRaw: String = MaintenanceCategory.appliance.rawValue,
        recurrenceUnitRaw: String = RecurrenceUnit.months.rawValue,
        recurrenceInterval: Int = 6,
        estimatedDurationMinutes: Int = 20,
        reminderLeadDays: Int = 7,
        guidanceNote: String = "",
        requiredToolsJSON: String = "[]",
        checklistStepsJSON: String = "[]",
        suggestedAssetCategoriesJSON: String = "[]",
        isBuiltIn: Bool = false,
        isEnabled: Bool = true,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.code = code
        self.title = title
        self.categoryRaw = categoryRaw
        self.recurrenceUnitRaw = recurrenceUnitRaw
        self.recurrenceInterval = recurrenceInterval
        self.estimatedDurationMinutes = estimatedDurationMinutes
        self.reminderLeadDays = reminderLeadDays
        self.guidanceNote = guidanceNote
        self.requiredToolsJSON = requiredToolsJSON
        self.checklistStepsJSON = checklistStepsJSON
        self.suggestedAssetCategoriesJSON = suggestedAssetCategoriesJSON
        self.isBuiltIn = isBuiltIn
        self.isEnabled = isEnabled
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
