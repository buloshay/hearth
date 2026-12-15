import Foundation

/// 【职责说明】：文档归档可撤销命令，首次执行落盘二进制并建索引（同时回写维保日志与保修单），撤销时移除记录，重做时无损复原。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class ArchiveDocumentCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "ArchiveDocument"
    public let completionHapticCue: HapticCue? = .blueprintSnap

    private let draft: DocumentRecordEntity
    private let binary: DocumentBinaryPayload?
    private let pagePayloads: [DocumentBinaryPayload]
    private let service: any IDocumentVaultService
    private var archivedSnapshot: DocumentRecordEntity?

    /// 【业务意图】：构造单文件文档归档命令（兼容既往调用签名）。
    /// 【边界条件】：由 `service` 执行参数与文件体合法性校验。
    /// 【副作用说明】：无立即 I/O 副作用。
    public init(
        draft: DocumentRecordEntity,
        binary: DocumentBinaryPayload,
        service: any IDocumentVaultService
    ) {
        self.draft = draft
        self.binary = binary
        self.pagePayloads = []
        self.service = service
    }

    /// 【业务意图】：构造多模式文档归档命令（支持单文件、多页连续采集影像、以及纯手动元数据建档）。
    /// 【边界条件】：若 `binary` 与 `pagePayloads` 均为空，按纯手动建档处理。
    /// 【副作用说明】：无立即 I/O 副作用。
    public init(
        draft: DocumentRecordEntity,
        binary: DocumentBinaryPayload? = nil,
        pagePayloads: [DocumentBinaryPayload] = [],
        service: any IDocumentVaultService
    ) {
        self.draft = draft
        self.binary = binary
        self.pagePayloads = pagePayloads
        self.service = service
    }

    /// 【业务意图】：执行归档或重做恢复。
    /// 【边界条件】：首次执行落盘并生成 `archivedSnapshot`；重做直接复用原快照保证相对路径与 ID 一致。
    /// 【副作用说明】：写入沙盒文件、数据库记录及维保/保修双向引用。
    public func execute() async throws {
        if let archivedSnapshot {
            try await service.restoreDocument(archivedSnapshot)
        } else {
            archivedSnapshot = try await service.archiveDocument(
                draft: draft,
                binary: binary,
                pagePayloads: pagePayloads
            )
        }
    }

    /// 【业务意图】：撤销本次文档归档，移除索引并撤销维保日志/保修单回写（保留沙盒物理文件以支持后续 Redo）。
    /// 【边界条件】：若文档已被外部删除抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：移除元信息索引并清理关联引用。
    public func undo() async throws {
        let targetID = archivedSnapshot?.id ?? draft.id
        _ = try await service.deleteDocument(id: targetID, purgeBinary: false)
    }
}

/// 【职责说明】：文档元信息编辑或原件替换可撤销命令，记录变更前后完整快照以实现无损 Undo / Redo。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class UpdateDocumentCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "UpdateDocument"
    public let completionHapticCue: HapticCue? = .blueprintSnap

    private let before: DocumentRecordEntity
    private let after: DocumentRecordEntity
    private let replacementBinary: DocumentBinaryPayload?
    private let appendedPagePayloads: [DocumentBinaryPayload]
    private let service: any IDocumentVaultService
    private var updatedSnapshot: DocumentRecordEntity?

    /// 【业务意图】：构造更新文档命令，支持同时替换物理原件、重排页序或追加多页扫描影像。
    /// 【边界条件】：`before.id == after.id`。
    /// 【副作用说明】：无立即 I/O 副作用。
    public init(
        before: DocumentRecordEntity,
        after: DocumentRecordEntity,
        replacementBinary: DocumentBinaryPayload? = nil,
        appendedPagePayloads: [DocumentBinaryPayload] = [],
        service: any IDocumentVaultService
    ) {
        self.before = before
        self.after = after
        self.replacementBinary = replacementBinary
        self.appendedPagePayloads = appendedPagePayloads
        self.service = service
    }

    /// 【业务意图】：执行文档修改与关联迁移；若重做且先前已写入新文件则直接复用 `updatedSnapshot`。
    /// 【边界条件】：目标记录不存在时抛出错误。
    /// 【副作用说明】：更新仓储与维保/保修关联引用。
    public func execute() async throws {
        if let updatedSnapshot {
            _ = try await service.updateDocument(
                updatedSnapshot,
                replacementBinary: nil,
                appendedPagePayloads: []
            )
        } else {
            updatedSnapshot = try await service.updateDocument(
                after,
                replacementBinary: replacementBinary,
                appendedPagePayloads: appendedPagePayloads
            )
        }
    }

    /// 【业务意图】：撤销文档编辑并恢复修改前原件路径、分页顺序与维保/保修关联。
    /// 【边界条件】：目标文档需仍存在。
    /// 【副作用说明】：回写 `before` 快照并迁移关联引用。
    public func undo() async throws {
        _ = try await service.updateDocument(
            before,
            replacementBinary: nil,
            appendedPagePayloads: []
        )
    }
}

/// 【职责说明】：删除文档可撤销命令，执行时保留沙盒文件并捕获完整元数据，撤销时恢复索引及维保/保修回写。
/// 【设计模式】：命令模式 (Command) + 备忘录快照 (Memento)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public final class DeleteDocumentCommand: IHearthCommand, @unchecked Sendable {
    public let commandName: String = "DeleteDocument"
    public let completionHapticCue: HapticCue? = .destructiveAlert

    private let documentID: UUID
    private let service: any IDocumentVaultService
    private var capturedSnapshot: DocumentRecordEntity?

    /// 【业务意图】：构造删除文档命令。
    /// 【边界条件】：实际快照在 `execute()` 时捕获。
    /// 【副作用说明】：无立即副作用。
    public init(documentID: UUID, service: any IDocumentVaultService) {
        self.documentID = documentID
        self.service = service
    }

    /// 【业务意图】：删除文档元数据并清理双向关联引用。
    /// 【边界条件】：文档不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除数据库记录与维保/保修回写 ID。
    public func execute() async throws {
        capturedSnapshot = try await service.deleteDocument(id: documentID, purgeBinary: false)
    }

    /// 【业务意图】：撤销删除，无损恢复文档元数据与维保/保修双向引用。
    /// 【边界条件】：仅在已成功捕获快照后有效。
    /// 【副作用说明】：恢复数据库索引与维保日志 `attachmentDocumentIDs`。
    public func undo() async throws {
        guard let capturedSnapshot else {
            throw HearthError.commandExecutionFailure(commandName: commandName, reason: "缺少待恢复的文档快照。")
        }
        try await service.restoreDocument(capturedSnapshot)
    }
}
