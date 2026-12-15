import Foundation

/// 【职责说明】：维保任务周期单位枚举，支撑按天、周、月、季度、年等不同颗粒度的循环规则。
/// 【设计模式】：策略模式 (Strategy) 的规则参数。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum RecurrenceUnit: String, CaseIterable, Codable, Sendable, Identifiable {
    /// 按天循环（例如绿植浇水每 5 天）。
    case days
    /// 按周循环（例如空调滤网清洗每 4 周）。
    case weeks
    /// 按月循环（例如 RO 反渗透滤芯每 6 个月）。
    case months
    /// 按季度循环（例如油烟机深度清洗每 1 季度）。
    case quarters
    /// 按年循环（例如热水器镁棒检查、车辆年检）。
    case years

    /// 唯一标识。
    public var id: String { rawValue }

    /// 【业务意图】：返回用于中文周期拼接的单位文本。
    /// 【边界条件】：覆盖 `RecurrenceUnit` 全部分支。
    /// 【副作用说明】：纯计算属性，无副作用。
    public var displayUnitLabel: String {
        switch self {
        case .days: return "天"
        case .weeks: return "周"
        case .months: return "个月"
        case .quarters: return "季度"
        case .years: return "年"
        }
    }

    /// 【业务意图】：返回用于图纸标牌的英文短码。
    /// 【边界条件】：全大写短码。
    /// 【副作用说明】：纯计算属性，无副作用。
    public var shortCode: String {
        switch self {
        case .days: return "DAY"
        case .weeks: return "WK"
        case .months: return "MO"
        case .quarters: return "QTR"
        case .years: return "YR"
        }
    }
}

/// 【职责说明】：维保计划业务品类枚举，覆盖家电、厨卫、出行车辆、房屋设施、绿植园艺、安防应急与自定义项。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public enum MaintenanceCategory: String, CaseIterable, Codable, Sendable, Identifiable {
    /// 家用电器保养。
    case appliance
    /// 厨卫净水与卫浴设备。
    case kitchenBath
    /// 出行车辆维保与年检。
    case vehicle
    /// 房屋水电暖通与门窗设施。
    case homeInfra
    /// 绿植园艺浇灌与修剪。
    case botanical
    /// 居家安防与应急器材。
    case safety
    /// 用户自定义维保品类。
    case custom

    /// 唯一标识。
    public var id: String { rawValue }

    /// 【业务意图】：返回维保品类的中文展示名称。
    /// 【边界条件】：覆盖全部枚举分支。
    /// 【副作用说明】：无副作用。
    public var displayName: String {
        switch self {
        case .appliance: return "家电保养"
        case .kitchenBath: return "厨卫设备"
        case .vehicle: return "出行车辆"
        case .homeInfra: return "房屋设施"
        case .botanical: return "绿植园艺"
        case .safety: return "安防应急"
        case .custom: return "自定义项"
        }
    }

    /// 【业务意图】：返回用于工程角标的短码。
    /// 【边界条件】：覆盖全部枚举分支。
    /// 【副作用说明】：无副作用。
    public var shortCode: String {
        switch self {
        case .appliance: return "APP"
        case .kitchenBath: return "K&B"
        case .vehicle: return "VEH"
        case .homeInfra: return "INF"
        case .botanical: return "BOT"
        case .safety: return "SEC"
        case .custom: return "CST"
        }
    }

    /// 【业务意图】：返回对应 SF Symbols 系统图标名。
    /// 【边界条件】：均采用 iOS 17 原生可用图标。
    /// 【副作用说明】：无副作用。
    public var symbolName: String {
        switch self {
        case .appliance: return "refrigerator"
        case .kitchenBath: return "drop"
        case .vehicle: return "car.side"
        case .homeInfra: return "dial.medium"
        case .botanical: return "leaf"
        case .safety: return "shield.checkered"
        case .custom: return "wrench.and.screwdriver"
        }
    }
}

/// 【职责说明】：维保周期规则值对象，定义标准周期单位与步长。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenanceRecurrenceRule: Hashable, Codable, Sendable {
    /// 周期单位。
    public var unit: RecurrenceUnit
    /// 周期间隔步长（例如 6 个月则 `interval = 6`）。
    public var interval: Int

    /// 【业务意图】：构造标准周期规则，防止非法非正间隔。
    /// 【边界条件】：`interval` 小于 1 时自动钳位为 1。
    /// 【副作用说明】：无副作用。
    public init(unit: RecurrenceUnit, interval: Int) {
        self.unit = unit
        self.interval = max(1, interval)
    }

    /// 【业务意图】：输出人类可读的中文周期描述（例如 `"每 6 个月"`）。
    /// 【边界条件】：保证至少为 `"每 1 <单位>"`。
    /// 【副作用说明】：纯计算属性，无副作用。
    public var displayText: String {
        "每 \(interval) \(unit.displayUnitLabel)"
    }
}

/// 【职责说明】：家庭周期性维保任务领域实体（滤芯、油烟机、热水器、车辆、绿植等），支持模板化下发、提醒调度与打卡。
/// 【设计模式】：领域实体 (Domain Entity) + 状态模式宿主。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct MaintenanceTaskEntity: Identifiable, Hashable, Codable, Sendable {
    /// 任务唯一标识。
    public let id: UUID
    /// 关联的资产标识（可选，例如绿植浇水或全屋巡检可能仅关联房间或公共设备）。
    public var assetID: UUID?
    /// 关联的房间标识（可选）。
    public var roomID: UUID?
    /// 维保任务标题（例如“更换厨房前置粗滤滤芯”）。
    public var title: String
    /// 内置或自定义维保模板编码（可选，例如 `"TPL-RO-MEMBRANE"`）。
    public var templateCode: String?
    /// 当前任务状态。
    public var state: MaintenanceTaskState
    /// 循环周期规则。
    public var recurrenceRule: MaintenanceRecurrenceRule
    /// 下次预计执行日期。
    public var nextDueDate: Date?
    /// 上次完成打卡时间。
    public var lastCompletedAt: Date?
    /// 提前提醒天数（例如提前 7 天触发临期提醒）。
    public var reminderLeadDays: Int
    /// 标准化作业检查步骤清单。
    public var checklistSteps: [String]
    /// 创建时间戳。
    public let createdAt: Date
    /// 最近修改时间戳。
    public var updatedAt: Date
    /// 维保品类分类。
    public var category: MaintenanceCategory
    /// 预计单次工时（分钟）。
    public var estimatedDurationMinutes: Int
    /// 维保操作要点与注意事项文案。
    public var guidanceNote: String
    /// 所需工具与耗材清单。
    public var requiredToolsAndConsumables: [String]
    /// 是否开启本地通知提醒。
    public var isReminderEnabled: Bool
    /// 本地通知提醒小时（0...23）。
    public var reminderHour: Int
    /// 本地通知提醒分钟（0...59）。
    public var reminderMinute: Int
    /// 按月/季/年循环时的锚定日期（1...31，用于在短月后自动恢复月末习惯日）。
    public var anchorDayOfMonth: Int?
    /// 任务补充备注。
    public var notes: String

    /// 【业务意图】：构造一条维保计划任务实体，新增字段置于末尾并提供默认值以保持完全向后兼容。
    /// 【边界条件】：`reminderLeadDays` 非负、`estimatedDurationMinutes >= 1`、提醒时分合法钳位。
    /// 【副作用说明】：纯内存值类型构造，无副作用。
    public init(
        id: UUID,
        assetID: UUID? = nil,
        roomID: UUID? = nil,
        title: String,
        templateCode: String? = nil,
        state: MaintenanceTaskState = .scheduled,
        recurrenceRule: MaintenanceRecurrenceRule = MaintenanceRecurrenceRule(unit: .months, interval: 6),
        nextDueDate: Date? = nil,
        lastCompletedAt: Date? = nil,
        reminderLeadDays: Int = 7,
        checklistSteps: [String] = [],
        createdAt: Date,
        updatedAt: Date,
        category: MaintenanceCategory = .appliance,
        estimatedDurationMinutes: Int = 20,
        guidanceNote: String = "",
        requiredToolsAndConsumables: [String] = [],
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
        self.state = state
        self.recurrenceRule = recurrenceRule
        self.nextDueDate = nextDueDate
        self.lastCompletedAt = lastCompletedAt
        self.reminderLeadDays = max(0, reminderLeadDays)
        self.checklistSteps = checklistSteps
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.category = category
        self.estimatedDurationMinutes = max(1, estimatedDurationMinutes)
        self.guidanceNote = guidanceNote
        self.requiredToolsAndConsumables = requiredToolsAndConsumables
        self.isReminderEnabled = isReminderEnabled
        self.reminderHour = min(max(0, reminderHour), 23)
        self.reminderMinute = min(max(0, reminderMinute), 59)
        self.anchorDayOfMonth = anchorDayOfMonth.map { min(max(1, $0), 31) }
        self.notes = notes
    }
}
