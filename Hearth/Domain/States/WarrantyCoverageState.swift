import Foundation

/// 【职责说明】：保修保障状态枚举，精确描述在保中、临期、已过期、延保中与无保修五种法定及商业保障状态。
/// 【设计模式】：状态模式 (State)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum WarrantyCoverageState: String, CaseIterable, IFiniteState {
    /// 处于有效质保期内。
    case active
    /// 即将到期（位于到期预警窗口内，默认 30 天）。
    case expiringSoon
    /// 已超过保修截止日期。
    case expired
    /// 延保方案或附加保障期生效中。
    case extended
    /// 无保修保障（保修月数为 0 或未购买/未纳入质保）。
    case noWarranty

    /// 状态域中文名称。
    public static let stateDomainName = "保修记录"

    /// 【业务意图】：定义五态保修记录允许迁移的目标状态集合。
    /// 【边界条件】：
    /// - `.noWarranty` 可通过补登质保或延保迁移至 `.active` / `.expiringSoon` / `.extended`，不允许直接越迁至 `.expired`；
    /// - `.expired` 可通过办理延保或修正起保日期恢复至 `.active` / `.expiringSoon` / `.extended`，不允许退回 `.noWarranty`。
    /// 【副作用说明】：无副作用。
    public var allowedNextStates: Set<WarrantyCoverageState> {
        switch self {
        case .noWarranty:
            return [.active, .expiringSoon, .extended]
        case .active:
            return [.expiringSoon, .expired, .extended, .noWarranty]
        case .expiringSoon:
            return [.active, .expired, .extended]
        case .extended:
            return [.expiringSoon, .expired, .active]
        case .expired:
            return [.active, .expiringSoon, .extended]
        }
    }
}
