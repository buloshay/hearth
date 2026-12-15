import Foundation

/// 【职责说明】：资产台账业务编排服务抽象契约，统一封装物品与房间的增删改、批量操作、层级校对、照片清理与领域事件广播。
/// 【设计模式】：外观模式 (Facade) + 观察者发布端。
/// 【设计原则】：遵循单一职责原则(SRP)、接口隔离原则(ISP)与依赖倒置原则(DIP)，表现层禁止直接零散操作多个仓储与事件总线。
public protocol IAssetLedgerService: Sendable {
    /// 【业务意图】：新建并持久化物品台账，同时广播 `AssetRegisteredEvent`。
    /// 【边界条件】：校验物品名称非空与寿命/金额合法性。
    /// 【副作用说明】：写入资产仓储并发布领域事件。
    func createAsset(_ draft: AssetEntity) async throws -> AssetEntity

    /// 【业务意图】：更新现有物品台账，校验状态机流转合法性、清理被移除的照片沙盒文件，并广播 `AssetUpdatedEvent`。
    /// 【边界条件】：目标不存在时抛出 `HearthError.recordNotFound`；非法状态迁移抛出 `HearthError.invalidStateTransition`。
    /// 【副作用说明】：更新资产仓储、按需删除旧照片磁盘文件并发布领域事件。
    func updateAsset(_ updated: AssetEntity) async throws -> AssetEntity

    /// 【业务意图】：执行单件资产生命周期状态迁移（经过 `IFiniteState` 状态机矩阵校验）。
    /// 【边界条件】：终态 `retired` 不可逆；目标与当前相同时幂等返回。
    /// 【副作用说明】：更新资产仓储并发布 `AssetUpdatedEvent`。
    func transitionLifecycle(assetID: UUID, to newState: AssetLifecycleState) async throws -> AssetEntity

    /// 【业务意图】：归档或恢复指定资产记录，并记录归档时间。
    /// 【边界条件】：状态未变化时幂等返回。
    /// 【副作用说明】：更新资产仓储并发布 `AssetUpdatedEvent`。
    func setArchived(assetID: UUID, archived: Bool) async throws -> AssetEntity

    /// 【业务意图】：永久删除单件物品台账，清理关联照片磁盘文件并广播 `AssetDeletedEvent`。
    /// 【边界条件】：物品不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除数据库记录与沙盒照片文件并发布事件。
    func deleteAsset(id: UUID) async throws

    /// 【业务意图】：批量将选中物品移动到目标房间（`toRoomID == nil` 表示转为未分配空间）并广播 `AssetsBatchModifiedEvent`。
    /// 【边界条件】：空 ID 集合直接返回空数组；目标房间若非空则校验其存在。
    /// 【副作用说明】：批量写入资产仓储并发布事件。
    @discardableResult
    func batchMoveAssets(ids: [UUID], toRoomID: UUID?) async throws -> [AssetEntity]

    /// 【业务意图】：批量为选中物品追加标签（自动去重清洗空白）并广播 `AssetsBatchModifiedEvent`。
    /// 【边界条件】：无有效标签或空 ID 列表时安全跳过。
    /// 【副作用说明】：批量写入资产仓储并发布事件。
    @discardableResult
    func batchAddTags(_ tags: [String], toAssetIDs ids: [UUID]) async throws -> [AssetEntity]

    /// 【业务意图】：批量删除选中物品并级联清理其全部照片沙盒文件，完成后广播 `AssetsBatchModifiedEvent`。
    /// 【边界条件】：跳过已缺失的记录，返回实际删除数量。
    /// 【副作用说明】：批量删除数据库与沙盒文件并发布事件。
    @discardableResult
    func batchDeleteAssets(ids: [UUID]) async throws -> Int

    /// 【业务意图】：创建家庭房间并通过 `RoomHierarchyPolicy` 校验层级与参数合法性，完成后广播 `RoomCreatedEvent`。
    /// 【边界条件】：若名称为空、形成循环或超深则抛出 `HearthError.invalidInput`。
    /// 【副作用说明】：写入房间仓储并发布事件。
    func createRoom(_ draft: RoomEntity) async throws -> RoomEntity

    /// 【业务意图】：更新家庭房间信息与父子层级归属，并通过 `RoomHierarchyPolicy` 校验全树约束后广播 `RoomUpdatedEvent`。
    /// 【边界条件】：目标房间不存在抛出 `HearthError.recordNotFound`；防环/超深校验不通过抛出 `HearthError.invalidInput`。
    /// 【副作用说明】：写入房间仓储并发布事件。
    func updateRoom(_ updated: RoomEntity) async throws -> RoomEntity

    /// 【业务意图】：删除家庭房间：自动将直接子空间提升至上一级、将所属资产置为未分配空间，再移除房间并广播 `RoomDeletedEvent`。
    /// 【边界条件】：房间不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：更新子空间父级、更新受影响资产外键、删除房间并发布事件。
    func deleteRoom(id: UUID) async throws

    /// 【业务意图】：持久化新的房间顺序权重并广播 `RoomsReorderedEvent`。
    /// 【边界条件】：空数组安全忽略。
    /// 【副作用说明】：批量更新房间排序字段并发布事件。
    func reorderRooms(orderedIDs: [UUID]) async throws
}

/// 【职责说明】：资产台账核心业务用例服务默认实现，统一协调仓储持久化、沙盒照片生命周期、状态机、房间层级规则与领域事件广播。
/// 【设计模式】：外观模式 (Facade) + 依赖注入领域协调器。
/// 【设计原则】：遵循单一职责原则(SRP)、依赖倒置原则(DIP)与迪米特法则(LoD)。
public final class AssetLedgerService: IAssetLedgerService {
    private let assetRepository: any IAssetRepository
    private let roomRepository: any IRoomRepository
    private let photoStore: any IAssetPhotoStore
    private let eventBus: any IDomainEventBus
    private let clock: any IClock
    private let idGenerator: any IIDGenerator
    private let hierarchyPolicy: RoomHierarchyPolicy

    /// 【业务意图】：注入抽象仓储、照片存储、事件总线与系统策略构造资产台账服务。
    /// 【边界条件】：全参数均通过协议注入，支持生产与纯内存测试隔离。
    /// 【副作用说明】：无立即 I/O 副作用。
    public init(
        assetRepository: any IAssetRepository,
        roomRepository: any IRoomRepository,
        photoStore: any IAssetPhotoStore,
        eventBus: any IDomainEventBus,
        clock: any IClock,
        idGenerator: any IIDGenerator,
        hierarchyPolicy: RoomHierarchyPolicy = RoomHierarchyPolicy(maxDepth: 3)
    ) {
        self.assetRepository = assetRepository
        self.roomRepository = roomRepository
        self.photoStore = photoStore
        self.eventBus = eventBus
        self.clock = clock
        self.idGenerator = idGenerator
        self.hierarchyPolicy = hierarchyPolicy
    }

    public func createAsset(_ draft: AssetEntity) async throws -> AssetEntity {
        var normalized = try validateAndNormalizeAsset(draft)
        let now = clock.now()
        normalized.updatedAt = now
        try await assetRepository.save(normalized)

        await eventBus.publish(
            AssetRegisteredEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                assetID: normalized.id,
                assetName: normalized.name,
                roomID: normalized.roomID,
                category: normalized.category
            )
        )
        return normalized
    }

    public func updateAsset(_ updated: AssetEntity) async throws -> AssetEntity {
        guard let existing = try await assetRepository.fetch(byID: updated.id) else {
            throw HearthError.recordNotFound(entityName: "Asset", id: updated.id)
        }

        if updated.lifecycleState != existing.lifecycleState {
            _ = try existing.lifecycleState.transition(to: updated.lifecycleState)
        }

        var normalized = try validateAndNormalizeAsset(updated)
        let now = clock.now()
        normalized.updatedAt = now
        if normalized.isArchived && normalized.archivedAt == nil {
            normalized.archivedAt = now
        } else if !normalized.isArchived {
            normalized.archivedAt = nil
        }

        try await assetRepository.save(normalized)

        // 清理编辑过程中从台账中移出的照片文件
        let remainingPhotoIDs = Set(normalized.photos.map(\.id))
        let removedPhotos = existing.photos.filter { !remainingPhotoIDs.contains($0.id) }
        if !removedPhotos.isEmpty {
            try? await photoStore.deletePhotos(removedPhotos)
        }

        let changedFields = computeChangedFields(from: existing, to: normalized)
        await eventBus.publish(
            AssetUpdatedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                assetID: normalized.id,
                assetName: normalized.name,
                previousRoomID: existing.roomID,
                newRoomID: normalized.roomID,
                previousLifecycleState: existing.lifecycleState,
                newLifecycleState: normalized.lifecycleState,
                isArchived: normalized.isArchived,
                tags: normalized.tags,
                changedFields: changedFields
            )
        )
        return normalized
    }

    public func transitionLifecycle(assetID: UUID, to newState: AssetLifecycleState) async throws -> AssetEntity {
        guard var asset = try await assetRepository.fetch(byID: assetID) else {
            throw HearthError.recordNotFound(entityName: "Asset", id: assetID)
        }
        if asset.lifecycleState == newState {
            return asset
        }
        asset.lifecycleState = try asset.lifecycleState.transition(to: newState)
        return try await updateAsset(asset)
    }

    public func setArchived(assetID: UUID, archived: Bool) async throws -> AssetEntity {
        guard var asset = try await assetRepository.fetch(byID: assetID) else {
            throw HearthError.recordNotFound(entityName: "Asset", id: assetID)
        }
        if asset.isArchived == archived {
            return asset
        }
        let now = clock.now()
        asset.isArchived = archived
        asset.archivedAt = archived ? now : nil
        return try await updateAsset(asset)
    }

    public func deleteAsset(id: UUID) async throws {
        guard let existing = try await assetRepository.fetch(byID: id) else {
            throw HearthError.recordNotFound(entityName: "Asset", id: id)
        }
        let removedPaths = existing.photos.map(\.relativeStoragePath)
        try await assetRepository.delete(id: id)
        if !existing.photos.isEmpty {
            try? await photoStore.deletePhotos(existing.photos)
        }

        await eventBus.publish(
            AssetDeletedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: clock.now(),
                assetID: existing.id,
                assetName: existing.name,
                roomID: existing.roomID,
                removedPhotoPaths: removedPaths
            )
        )
    }

    @discardableResult
    public func batchMoveAssets(ids: [UUID], toRoomID: UUID?) async throws -> [AssetEntity] {
        guard !ids.isEmpty else { return [] }
        if let toRoomID {
            guard (try await roomRepository.fetch(byID: toRoomID)) != nil else {
                throw HearthError.recordNotFound(entityName: "Room", id: toRoomID)
            }
        }
        let now = clock.now()
        let updated = try await assetRepository.moveAssets(ids: ids, toRoomID: toRoomID, updatedAt: now)
        if !updated.isEmpty {
            await eventBus.publish(
                AssetsBatchModifiedEvent(
                    eventID: idGenerator.nextID(),
                    occurredAt: now,
                    operationKind: .movedRoom,
                    affectedAssetIDs: updated.map(\.id),
                    targetRoomID: toRoomID
                )
            )
        }
        return updated
    }

    @discardableResult
    public func batchAddTags(_ tags: [String], toAssetIDs ids: [UUID]) async throws -> [AssetEntity] {
        let cleaned = normalizeTags(tags)
        guard !cleaned.isEmpty, !ids.isEmpty else { return [] }
        let now = clock.now()
        let updated = try await assetRepository.addTags(cleaned, toAssetIDs: ids, updatedAt: now)
        if !updated.isEmpty {
            await eventBus.publish(
                AssetsBatchModifiedEvent(
                    eventID: idGenerator.nextID(),
                    occurredAt: now,
                    operationKind: .tagged,
                    affectedAssetIDs: updated.map(\.id),
                    addedTags: cleaned
                )
            )
        }
        return updated
    }

    @discardableResult
    public func batchDeleteAssets(ids: [UUID]) async throws -> Int {
        guard !ids.isEmpty else { return 0 }
        let deleted = try await assetRepository.deleteBatch(ids: ids)
        let allPhotos = deleted.flatMap(\.photos)
        if !allPhotos.isEmpty {
            try? await photoStore.deletePhotos(allPhotos)
        }
        if !deleted.isEmpty {
            await eventBus.publish(
                AssetsBatchModifiedEvent(
                    eventID: idGenerator.nextID(),
                    occurredAt: clock.now(),
                    operationKind: .deleted,
                    affectedAssetIDs: deleted.map(\.id)
                )
            )
        }
        return deleted.count
    }

    public func createRoom(_ draft: RoomEntity) async throws -> RoomEntity {
        let existingRooms = try await roomRepository.fetchAll()
        var normalized = draft
        normalized.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.floorLabel = draft.floorLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        if normalized.floorLabel.isEmpty {
            normalized.floorLabel = "1F"
        }
        if normalized.sortOrder <= 0 {
            normalized.sortOrder = (existingRooms.map(\.sortOrder).max() ?? 0) + 1
        }
        let now = clock.now()
        normalized.updatedAt = now

        try hierarchyPolicy.validate(room: normalized, in: existingRooms)
        try await roomRepository.save(normalized)

        await eventBus.publish(
            RoomCreatedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                roomID: normalized.id,
                roomName: normalized.name,
                parentRoomID: normalized.parentRoomID,
                category: normalized.category
            )
        )
        return normalized
    }

    public func updateRoom(_ updated: RoomEntity) async throws -> RoomEntity {
        let existingRooms = try await roomRepository.fetchAll()
        guard let previous = existingRooms.first(where: { $0.id == updated.id }) else {
            throw HearthError.recordNotFound(entityName: "Room", id: updated.id)
        }

        var normalized = updated
        normalized.name = updated.name.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.floorLabel = updated.floorLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        if normalized.floorLabel.isEmpty {
            normalized.floorLabel = "1F"
        }
        let now = clock.now()
        normalized.updatedAt = now

        try hierarchyPolicy.validate(room: normalized, in: existingRooms)
        try await roomRepository.save(normalized)

        await eventBus.publish(
            RoomUpdatedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                roomID: normalized.id,
                roomName: normalized.name,
                previousParentRoomID: previous.parentRoomID,
                newParentRoomID: normalized.parentRoomID,
                sortOrder: normalized.sortOrder
            )
        )
        return normalized
    }

    public func deleteRoom(id: UUID) async throws {
        let existingRooms = try await roomRepository.fetchAll()
        guard let target = existingRooms.first(where: { $0.id == id }) else {
            throw HearthError.recordNotFound(entityName: "Room", id: id)
        }

        let now = clock.now()
        let reparentedChildren = hierarchyPolicy.reparentedChildren(
            deletingRoomID: id,
            in: existingRooms,
            updatedAt: now
        )
        if !reparentedChildren.isEmpty {
            try await roomRepository.saveBatch(reparentedChildren)
        }

        let unassignedAssets = try await assetRepository.clearRoomAssignment(forRoomID: id, updatedAt: now)
        try await roomRepository.delete(id: id)

        await eventBus.publish(
            RoomDeletedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                roomID: target.id,
                roomName: target.name,
                unassignedAssetIDs: unassignedAssets,
                reparentedChildRoomIDs: reparentedChildren.map(\.id)
            )
        )
    }

    public func reorderRooms(orderedIDs: [UUID]) async throws {
        guard !orderedIDs.isEmpty else { return }
        let now = clock.now()
        try await roomRepository.updateSortOrders(orderedIDs, updatedAt: now)
        await eventBus.publish(
            RoomsReorderedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                orderedRoomIDs: orderedIDs
            )
        )
    }

    private func validateAndNormalizeAsset(_ draft: AssetEntity) throws -> AssetEntity {
        var entity = draft
        entity.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !entity.name.isEmpty else {
            throw HearthError.invalidInput(field: "物品名称", reason: "物品名称不能为空。")
        }

        if let price = entity.purchasePrice, price.minorUnits < 0 {
            throw HearthError.invalidInput(field: "购入价格", reason: "购入价格不能为负数。")
        }

        entity.brand = draft.brand.trimmingCharacters(in: .whitespacesAndNewlines)
        entity.modelNumber = draft.modelNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        entity.serialNumber = draft.serialNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        entity.subcategory = draft.subcategory.trimmingCharacters(in: .whitespacesAndNewlines)
        entity.purchaseChannel = draft.purchaseChannel.trimmingCharacters(in: .whitespacesAndNewlines)
        entity.orderNumber = draft.orderNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        entity.storageLocation = draft.storageLocation.trimmingCharacters(in: .whitespacesAndNewlines)
        entity.warrantyProviderHint = draft.warrantyProviderHint.trimmingCharacters(in: .whitespacesAndNewlines)
        entity.expectedLifespanMonths = max(0, draft.expectedLifespanMonths)
        entity.salvageRate = min(max(0.0, draft.salvageRate), 0.5)
        entity.tags = normalizeTags(draft.tags)

        // 重排照片序号保证 0, 1, 2... 连续
        entity.photos = draft.orderedPhotos.enumerated().map { idx, photo in
            var copy = photo
            copy.sortOrder = idx
            return copy
        }
        return entity
    }

    private func normalizeTags(_ tags: [String]) -> [String] {
        var result: [String] = []
        for raw in tags {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && !result.contains(trimmed) {
                result.append(trimmed)
            }
        }
        return result
    }

    private func computeChangedFields(from old: AssetEntity, to new: AssetEntity) -> [String] {
        var fields: [String] = []
        if old.name != new.name { fields.append("name") }
        if old.roomID != new.roomID { fields.append("roomID") }
        if old.category != new.category || old.subcategory != new.subcategory { fields.append("category") }
        if old.lifecycleState != new.lifecycleState { fields.append("lifecycleState") }
        if old.isArchived != new.isArchived { fields.append("isArchived") }
        if old.purchasePrice != new.purchasePrice || old.depreciationMethod != new.depreciationMethod {
            fields.append("valuation")
        }
        if old.tags != new.tags { fields.append("tags") }
        if old.photos != new.photos { fields.append("photos") }
        if old.warrantyDurationMonths != new.warrantyDurationMonths || old.warrantyExpirationDate != new.warrantyExpirationDate {
            fields.append("warranty")
        }
        return fields
    }
}
