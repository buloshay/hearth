import Foundation

/// 【职责说明】：新建家庭房间命令，执行创建、层级校验与领域事件发布，并支持原子撤销移除。
/// 【设计模式】：命令模式 (Command)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct CreateRoomCommand: IHearthCommand {
    public let commandName: String = "CreateRoom"
    public let completionHapticCue: HapticCue? = .blueprintSnap

    private let room: RoomEntity
    private let ledgerService: any IAssetLedgerService

    /// 【业务意图】：构造新建房间命令。
    /// 【边界条件】：传入完整 `RoomEntity` 草稿，名称等规则由 `ledgerService` 统一校验。
    /// 【副作用说明】：无立即副作用。
    public init(room: RoomEntity, ledgerService: any IAssetLedgerService) {
        self.room = room
        self.ledgerService = ledgerService
    }

    /// 【业务意图】：执行房间创建并发布 `RoomCreatedEvent`。
    /// 【边界条件】：校验失败抛出 `HearthError.invalidInput`。
    /// 【副作用说明】：写入房间仓储并广播领域事件。
    public func execute() async throws {
        _ = try await ledgerService.createRoom(room)
    }

    /// 【业务意图】：撤销创建操作，将对应房间安全移除。
    /// 【边界条件】：若房间已被删除则抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除房间并广播 `RoomDeletedEvent`。
    public func undo() async throws {
        try await ledgerService.deleteRoom(id: room.id)
    }
}

/// 【职责说明】：编辑家庭房间属性与层级关系的可撤销命令，保存修改前后快照以支持无损回退。
/// 【设计模式】：命令模式 (Command)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct UpdateRoomCommand: IHearthCommand {
    public let commandName: String = "UpdateRoom"
    public let completionHapticCue: HapticCue? = .blueprintSnap

    private let before: RoomEntity
    private let after: RoomEntity
    private let ledgerService: any IAssetLedgerService

    /// 【业务意图】：注入编辑前后房间快照构造更新命令。
    /// 【边界条件】：`before.id` 应与 `after.id` 一致。
    /// 【副作用说明】：无立即副作用。
    public init(before: RoomEntity, after: RoomEntity, ledgerService: any IAssetLedgerService) {
        self.before = before
        self.after = after
        self.ledgerService = ledgerService
    }

    /// 【业务意图】：应用修改后的房间属性并执行层级校验。
    /// 【边界条件】：形成循环或超深时拒绝执行并保持原状。
    /// 【副作用说明】：更新房间仓储并广播 `RoomUpdatedEvent`。
    public func execute() async throws {
        _ = try await ledgerService.updateRoom(after)
    }

    /// 【业务意图】：撤销编辑，恢复修改前的房间属性与父子归属。
    /// 【边界条件】：若房间已删除则无法恢复。
    /// 【副作用说明】：更新房间仓储并广播 `RoomUpdatedEvent`。
    public func undo() async throws {
        _ = try await ledgerService.updateRoom(before)
    }
}

/// 【职责说明】：删除家庭房间命令，执行时安全解绑资产并提升子空间，撤销时完整复原房间、原直接子空间父级与原属资产关联。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct DeleteRoomCommand: IHearthCommand {
    public let commandName: String = "DeleteRoom"
    public let completionHapticCue: HapticCue? = .destructiveAlert

    private let room: RoomEntity
    private let directChildrenBeforeDelete: [RoomEntity]
    private let affectedAssetIDs: [UUID]
    private let ledgerService: any IAssetLedgerService
    private let roomRepository: any IRoomRepository
    private let assetRepository: any IAssetRepository
    private let eventBus: any IDomainEventBus
    private let clock: any IClock
    private let idGenerator: any IIDGenerator

    /// 【业务意图】：捕获删除前的空间快照、直接子空间及受影响资产 ID 清单构造删除命令。
    /// 【边界条件】：应由调用方在执行前从当前快照读取 `directChildrenBeforeDelete` 与 `affectedAssetIDs`。
    /// 【副作用说明】：无立即副作用。
    public init(
        room: RoomEntity,
        directChildrenBeforeDelete: [RoomEntity],
        affectedAssetIDs: [UUID],
        ledgerService: any IAssetLedgerService,
        roomRepository: any IRoomRepository,
        assetRepository: any IAssetRepository,
        eventBus: any IDomainEventBus,
        clock: any IClock,
        idGenerator: any IIDGenerator
    ) {
        self.room = room
        self.directChildrenBeforeDelete = directChildrenBeforeDelete
        self.affectedAssetIDs = affectedAssetIDs
        self.ledgerService = ledgerService
        self.roomRepository = roomRepository
        self.assetRepository = assetRepository
        self.eventBus = eventBus
        self.clock = clock
        self.idGenerator = idGenerator
    }

    /// 【业务意图】：委托领域编排服务删除房间并置空所属资产 `roomID`、平滑提升子空间层级。
    /// 【边界条件】：房间不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：写入子空间更新、清理资产外键、移除房间并广播 `RoomDeletedEvent`。
    public func execute() async throws {
        try await ledgerService.deleteRoom(id: room.id)
    }

    /// 【业务意图】：无损撤销房间删除，重新建回房间、恢复子空间原有的 `parentRoomID` 并重新绑定受影响的资产。
    /// 【边界条件】：若原本受影响资产本身已被用户单独删除，`moveAssets` 会安全跳过缺失条目。
    /// 【副作用说明】：恢复持久化状态并发布 `RoomCreatedEvent`。
    public func undo() async throws {
        let now = clock.now()
        try await roomRepository.save(room)
        if !directChildrenBeforeDelete.isEmpty {
            try await roomRepository.saveBatch(directChildrenBeforeDelete)
        }
        if !affectedAssetIDs.isEmpty {
            try await assetRepository.moveAssets(ids: affectedAssetIDs, toRoomID: room.id, updatedAt: now)
        }
        await eventBus.publish(
            RoomCreatedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                roomID: room.id,
                roomName: room.name,
                parentRoomID: room.parentRoomID,
                category: room.category
            )
        )
    }
}

/// 【职责说明】：新建家庭资产台账命令，执行创建并广播 `AssetRegisteredEvent`，支持一键撤销。
/// 【设计模式】：命令模式 (Command)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct CreateAssetCommand: IHearthCommand {
    public let commandName: String = "CreateAsset"
    public let completionHapticCue: HapticCue? = .blueprintSnap

    private let asset: AssetEntity
    private let ledgerService: any IAssetLedgerService
    private let assetRepository: any IAssetRepository
    private let eventBus: any IDomainEventBus
    private let clock: any IClock
    private let idGenerator: any IIDGenerator

    /// 【业务意图】：构造新建资产命令。
    /// 【边界条件】：名称与金额/寿命校验在执行阶段由 `ledgerService` 完成。
    /// 【副作用说明】：无立即副作用。
    public init(
        asset: AssetEntity,
        ledgerService: any IAssetLedgerService,
        assetRepository: any IAssetRepository,
        eventBus: any IDomainEventBus,
        clock: any IClock,
        idGenerator: any IIDGenerator
    ) {
        self.asset = asset
        self.ledgerService = ledgerService
        self.assetRepository = assetRepository
        self.eventBus = eventBus
        self.clock = clock
        self.idGenerator = idGenerator
    }

    /// 【业务意图】：校验并写入新资产并发布 `AssetRegisteredEvent`。
    /// 【边界条件】：名称为空或负金额时抛出 `HearthError.invalidInput`。
    /// 【副作用说明】：写入资产仓储并发布领域事件。
    public func execute() async throws {
        _ = try await ledgerService.createAsset(asset)
    }

    /// 【业务意图】：撤销新建资产，仅移除数据库记录而保留本地照片沙盒文件以保证可随时 Redo 重做。
    /// 【边界条件】：记录不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除持久化记录并广播 `AssetDeletedEvent`。
    public func undo() async throws {
        try await assetRepository.delete(id: asset.id)
        await eventBus.publish(
            AssetDeletedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: clock.now(),
                assetID: asset.id,
                assetName: asset.name,
                roomID: asset.roomID,
                removedPhotoPaths: []
            )
        )
    }
}

/// 【职责说明】：更新家庭资产台账（含状态切换、归档与属性修改）的可撤销命令，保存变更前后完整实体快照。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct UpdateAssetCommand: IHearthCommand {
    public let commandName: String = "UpdateAsset"
    public let completionHapticCue: HapticCue? = .blueprintSnap

    private let before: AssetEntity
    private let after: AssetEntity
    private let ledgerService: any IAssetLedgerService
    private let assetRepository: any IAssetRepository
    private let eventBus: any IDomainEventBus
    private let clock: any IClock
    private let idGenerator: any IIDGenerator

    /// 【业务意图】：使用变更前后资产快照构造更新命令。
    /// 【边界条件】：执行时经由 `ledgerService` 强制校对生命周期状态机流转规则。
    /// 【副作用说明】：无立即副作用。
    public init(
        before: AssetEntity,
        after: AssetEntity,
        ledgerService: any IAssetLedgerService,
        assetRepository: any IAssetRepository,
        eventBus: any IDomainEventBus,
        clock: any IClock,
        idGenerator: any IIDGenerator
    ) {
        self.before = before
        self.after = after
        self.ledgerService = ledgerService
        self.assetRepository = assetRepository
        self.eventBus = eventBus
        self.clock = clock
        self.idGenerator = idGenerator
    }

    /// 【业务意图】：提交更新后的资产实体（支持生命周期状态机流转拦截）。
    /// 【边界条件】：非法状态流转抛出 `HearthError.invalidStateTransition`。
    /// 【副作用说明】：写入资产仓储并广播 `AssetUpdatedEvent`。
    public func execute() async throws {
        _ = try await ledgerService.updateAsset(after)
    }

    /// 【业务意图】：回滚恢复至变更前的资产快照（包括从终态 `retired` 撤销误操作）。
    /// 【边界条件】：直写仓储以绕过不可逆终态限制，仅用于明确的 Undo 回滚场景。
    /// 【副作用说明】：恢复持久化状态并广播 `AssetUpdatedEvent`。
    public func undo() async throws {
        try await assetRepository.save(before)
        await eventBus.publish(
            AssetUpdatedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: clock.now(),
                assetID: before.id,
                assetName: before.name,
                previousRoomID: after.roomID,
                newRoomID: before.roomID,
                previousLifecycleState: after.lifecycleState,
                newLifecycleState: before.lifecycleState,
                isArchived: before.isArchived,
                tags: before.tags,
                changedFields: ["undo"]
            )
        )
    }
}

/// 【职责说明】：删除单件家庭资产的可撤销命令，在删除前捕获保修记录快照以便撤销时一并恢复，同时保留沙盒照片以支撑重做。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct DeleteAssetCommand: IHearthCommand {
    public let commandName: String = "DeleteAsset"
    public let completionHapticCue: HapticCue? = .destructiveAlert

    private let asset: AssetEntity
    private let linkedWarranties: [WarrantyRecordEntity]
    private let assetRepository: any IAssetRepository
    private let warrantyRepository: any IWarrantyRepository
    private let eventBus: any IDomainEventBus
    private let clock: any IClock
    private let idGenerator: any IIDGenerator

    /// 【业务意图】：注入待删除资产及其关联保修快照构造删除命令。
    /// 【边界条件】：由于持久化模型对保修设置了 `.cascade` 级联删除，必须提前捕获 `linkedWarranties` 以确保撤销无损。
    /// 【副作用说明】：无立即副作用。
    public init(
        asset: AssetEntity,
        linkedWarranties: [WarrantyRecordEntity],
        assetRepository: any IAssetRepository,
        warrantyRepository: any IWarrantyRepository,
        eventBus: any IDomainEventBus,
        clock: any IClock,
        idGenerator: any IIDGenerator
    ) {
        self.asset = asset
        self.linkedWarranties = linkedWarranties
        self.assetRepository = assetRepository
        self.warrantyRepository = warrantyRepository
        self.eventBus = eventBus
        self.clock = clock
        self.idGenerator = idGenerator
    }

    /// 【业务意图】：从仓储删除资产并广播 `AssetDeletedEvent`。
    /// 【边界条件】：记录不存在时抛出 `HearthError.recordNotFound`；沙盒照片保留以支撑后续撤销重做。
    /// 【副作用说明】：移除数据库记录（含级联保修单）并发布领域事件。
    public func execute() async throws {
        try await assetRepository.delete(id: asset.id)
        await eventBus.publish(
            AssetDeletedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: clock.now(),
                assetID: asset.id,
                assetName: asset.name,
                roomID: asset.roomID,
                removedPhotoPaths: []
            )
        )
    }

    /// 【业务意图】：撤销资产删除，还原资产档案与其名下关联保修记录并发布 `AssetRegisteredEvent`。
    /// 【边界条件】：幂等写入资产与保修单仓储。
    /// 【副作用说明】：恢复本地持久化数据并广播领域事件。
    public func undo() async throws {
        try await assetRepository.save(asset)
        for warranty in linkedWarranties {
            try await warrantyRepository.save(warranty)
        }
        await eventBus.publish(
            AssetRegisteredEvent(
                eventID: idGenerator.nextID(),
                occurredAt: clock.now(),
                assetID: asset.id,
                assetName: asset.name,
                roomID: asset.roomID,
                category: asset.category
            )
        )
    }
}

/// 【职责说明】：家庭房间展示顺序重排命令，保存重排前后房间 ID 序列以支持原子撤销与重做。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct ReorderRoomsCommand: IHearthCommand {
    public let commandName: String = "ReorderRooms"
    public let completionHapticCue: HapticCue? = .blueprintSnap

    private let previousOrderedIDs: [UUID]
    private let newOrderedIDs: [UUID]
    private let ledgerService: any IAssetLedgerService

    /// 【业务意图】：构造房间重排可撤销命令。
    /// 【边界条件】：传入重排前后的完整房间 ID 顺序数组；空数组在执行时由服务层安全跳过。
    /// 【副作用说明】：无立即副作用。
    public init(
        previousOrderedIDs: [UUID],
        newOrderedIDs: [UUID],
        ledgerService: any IAssetLedgerService
    ) {
        self.previousOrderedIDs = previousOrderedIDs
        self.newOrderedIDs = newOrderedIDs
        self.ledgerService = ledgerService
    }

    /// 【业务意图】：持久化新房间排序权重并广播 `RoomsReorderedEvent`。
    /// 【边界条件】：空数组安全跳过。
    /// 【副作用说明】：更新房间仓储 `sortOrder` 并发布领域事件。
    public func execute() async throws {
        try await ledgerService.reorderRooms(orderedIDs: newOrderedIDs)
    }

    /// 【业务意图】：撤销房间重排，将房间排序恢复为操作前顺序并广播 `RoomsReorderedEvent`。
    /// 【边界条件】：若原数组为空则安全跳过；已删除的房间会被仓储层安全忽略。
    /// 【副作用说明】：恢复房间仓储 `sortOrder` 并发布领域事件。
    public func undo() async throws {
        try await ledgerService.reorderRooms(orderedIDs: previousOrderedIDs)
    }
}
