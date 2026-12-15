import Foundation

/// 【职责说明】：家庭资产仓储抽象接口，定义资产台账的查询、单条持久化与批量操作契约。
/// 【设计模式】：仓储模式 (Repository)。
/// 【设计原则】：遵循接口隔离原则(ISP)与依赖倒置原则(DIP)。
public protocol IAssetRepository: Sendable {
    /// 【业务意图】：查询全屋所有资产记录。
    /// 【边界条件】：空库时返回空数组。
    /// 【副作用说明】：只读持久化查询。
    func fetchAll() async throws -> [AssetEntity]

    /// 【业务意图】：按指定房间过滤查询归属该空间的资产列表。
    /// 【边界条件】：`roomID` 无匹配资产时返回空数组。
    /// 【副作用说明】：只读持久化查询。
    func fetch(inRoomID roomID: UUID) async throws -> [AssetEntity]

    /// 【业务意图】：按唯一标识获取单件资产详情。
    /// 【边界条件】：未找到时返回 `nil`。
    /// 【副作用说明】：只读持久化查询。
    func fetch(byID id: UUID) async throws -> AssetEntity?

    /// 【业务意图】：新增或更新资产台账记录，并维护房间关联关系。
    /// 【边界条件】：若关联的 `roomID` 不存在，房间关系保持为 `nil` 并保留 `roomID` 标识或由存储层绑定。
    /// 【副作用说明】：持久化写入本地存储。
    func save(_ asset: AssetEntity) async throws

    /// 【业务意图】：在同一持久化事务内批量新增或更新多条资产记录。
    /// 【边界条件】：空数组时直接成功返回；任一失败则整体回滚异常。
    /// 【副作用说明】：批量写入本地存储。
    func saveBatch(_ assets: [AssetEntity]) async throws

    /// 【业务意图】：将指定资产集合批量迁移到目标房间（`toRoomID == nil` 表示移出房间转为待分配）。
    /// 【边界条件】：忽略不存在的 ID，返回实际更新后的实体列表。
    /// 【副作用说明】：批量更新房间关联与 `updatedAt`。
    @discardableResult
    func moveAssets(ids: [UUID], toRoomID: UUID?, updatedAt: Date) async throws -> [AssetEntity]

    /// 【业务意图】：为指定资产集合批量追加标签（自动去重与清理空白）。
    /// 【边界条件】：忽略空白标签与不存在的资产 ID，返回实际受影响实体列表。
    /// 【副作用说明】：批量更新 `tags` 与 `updatedAt`。
    @discardableResult
    func addTags(_ tags: [String], toAssetIDs ids: [UUID], updatedAt: Date) async throws -> [AssetEntity]

    /// 【业务意图】：删除指定资产记录（级联清理其专属保修单与任务）。
    /// 【边界条件】：记录不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除持久化数据。
    func delete(id: UUID) async throws

    /// 【业务意图】：在同一事务内批量删除指定资产集合，并返回被删除的完整实体快照（便于上层清理照片沙盒与发事件）。
    /// 【边界条件】：未找到的 ID 自动跳过；空数组直接返回空集合。
    /// 【副作用说明】：批量删除本地持久化数据。
    @discardableResult
    func deleteBatch(ids: [UUID]) async throws -> [AssetEntity]

    /// 【业务意图】：解除所有归属 `roomID` 的资产房间引用（用于删除房间时保护旗下资产安全转为待分配）。
    /// 【边界条件】：返回受影响资产的唯一标识列表。
    /// 【副作用说明】：批量置空资产的 `roomID` 与 ORM 关系。
    @discardableResult
    func clearRoomAssignment(forRoomID roomID: UUID, updatedAt: Date) async throws -> [UUID]
}
