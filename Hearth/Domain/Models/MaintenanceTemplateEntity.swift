import Foundation

/// 【职责说明】：标准化维保方案模板领域实体，定义内置及用户自定义的周期、工时、提示文案、所需工具耗材与标准步骤。
/// 【设计模式】：原型模式 (Prototype) + 领域实体 (Domain Entity)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)，支持一键下发为维保计划及自定义扩展。
public struct MaintenanceTemplateEntity: Identifiable, Hashable, Codable, Sendable {
    /// 模板唯一标识。
    public let id: UUID
    /// 工程模板编码（例如 `"TPL-RO-PPC"` 或自定义编码）。
    public var code: String
    /// 模板标题。
    public var title: String
    /// 所属维保品类。
    public var category: MaintenanceCategory
    /// 默认循环周期规则。
    public var defaultRecurrenceRule: MaintenanceRecurrenceRule
    /// 预计单次工时（分钟）。
    public var estimatedDurationMinutes: Int
    /// 默认提前提醒天数。
    public var reminderLeadDays: Int
    /// 维保提示文案（安全提醒/操作要点）。
    public var guidanceNote: String
    /// 所需工具与耗材说明列表。
    public var requiredToolsAndConsumables: [String]
    /// 标准化作业检查步骤清单。
    public var checklistSteps: [String]
    /// 推荐匹配的家庭资产大类集合（用于资产详情智能推荐）。
    public var suggestedAssetCategories: [AssetCategory]
    /// 是否为系统内置标准模板。
    public let isBuiltIn: Bool
    /// 是否启用（停用后不在快捷下发列表中推荐，但保留档案）。
    public var isEnabled: Bool
    /// 创建时间戳。
    public let createdAt: Date
    /// 最近修改时间戳。
    public var updatedAt: Date

    /// 【业务意图】：构造一条维保模板领域实体。
    /// 【边界条件】：`estimatedDurationMinutes` 至少为 1，`reminderLeadDays` 钳位非负。
    /// 【副作用说明】：纯内存值类型构造，无副作用。
    public init(
        id: UUID,
        code: String,
        title: String,
        category: MaintenanceCategory,
        defaultRecurrenceRule: MaintenanceRecurrenceRule,
        estimatedDurationMinutes: Int = 20,
        reminderLeadDays: Int = 7,
        guidanceNote: String = "",
        requiredToolsAndConsumables: [String] = [],
        checklistSteps: [String] = [],
        suggestedAssetCategories: [AssetCategory] = [],
        isBuiltIn: Bool = false,
        isEnabled: Bool = true,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.code = code
        self.title = title
        self.category = category
        self.defaultRecurrenceRule = defaultRecurrenceRule
        self.estimatedDurationMinutes = max(1, estimatedDurationMinutes)
        self.reminderLeadDays = max(0, reminderLeadDays)
        self.guidanceNote = guidanceNote
        self.requiredToolsAndConsumables = requiredToolsAndConsumables
        self.checklistSteps = checklistSteps
        self.suggestedAssetCategories = suggestedAssetCategories
        self.isBuiltIn = isBuiltIn
        self.isEnabled = isEnabled
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
