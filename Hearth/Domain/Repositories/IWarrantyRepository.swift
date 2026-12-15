import Foundation

/// 【职责说明】：保修记录仓储抽象接口，负责物品保修档案的存取契约。
/// 【设计模式】：仓储模式 (Repository)。
/// 【设计原则】：遵循接口隔离原则(ISP)与依赖倒置原则(DIP)。
public protocol IWarrantyRepository: Sendable {
    /// 【业务意图】：查询全屋所有保修档案。
    /// 【边界条件】：空库返回空数组。
    /// 【副作用说明】：只读查询。
    func fetchAll() async throws -> [WarrantyRecordEntity]

    /// 【业务意图】：查询指定物品关联的所有保修记录。
    /// 【边界条件】：无记录时返回空数组。
    /// 【副作用说明】：只读查询。
    func fetch(forAssetID assetID: UUID) async throws -> [WarrantyRecordEntity]

    /// 【业务意图】：按保修档案唯一标识检索单条记录。
    /// 【边界条件】：未找到时返回 `nil`。
    /// 【副作用说明】：只读查询。
    func fetch(byID id: UUID) async throws -> WarrantyRecordEntity?

    /// 【业务意图】：新增或更新一条保修档案。
    /// 【边界条件】：以 `warranty.id` 为幂等键；关联资产存在时自动建立外键关联。
    /// 【副作用说明】：写入本地持久化存储。
    func save(_ warranty: WarrantyRecordEntity) async throws

    /// 【业务意图】：删除指定保修档案。
    /// 【边界条件】：找不到目标时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除本地持久化记录。
    func delete(id: UUID) async throws
}
