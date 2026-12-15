import Foundation

/// 【职责说明】：家庭房间仓储抽象接口，定义房间实体的持久化读写、批量保存与排序权重更新契约。
/// 【设计模式】：仓储模式 (Repository)。
/// 【设计原则】：遵循接口隔离原则(ISP)与依赖倒置原则(DIP)，仅包含房间领域所需操作。
public protocol IRoomRepository: Sendable {
    /// 【业务意图】：按排序权重与名称读取所有家庭房间列表。
    /// 【边界条件】：无房间时返回空数组。
    /// 【副作用说明】：只读数据库查询。
    func fetchAll() async throws -> [RoomEntity]

    /// 【业务意图】：按唯一标识精确查找单个房间。
    /// 【边界条件】：找不到时返回 `nil`，不抛出异常。
    /// 【副作用说明】：只读数据库查询。
    func fetch(byID id: UUID) async throws -> RoomEntity?

    /// 【业务意图】：新增或更新（Upsert）一条家庭房间记录。
    /// 【边界条件】：以 `room.id` 作为幂等主键进行更新或插入。
    /// 【副作用说明】：持久化写入本地存储上下文。
    func save(_ room: RoomEntity) async throws

    /// 【业务意图】：在单一持久化事务内批量保存多个房间实体（用于子空间层级调整）。
    /// 【边界条件】：空数组时安全跳过。
    /// 【副作用说明】：写入本地持久化存储。
    func saveBatch(_ rooms: [RoomEntity]) async throws

    /// 【业务意图】：按传入 ID 列表顺序批量重设各房间的 `sortOrder`。
    /// 【边界条件】：列表外的其余房间保持原有相对顺序紧随其后。
    /// 【副作用说明】：持久化更新 `sortOrder` 与 `updatedAt`。
    func updateSortOrders(_ orderedRoomIDs: [UUID], updatedAt: Date) async throws

    /// 【业务意图】：按标识删除指定房间；关联资产的房间外键（含标量 `roomID`）将安全置空，不误删资产。
    /// 【边界条件】：若目标不存在，明确抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：修改本地持久化存储。
    func delete(id: UUID) async throws
}
