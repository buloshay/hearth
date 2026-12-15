import Foundation

/// 【职责说明】：保修追踪领域服务抽象契约，统一封装规则推算、评估、起保日预填、单/批量 CRUD、延保、报修时间轴、状态机巡检与本地通知同步。
/// 【设计模式】：外观模式 (Facade) + 领域服务接口。
/// 【设计原则】：遵循依赖倒置原则(DIP)与接口隔离原则(ISP)。
public protocol IWarrantyTrackingService: Sendable {
    /// 【业务意图】：使用内置评估策略实时计算保修到期日、剩余天数与五态保障状态。
    /// 【边界条件】：`referenceDate` 为空时默认使用当前时钟时间。
    /// 【副作用说明】：只读计算，无副作用。
    func evaluate(_ record: WarrantyRecordEntity, asOf referenceDate: Date?) -> WarrantyEvaluationResult

    /// 【业务意图】：调用规则引擎为选定资产与凭证日期推算推荐规则及截止日期。
    /// 【边界条件】：不写入持久化仓储。
    /// 【副作用说明】：纯只读推算。
    func resolveRule(
        forAsset asset: AssetEntity?,
        receiptDate: Date?,
        customDurationMonths: Int?,
        customExtendedMonths: Int?
    ) -> WarrantyRuleResolution

    /// 【业务意图】：基于关联资产与保修规则引擎自动构造保修登记草稿（起保日默认取资产购入日，自动匹配法定/品牌月数与官方售后）。
    /// 【边界条件】：`asset` 为空时采用 `referenceDate` 及默认 12 个月保修。
    /// 【副作用说明】：纯内存构造，无持久化副作用。
    func makeDraft(forAsset asset: AssetEntity?, referenceDate: Date?) -> WarrantyRecordEntity

    /// 【业务意图】：校验并创建一条新保修档案，同步状态机初始状态、本地通知并发布领域事件。
    /// 【边界条件】：校验失败抛出 `HearthError.invalidInput`。
    /// 【副作用说明】：持久化写入、排程通知并广播 `WarrantyCreatedEvent`。
    func createWarranty(_ warranty: WarrantyRecordEntity) async throws -> WarrantyRecordEntity

    /// 【业务意图】：同订单多件物品原子批量新建保修档案并广播 `WarrantiesBatchCreatedEvent`。
    /// 【边界条件】：空数组直接返回空结果；任意一项校验失败则整批中止不写入部分脏数据。
    /// 【副作用说明】：批量写入保修仓储、同步关联资产摘要、调度本地通知并发布批量事件。
    func createBatchWarranties(_ warranties: [WarrantyRecordEntity], orderNumber: String) async throws -> [WarrantyRecordEntity]

    /// 【业务意图】：更新既有保修档案并依据最新起保日/月数/报修情况通过状态机流转更新状态与本地通知。
    /// 【边界条件】：目标不存在抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：持久化更新、刷新通知并广播 `WarrantyUpdatedEvent`（状态变更时附加 `WarrantyStatusChangedEvent`）。
    func updateWarranty(_ warranty: WarrantyRecordEntity) async throws -> WarrantyRecordEntity

    /// 【业务意图】：删除指定保修档案并注销其本地通知，返回删除前快照供命令撤销使用。
    /// 【边界条件】：目标不存在抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除持久化记录、移除通知并广播 `WarrantyDeletedEvent`。
    @discardableResult
    func deleteWarranty(id: UUID) async throws -> WarrantyRecordEntity

    /// 【业务意图】：批量删除指定保修档案集合（供同订单批量创建命令撤销使用），返回删除前快照列表。
    /// 【边界条件】：跳过已缺失 ID。
    /// 【副作用说明】：批量清理仓储记录并注销通知。
    @discardableResult
    func deleteWarrantiesBatch(ids: [UUID]) async throws -> [WarrantyRecordEntity]

    /// 【业务意图】：按完整快照恢复先前删除的保修记录及全部报修记录并重建本地通知。
    /// 【边界条件】：专供 `DeleteWarrantyCommand.undo()` 或批量命令重做调用。
    /// 【副作用说明】：写回仓储并同步通知队列。
    func restoreWarranty(_ warranty: WarrantyRecordEntity) async throws

    /// 【业务意图】：为既有保修单办理延保（追加保障月数并经状态机流转至 `.extended` 或 `.expiringSoon`）。
    /// 【边界条件】：`additionalMonths` 必须大于 0。
    /// 【副作用说明】：写入更新、同步通知并广播 `WarrantyExtendedEvent` 及 `WarrantyStatusChangedEvent`。
    func extendWarranty(
        id: UUID,
        additionalMonths: Int,
        updatedTermsNote: String?
    ) async throws -> (before: WarrantyRecordEntity, after: WarrantyRecordEntity)

    /// 【业务意图】：在指定保修记录下新增一条售后报修记录，并重算保修状态。
    /// 【边界条件】：校验报修字段并确保 `claim.warrantyID == warrantyID`。
    /// 【副作用说明】：写入更新并广播 `WarrantyClaimRecordedEvent`。
    func addClaim(
        toWarrantyID warrantyID: UUID,
        claim: WarrantyClaimRecordEntity
    ) async throws -> (before: WarrantyRecordEntity, after: WarrantyRecordEntity)

    /// 【业务意图】：更新保修单下已有的一条售后报修记录并重新评估状态机。
    /// 【边界条件】：保修记录或目标报修项不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：更新仓储并广播 `WarrantyClaimRecordedEvent`。
    func updateClaim(
        inWarrantyID warrantyID: UUID,
        claim: WarrantyClaimRecordEntity
    ) async throws -> (before: WarrantyRecordEntity, after: WarrantyRecordEntity)

    /// 【业务意图】：移除保修单下指定的一条售后报修记录并重新评估状态机。
    /// 【边界条件】：找不到目标时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：更新仓储并广播状态事件。
    func deleteClaim(
        claimID: UUID,
        fromWarrantyID warrantyID: UUID
    ) async throws -> (before: WarrantyRecordEntity, after: WarrantyRecordEntity)

    /// 【业务意图】：全屋保修巡检，同步每条记录的最新五态状态、捕获新临期/到期事件并批量刷新通知队列。
    /// 【边界条件】：支持传入测试时钟时间点。
    /// 【副作用说明】：按需更新发生变化的状态记录、发布临期/到期/状态变更事件并同步通知队列。
    func refreshStatusesAndDetectExpiringSoon(asOf referenceDate: Date?) async throws -> [WarrantyRecordEntity]
}

/// 【职责说明】：保修追踪核心领域服务实现，协调仓储、保修规则引擎、评估策略、五态状态机跃迁、本地通知调度与领域事件总线。
/// 【设计模式】：外观模式 (Facade) + 策略模式消费端 + 状态机协调器。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class WarrantyTrackingService: IWarrantyTrackingService {
    private let warrantyRepository: any IWarrantyRepository
    private let assetRepository: any IAssetRepository
    private let evaluationStrategy: any IWarrantyEvaluationStrategy
    private let ruleEngine: WarrantyRuleEngine
    private let notificationScheduler: any IWarrantyNotificationScheduler
    private let eventBus: any IDomainEventBus
    private let clock: any IClock
    private let idGenerator: any IIDGenerator

    /// 【业务意图】：注入全套领域接口构造保修追踪服务。
    /// 【边界条件】：`ruleEngine` 默认构造标准规则引擎以保持向后兼容。
    /// 【副作用说明】：无立即 I/O 副作用。
    public init(
        warrantyRepository: any IWarrantyRepository,
        assetRepository: any IAssetRepository,
        evaluationStrategy: any IWarrantyEvaluationStrategy,
        ruleEngine: WarrantyRuleEngine = WarrantyRuleEngine(),
        notificationScheduler: any IWarrantyNotificationScheduler,
        eventBus: any IDomainEventBus,
        clock: any IClock,
        idGenerator: any IIDGenerator
    ) {
        self.warrantyRepository = warrantyRepository
        self.assetRepository = assetRepository
        self.evaluationStrategy = evaluationStrategy
        self.ruleEngine = ruleEngine
        self.notificationScheduler = notificationScheduler
        self.eventBus = eventBus
        self.clock = clock
        self.idGenerator = idGenerator
    }

    /// 【业务意图】：调用注入的评估策略计算保修截止日期与五态保障状态。
    /// 【边界条件】：默认采用 `clock.now()` 作为评估时间点。
    /// 【副作用说明】：纯计算，无副作用。
    public func evaluate(_ record: WarrantyRecordEntity, asOf referenceDate: Date? = nil) -> WarrantyEvaluationResult {
        evaluationStrategy.evaluate(record: record, asOf: referenceDate ?? clock.now())
    }

    /// 【业务意图】：调用规则引擎为选定资产与凭证日期推算推荐保修规则。
    /// 【边界条件】：资产为空时按 `.other` 品类法定默认规则推算。
    /// 【副作用说明】：纯只读计算。
    public func resolveRule(
        forAsset asset: AssetEntity?,
        receiptDate: Date? = nil,
        customDurationMonths: Int? = nil,
        customExtendedMonths: Int? = nil
    ) -> WarrantyRuleResolution {
        ruleEngine.resolve(
            for: asset,
            receiptDate: receiptDate,
            customDurationMonths: customDurationMonths,
            customExtendedMonths: customExtendedMonths,
            fallbackDate: clock.now()
        )
    }

    /// 【业务意图】：依据关联资产与规则引擎自动生成保修录入草稿，自动带出购入/凭证日、法定或品牌保修月数、官方售后与序列号。
    /// 【边界条件】：若资产缺失购入日则回退当前时间。
    /// 【副作用说明】：纯内存构造，无副作用。
    public func makeDraft(forAsset asset: AssetEntity?, referenceDate: Date? = nil) -> WarrantyRecordEntity {
        let now = referenceDate ?? clock.now()
        let resolution = ruleEngine.resolve(for: asset, receiptDate: nil, fallbackDate: now)
        let matched = resolution.matchedRule
        let start = asset?.purchaseDate ?? now

        let provider: String = {
            if let hint = asset?.warrantyProviderHint, !hint.isEmpty {
                return hint
            }
            if !matched.defaultProviderName.isEmpty {
                return matched.defaultProviderName
            }
            if let brand = asset?.brand, !brand.isEmpty {
                return "\(brand)官方售后"
            }
            return ""
        }()

        let coverageType: WarrantyCoverageType = resolution.extendedMonths > 0 ? .extendedPlan : .manufacturerStandard
        let initialState = evaluationStrategy.evaluate(
            record: WarrantyRecordEntity(
                id: UUID(),
                assetID: asset?.id ?? UUID(),
                providerName: provider.isEmpty ? "官方售后" : provider,
                coverageType: coverageType,
                startDate: start,
                durationMonths: resolution.statutoryMonths,
                createdAt: now,
                updatedAt: now,
                extendedMonths: resolution.extendedMonths
            ),
            asOf: now
        ).coverageState

        return WarrantyRecordEntity(
            id: idGenerator.nextID(),
            assetID: asset?.id ?? UUID(),
            providerName: provider,
            policyNumber: "",
            coverageType: coverageType,
            startDate: start,
            durationMonths: resolution.statutoryMonths,
            supportContact: matched.defaultSupportContact,
            serviceClaimNotes: "",
            createdAt: now,
            updatedAt: now,
            coverageScopeAndTerms: matched.coverageSummary,
            purchaseChannel: asset?.purchaseChannel ?? "",
            serialNumber: asset?.serialNumber ?? "",
            extendedMonths: resolution.extendedMonths,
            reminderLeadDays: 30,
            isReminderEnabled: resolution.statutoryMonths + resolution.extendedMonths > 0,
            reminderHour: 10,
            reminderMinute: 0,
            coverageState: initialState,
            claims: [],
            receiptDate: asset?.purchaseDate,
            appliedRuleCode: matched.code,
            isCustomDurationOverride: false,
            orderNumber: asset?.orderNumber ?? "",
            linkedDocumentIDs: [],
            proofPhotos: []
        )
    }

    /// 【业务意图】：创建并落库保修记录，同步五态评估状态、本地通知与关联资产摘要字段，并发布领域事件。
    /// 【边界条件】：校验承保方非空与月数合法性。
    /// 【副作用说明】：写入仓储、调度通知并发布 `WarrantyCreatedEvent` 及按需发布的临期/到期事件。
    public func createWarranty(_ warranty: WarrantyRecordEntity) async throws -> WarrantyRecordEntity {
        try WarrantyValidator.validateWarranty(warranty)
        let now = clock.now()
        var normalized = normalize(warranty, now: now)
        let eval = evaluationStrategy.evaluate(record: normalized, asOf: now)
        normalized.coverageState = eval.coverageState

        try await warrantyRepository.save(normalized)
        let assetName = await resolveAssetName(assetID: normalized.assetID)
        await syncAssetPrimaryWarrantySummaryIfNeeded(for: normalized, evaluation: eval)
        await notificationScheduler.syncReminder(for: normalized, assetName: assetName)

        await eventBus.publish(
            WarrantyCreatedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                warrantyID: normalized.id,
                assetID: normalized.assetID,
                providerName: normalized.providerName,
                coverageType: normalized.coverageType,
                expirationDate: eval.expirationDate,
                coverageState: eval.coverageState
            )
        )
        await publishAlertEventsIfNeeded(for: normalized, evaluation: eval, now: now)
        return normalized
    }

    /// 【业务意图】：同一订单多件物品原子批量创建保修档案，并统一广播 `WarrantiesBatchCreatedEvent`。
    /// 【边界条件】：先全量通过 `WarrantyValidator.validateWarranty`，确保任意一项非法时不写入任何部分数据。
    /// 【副作用说明】：批量写入仓储、同步通知队列并广播事件。
    public func createBatchWarranties(
        _ warranties: [WarrantyRecordEntity],
        orderNumber: String
    ) async throws -> [WarrantyRecordEntity] {
        guard !warranties.isEmpty else { return [] }
        for item in warranties {
            try WarrantyValidator.validateWarranty(item)
        }

        let now = clock.now()
        let cleanedOrder = orderNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        var createdList: [WarrantyRecordEntity] = []
        createdList.reserveCapacity(warranties.count)

        for item in warranties {
            var normalized = normalize(item, now: now)
            if !cleanedOrder.isEmpty && normalized.orderNumber.isEmpty {
                normalized.orderNumber = cleanedOrder
            }
            let eval = evaluationStrategy.evaluate(record: normalized, asOf: now)
            normalized.coverageState = eval.coverageState

            try await warrantyRepository.save(normalized)
            let assetName = await resolveAssetName(assetID: normalized.assetID)
            await syncAssetPrimaryWarrantySummaryIfNeeded(for: normalized, evaluation: eval)
            await notificationScheduler.syncReminder(for: normalized, assetName: assetName)

            await eventBus.publish(
                WarrantyCreatedEvent(
                    eventID: idGenerator.nextID(),
                    occurredAt: now,
                    warrantyID: normalized.id,
                    assetID: normalized.assetID,
                    providerName: normalized.providerName,
                    coverageType: normalized.coverageType,
                    expirationDate: eval.expirationDate,
                    coverageState: eval.coverageState
                )
            )
            await publishAlertEventsIfNeeded(for: normalized, evaluation: eval, now: now)
            createdList.append(normalized)
        }

        await eventBus.publish(
            WarrantiesBatchCreatedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                orderNumber: cleanedOrder,
                warrantyIDs: createdList.map(\.id),
                assetIDs: createdList.map(\.assetID)
            )
        )
        return createdList
    }

    /// 【业务意图】：更新保修记录，经状态机验证后落库并广播领域事件。
    /// 【边界条件】：不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：更新仓储与通知队列。
    public func updateWarranty(_ warranty: WarrantyRecordEntity) async throws -> WarrantyRecordEntity {
        try WarrantyValidator.validateWarranty(warranty)
        guard let existing = try await warrantyRepository.fetch(byID: warranty.id) else {
            throw HearthError.recordNotFound(entityName: "Warranty", id: warranty.id)
        }
        let now = clock.now()
        var updated = normalize(warranty, now: now)
        let eval = evaluationStrategy.evaluate(record: updated, asOf: now)
        let targetState = try transitionStateSafely(from: existing.coverageState, to: eval.coverageState)
        updated.coverageState = targetState

        try await warrantyRepository.save(updated)
        let assetName = await resolveAssetName(assetID: updated.assetID)
        await syncAssetPrimaryWarrantySummaryIfNeeded(for: updated, evaluation: eval)
        await notificationScheduler.syncReminder(for: updated, assetName: assetName)

        await eventBus.publish(
            WarrantyUpdatedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                warrantyID: updated.id,
                assetID: updated.assetID,
                providerName: updated.providerName,
                previousState: existing.coverageState,
                newState: targetState,
                expirationDate: eval.expirationDate
            )
        )
        if existing.coverageState != targetState {
            await eventBus.publish(
                WarrantyStatusChangedEvent(
                    eventID: idGenerator.nextID(),
                    occurredAt: now,
                    warrantyID: updated.id,
                    assetID: updated.assetID,
                    newState: targetState,
                    previousState: existing.coverageState,
                    providerName: updated.providerName,
                    remainingDays: eval.remainingDays
                )
            )
            await publishAlertEventsIfNeeded(for: updated, evaluation: eval, now: now)
        }
        return updated
    }

    /// 【业务意图】：删除保修记录并移除对应通知，返回删除前完整快照。
    /// 【边界条件】：不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除数据库记录并清理通知。
    @discardableResult
    public func deleteWarranty(id: UUID) async throws -> WarrantyRecordEntity {
        guard let existing = try await warrantyRepository.fetch(byID: id) else {
            throw HearthError.recordNotFound(entityName: "Warranty", id: id)
        }
        try await warrantyRepository.delete(id: id)
        await notificationScheduler.removeReminders(forWarrantyID: id)

        let now = clock.now()
        await eventBus.publish(
            WarrantyDeletedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                warrantyID: existing.id,
                assetID: existing.assetID,
                providerName: existing.providerName
            )
        )
        return existing
    }

    /// 【业务意图】：批量删除保修记录集合（专供批量登记命令撤销使用），并返回删除前快照列表。
    /// 【边界条件】：跳过已不存在的记录。
    /// 【副作用说明】：删除持久化记录、移除本地通知并发布 `WarrantyDeletedEvent`。
    @discardableResult
    public func deleteWarrantiesBatch(ids: [UUID]) async throws -> [WarrantyRecordEntity] {
        var removed: [WarrantyRecordEntity] = []
        for id in ids {
            if let item = try? await deleteWarranty(id: id) {
                removed.append(item)
            }
        }
        return removed
    }

    /// 【业务意图】：恢复被删除的保修记录及其报修历史与通知队列。
    /// 【边界条件】：幂等写回原主键记录。
    /// 【副作用说明】：写入数据库并同步通知。
    public func restoreWarranty(_ warranty: WarrantyRecordEntity) async throws {
        try WarrantyValidator.validateWarranty(warranty)
        let now = clock.now()
        var restored = warranty
        let eval = evaluationStrategy.evaluate(record: restored, asOf: now)
        restored.coverageState = eval.coverageState
        restored.updatedAt = now
        try await warrantyRepository.save(restored)
        let assetName = await resolveAssetName(assetID: restored.assetID)
        await syncAssetPrimaryWarrantySummaryIfNeeded(for: restored, evaluation: eval)
        await notificationScheduler.syncReminder(for: restored, assetName: assetName)

        await eventBus.publish(
            WarrantyCreatedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                warrantyID: restored.id,
                assetID: restored.assetID,
                providerName: restored.providerName,
                coverageType: restored.coverageType,
                expirationDate: eval.expirationDate,
                coverageState: eval.coverageState
            )
        )
    }

    /// 【业务意图】：办理保修延保，追加延保月数并更新保修条款与状态机状态。
    /// 【边界条件】：`additionalMonths` 必须 `>= 1` 且总保障月数不越界。
    /// 【副作用说明】：写入持久化并发布 `WarrantyExtendedEvent`。
    public func extendWarranty(
        id: UUID,
        additionalMonths: Int,
        updatedTermsNote: String? = nil
    ) async throws -> (before: WarrantyRecordEntity, after: WarrantyRecordEntity) {
        guard additionalMonths > 0 else {
            throw HearthError.invalidInput(field: "延保月数", reason: "追加延保月数必须大于 0")
        }
        guard let existing = try await warrantyRepository.fetch(byID: id) else {
            throw HearthError.recordNotFound(entityName: "Warranty", id: id)
        }
        let now = clock.now()
        var updated = existing
        updated.extendedMonths += additionalMonths
        if let note = updatedTermsNote?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            updated.coverageScopeAndTerms = updated.coverageScopeAndTerms.isEmpty
                ? note
                : "\(updated.coverageScopeAndTerms)\n延保补充：\(note)"
        }
        updated.updatedAt = now
        try WarrantyValidator.validateWarranty(updated)

        let eval = evaluationStrategy.evaluate(record: updated, asOf: now)
        let nextState = try transitionStateSafely(from: existing.coverageState, to: eval.coverageState)
        updated.coverageState = nextState

        try await warrantyRepository.save(updated)
        let assetName = await resolveAssetName(assetID: updated.assetID)
        await syncAssetPrimaryWarrantySummaryIfNeeded(for: updated, evaluation: eval)
        await notificationScheduler.syncReminder(for: updated, assetName: assetName)

        await eventBus.publish(
            WarrantyExtendedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                warrantyID: updated.id,
                assetID: updated.assetID,
                addedMonths: additionalMonths,
                newExpirationDate: eval.expirationDate,
                newState: nextState
            )
        )
        if existing.coverageState != nextState {
            await eventBus.publish(
                WarrantyStatusChangedEvent(
                    eventID: idGenerator.nextID(),
                    occurredAt: now,
                    warrantyID: updated.id,
                    assetID: updated.assetID,
                    newState: nextState,
                    previousState: existing.coverageState,
                    providerName: updated.providerName,
                    remainingDays: eval.remainingDays
                )
            )
        }
        return (existing, updated)
    }

    /// 【业务意图】：向保修档案追加一条售后报修记录（含维修商、更换零件与照片）并重算保障状态。
    /// 【边界条件】：校验报修字段合法性。
    /// 【副作用说明】：更新持久化并发布 `WarrantyClaimRecordedEvent`。
    public func addClaim(
        toWarrantyID warrantyID: UUID,
        claim: WarrantyClaimRecordEntity
    ) async throws -> (before: WarrantyRecordEntity, after: WarrantyRecordEntity) {
        try WarrantyValidator.validateClaim(claim)
        guard let existing = try await warrantyRepository.fetch(byID: warrantyID) else {
            throw HearthError.recordNotFound(entityName: "Warranty", id: warrantyID)
        }
        let now = clock.now()
        let normalizedClaim = normalizeClaim(claim, warrantyID: warrantyID, now: now)

        var updated = existing
        updated.claims.append(normalizedClaim)
        updated.claims = updated.orderedClaims
        updated.updatedAt = now

        let eval = evaluationStrategy.evaluate(record: updated, asOf: now)
        updated.coverageState = try transitionStateSafely(from: existing.coverageState, to: eval.coverageState)

        try await warrantyRepository.save(updated)
        await publishClaimEvents(before: existing, after: updated, claim: normalizedClaim, eval: eval, now: now)
        return (existing, updated)
    }

    /// 【业务意图】：更新保修档案下已存在的一条售后报修记录。
    /// 【边界条件】：保修档案或报修项不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：写入仓储并发布事件。
    public func updateClaim(
        inWarrantyID warrantyID: UUID,
        claim: WarrantyClaimRecordEntity
    ) async throws -> (before: WarrantyRecordEntity, after: WarrantyRecordEntity) {
        try WarrantyValidator.validateClaim(claim)
        guard let existing = try await warrantyRepository.fetch(byID: warrantyID) else {
            throw HearthError.recordNotFound(entityName: "Warranty", id: warrantyID)
        }
        guard let index = existing.claims.firstIndex(where: { $0.id == claim.id }) else {
            throw HearthError.recordNotFound(entityName: "WarrantyClaim", id: claim.id)
        }
        let now = clock.now()
        let normalizedClaim = normalizeClaim(claim, warrantyID: warrantyID, now: now)

        var updated = existing
        updated.claims[index] = normalizedClaim
        updated.claims = updated.orderedClaims
        updated.updatedAt = now

        let eval = evaluationStrategy.evaluate(record: updated, asOf: now)
        updated.coverageState = try transitionStateSafely(from: existing.coverageState, to: eval.coverageState)

        try await warrantyRepository.save(updated)
        await publishClaimEvents(before: existing, after: updated, claim: normalizedClaim, eval: eval, now: now)
        return (existing, updated)
    }

    /// 【业务意图】：删除保修单下指定的一条报修记录并重算状态。
    /// 【边界条件】：目标不存在抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：写入仓储并广播状态变更事件。
    public func deleteClaim(
        claimID: UUID,
        fromWarrantyID warrantyID: UUID
    ) async throws -> (before: WarrantyRecordEntity, after: WarrantyRecordEntity) {
        guard let existing = try await warrantyRepository.fetch(byID: warrantyID) else {
            throw HearthError.recordNotFound(entityName: "Warranty", id: warrantyID)
        }
        guard let removed = existing.claims.first(where: { $0.id == claimID }) else {
            throw HearthError.recordNotFound(entityName: "WarrantyClaim", id: claimID)
        }
        let now = clock.now()
        var updated = existing
        updated.claims.removeAll { $0.id == claimID }
        updated.updatedAt = now

        let eval = evaluationStrategy.evaluate(record: updated, asOf: now)
        updated.coverageState = try transitionStateSafely(from: existing.coverageState, to: eval.coverageState)

        try await warrantyRepository.save(updated)
        await publishClaimEvents(before: existing, after: updated, claim: removed, eval: eval, now: now)
        return (existing, updated)
    }

    /// 【业务意图】：巡检全屋保修记录，推进五态状态机流转、触发新临期/到期告警并批量同步本地通知。
    /// 【边界条件】：仅在状态真实发生变化时写入磁盘并发布领域事件。
    /// 【副作用说明】：更新仓储、发布领域事件与重建通知。
    public func refreshStatusesAndDetectExpiringSoon(asOf referenceDate: Date? = nil) async throws -> [WarrantyRecordEntity] {
        let now = referenceDate ?? clock.now()
        let all = try await warrantyRepository.fetchAll()
        let allAssets = (try? await assetRepository.fetchAll()) ?? []
        let assetNames = Dictionary(uniqueKeysWithValues: allAssets.map { ($0.id, $0.name) })

        var result: [WarrantyRecordEntity] = []
        result.reserveCapacity(all.count)

        for item in all {
            let eval = evaluationStrategy.evaluate(record: item, asOf: now)
            if eval.coverageState != item.coverageState,
               let nextState = try? transitionStateSafely(from: item.coverageState, to: eval.coverageState) {
                var updated = item
                updated.coverageState = nextState
                updated.updatedAt = now
                try await warrantyRepository.save(updated)
                result.append(updated)

                await eventBus.publish(
                    WarrantyStatusChangedEvent(
                        eventID: idGenerator.nextID(),
                        occurredAt: now,
                        warrantyID: updated.id,
                        assetID: updated.assetID,
                        newState: nextState,
                        previousState: item.coverageState,
                        providerName: updated.providerName,
                        remainingDays: eval.remainingDays
                    )
                )
                await publishAlertEventsIfNeeded(for: updated, evaluation: eval, now: now)
            } else {
                result.append(item)
            }
        }

        await notificationScheduler.syncAllReminders(for: result, assetNamesByID: assetNames)
        return result
    }

    // MARK: - 内部辅助方法

    private func normalize(_ warranty: WarrantyRecordEntity, now: Date) -> WarrantyRecordEntity {
        var copy = warranty
        copy.providerName = warranty.providerName.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.policyNumber = warranty.policyNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.supportContact = warranty.supportContact.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.serviceClaimNotes = warranty.serviceClaimNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.coverageScopeAndTerms = warranty.coverageScopeAndTerms.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.purchaseChannel = warranty.purchaseChannel.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.serialNumber = warranty.serialNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.appliedRuleCode = warranty.appliedRuleCode.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.orderNumber = warranty.orderNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.claims = warranty.orderedClaims
        copy.proofPhotos = warranty.orderedProofPhotos
        copy.updatedAt = now
        return copy
    }

    private func normalizeClaim(
        _ claim: WarrantyClaimRecordEntity,
        warrantyID: UUID,
        now: Date
    ) -> WarrantyClaimRecordEntity {
        let cleanedParts = claim.replacedParts
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return WarrantyClaimRecordEntity(
            id: claim.id,
            warrantyID: warrantyID,
            reportedAt: claim.reportedAt,
            issueDescription: claim.issueDescription.trimmingCharacters(in: .whitespacesAndNewlines),
            resolution: claim.resolution.trimmingCharacters(in: .whitespacesAndNewlines),
            cost: claim.cost,
            status: claim.status,
            serviceOrderNumber: claim.serviceOrderNumber.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: claim.createdAt,
            updatedAt: now,
            repairVendor: claim.repairVendor.trimmingCharacters(in: .whitespacesAndNewlines),
            replacedParts: cleanedParts,
            photos: claim.photos.sorted { $0.sortOrder < $1.sortOrder }
        )
    }

    private func transitionStateSafely(
        from current: WarrantyCoverageState,
        to target: WarrantyCoverageState
    ) throws -> WarrantyCoverageState {
        if current == target {
            return target
        }
        return try current.transition(to: target)
    }

    private func resolveAssetName(assetID: UUID) async -> String? {
        try? await assetRepository.fetch(byID: assetID)?.name
    }

    private func syncAssetPrimaryWarrantySummaryIfNeeded(
        for warranty: WarrantyRecordEntity,
        evaluation: WarrantyEvaluationResult
    ) async {
        guard var asset = try? await assetRepository.fetch(byID: warranty.assetID) else { return }
        if asset.primaryWarrantyID == nil || asset.primaryWarrantyID == warranty.id {
            asset.primaryWarrantyID = warranty.id
            asset.warrantyDurationMonths = warranty.totalDurationMonths
            asset.warrantyExpirationDate = evaluation.expirationDate
            if !warranty.providerName.isEmpty {
                asset.warrantyProviderHint = warranty.supportContact.isEmpty
                    ? warranty.providerName
                    : "\(warranty.providerName) · \(warranty.supportContact)"
            }
            try? await assetRepository.save(asset)
        }
    }

    private func publishAlertEventsIfNeeded(
        for warranty: WarrantyRecordEntity,
        evaluation: WarrantyEvaluationResult,
        now: Date
    ) async {
        if evaluation.coverageState == .expiringSoon {
            await eventBus.publish(
                WarrantyExpiringSoonDetectedEvent(
                    eventID: idGenerator.nextID(),
                    occurredAt: now,
                    warrantyID: warranty.id,
                    assetID: warranty.assetID,
                    providerName: warranty.providerName,
                    remainingDays: evaluation.remainingDays,
                    expirationDate: evaluation.expirationDate
                )
            )
        } else if evaluation.coverageState == .expired {
            await eventBus.publish(
                WarrantyExpiredDetectedEvent(
                    eventID: idGenerator.nextID(),
                    occurredAt: now,
                    warrantyID: warranty.id,
                    assetID: warranty.assetID,
                    providerName: warranty.providerName,
                    expirationDate: evaluation.expirationDate,
                    expiredDays: abs(evaluation.remainingDays)
                )
            )
        }
    }

    private func publishClaimEvents(
        before: WarrantyRecordEntity,
        after: WarrantyRecordEntity,
        claim: WarrantyClaimRecordEntity,
        eval: WarrantyEvaluationResult,
        now: Date
    ) async {
        await eventBus.publish(
            WarrantyClaimRecordedEvent(
                eventID: idGenerator.nextID(),
                occurredAt: now,
                warrantyID: after.id,
                assetID: after.assetID,
                claimID: claim.id,
                status: claim.status,
                cost: claim.cost,
                repairVendor: claim.repairVendor,
                replacedPartsCount: claim.replacedParts.count
            )
        )
        if before.coverageState != after.coverageState {
            await eventBus.publish(
                WarrantyStatusChangedEvent(
                    eventID: idGenerator.nextID(),
                    occurredAt: now,
                    warrantyID: after.id,
                    assetID: after.assetID,
                    newState: after.coverageState,
                    previousState: before.coverageState,
                    providerName: after.providerName,
                    remainingDays: eval.remainingDays
                )
            )
        }
    }
}
