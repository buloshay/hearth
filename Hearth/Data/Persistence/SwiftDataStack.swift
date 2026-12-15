import Foundation
import SwiftData

/// 【职责说明】：统一配置并构建「Hearth · 家档」的 SwiftData `ModelContainer`，支持磁盘落盘与纯内存测试隔离。
/// 【设计模式】：工厂方法模式 (Factory Method)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，向入口组装根提供稳定可控的持久化底座。
public enum SwiftDataStack {
    /// 声明应用全部持久化模型 Schema，便于未来版本化迁移（SchemaMigrationPlan）。
    public static let schema = Schema([
        RoomRecord.self,
        AssetRecord.self,
        MaintenanceTaskRecord.self,
        MaintenanceLogRecord.self,
        MaintenanceTemplateRecord.self,
        WarrantyPersistenceRecord.self,
        DocumentPersistenceRecord.self,
        ValuationSnapshotRecord.self
    ])

    /// 【业务意图】：创建并初始化 SwiftData 容器实例，供仓储层通过 `@ModelActor` 使用。
    /// 【边界条件】：
    /// - 当 `inMemory == true` 时仅驻留内存，适合单元测试；
    /// - 生产环境显式禁用 CloudKit 自动开启（`cloudKitDatabase: .none`），为后续步骤增量接入 CloudKit 预留平滑升级点。
    /// 【副作用说明】：当 `inMemory == false` 时会在应用沙盒 Application Support 下创建 SQLite 数据库文件。
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        if !inMemory,
           let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            try? FileManager.default.createDirectory(at: appSupport, withIntermediateDirectories: true)
        }
        let configuration = ModelConfiguration(
            "HearthLocalStore",
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            allowsSave: true,
            cloudKitDatabase: .none
        )
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            throw HearthError.persistenceFailure(reason: "初始化 SwiftData ModelContainer 失败：\(error.localizedDescription)")
        }
    }
}
