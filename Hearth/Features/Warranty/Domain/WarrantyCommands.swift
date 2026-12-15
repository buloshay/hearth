import Foundation

/// 【职责说明】：新建保修档案的可撤销命令，执行时保存保修记录并排程本地临期通知，撤销时自动清理。
/// 【设计模式】：命令模式 (Command)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class CreateWarrantyCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "CreateWarranty"
    public let completionHapticCue: HapticCue? = .blueprintSnap

    private let warranty: WarrantyRecordEntity
    private let service: any IWarrantyTrackingService
    private var createdSnapshot: WarrantyRecordEntity?

    /// 【业务意图】：构造创建保修命令。
    /// 【边界条件】：参数校验由 `service` 完成。
    /// 【副作用说明】：无立即副作用。
    public init(warranty: WarrantyRecordEntity, service: any IWarrantyTrackingService) {
        self.warranty = warranty
        self.service = service
    }

    /// 【业务意图】：持久化新建保修档案并调度本地临期通知。
    /// 【边界条件】：校验失败抛出 `HearthError.invalidInput`。
    /// 【副作用说明】：写入保修仓储并发布 `WarrantyCreatedEvent`。
    public func execute() async throws {
        createdSnapshot = try await service.createWarranty(createdSnapshot ?? warranty)
    }

    /// 【业务意图】：撤销保修登记并移除本地通知队列。
    /// 【边界条件】：若目标已不存在则抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除刚创建的保修档案。
    public func undo() async throws {
        let targetID = createdSnapshot?.id ?? warranty.id
        _ = try await service.deleteWarranty(id: targetID)
    }
}

/// 【职责说明】：编辑保修档案的可撤销命令，基于变更前后快照实现无损回滚。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct UpdateWarrantyCommand: IHearthCommand {
    public let commandName: String = "UpdateWarranty"
    public let completionHapticCue: HapticCue? = .blueprintSnap

    private let before: WarrantyRecordEntity
    private let after: WarrantyRecordEntity
    private let service: any IWarrantyTrackingService

    /// 【业务意图】：注入编辑前后保修记录快照构造更新命令。
    /// 【边界条件】：`before.id == after.id`。
    /// 【副作用说明】：无立即副作用。
    public init(
        before: WarrantyRecordEntity,
        after: WarrantyRecordEntity,
        service: any IWarrantyTrackingService
    ) {
        self.before = before
        self.after = after
        self.service = service
    }

    /// 【业务意图】：提交更新后保修档案并重建本地通知。
    /// 【边界条件】：目标不存在或校验失败抛出错误。
    /// 【副作用说明】：更新仓储并广播 `WarrantyUpdatedEvent`。
    public func execute() async throws {
        _ = try await service.updateWarranty(after)
    }

    /// 【业务意图】：撤销编辑，精确还原变更前所有字段与本地提醒。
    /// 【边界条件】：目标仍存在时方可还原。
    /// 【副作用说明】：回写原保修快照。
    public func undo() async throws {
        _ = try await service.updateWarranty(before)
    }
}

/// 【职责说明】：删除保修档案的可撤销命令，缓存删除前完整档案及多条售后报修记录以便一键复原。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class DeleteWarrantyCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "DeleteWarranty"
    public let completionHapticCue: HapticCue? = .destructiveAlert

    private let warrantyID: UUID
    private let service: any IWarrantyTrackingService
    private var capturedSnapshot: WarrantyRecordEntity?

    /// 【业务意图】：构造删除保修档案命令。
    /// 【边界条件】：执行时才会捕获完整记录快照。
    /// 【副作用说明】：无立即副作用。
    public init(warrantyID: UUID, service: any IWarrantyTrackingService) {
        self.warrantyID = warrantyID
        self.service = service
    }

    /// 【业务意图】：删除保修档案并注销其本地通知。
    /// 【边界条件】：目标不存在抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除持久化记录并缓存备忘录快照。
    public func execute() async throws {
        capturedSnapshot = try await service.deleteWarranty(id: warrantyID)
    }

    /// 【业务意图】：撤销删除，完整恢复保修记录、所有售后报修时间轴与本地提醒。
    /// 【边界条件】：需先成功执行过 `execute()`。
    /// 【副作用说明】：写回持久化仓储并重建通知。
    public func undo() async throws {
        guard let capturedSnapshot else {
            throw HearthError.commandExecutionFailure(commandName: commandName, reason: "缺少待恢复的保修快照。")
        }
        try await service.restoreWarranty(capturedSnapshot)
    }
}

/// 【职责说明】：办理保修延保的可撤销命令，追加延保月数并保留延保前快照以供回滚。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class ExtendWarrantyCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "ExtendWarranty"
    public let completionHapticCue: HapticCue? = .taskComplete

    private let warrantyID: UUID
    private let additionalMonths: Int
    private let updatedTermsNote: String?
    private let service: any IWarrantyTrackingService
    private var beforeSnapshot: WarrantyRecordEntity?

    /// 【业务意图】：构造延保办理命令。
    /// 【边界条件】：`additionalMonths` 必须为正整数。
    /// 【副作用说明】：无立即副作用。
    public init(
        warrantyID: UUID,
        additionalMonths: Int,
        updatedTermsNote: String? = nil,
        service: any IWarrantyTrackingService
    ) {
        self.warrantyID = warrantyID
        self.additionalMonths = additionalMonths
        self.updatedTermsNote = updatedTermsNote
        self.service = service
    }

    /// 【业务意图】：追加延保月数并流转保修状态至 `.extended`（或临期）。
    /// 【边界条件】：总月数越界时抛出异常。
    /// 【副作用说明】：写入仓储、重建通知并广播 `WarrantyExtendedEvent`。
    public func execute() async throws {
        let pair = try await service.extendWarranty(
            id: warrantyID,
            additionalMonths: additionalMonths,
            updatedTermsNote: updatedTermsNote
        )
        beforeSnapshot = pair.before
    }

    /// 【业务意图】：撤销本次延保操作，精确还原延保前月数、条款与状态。
    /// 【边界条件】：需已执行过 `execute()`。
    /// 【副作用说明】：恢复延保前记录。
    public func undo() async throws {
        guard let beforeSnapshot else {
            throw HearthError.commandExecutionFailure(commandName: commandName, reason: "缺少延保前状态快照。")
        }
        _ = try await service.updateWarranty(beforeSnapshot)
    }
}

/// 【职责说明】：新增售后报修记录的可撤销命令。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class AddWarrantyClaimCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "AddWarrantyClaim"
    public let completionHapticCue: HapticCue? = .blueprintSnap

    private let warrantyID: UUID
    private let claim: WarrantyClaimRecordEntity
    private let service: any IWarrantyTrackingService
    private var beforeSnapshot: WarrantyRecordEntity?

    /// 【业务意图】：构造新增售后报修命令。
    /// 【边界条件】：需传入完整 `WarrantyClaimRecordEntity`。
    /// 【副作用说明】：无立即副作用。
    public init(
        warrantyID: UUID,
        claim: WarrantyClaimRecordEntity,
        service: any IWarrantyTrackingService
    ) {
        self.warrantyID = warrantyID
        self.claim = claim
        self.service = service
    }

    /// 【业务意图】：追加售后报修记录并重算保修状态。
    /// 【边界条件】：故障描述不能为空。
    /// 【副作用说明】：更新持久化记录并广播 `WarrantyClaimRecordedEvent`。
    public func execute() async throws {
        let pair = try await service.addClaim(toWarrantyID: warrantyID, claim: claim)
        beforeSnapshot = pair.before
    }

    /// 【业务意图】：撤销新增报修记录并还原变更前保修状态。
    /// 【边界条件】：需先成功执行过 `execute()`。
    /// 【副作用说明】：恢复保修记录。
    public func undo() async throws {
        guard let beforeSnapshot else {
            throw HearthError.commandExecutionFailure(commandName: commandName, reason: "缺少新增报修前快照。")
        }
        _ = try await service.updateWarranty(beforeSnapshot)
    }
}

/// 【职责说明】：更新售后报修记录的可撤销命令。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class UpdateWarrantyClaimCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "UpdateWarrantyClaim"
    public let completionHapticCue: HapticCue? = .tactileTap

    private let warrantyID: UUID
    private let claim: WarrantyClaimRecordEntity
    private let service: any IWarrantyTrackingService
    private var beforeSnapshot: WarrantyRecordEntity?

    /// 【业务意图】：构造编辑报修记录命令。
    /// 【边界条件】：目标报修记录须存在。
    /// 【副作用说明】：无立即副作用。
    public init(
        warrantyID: UUID,
        claim: WarrantyClaimRecordEntity,
        service: any IWarrantyTrackingService
    ) {
        self.warrantyID = warrantyID
        self.claim = claim
        self.service = service
    }

    /// 【业务意图】：提交报修记录变更并重算状态。
    /// 【边界条件】：校验失败或记录缺失抛出异常。
    /// 【副作用说明】：写入数据库并广播事件。
    public func execute() async throws {
        let pair = try await service.updateClaim(inWarrantyID: warrantyID, claim: claim)
        beforeSnapshot = pair.before
    }

    /// 【业务意图】：撤销报修记录编辑。
    /// 【边界条件】：需先成功执行过 `execute()`。
    /// 【副作用说明】：恢复变更前保修与报修快照。
    public func undo() async throws {
        guard let beforeSnapshot else {
            throw HearthError.commandExecutionFailure(commandName: commandName, reason: "缺少编辑报修前快照。")
        }
        _ = try await service.updateWarranty(beforeSnapshot)
    }
}

/// 【职责说明】：删除售后报修记录的可撤销命令。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class DeleteWarrantyClaimCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "DeleteWarrantyClaim"
    public let completionHapticCue: HapticCue? = .destructiveAlert

    private let warrantyID: UUID
    private let claimID: UUID
    private let service: any IWarrantyTrackingService
    private var beforeSnapshot: WarrantyRecordEntity?

    /// 【业务意图】：构造删除报修记录命令。
    /// 【边界条件】：目标存在方可删除。
    /// 【副作用说明】：无立即副作用。
    public init(warrantyID: UUID, claimID: UUID, service: any IWarrantyTrackingService) {
        self.warrantyID = warrantyID
        self.claimID = claimID
        self.service = service
    }

    /// 【业务意图】：删除指定报修记录并重算保修状态。
    /// 【边界条件】：找不到目标报修记录抛出错误。
    /// 【副作用说明】：更新仓储并留存回滚快照。
    public func execute() async throws {
        let pair = try await service.deleteClaim(claimID: claimID, fromWarrantyID: warrantyID)
        beforeSnapshot = pair.before
    }

    /// 【业务意图】：撤销删除，恢复该报修记录及原保障状态。
    /// 【边界条件】：需先成功执行过 `execute()`。
    /// 【副作用说明】：回写保修快照。
    public func undo() async throws {
        guard let beforeSnapshot else {
            throw HearthError.commandExecutionFailure(commandName: commandName, reason: "缺少删除报修前快照。")
        }
        _ = try await service.updateWarranty(beforeSnapshot)
    }
}

/// 【职责说明】：同订单多件物品批量登记保修的可撤销命令，单次执行落库整批档案，撤销时原子回滚全部批次记录。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class BatchCreateWarrantiesCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "BatchCreateWarranties"
    public let completionHapticCue: HapticCue? = .taskComplete

    private let warranties: [WarrantyRecordEntity]
    private let orderNumber: String
    private let service: any IWarrantyTrackingService
    private var createdSnapshots: [WarrantyRecordEntity] = []

    /// 【业务意图】：构造同订单批量创建保修命令。
    /// 【边界条件】：`warranties` 非空时逐条校验并落库。
    /// 【副作用说明】：无立即副作用。
    public init(
        warranties: [WarrantyRecordEntity],
        orderNumber: String,
        service: any IWarrantyTrackingService
    ) {
        self.warranties = warranties
        self.orderNumber = orderNumber
        self.service = service
    }

    /// 【业务意图】：执行批量登记（或重做恢复先前捕获的整批记录）。
    /// 【边界条件】：校验任一条目失败时整批不写入。
    /// 【副作用说明】：写入保修仓储、排程通知并发布 `WarrantiesBatchCreatedEvent`。
    public func execute() async throws {
        let targets = createdSnapshots.isEmpty ? warranties : createdSnapshots
        createdSnapshots = try await service.createBatchWarranties(targets, orderNumber: orderNumber)
    }

    /// 【业务意图】：原子撤销本批次新建的全部保修单并清除本地通知排程。
    /// 【边界条件】：依赖 `execute()` 捕获的记录快照集合。
    /// 【副作用说明】：批量移除本批次创建的保修记录。
    public func undo() async throws {
        let targetIDs = createdSnapshots.isEmpty ? warranties.map(\.id) : createdSnapshots.map(\.id)
        _ = try await service.deleteWarrantiesBatch(ids: targetIDs)
    }
}
