import Foundation

/// 【职责说明】：新家庭资产入库登记领域事件，通知总览估值面板、维保计划推荐与文档索引模块响应。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct AssetRegisteredEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "AssetRegistered"
    /// 新入库资产的唯一标识。
    public let assetID: UUID
    /// 新入库资产的名称。
    public let assetName: String
    /// 所属房间标识（可选）。
    public let roomID: UUID?
    /// 资产分类。
    public let category: AssetCategory

    /// 【业务意图】：构造资产登记完成事件，新增字段带默认值以兼容既有调用方。
    /// 【边界条件】：需传入由时钟与 ID 生成器产生的标准上下文值。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        assetID: UUID,
        assetName: String,
        roomID: UUID? = nil,
        category: AssetCategory = .other
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.assetID = assetID
        self.assetName = assetName
        self.roomID = roomID
        self.category = category
    }
}

/// 【职责说明】：家庭资产信息变更、位置移动、生命周期切换或归档领域事件，供维保/保修/总览模块按需同步。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct AssetUpdatedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "AssetUpdated"
    /// 发生变更的资产 ID。
    public let assetID: UUID
    /// 最新物品名称。
    public let assetName: String
    /// 变更前所属房间 ID。
    public let previousRoomID: UUID?
    /// 变更后所属房间 ID。
    public let newRoomID: UUID?
    /// 变更前生命周期状态。
    public let previousLifecycleState: AssetLifecycleState
    /// 变更后生命周期状态。
    public let newLifecycleState: AssetLifecycleState
    /// 最新归档状态。
    public let isArchived: Bool
    /// 最新标签集合。
    public let tags: [String]
    /// 发生变化的语义字段列表（如 `"roomID"`、`"lifecycleState"`、`"photos"`）。
    public let changedFields: [String]

    /// 【业务意图】：构造资产更新领域事件。
    /// 【边界条件】：字段变更列表可为空，表示常规全量保存。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        assetID: UUID,
        assetName: String,
        previousRoomID: UUID?,
        newRoomID: UUID?,
        previousLifecycleState: AssetLifecycleState,
        newLifecycleState: AssetLifecycleState,
        isArchived: Bool,
        tags: [String],
        changedFields: [String] = []
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.assetID = assetID
        self.assetName = assetName
        self.previousRoomID = previousRoomID
        self.newRoomID = newRoomID
        self.previousLifecycleState = previousLifecycleState
        self.newLifecycleState = newLifecycleState
        self.isArchived = isArchived
        self.tags = tags
        self.changedFields = changedFields
    }
}

/// 【职责说明】：家庭资产被永久删除领域事件，携带关联房间与已清理照片路径供下游模块解除引用或重新估值。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct AssetDeletedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "AssetDeleted"
    /// 已删除的资产唯一标识。
    public let assetID: UUID
    /// 已删除资产名称快照。
    public let assetName: String
    /// 删除前所属房间标识。
    public let roomID: UUID?
    /// 随资产一并清理的照片原图相对路径清单。
    public let removedPhotoPaths: [String]

    /// 【业务意图】：构造资产删除事件。
    /// 【边界条件】：无特殊限制。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        assetID: UUID,
        assetName: String,
        roomID: UUID?,
        removedPhotoPaths: [String] = []
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.assetID = assetID
        self.assetName = assetName
        self.roomID = roomID
        self.removedPhotoPaths = removedPhotoPaths
    }
}

/// 【职责说明】：资产台账多选批量变更领域事件（批量移动房间、批量打标签、批量删除、批量归档）。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct AssetsBatchModifiedEvent: IDomainEvent {
    /// 批量操作动作类型。
    public enum BatchOperationKind: String, Codable, Sendable {
        /// 批量移动至指定空间（或置为未分配）。
        case movedRoom
        /// 批量附加标签。
        case tagged
        /// 批量永久删除。
        case deleted
        /// 批量归档或恢复。
        case archived
    }

    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "AssetsBatchModified"
    /// 批量动作类型。
    public let operationKind: BatchOperationKind
    /// 受影响的全部资产唯一标识集合。
    public let affectedAssetIDs: [UUID]
    /// 批量移动操作的目标房间标识（仅 `.movedRoom` 有意义）。
    public let targetRoomID: UUID?
    /// 批量打标签操作新增的标签列表（仅 `.tagged` 有意义）。
    public let addedTags: [String]

    /// 【业务意图】：构造资产批量操作领域事件。
    /// 【边界条件】：`affectedAssetIDs` 应非空。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        operationKind: BatchOperationKind,
        affectedAssetIDs: [UUID],
        targetRoomID: UUID? = nil,
        addedTags: [String] = []
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.operationKind = operationKind
        self.affectedAssetIDs = affectedAssetIDs
        self.targetRoomID = targetRoomID
        self.addedTags = addedTags
    }
}

/// 【职责说明】：新建家庭房间空间领域事件。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct RoomCreatedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "RoomCreated"
    /// 新建房间标识。
    public let roomID: UUID
    /// 房间名称。
    public let roomName: String
    /// 父级空间标识（如有）。
    public let parentRoomID: UUID?
    /// 房间功能分类。
    public let category: RoomCategory

    /// 【业务意图】：构造房间创建事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        roomID: UUID,
        roomName: String,
        parentRoomID: UUID?,
        category: RoomCategory
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.roomID = roomID
        self.roomName = roomName
        self.parentRoomID = parentRoomID
        self.category = category
    }
}

/// 【职责说明】：家庭房间属性或父级归属变更领域事件。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct RoomUpdatedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "RoomUpdated"
    /// 变更的房间标识。
    public let roomID: UUID
    /// 最新房间名称。
    public let roomName: String
    /// 变更前父级空间标识。
    public let previousParentRoomID: UUID?
    /// 变更后父级空间标识。
    public let newParentRoomID: UUID?
    /// 最新排序权重。
    public let sortOrder: Int

    /// 【业务意图】：构造房间更新事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        roomID: UUID,
        roomName: String,
        previousParentRoomID: UUID?,
        newParentRoomID: UUID?,
        sortOrder: Int
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.roomID = roomID
        self.roomName = roomName
        self.previousParentRoomID = previousParentRoomID
        self.newParentRoomID = newParentRoomID
        self.sortOrder = sortOrder
    }
}

/// 【职责说明】：家庭房间删除领域事件，记录被置为待分配空间的资产与被平滑提升层级的子空间清单。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct RoomDeletedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "RoomDeleted"
    /// 已删除的房间标识。
    public let roomID: UUID
    /// 已删除房间名称快照。
    public let roomName: String
    /// 原本归属该房间现已转为“未分配空间”的资产标识集合。
    public let unassignedAssetIDs: [UUID]
    /// 原本归属该房间现已自动提升父级的子空间标识集合。
    public let reparentedChildRoomIDs: [UUID]

    /// 【业务意图】：构造房间删除完成事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        roomID: UUID,
        roomName: String,
        unassignedAssetIDs: [UUID],
        reparentedChildRoomIDs: [UUID]
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.roomID = roomID
        self.roomName = roomName
        self.unassignedAssetIDs = unassignedAssetIDs
        self.reparentedChildRoomIDs = reparentedChildRoomIDs
    }
}

/// 【职责说明】：家庭房间全局顺序重排领域事件。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct RoomsReorderedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "RoomsReordered"
    /// 按最新展示顺序排列的房间 ID 数组。
    public let orderedRoomIDs: [UUID]

    /// 【业务意图】：构造房间重排序完成事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        orderedRoomIDs: [UUID]
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.orderedRoomIDs = orderedRoomIDs
    }
}

/// 【职责说明】：维保任务完成打卡领域事件，用于触发提醒重置、日志统计、估值折旧关联与完成触觉/动效响应。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenanceTaskCompletedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "MaintenanceTaskCompleted"
    /// 已完成维保任务标识。
    public let taskID: UUID
    /// 本次打卡生成的日志记录标识。
    public let logID: UUID
    /// 推算出的下一次截止日期（如有）。
    public let nextDueDate: Date?
    /// 关联家庭资产标识（可选）。
    public let assetID: UUID?
    /// 维保任务标题快照。
    public let taskTitle: String
    /// 本次维保实际费用（可选，供资产维护成本与估值模块消费）。
    public let cost: MonetaryAmount?
    /// 记录动作类型（正常打卡 / 历史补录）。
    public let logKind: MaintenanceLogKind

    /// 【业务意图】：构造维保打卡完成事件，新增字段置于末尾带默认值以兼容既有调用方。
    /// 【边界条件】：`nextDueDate` 可选。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        taskID: UUID,
        logID: UUID,
        nextDueDate: Date?,
        assetID: UUID? = nil,
        taskTitle: String = "",
        cost: MonetaryAmount? = nil,
        logKind: MaintenanceLogKind = .completed
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.taskID = taskID
        self.logID = logID
        self.nextDueDate = nextDueDate
        self.assetID = assetID
        self.taskTitle = taskTitle
        self.cost = cost
        self.logKind = logKind
    }
}

/// 【职责说明】：维保计划新建/下发领域事件，通知提醒调度、资产详情页与小组件中心刷新排期。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenancePlanCreatedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "MaintenancePlanCreated"
    /// 新建计划标识。
    public let taskID: UUID
    /// 计划标题。
    public let title: String
    /// 关联资产标识（为空表示家庭公共设施/全屋计划）。
    public let assetID: UUID?
    /// 关联房间标识（可选）。
    public let roomID: UUID?
    /// 来源模板编码（可选）。
    public let templateCode: String?
    /// 维保品类。
    public let category: MaintenanceCategory
    /// 下次预计执行日期。
    public let nextDueDate: Date?
    /// 循环周期规则。
    public let recurrenceRule: MaintenanceRecurrenceRule

    /// 【业务意图】：构造维保计划新建事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        taskID: UUID,
        title: String,
        assetID: UUID?,
        roomID: UUID?,
        templateCode: String?,
        category: MaintenanceCategory,
        nextDueDate: Date?,
        recurrenceRule: MaintenanceRecurrenceRule
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.taskID = taskID
        self.title = title
        self.assetID = assetID
        self.roomID = roomID
        self.templateCode = templateCode
        self.category = category
        self.nextDueDate = nextDueDate
        self.recurrenceRule = recurrenceRule
    }
}

/// 【职责说明】：维保计划内容或生命周期状态变更领域事件。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenancePlanUpdatedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "MaintenancePlanUpdated"
    /// 变更的计划标识。
    public let taskID: UUID
    /// 最新计划标题。
    public let title: String
    /// 变更前任务状态。
    public let previousState: MaintenanceTaskState
    /// 变更后任务状态。
    public let newState: MaintenanceTaskState
    /// 最新截止日期。
    public let nextDueDate: Date?

    /// 【业务意图】：构造维保计划更新事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        taskID: UUID,
        title: String,
        previousState: MaintenanceTaskState,
        newState: MaintenanceTaskState,
        nextDueDate: Date?
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.taskID = taskID
        self.title = title
        self.previousState = previousState
        self.newState = newState
        self.nextDueDate = nextDueDate
    }
}

/// 【职责说明】：维保计划永久删除领域事件，通知提醒系统注销队列及关联视图刷新。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenancePlanDeletedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "MaintenancePlanDeleted"
    /// 已删除的任务标识。
    public let taskID: UUID
    /// 任务标题快照。
    public let title: String
    /// 原关联资产标识（可选）。
    public let assetID: UUID?

    /// 【业务意图】：构造维保计划删除事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        taskID: UUID,
        title: String,
        assetID: UUID?
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.taskID = taskID
        self.title = title
        self.assetID = assetID
    }
}

/// 【职责说明】：维保计划当期跳过顺延领域事件。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenancePlanSkippedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "MaintenancePlanSkipped"
    /// 计划标识。
    public let taskID: UUID
    /// 计划标题。
    public let title: String
    /// 顺延前原到期日。
    public let previousDueDate: Date?
    /// 顺延后新到期日。
    public let nextDueDate: Date?
    /// 跳过说明。
    public let reason: String

    /// 【业务意图】：构造跳过顺延事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        taskID: UUID,
        title: String,
        previousDueDate: Date?,
        nextDueDate: Date?,
        reason: String
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.taskID = taskID
        self.title = title
        self.previousDueDate = previousDueDate
        self.nextDueDate = nextDueDate
        self.reason = reason
    }
}

/// 【职责说明】：维保计划手动改期领域事件。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenancePlanRescheduledEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "MaintenancePlanRescheduled"
    /// 计划标识。
    public let taskID: UUID
    /// 计划标题。
    public let title: String
    /// 改期前到期日。
    public let previousDueDate: Date?
    /// 改期后新到期日。
    public let newDueDate: Date

    /// 【业务意图】：构造改期领域事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        taskID: UUID,
        title: String,
        previousDueDate: Date?,
        newDueDate: Date
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.taskID = taskID
        self.title = title
        self.previousDueDate = previousDueDate
        self.newDueDate = newDueDate
    }
}

/// 【职责说明】：维保任务逾期检测告警领域事件，供感官反馈观察者、总览仪表盘与小组件消费。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenancePlanOverdueDetectedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "MaintenancePlanOverdueDetected"
    /// 逾期任务标识。
    public let taskID: UUID
    /// 逾期任务标题。
    public let title: String
    /// 关联资产标识（可选）。
    public let assetID: UUID?
    /// 已逾期天数（正整数）。
    public let overdueDays: Int
    /// 截止日期。
    public let dueDate: Date

    /// 【业务意图】：构造逾期告警领域事件。
    /// 【边界条件】：`overdueDays` 至少为 1。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        taskID: UUID,
        title: String,
        assetID: UUID?,
        overdueDays: Int,
        dueDate: Date
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.taskID = taskID
        self.title = title
        self.assetID = assetID
        self.overdueDays = max(1, overdueDays)
        self.dueDate = dueDate
    }
}

/// 【职责说明】：维保模板库变更领域事件（新增、编辑、启停、删除、恢复内置）。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MaintenanceTemplateChangedEvent: IDomainEvent {
    /// 模板变更动作类型。
    public enum ChangeKind: String, Codable, Sendable {
        case created
        case updated
        case toggled
        case deleted
        case restored
    }

    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "MaintenanceTemplateChanged"
    /// 模板唯一标识。
    public let templateID: UUID
    /// 模板工程编码。
    public let code: String
    /// 模板标题。
    public let title: String
    /// 变更类型。
    public let changeKind: ChangeKind

    /// 【业务意图】：构造模板变更事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        templateID: UUID,
        code: String,
        title: String,
        changeKind: ChangeKind
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.templateID = templateID
        self.code = code
        self.title = title
        self.changeKind = changeKind
    }
}

/// 【职责说明】：保修状态变化领域事件，用于临期提醒、总览健康度或理赔追踪视图刷新。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyStatusChangedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "WarrantyStatusChanged"
    /// 保修记录标识。
    public let warrantyID: UUID
    /// 关联资产标识。
    public let assetID: UUID
    /// 变更后的最新状态。
    public let newState: WarrantyCoverageState
    /// 变更前状态（可选，向后兼容）。
    public let previousState: WarrantyCoverageState?
    /// 承保方名称快照。
    public let providerName: String
    /// 剩余保障天数（可选）。
    public let remainingDays: Int?

    /// 【业务意图】：构造保修状态变化事件，新增字段置末并带默认值保持兼容。
    /// 【边界条件】：无特殊约束。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        warrantyID: UUID,
        assetID: UUID,
        newState: WarrantyCoverageState,
        previousState: WarrantyCoverageState? = nil,
        providerName: String = "",
        remainingDays: Int? = nil
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.warrantyID = warrantyID
        self.assetID = assetID
        self.newState = newState
        self.previousState = previousState
        self.providerName = providerName
        self.remainingDays = remainingDays
    }
}

/// 【职责说明】：保修档案新建登记领域事件，通知提醒调度、资产详情页与总览仪表盘更新。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyCreatedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "WarrantyCreated"
    /// 新建保修档案标识。
    public let warrantyID: UUID
    /// 关联家庭资产标识。
    public let assetID: UUID
    /// 承保方名称。
    public let providerName: String
    /// 保障类型。
    public let coverageType: WarrantyCoverageType
    /// 推算保修到期日。
    public let expirationDate: Date
    /// 初始评估状态。
    public let coverageState: WarrantyCoverageState

    /// 【业务意图】：构造保修创建领域事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        warrantyID: UUID,
        assetID: UUID,
        providerName: String,
        coverageType: WarrantyCoverageType,
        expirationDate: Date,
        coverageState: WarrantyCoverageState
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.warrantyID = warrantyID
        self.assetID = assetID
        self.providerName = providerName
        self.coverageType = coverageType
        self.expirationDate = expirationDate
        self.coverageState = coverageState
    }
}

/// 【职责说明】：保修档案内容变更领域事件，通知本地通知中心与相关视图重算状态。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyUpdatedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "WarrantyUpdated"
    /// 更新的保修档案标识。
    public let warrantyID: UUID
    /// 关联资产标识。
    public let assetID: UUID
    /// 承保方名称。
    public let providerName: String
    /// 变更前状态。
    public let previousState: WarrantyCoverageState
    /// 变更后状态。
    public let newState: WarrantyCoverageState
    /// 更新后到期日。
    public let expirationDate: Date

    /// 【业务意图】：构造保修更新领域事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        warrantyID: UUID,
        assetID: UUID,
        providerName: String,
        previousState: WarrantyCoverageState,
        newState: WarrantyCoverageState,
        expirationDate: Date
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.warrantyID = warrantyID
        self.assetID = assetID
        self.providerName = providerName
        self.previousState = previousState
        self.newState = newState
        self.expirationDate = expirationDate
    }
}

/// 【职责说明】：保修档案删除领域事件，用于注销本地通知队列并通知关联资产解除主保修引用。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyDeletedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "WarrantyDeleted"
    /// 已删除的保修记录标识。
    public let warrantyID: UUID
    /// 关联资产标识。
    public let assetID: UUID
    /// 承保方名称快照。
    public let providerName: String

    /// 【业务意图】：构造保修删除领域事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        warrantyID: UUID,
        assetID: UUID,
        providerName: String
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.warrantyID = warrantyID
        self.assetID = assetID
        self.providerName = providerName
    }
}

/// 【职责说明】：保修延保办理完成领域事件，记录追加保障月数与新到期日。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyExtendedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "WarrantyExtended"
    /// 保修记录标识。
    public let warrantyID: UUID
    /// 关联资产标识。
    public let assetID: UUID
    /// 本次追加延保月数。
    public let addedMonths: Int
    /// 延保后的最新到期日。
    public let newExpirationDate: Date
    /// 延保后的最新保障状态。
    public let newState: WarrantyCoverageState

    /// 【业务意图】：构造延保事件。
    /// 【边界条件】：`addedMonths` 为正整数。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        warrantyID: UUID,
        assetID: UUID,
        addedMonths: Int,
        newExpirationDate: Date,
        newState: WarrantyCoverageState
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.warrantyID = warrantyID
        self.assetID = assetID
        self.addedMonths = addedMonths
        self.newExpirationDate = newExpirationDate
        self.newState = newState
    }
}

/// 【职责说明】：售后报修记录登记或变更领域事件，用于售后留痕同步、TCO 成本汇总与多感官反馈。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyClaimRecordedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "WarrantyClaimRecorded"
    /// 所属保修档案标识。
    public let warrantyID: UUID
    /// 关联资产标识。
    public let assetID: UUID
    /// 报修记录标识。
    public let claimID: UUID
    /// 报修当前状态。
    public let status: WarrantyClaimStatus
    /// 本次报修自付费用（可选）。
    public let cost: MonetaryAmount?
    /// 维修商名称（可选）。
    public let repairVendor: String
    /// 本次更换零件数量。
    public let replacedPartsCount: Int

    /// 【业务意图】：构造报修记录变更领域事件。
    /// 【边界条件】：新增字段置末并带默认值，保持既往调用方兼容。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        warrantyID: UUID,
        assetID: UUID,
        claimID: UUID,
        status: WarrantyClaimStatus,
        cost: MonetaryAmount? = nil,
        repairVendor: String = "",
        replacedPartsCount: Int = 0
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.warrantyID = warrantyID
        self.assetID = assetID
        self.claimID = claimID
        self.status = status
        self.cost = cost
        self.repairVendor = repairVendor
        self.replacedPartsCount = max(0, replacedPartsCount)
    }
}

/// 【职责说明】：保修进入 30 天临期预警窗口领域事件，通知总览雷达与感官观察者提示用户续保或检修。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyExpiringSoonDetectedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "WarrantyExpiringSoonDetected"
    /// 临期保修记录标识。
    public let warrantyID: UUID
    /// 关联资产标识。
    public let assetID: UUID
    /// 承保方名称。
    public let providerName: String
    /// 距离过期剩余天数（0...180）。
    public let remainingDays: Int
    /// 保修到期日。
    public let expirationDate: Date

    /// 【业务意图】：构造保修临期预警事件。
    /// 【边界条件】：`remainingDays` 钳位非负。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        warrantyID: UUID,
        assetID: UUID,
        providerName: String,
        remainingDays: Int,
        expirationDate: Date
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.warrantyID = warrantyID
        self.assetID = assetID
        self.providerName = providerName
        self.remainingDays = max(0, remainingDays)
        self.expirationDate = expirationDate
    }
}

/// 【职责说明】：保修已正式过期领域事件，供总览健康度、本地提醒清理与后续续保推荐消费。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyExpiredDetectedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "WarrantyExpiredDetected"
    /// 已过期保修记录标识。
    public let warrantyID: UUID
    /// 关联资产标识。
    public let assetID: UUID
    /// 承保方名称。
    public let providerName: String
    /// 保修截止日期。
    public let expirationDate: Date
    /// 已过期天数（正整数）。
    public let expiredDays: Int

    /// 【业务意图】：构造保修到期事件。
    /// 【边界条件】：`expiredDays` 钳位至少为 1。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        warrantyID: UUID,
        assetID: UUID,
        providerName: String,
        expirationDate: Date,
        expiredDays: Int
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.warrantyID = warrantyID
        self.assetID = assetID
        self.providerName = providerName
        self.expirationDate = expirationDate
        self.expiredDays = max(1, expiredDays)
    }
}

/// 【职责说明】：同一订单多件物品批量登记保修完成领域事件。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantiesBatchCreatedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "WarrantiesBatchCreated"
    /// 共享订单编号（可选）。
    public let orderNumber: String
    /// 本次批量生成的保修记录 ID 集合。
    public let warrantyIDs: [UUID]
    /// 关联的资产 ID 集合。
    public let assetIDs: [UUID]
    /// 批量创建条数。
    public let count: Int

    /// 【业务意图】：构造同订单批量保修创建事件。
    /// 【边界条件】：`count` 与数组长度一致。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        orderNumber: String,
        warrantyIDs: [UUID],
        assetIDs: [UUID]
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.orderNumber = orderNumber
        self.warrantyIDs = warrantyIDs
        self.assetIDs = assetIDs
        self.count = warrantyIDs.count
    }
}

/// 【职责说明】：家庭文档归档完成领域事件，用于文档库索引刷新、维保/保修双向联动与保险导出清单同步。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct DocumentArchivedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "DocumentArchived"
    /// 文档元信息标识。
    public let documentID: UUID
    /// 文档归档分类。
    public let documentType: DocumentKind
    /// 文档标题快照。
    public let title: String
    /// 关联资产标识（可选）。
    public let linkedAssetID: UUID?
    /// 关联保修记录标识（可选）。
    public let linkedWarrantyID: UUID?
    /// 关联维保日志标识（可选）。
    public let linkedMaintenanceLogID: UUID?

    /// 【业务意图】：构造文档归档完成事件，新增字段置于末尾带默认值以兼容既往调用方。
    /// 【边界条件】：无特殊约束。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        documentID: UUID,
        documentType: DocumentKind,
        title: String = "",
        linkedAssetID: UUID? = nil,
        linkedWarrantyID: UUID? = nil,
        linkedMaintenanceLogID: UUID? = nil
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.documentID = documentID
        self.documentType = documentType
        self.title = title
        self.linkedAssetID = linkedAssetID
        self.linkedWarrantyID = linkedWarrantyID
        self.linkedMaintenanceLogID = linkedMaintenanceLogID
    }
}

/// 【职责说明】：家庭文档元信息更新或原件二进制替换领域事件。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct DocumentUpdatedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "DocumentUpdated"
    /// 文档元信息标识。
    public let documentID: UUID
    /// 更新后文档归档分类。
    public let documentType: DocumentKind
    /// 更新后文档标题。
    public let title: String
    /// 是否同时替换了沙盒物理原件文件。
    public let didReplaceBinary: Bool

    /// 【业务意图】：构造文档更新领域事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        documentID: UUID,
        documentType: DocumentKind,
        title: String,
        didReplaceBinary: Bool = false
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.documentID = documentID
        self.documentType = documentType
        self.title = title
        self.didReplaceBinary = didReplaceBinary
    }
}

/// 【职责说明】：家庭文档移除领域事件，通知维保时间轴、保修面板与文档列表刷新关联状态。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct DocumentDeletedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "DocumentDeleted"
    /// 被删除的文档标识。
    public let documentID: UUID
    /// 文档标题快照。
    public let title: String
    /// 原关联资产标识。
    public let linkedAssetID: UUID?
    /// 原关联维保日志标识。
    public let linkedMaintenanceLogID: UUID?

    /// 【业务意图】：构造文档删除领域事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        documentID: UUID,
        title: String,
        linkedAssetID: UUID? = nil,
        linkedMaintenanceLogID: UUID? = nil
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.documentID = documentID
        self.title = title
        self.linkedAssetID = linkedAssetID
        self.linkedMaintenanceLogID = linkedMaintenanceLogID
    }
}

/// 【职责说明】：文档进入到期提醒窗口领域事件，供多感官观察者与总览预警刷新消费。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct DocumentExpiringSoonDetectedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "DocumentExpiringSoonDetected"
    /// 文档唯一标识。
    public let documentID: UUID
    /// 文档标题。
    public let title: String
    /// 文档归档分类。
    public let documentType: DocumentKind
    /// 文档到期日期。
    public let expirationDate: Date
    /// 距离到期剩余自然日天数。
    public let remainingDays: Int
    /// 关联资产标识（可选）。
    public let linkedAssetID: UUID?

    /// 【业务意图】：构造文档临期预警事件。
    /// 【边界条件】：`remainingDays` 钳位非负。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        documentID: UUID,
        title: String,
        documentType: DocumentKind,
        expirationDate: Date,
        remainingDays: Int,
        linkedAssetID: UUID? = nil
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.documentID = documentID
        self.title = title
        self.documentType = documentType
        self.expirationDate = expirationDate
        self.remainingDays = max(0, remainingDays)
        self.linkedAssetID = linkedAssetID
    }
}

/// 【职责说明】：文档已过期领域事件，用于通知总览雷达提示续签或替换归档。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct DocumentExpiredDetectedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "DocumentExpiredDetected"
    /// 文档唯一标识。
    public let documentID: UUID
    /// 文档标题。
    public let title: String
    /// 文档归档分类。
    public let documentType: DocumentKind
    /// 文档到期日期。
    public let expirationDate: Date
    /// 已过期天数（至少为 1）。
    public let expiredDays: Int
    /// 关联资产标识（可选）。
    public let linkedAssetID: UUID?

    /// 【业务意图】：构造文档过期事件。
    /// 【边界条件】：`expiredDays` 钳位至少为 1。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        documentID: UUID,
        title: String,
        documentType: DocumentKind,
        expirationDate: Date,
        expiredDays: Int,
        linkedAssetID: UUID? = nil
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.documentID = documentID
        self.title = title
        self.documentType = documentType
        self.expirationDate = expirationDate
        self.expiredDays = max(1, expiredDays)
        self.linkedAssetID = linkedAssetID
    }
}

/// 【职责说明】：家庭资产清单或保险估值报告导出文件格式枚举。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum ValuationExportFileFormat: String, Codable, Sendable {
    /// 工业蓝图 A4 PDF 文档。
    case pdf
    /// 带 UTF-8 BOM 的 RFC 4180 CSV 电子表格。
    case csv

    /// 文件标准扩展名。
    public var fileExtension: String {
        rawValue
    }
}

/// 【职责说明】：家庭资产清单或保险估值报告导出种类枚举。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum ValuationExportReportKind: String, Codable, Sendable, CaseIterable, Identifiable {
    /// 家庭资产清单 PDF。
    case assetInventory
    /// 家庭资产清单 CSV。
    case assetInventoryCSV
    /// 保险估值报告 PDF（含建议投保总额、分项明细与凭证附件引用页）。
    case insuranceValuationReport
    /// 保险估值与全生命周期 TCO 报告 PDF（兼容第 6 步入口）。
    case insuranceTCO

    /// 唯一标识。
    public var id: String { rawValue }

    /// 【业务意图】：返回对应导出报告的文件格式（PDF 或 CSV）。
    /// 【边界条件】：覆盖全部枚举分支。
    /// 【副作用说明】：无副作用。
    public var fileFormat: ValuationExportFileFormat {
        switch self {
        case .assetInventoryCSV:
            return .csv
        case .assetInventory, .insuranceValuationReport, .insuranceTCO:
            return .pdf
        }
    }

    /// 【业务意图】：返回导出报告中文展示标题。
    /// 【边界条件】：覆盖全部枚举分支。
    /// 【副作用说明】：无副作用。
    public var displayName: String {
        switch self {
        case .assetInventory: return "家庭资产清单 (PDF)"
        case .assetInventoryCSV: return "家庭资产清单 (CSV)"
        case .insuranceValuationReport: return "保险估值报告 (PDF)"
        case .insuranceTCO: return "保险估值与 TCO 报告 (PDF)"
        }
    }

    /// 【业务意图】：返回图纸工程短码。
    /// 【边界条件】：覆盖全部枚举分支。
    /// 【副作用说明】：无副作用。
    public var shortCode: String {
        switch self {
        case .assetInventory: return "INV-PDF"
        case .assetInventoryCSV: return "INV-CSV"
        case .insuranceValuationReport: return "INS-VAL"
        case .insuranceTCO: return "INS-TCO"
        }
    }

    /// 导出工作室向导默认呈现的核心三种导出类型。
    public static let studioPrimaryKinds: [ValuationExportReportKind] = [
        .assetInventory,
        .assetInventoryCSV,
        .insuranceValuationReport
    ]
}

/// 【职责说明】：资产清单或保险估值报告生成导出领域事件，触发多感官反馈与总览联动。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct ValuationReportExportedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "ValuationReportExported"
    /// 导出报告类型。
    public let reportKind: ValuationExportReportKind
    /// 纳入报告的资产件数。
    public let assetCount: Int
    /// 全屋当前估算残值总计。
    public let totalResidual: MonetaryAmount
    /// 全屋全生命周期净持有成本 TCO 总计。
    public let totalTCO: MonetaryAmount
    /// 导出文件格式（PDF / CSV）。
    public let fileFormat: ValuationExportFileFormat
    /// 全屋重置成本总计（可选，向后兼容）。
    public let totalReplacementCost: MonetaryAmount?
    /// 全屋建议投保总额（可选，向后兼容）。
    public let recommendedInsuredTotal: MonetaryAmount?
    /// 生成产物体积字节数。
    public let fileSizeBytes: Int64

    /// 【业务意图】：构造估值报告导出事件，新增字段置末并带默认值保持兼容。
    /// 【边界条件】：`assetCount` 与 `fileSizeBytes` 钳位非负。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        reportKind: ValuationExportReportKind,
        assetCount: Int,
        totalResidual: MonetaryAmount,
        totalTCO: MonetaryAmount,
        fileFormat: ValuationExportFileFormat? = nil,
        totalReplacementCost: MonetaryAmount? = nil,
        recommendedInsuredTotal: MonetaryAmount? = nil,
        fileSizeBytes: Int64 = 0
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.reportKind = reportKind
        self.assetCount = max(0, assetCount)
        self.totalResidual = totalResidual
        self.totalTCO = totalTCO
        self.fileFormat = fileFormat ?? reportKind.fileFormat
        self.totalReplacementCost = totalReplacementCost
        self.recommendedInsuredTotal = recommendedInsuredTotal
        self.fileSizeBytes = max(0, fileSizeBytes)
    }
}

/// 【职责说明】：家庭资产估值快照定格落库领域事件，用于通知总览仪表盘刷新走势与多感官反馈。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct ValuationSnapshotCapturedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "ValuationSnapshotCaptured"
    /// 快照唯一标识。
    public let snapshotID: UUID
    /// 报表流水号。
    public let reportCode: String
    /// 纳入快照的资产数量。
    public let assetCount: Int
    /// 取得成本合计。
    public let totalOriginal: MonetaryAmount
    /// 当前残值合计。
    public let totalResidual: MonetaryAmount
    /// 重置成本合计。
    public let totalReplacement: MonetaryAmount
    /// 建议投保总额。
    public let recommendedInsuredTotal: MonetaryAmount
    /// 快照备注。
    public let note: String

    /// 【业务意图】：构造估值快照定格领域事件。
    /// 【边界条件】：`assetCount` 非负。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        snapshotID: UUID,
        reportCode: String,
        assetCount: Int,
        totalOriginal: MonetaryAmount,
        totalResidual: MonetaryAmount,
        totalReplacement: MonetaryAmount,
        recommendedInsuredTotal: MonetaryAmount,
        note: String = ""
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.snapshotID = snapshotID
        self.reportCode = reportCode
        self.assetCount = max(0, assetCount)
        self.totalOriginal = totalOriginal
        self.totalResidual = totalResidual
        self.totalReplacement = totalReplacement
        self.recommendedInsuredTotal = recommendedInsuredTotal
        self.note = note
    }
}

/// 【职责说明】：家庭资产估值快照删除领域事件，通知总览仪表盘与历史走势列表同步刷新。
/// 【设计模式】：观察者模式 (Observer) 的消息载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct ValuationSnapshotDeletedEvent: IDomainEvent {
    public let eventID: UUID
    public let occurredAt: Date
    public let eventName: String = "ValuationSnapshotDeleted"
    /// 被删除的快照唯一标识。
    public let snapshotID: UUID
    /// 原快照报表流水号。
    public let reportCode: String

    /// 【业务意图】：构造估值快照删除领域事件。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        eventID: UUID = UUID(),
        occurredAt: Date,
        snapshotID: UUID,
        reportCode: String
    ) {
        self.eventID = eventID
        self.occurredAt = occurredAt
        self.snapshotID = snapshotID
        self.reportCode = reportCode
    }
}
