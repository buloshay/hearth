import Foundation

/// 【职责说明】：可撤销与可重做的用户操作命令抽象契约，将业务动作封装为独立对象。
/// 【设计模式】：命令模式 (Command)。
/// 【设计原则】：遵循开闭原则(OCP)与依赖倒置原则(DIP)，新增操作只需新增命令实现类，无需修改调度器。
public protocol IHearthCommand: Sendable {
    /// 命令的唯一可读名称，用于审计日志与调试展示。
    var commandName: String { get }

    /// 命令关联的触觉反馈提示类型，为 nil 时不主动触发额外震动。
    var completionHapticCue: HapticCue? { get }

    /// 【业务意图】：执行该命令对应的业务变更动作。
    /// 【边界条件】：若执行失败应抛出 `HearthError`，并确保不产生半成品脏状态。
    /// 【副作用说明】：可能修改持久化仓储或发布领域事件。
    func execute() async throws

    /// 【业务意图】：逆向回滚该命令产生的变更，恢复到执行前快照状态。
    /// 【边界条件】：仅在命令成功执行后允许调用；不可撤销命令应显式抛出异常。
    /// 【副作用说明】：恢复持久化状态并可能发布回滚关联事件。
    func undo() async throws
}
