import Foundation

/// 【职责说明】：示例数据装载结果统计报告，用于反馈本轮操作写入或清理的数据条目规模。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct SampleSeedReport: Equatable, Sendable {
    /// 写入或清理的房间数量。
    public let roomsCount: Int
    /// 写入或清理的资产数量。
    public let assetsCount: Int
    /// 写入或清理的维保任务数量。
    public let tasksCount: Int
    /// 写入或清理的保修档案数量。
    public let warrantiesCount: Int
    /// 写入或清理的文档索引数量。
    public let documentsCount: Int

    /// 【业务意图】：构造示例装载/清理统计报告。
    /// 【边界条件】：所有计数非负。
    /// 【副作用说明】：无副作用。
    public init(
        roomsCount: Int,
        assetsCount: Int,
        tasksCount: Int,
        warrantiesCount: Int,
        documentsCount: Int
    ) {
        self.roomsCount = max(0, roomsCount)
        self.assetsCount = max(0, assetsCount)
        self.tasksCount = max(0, tasksCount)
        self.warrantiesCount = max(0, warrantiesCount)
        self.documentsCount = max(0, documentsCount)
    }

    /// 合计涉及的记录总条目数。
    public var totalRecordsCount: Int {
        roomsCount + assetsCount + tasksCount + warrantiesCount + documentsCount
    }
}

/// 【职责说明】：家庭示例数据装载与重置服务抽象契约，支撑首启引导与框架预览模式一键切换。
/// 【设计模式】：服务外观契约 (Service Facade Interface)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与接口隔离原则(ISP)。
public protocol ISampleDataSeeder: Sendable {
    /// 【业务意图】：以幂等方式将全套家庭演示数据写入本地持久化仓储。
    /// 【边界条件】：重复调用应以固定 UUID 覆盖更新，不得产生重复脏记录。
    /// 【副作用说明】：写入本地房间、资产、维保、保修及文档索引仓储。
    @discardableResult
    func loadSampleData() async throws -> SampleSeedReport

    /// 【业务意图】：仅移除由 `SampleHouseholdCatalog` 预置的演示记录，绝不误删用户自己创建的数据。
    /// 【边界条件】：遇到已不存在的样本 ID 应安全忽略不抛错。
    /// 【副作用说明】：从本地持久化删除预置样本实体。
    @discardableResult
    func clearSampleData() async throws -> SampleSeedReport

    /// 【业务意图】：探测当前本地仓储中是否已载入示例数据集。
    /// 【边界条件】：任一核心样本记录存在即视作已装载；空库返回 `false`。
    /// 【副作用说明】：只读仓储探测。
    func hasSampleDataLoaded() async throws -> Bool

    /// 【业务意图】：一次性读取全部仓储中当前持久化的家庭数据快照，供框架展示层统一刷新渲染。
    /// 【边界条件】：并发抓取五个仓储实体集合。
    /// 【副作用说明】：只读数据库查询。
    func fetchCurrentSnapshot() async throws -> SampleHouseholdSnapshot
}

/// 【职责说明】：标准示例数据装载器实现，编排 5 大本地仓储协同完成演示数据注入、探测与精准移除。
/// 【设计模式】：外观模式 (Facade) + 依赖注入仓储消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，不触碰具体 SwiftData 类型。
public final class SampleDataSeeder: ISampleDataSeeder {
    private let roomRepository: any IRoomRepository
    private let assetRepository: any IAssetRepository
    private let maintenanceRepository: any IMaintenanceRepository
    private let warrantyRepository: any IWarrantyRepository
    private let documentRepository: any IDocumentRepository
    private let clock: any IClock

    /// 【业务意图】：注入五大领域仓储接口与时钟策略构造示例数据装载器。
    /// 【边界条件】：所有参数均为线程安全协议实例。
    /// 【副作用说明】：无立即 I/O 副作用。
    public init(
        roomRepository: any IRoomRepository,
        assetRepository: any IAssetRepository,
        maintenanceRepository: any IMaintenanceRepository,
        warrantyRepository: any IWarrantyRepository,
        documentRepository: any IDocumentRepository,
        clock: any IClock
    ) {
        self.roomRepository = roomRepository
        self.assetRepository = assetRepository
        self.maintenanceRepository = maintenanceRepository
        self.warrantyRepository = warrantyRepository
        self.documentRepository = documentRepository
        self.clock = clock
    }

    /// 【业务意图】：生成当前基准时间的演示快照并按外键依赖顺序（房间 -> 资产 -> 维保/保修/文档）写入仓储。
    /// 【边界条件】：固定 UUID 写入，天然幂等。
    /// 【副作用说明】：持久化写入本地 SwiftData 容器。
    @discardableResult
    public func loadSampleData() async throws -> SampleSeedReport {
        let snapshot = SampleHouseholdCatalog.makeSnapshot(referenceDate: clock.now())

        for room in snapshot.rooms {
            try await roomRepository.save(room)
        }
        for asset in snapshot.assets {
            try await assetRepository.save(asset)
        }
        for task in snapshot.tasks {
            try await maintenanceRepository.saveTask(task)
        }
        for log in SampleHouseholdCatalog.makeSampleMaintenanceLogs(referenceDate: clock.now()) {
            try await maintenanceRepository.saveLog(log)
        }
        for warranty in snapshot.warranties {
            try await warrantyRepository.save(warranty)
        }
        for document in snapshot.documents {
            try await documentRepository.save(document)
        }

        return SampleSeedReport(
            roomsCount: snapshot.rooms.count,
            assetsCount: snapshot.assets.count,
            tasksCount: snapshot.tasks.count,
            warrantiesCount: snapshot.warranties.count,
            documentsCount: snapshot.documents.count
        )
    }

    /// 【业务意图】：按外键反序安全清除预置演示样本，保留非样本 ID 对应的真实用户数据。
    /// 【边界条件】：若某条样本记录已被手动删除，`HearthError.recordNotFound` 会被安全忽略。
    /// 【副作用说明】：删除持久化层中的样本数据。
    @discardableResult
    public func clearSampleData() async throws -> SampleSeedReport {
        var docRemoved = 0
        for id in SampleHouseholdCatalog.DocumentID.all {
            if try await deleteIgnoringNotFound { try await documentRepository.delete(id: id) } {
                docRemoved += 1
            }
        }

        var warrantyRemoved = 0
        for id in SampleHouseholdCatalog.WarrantyID.all {
            if try await deleteIgnoringNotFound { try await warrantyRepository.delete(id: id) } {
                warrantyRemoved += 1
            }
        }

        var taskRemoved = 0
        for id in SampleHouseholdCatalog.TaskID.all {
            if try await deleteIgnoringNotFound { try await maintenanceRepository.deleteTask(id: id) } {
                taskRemoved += 1
            }
        }

        var assetRemoved = 0
        for id in SampleHouseholdCatalog.AssetID.all {
            if try await deleteIgnoringNotFound { try await assetRepository.delete(id: id) } {
                assetRemoved += 1
            }
        }

        var roomRemoved = 0
        for id in SampleHouseholdCatalog.RoomID.all {
            if try await deleteIgnoringNotFound { try await roomRepository.delete(id: id) } {
                roomRemoved += 1
            }
        }

        return SampleSeedReport(
            roomsCount: roomRemoved,
            assetsCount: assetRemoved,
            tasksCount: taskRemoved,
            warrantiesCount: warrantyRemoved,
            documentsCount: docRemoved
        )
    }

    /// 【业务意图】：检测本地仓储中是否已有预置样本房间或样本资产。
    /// 【边界条件】：以 `RoomID.all` 或 `AssetID.all` 是否任一存在为准。
    /// 【副作用说明】：只读查询。
    public func hasSampleDataLoaded() async throws -> Bool {
        let sampleRoomIDs = Set(SampleHouseholdCatalog.RoomID.all)
        let rooms = try await roomRepository.fetchAll()
        if rooms.contains(where: { sampleRoomIDs.contains($0.id) }) {
            return true
        }
        let sampleAssetIDs = Set(SampleHouseholdCatalog.AssetID.all)
        let assets = try await assetRepository.fetchAll()
        return assets.contains(where: { sampleAssetIDs.contains($0.id) })
    }

    /// 【业务意图】：并发汇总五个持久化仓储中的所有当前实体。
    /// 【边界条件】：任一仓储抛错时中断并向上传递错误。
    /// 【副作用说明】：只读查询。
    public func fetchCurrentSnapshot() async throws -> SampleHouseholdSnapshot {
        async let rooms = roomRepository.fetchAll()
        async let assets = assetRepository.fetchAll()
        async let tasks = maintenanceRepository.fetchAllTasks()
        async let warranties = warrantyRepository.fetchAll()
        async let documents = documentRepository.fetchAll()

        return try await SampleHouseholdSnapshot(
            rooms: rooms,
            assets: assets,
            tasks: tasks,
            warranties: warranties,
            documents: documents
        )
    }

    /// 执行删除并在捕获 `recordNotFound` 时返回 `false` 而不是报错中断。
    private func deleteIgnoringNotFound(_ operation: () async throws -> Void) async throws -> Bool {
        do {
            try await operation()
            return true
        } catch HearthError.recordNotFound {
            return false
        }
    }
}
