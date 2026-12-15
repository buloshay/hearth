import Foundation

/// 【职责说明】：家庭资产估值快照持久化仓储接口协议，负责带时间戳快照的落盘写入、区间查询、最新快照检索与删除。
/// 【设计模式】：仓储模式 (Repository) + 接口隔离原则 (ISP)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与单一职责原则(SRP)，领域层不感知底层 SwiftData 实现细节。
public protocol IValuationSnapshotRepository: Sendable {
    /// 【业务意图】：按快照定格时间倒序拉取全部历史估值快照。
    /// 【边界条件】：空库返回空数组。
    /// 【副作用说明】：只读持久化查询。
    func fetchAll() async throws -> [ValuationSnapshotEntity]

    /// 【业务意图】：按唯一标识查询单条估值快照记录。
    /// 【边界条件】：不存在返回 `nil`。
    /// 【副作用说明】：只读持久化查询。
    func fetch(byID id: UUID) async throws -> ValuationSnapshotEntity?

    /// 【业务意图】：查询最近一次定格落库的估值快照。
    /// 【边界条件】：尚无快照时返回 `nil`。
    /// 【副作用说明】：只读持久化查询。
    func fetchLatest() async throws -> ValuationSnapshotEntity?

    /// 【业务意图】：按时间闭合区间与最大条数条件查询历史估值快照列表（按 `capturedAt` 倒序）。
    /// 【边界条件】：`startDate`、`endDate` 或 `limit` 为 `nil` 时对应边界不设限；`limit <= 0` 返回空数组。
    /// 【副作用说明】：只读持久化查询。
    func fetch(from startDate: Date?, to endDate: Date?, limit: Int?) async throws -> [ValuationSnapshotEntity]

    /// 【业务意图】：新增或覆盖保存一条估值快照实体。
    /// 【边界条件】：全部维度汇总以结构化 JSON 无损保存。
    /// 【副作用说明】：写入本地 SwiftData 数据库。
    func save(_ snapshot: ValuationSnapshotEntity) async throws

    /// 【业务意图】：按 ID 删除指定估值快照。
    /// 【边界条件】：记录不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：从本地数据库删除记录。
    func delete(id: UUID) async throws
}
