import Foundation

/// 【职责说明】：定义「Hearth · 家档」全应用统一的领域与基础设施错误契约，便于上层统一捕获与用户提示。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)与里氏替换原则(LSP)，实现 `Sendable` 以适配 Swift 6 并发边界。
public enum HearthError: Error, Sendable, Equatable, LocalizedError {
    /// 指定的领域实体记录在持久化层中不存在。
    case recordNotFound(entityName: String, id: UUID)
    /// 持久化引擎读写或上下文保存失败。
    case persistenceFailure(reason: String)
    /// 非法的生命周期或任务状态流转请求。
    case invalidStateTransition(entityName: String, fromState: String, toState: String)
    /// 本地文档二进制存储读写失败或路径校验不通过。
    case documentStorageFailure(reason: String)
    /// 命令调度执行或撤销栈操作失败。
    case commandExecutionFailure(commandName: String, reason: String)
    /// 领域参数输入不合法（如负数金额、越界工期）。
    case invalidInput(field: String, reason: String)

    /// 【业务意图】：向日志与测试断言提供可读的中文错误描述。
    /// 【边界条件】：所有枚举分支均返回非空描述文本。
    /// 【副作用说明】：纯计算属性，无副作用。
    public var errorDescription: String? {
        switch self {
        case .recordNotFound(let entityName, let id):
            return "未找到类型为 \(entityName) 的记录（ID: \(id.uuidString)）。"
        case .persistenceFailure(let reason):
            return "本地持久化失败：\(reason)"
        case .invalidStateTransition(let entityName, let fromState, let toState):
            return "\(entityName) 不允许从状态 [\(fromState)] 流转至 [\(toState)]。"
        case .documentStorageFailure(let reason):
            return "文档存储操作失败：\(reason)"
        case .commandExecutionFailure(let commandName, let reason):
            return "命令 [\(commandName)] 执行异常：\(reason)"
        case .invalidInput(let field, let reason):
            return "字段 [\(field)] 参数无效：\(reason)"
        }
    }
}
