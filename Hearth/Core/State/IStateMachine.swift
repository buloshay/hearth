import Foundation

/// 【职责说明】：状态机流转抽象契约，用于规范领域实体的合法状态集合与迁移校验，消除深层分支判断。
/// 【设计模式】：状态模式 (State)。
/// 【设计原则】：遵循开闭原则(OCP)与单一职责原则(SRP)。
public protocol IFiniteState: RawRepresentable, Hashable, Codable, Sendable where RawValue == String {
    /// 用于报错或调试的实体名称（如“资产”、“维保任务”）。
    static var stateDomainName: String { get }

    /// 当前状态允许流转的下一跳目标状态集合。
    var allowedNextStates: Set<Self> { get }

    /// 【业务意图】：校验从当前状态迁移到目标状态是否符合业务规则。
    /// 【边界条件】：同状态幂等切换通常允许或由具体状态集合决定。
    /// 【副作用说明】：纯只读校验，无状态修改。
    func canTransition(to nextState: Self) -> Bool

    /// 【业务意图】：执行状态校验并返回目标状态，若迁移非法则抛出统一 `HearthError.invalidStateTransition`。
    /// 【边界条件】：`nextState` 不在 `allowedNextStates` 中且不等于当前状态时将抛出异常。
    /// 【副作用说明】：无内部可变副作用，返回合法的下一状态值。
    func transition(to nextState: Self) throws -> Self
}

public extension IFiniteState {
    /// 【业务意图】：默认合法性判断实现：目标状态与当前状态一致或位于允许集合内即视为合法。
    /// 【边界条件】：依赖各状态实现提供准确的 `allowedNextStates`。
    /// 【副作用说明】：无副作用。
    func canTransition(to nextState: Self) -> Bool {
        self == nextState || allowedNextStates.contains(nextState)
    }

    /// 【业务意图】：默认状态流转守护方法，统一封装异常构造逻辑，避免各状态枚举重复编写 `guard`。
    /// 【边界条件】：非法流转必抛出 `HearthError.invalidStateTransition`。
    /// 【副作用说明】：无副作用。
    func transition(to nextState: Self) throws -> Self {
        guard canTransition(to: nextState) else {
            throw HearthError.invalidStateTransition(
                entityName: Self.stateDomainName,
                fromState: self.rawValue,
                toState: nextState.rawValue
            )
        }
        return nextState
    }
}
