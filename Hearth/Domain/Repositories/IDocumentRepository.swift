import Foundation

/// 【职责说明】：家庭文档元信息索引仓储接口，负责说明书/发票/保单/合同的元数据持久化。
/// 【设计模式】：仓储模式 (Repository)。
/// 【设计原则】：遵循接口隔离原则(ISP)与依赖倒置原则(DIP)，与二进制文件体存储解耦。
public protocol IDocumentRepository: Sendable {
    /// 【业务意图】：查询所有已归档文档元信息。
    /// 【边界条件】：空库返回空数组。
    /// 【副作用说明】：只读查询。
    func fetchAll() async throws -> [DocumentRecordEntity]

    /// 【业务意图】：按唯一标识查询单条文档元信息。
    /// 【边界条件】：不存在返回 `nil`。
    /// 【副作用说明】：只读查询。
    func fetch(byID id: UUID) async throws -> DocumentRecordEntity?

    /// 【业务意图】：查询关联到特定资产的文档元信息列表。
    /// 【边界条件】：无关联文档时返回空数组。
    /// 【副作用说明】：只读查询。
    func fetch(forAssetID assetID: UUID) async throws -> [DocumentRecordEntity]

    /// 【业务意图】：查询关联到特定维保执行日志的文档元信息列表。
    /// 【边界条件】：无关联文档时返回空数组。
    /// 【副作用说明】：只读查询。
    func fetch(forMaintenanceLogID logID: UUID) async throws -> [DocumentRecordEntity]

    /// 【业务意图】：查询关联到特定保修记录的文档元信息列表。
    /// 【边界条件】：无关联文档时返回空数组。
    /// 【副作用说明】：只读查询。
    func fetch(forWarrantyID warrantyID: UUID) async throws -> [DocumentRecordEntity]

    /// 【业务意图】：新增或更新一条文档元信息记录。
    /// 【边界条件】：以 `document.id` 为幂等键。
    /// 【副作用说明】：写入本地存储。
    func save(_ document: DocumentRecordEntity) async throws

    /// 【业务意图】：删除指定的文档元信息记录。
    /// 【边界条件】：目标不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除元信息记录（二进制文件的清理由调用方协同 `IDocumentBinaryStore` 执行）。
    func delete(id: UUID) async throws
}
