import Foundation

/// 【职责说明】：统一拦截并调度用户操作命令，维护有限深度的撤销（Undo）与重做（Redo）历史栈，并联动触觉反馈。
/// 【设计模式】：命令模式 (Command) + 中介者模式 (Mediator)。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)，UI 层只需提交命令，无需知晓触觉策略与历史栈内部细节。
public actor CommandDispatcher {
    private var undoStack: [any IHearthCommand] = []
    private var redoStack: [any IHearthCommand] = []
    private let maxHistoryDepth: Int
    private let hapticStrategy: (any IHapticFeedbackStrategy)?

    /// 【业务意图】：初始化命令调度器，注入可选触觉反馈策略并设定历史栈最大容量。
    /// 【边界条件】：`maxHistoryDepth` 若小于 1 将被钳位为 1，防止非法配置导致历史不可用。
    /// 【副作用说明】：初始化内存中的撤销与重做栈。
    public init(
        maxHistoryDepth: Int = 50,
        hapticStrategy: (any IHapticFeedbackStrategy)? = nil
    ) {
        self.maxHistoryDepth = max(1, maxHistoryDepth)
        self.hapticStrategy = hapticStrategy
    }

    /// 【业务意图】：查询当前是否存在可撤销的操作命令。
    /// 【边界条件】：线程安全地通过 actor 隔离访问。
    /// 【副作用说明】：无副作用。
    public var canUndo: Bool {
        !undoStack.isEmpty
    }

    /// 【业务意图】：查询当前是否存在可重做的操作命令。
    /// 【边界条件】：当新命令执行后，重做栈会被清空。
    /// 【副作用说明】：无副作用。
    public var canRedo: Bool {
        !redoStack.isEmpty
    }

    /// 【业务意图】：执行命令并将其压入撤销栈，同时清空失效的重做分支并触发配置好的触觉反馈。
    /// 【边界条件】：若命令执行抛出错误，命令不会进入撤销栈，原有撤销/重做栈保持不变。
    /// 【副作用说明】：执行命令的业务副作用，更新历史栈，并可能触发主线程触觉反馈。
    public func dispatch(_ command: any IHearthCommand) async throws {
        try await command.execute()
        undoStack.append(command)
        if undoStack.count > maxHistoryDepth {
            undoStack.removeFirst(undoStack.count - maxHistoryDepth)
        }
        redoStack.removeAll()
        await triggerHapticIfNeeded(command.completionHapticCue)
    }

    /// 【业务意图】：撤销最近一次成功执行的命令，并将其转移到重做栈。
    /// 【边界条件】：当撤销栈为空时安全返回 `false`，不抛出异常。
    /// 【副作用说明】：回滚最近命令的状态变更并更新历史栈。
    @discardableResult
    public func undo() async throws -> Bool {
        guard let command = undoStack.popLast() else {
            return false
        }
        do {
            try await command.undo()
            redoStack.append(command)
            await triggerHapticIfNeeded(.tactileTap)
            return true
        } catch {
            // 回滚失败时将命令恢复回撤销栈，避免丢失历史记录。
            undoStack.append(command)
            throw error
        }
    }

    /// 【业务意图】：重做最近一次被撤销的命令，并将其重新压回撤销栈。
    /// 【边界条件】：当重做栈为空时安全返回 `false`。
    /// 【副作用说明】：重新应用命令变更并更新历史栈。
    @discardableResult
    public func redo() async throws -> Bool {
        guard let command = redoStack.popLast() else {
            return false
        }
        do {
            try await command.execute()
            undoStack.append(command)
            await triggerHapticIfNeeded(command.completionHapticCue)
            return true
        } catch {
            redoStack.append(command)
            throw error
        }
    }

    /// 【业务意图】：在主线程安全触发命令关联的触觉提示。
    /// 【边界条件】：当 `cue` 或 `hapticStrategy` 为空时直接忽略。
    /// 【副作用说明】：调用 UIKit 触觉生成器。
    private func triggerHapticIfNeeded(_ cue: HapticCue?) async {
        guard let cue, let hapticStrategy else { return }
        await hapticStrategy.trigger(cue)
    }
}
