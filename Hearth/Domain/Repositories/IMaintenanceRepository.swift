import Foundation

/// 【职责说明】：维保任务与打卡日志仓储抽象接口。
/// 【设计模式】：仓储模式 (Repository)。
/// 【设计原则】：遵循接口隔离原则(ISP)与依赖倒置原则(DIP)。
public protocol IMaintenanceRepository: Sendable {
    /// 【业务意图】：获取全部家庭维保任务列表。
    /// 【边界条件】：空库时返回空数组。
    /// 【副作用说明】：只读查询。
    func fetchAllTasks() async throws -> [MaintenanceTaskEntity]

    /// 【业务意图】：按任务 ID 查询单条维保计划。
    /// 【边界条件】：不存在返回 `nil`。
    /// 【副作用说明】：只读查询。
    func fetchTask(byID id: UUID) async throws -> MaintenanceTaskEntity?

    /// 【业务意图】：按资产标识查询挂载在该物品上的所有维保任务。
    /// 【边界条件】：无匹配任务时返回空数组。
    /// 【副作用说明】：只读查询。
    func fetchTasks(forAssetID assetID: UUID) async throws -> [MaintenanceTaskEntity]

    /// 【业务意图】：新增或更新维保任务记录。
    /// 【边界条件】：以 `task.id` 为幂等匹配键。
    /// 【副作用说明】：写入本地存储。
    func saveTask(_ task: MaintenanceTaskEntity) async throws

    /// 【业务意图】：删除指定维保任务及其下属打卡日志。
    /// 【边界条件】：目标不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除本地持久化记录。
    func deleteTask(id: UUID) async throws

    /// 【业务意图】：追加一条维保完成打卡历史记录。
    /// 【边界条件】：对应 `log.taskID` 的任务必须存在，否则抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：向本地存储追加一条日志。
    func appendLog(_ log: MaintenanceLogEntity) async throws

    /// 【业务意图】：幂等保存（新建或更新）一条维保历史记录，用于示例初始化或日志修正。
    /// 【边界条件】：对应 `log.taskID` 的任务必须存在，否则抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：写入本地持久化记录。
    func saveLog(_ log: MaintenanceLogEntity) async throws

    /// 【业务意图】：删除指定 ID 的打卡历史日志（常用于撤销打卡或补录）。
    /// 【边界条件】：日志不存在时抛出 `HearthError.recordNotFound`。
    /// 【副作用说明】：删除本地持久化记录。
    func deleteLog(id: UUID) async throws

    /// 【业务意图】：按打卡时间倒序获取全部历史执行日志。
    /// 【边界条件】：无日志时返回空数组。
    /// 【副作用说明】：只读查询。
    func fetchAllLogs() async throws -> [MaintenanceLogEntity]

    /// 【业务意图】：按打卡时间倒序获取指定任务的历史执行日志。
    /// 【边界条件】：无日志时返回空数组。
    /// 【副作用说明】：只读查询。
    func fetchLogs(forTaskID taskID: UUID) async throws -> [MaintenanceLogEntity]

    /// 【业务意图】：批量查询多个任务 ID 对应的历史执行日志（例如资产详情页聚合同设备多条维保任务记录）。
    /// 【边界条件】：`taskIDs` 为空时直接返回空数组。
    /// 【副作用说明】：只读查询。
    func fetchLogs(forTaskIDs taskIDs: [UUID]) async throws -> [MaintenanceLogEntity]

    /// 【业务意图】：原子恢复被删除的维保任务及其历史日志快照（支持删除任务命令撤销）。
    /// 【边界条件】：按 `task.id` 与 `log.id` 幂等写入。
    /// 【副作用说明】：写入本地持久化存储。
    func restoreTaskWithLogs(_ task: MaintenanceTaskEntity, logs: [MaintenanceLogEntity]) async throws
}
