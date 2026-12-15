import Foundation

/// 【职责说明】：应用启动引导状态枚举，向外观层反映持久化底座是否正常就绪或处于安全降级模式。
/// 【设计模式】：状态模式 (State)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum AppBootstrapState: Hashable, Sendable {
    /// 正在初始化容器与数据库。
    case initializing
    /// 持久化与依赖图全部正常就绪。
    case ready
    /// 磁盘数据库启动异常，已自动回退至内存安全容器以防止闪退。
    case degraded(reason: String)

    /// 【业务意图】：提供用于工程蓝图面板展示的简洁状态码。
    /// 【边界条件】：所有分支均返回大写等宽状态码。
    /// 【副作用说明】：无副作用。
    public var statusCode: String {
        switch self {
        case .initializing:
            return "INIT"
        case .ready:
            return "READY"
        case .degraded:
            return "DEGRADED"
        }
    }
}
