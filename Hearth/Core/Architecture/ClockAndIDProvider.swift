import Foundation

/// 【职责说明】：时间源抽象接口，隔离系统时钟与业务计算，保证折旧、保修及维保推算的可测试性。
/// 【设计模式】：策略模式 (Strategy)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与接口隔离原则(ISP)，仅暴露获取当前时间所需的最小契约。
public protocol IClock: Sendable {
    /// 【业务意图】：获取当前标准时间点，用于记录时间戳、折旧周期计算及保修到期比对。
    /// 【边界条件】：返回 UTC 基准的 `Date` 实例，不依赖设备本地时区展示格式。
    /// 【副作用说明】：纯只读操作，无任何外部状态副作用。
    func now() -> Date
}

/// 【职责说明】：系统实时时钟实现，在生产环境中向业务层提供真实系统时间。
/// 【设计模式】：策略模式 (Strategy) 的具体实现。
/// 【设计原则】：遵循里氏替换原则(LSP)与单一职责原则(SRP)，可无差别替换任何 `IClock` 实现。
public struct SystemClock: IClock {
    /// 【业务意图】：构造默认系统时钟实例。
    /// 【边界条件】：无特殊前置条件。
    /// 【副作用说明】：无副作用。
    public init() {}

    /// 【业务意图】：返回当前系统时间。
    /// 【边界条件】：受设备系统时间调整影响。
    /// 【副作用说明】：无副作用。
    public func now() -> Date {
        Date()
    }
}

/// 【职责说明】：固定时间桩实现，专用于单元测试与确定性回放场景。
/// 【设计模式】：策略模式 (Strategy) 的测试替身实现。
/// 【设计原则】：遵循里氏替换原则(LSP)，保证测试下时间计算完全可预测。
public struct FixedClock: IClock {
    private let fixedDate: Date

    /// 【业务意图】：使用指定的固定时间点初始化时钟桩。
    /// 【边界条件】：调用方需传入有效的 `Date` 值。
    /// 【副作用说明】：无副作用。
    public init(fixedDate: Date) {
        self.fixedDate = fixedDate
    }

    /// 【业务意图】：始终返回预设的固定时间点。
    /// 【边界条件】：时间不会随真实时间流逝而推进。
    /// 【副作用说明】：无副作用。
    public func now() -> Date {
        fixedDate
    }
}

/// 【职责说明】：唯一标识符生成器抽象接口，避免业务层直接硬编码 `UUID()` 构造逻辑。
/// 【设计模式】：策略模式 (Strategy)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与接口隔离原则(ISP)。
public protocol IIDGenerator: Sendable {
    /// 【业务意图】：生成一个新的全局唯一标识符，用于领域实体或事件标识。
    /// 【边界条件】：返回标准 RFC 4122 UUID。
    /// 【副作用说明】：无持久化副作用。
    func nextID() -> UUID
}

/// 【职责说明】：基于系统 `UUID` 的标准标识符生成器。
/// 【设计模式】：策略模式 (Strategy) 的具体实现。
/// 【设计原则】：遵循单一职责原则(SRP)与里氏替换原则(LSP)。
public struct UUIDGenerator: IIDGenerator {
    /// 【业务意图】：构造默认 UUID 生成器实例。
    /// 【边界条件】：无特殊前置条件。
    /// 【副作用说明】：无副作用。
    public init() {}

    /// 【业务意图】：生成随机 UUID。
    /// 【边界条件】：无特殊边界限制。
    /// 【副作用说明】：读取系统熵池生成随机 UUID，无业务状态变更。
    public func nextID() -> UUID {
        UUID()
    }
}
