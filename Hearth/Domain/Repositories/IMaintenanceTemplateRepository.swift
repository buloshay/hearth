import Foundation

/// 【职责说明】：维保方案模板库仓储抽象接口，独立于任务仓储隔离模板管理职责。
/// 【设计模式】：仓储模式 (Repository)。
/// 【设计原则】：遵循接口隔离原则(ISP)与依赖倒置原则(DIP)。
public protocol IMaintenanceTemplateRepository: Sendable {
    /// 【业务意图】：获取全部维保模板（含内置与自定义）。
    /// 【边界条件】：空库返回空数组。
    /// 【副作用说明】：只读查询。
    func fetchAll() async throws -> [MaintenanceTemplateEntity]

    /// 【业务意图】：按模板 ID 查询单条模板记录。
    /// 【边界条件】：不存在返回 `nil`。
    /// 【副作用说明】：只读查询。
    func fetch(byID id: UUID) async throws -> MaintenanceTemplateEntity?

    /// 【业务意图】：新增或更新单条维保模板。
    /// 【边界条件】：以 `template.id` 为幂等匹配键。
    /// 【副作用说明】：写入本地持久化存储。
    func save(_ template: MaintenanceTemplateEntity) async throws

    /// 【业务意图】：批量新增或更新模板列表（主要用于内置模板库初始化与恢复）。
    /// 【边界条件】：列表为空时安全返回。
    /// 【副作用说明】：批量写入本地持久化存储。
    func saveBatch(_ templates: [MaintenanceTemplateEntity]) async throws

    /// 【业务意图】：删除指定维保模板。
    /// 【边界条件】：目标不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：从本地持久化存储移除模板记录。
    func delete(id: UUID) async throws
}
