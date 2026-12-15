import Foundation

/// 【职责说明】：家庭资产生命周期状态机，管控“在役 -> 维护中 -> 封存 -> 报废退役”之间的合法流转。
/// 【设计模式】：状态模式 (State)。
/// 【设计原则】：遵循开闭原则(OCP)与单一职责原则(SRP)，将状态转移矩阵内聚于状态本身。
public enum AssetLifecycleState: String, CaseIterable, IFiniteState {
    /// 正在日常使用中。
    case inService
    /// 故障检修或送修中。
    case underMaintenance
    /// 暂时闲置或季节性封存（例如冬夏季收纳设备）。
    case inStorage
    /// 已报废、出售或回收退役（终态，不支持再直接恢复使用，防止历史台账失真）。
    case retired

    /// 状态域中文名称，用于异常提示。
    public static let stateDomainName = "家庭资产"

    /// 【业务意图】：定义当前资产生命周期状态允许迁移的合法目标状态集合。
    /// 【边界条件】：`retired` 为终态，允许集合为空。
    /// 【副作用说明】：纯计算属性，无副作用。
    public var allowedNextStates: Set<AssetLifecycleState> {
        switch self {
        case .inService:
            return [.underMaintenance, .inStorage, .retired]
        case .underMaintenance:
            return [.inService, .inStorage, .retired]
        case .inStorage:
            return [.inService, .underMaintenance, .retired]
        case .retired:
            return []
        }
    }
}
