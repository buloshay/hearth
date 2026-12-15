import Foundation

/// 【职责说明】：文档金库沙盒容量分级统计快照（区分原图目录、缩略图目录与其他文件）。
/// 【设计模式】：只读统计值对象 (Statistics Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct DocumentStorageStats: Equatable, Sendable {
    /// 沙盒内总占用字节数。
    public let totalBytes: Int64
    /// 原图分级目录（`originals/`）字节数。
    public let originalsBytes: Int64
    /// 缩略图分级目录（`thumbnails/`）字节数。
    public let thumbnailsBytes: Int64
    /// 其他直存文档文件（如 PDF 原件）字节数。
    public let otherFilesBytes: Int64
    /// 磁盘实际文件总数量。
    public let fileCount: Int
    /// 原图文件数量。
    public let originalFileCount: Int
    /// 缩略图文件数量。
    public let thumbnailFileCount: Int

    /// 【业务意图】：构造沙盒容量分级统计结果。
    /// 【边界条件】：全部字节数与件数钳位为非负整数。
    /// 【副作用说明】：纯内存值对象构造。
    public init(
        totalBytes: Int64,
        originalsBytes: Int64,
        thumbnailsBytes: Int64,
        otherFilesBytes: Int64,
        fileCount: Int,
        originalFileCount: Int,
        thumbnailFileCount: Int
    ) {
        self.totalBytes = max(0, totalBytes)
        self.originalsBytes = max(0, originalsBytes)
        self.thumbnailsBytes = max(0, thumbnailsBytes)
        self.otherFilesBytes = max(0, otherFilesBytes)
        self.fileCount = max(0, fileCount)
        self.originalFileCount = max(0, originalFileCount)
        self.thumbnailFileCount = max(0, thumbnailFileCount)
    }
}

/// 【职责说明】：沙盒孤儿文件清理执行报告（记录被清理的相对路径清单与释放的磁盘空间）。
/// 【设计模式】：只读结果值对象 (Report Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct OrphanCleanupReport: Equatable, Sendable {
    /// 已清理的孤儿文件相对路径列表。
    public let removedFilePaths: [String]
    /// 累计回收释放的磁盘字节数。
    public let reclaimedBytes: Int64
    /// 已清理的孤儿文件个数。
    public var removedCount: Int { removedFilePaths.count }

    /// 【业务意图】：构造孤儿文件清理结果报告。
    /// 【边界条件】：`reclaimedBytes` 钳位非负。
    /// 【副作用说明】：无副作用。
    public init(removedFilePaths: [String], reclaimedBytes: Int64) {
        self.removedFilePaths = removedFilePaths
        self.reclaimedBytes = max(0, reclaimedBytes)
    }
}

/// 【职责说明】：本地文档二进制文件存储接口，隔离沙盒文件 I/O、原图/缩略图分级存储、容量统计与孤儿文件清理细节。
/// 【设计模式】：策略模式 (Strategy) / 适配器模式 (Adapter)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，避免大体积 PDF/图片阻塞 SwiftData 数据库。
public protocol IDocumentBinaryStore: Sendable {
    /// 【业务意图】：将原始二进制数据写入安全沙盒目录，返回受控的相对存储路径。
    /// 【边界条件】：`data` 不能为空；扩展名会自动清洗非法路径字符。
    /// 【副作用说明】：在应用私有沙盒中创建新文件。
    func write(data: Data, fileExtension: String) async throws -> String

    /// 【业务意图】：根据受控相对路径读取对应的文档原始字节数据。
    /// 【边界条件】：拒绝包含 `..` 或以 `/` 开头的越权路径，文件不存在时抛出 `HearthError.documentStorageFailure`。
    /// 【副作用说明】：只读文件 I/O。
    func read(relativePath: String) async throws -> Data

    /// 【业务意图】：从沙盒目录移除指定相对路径对应的物理文件。
    /// 【边界条件】：路径非法时抛出异常；文件已不存在时幂等忽略。
    /// 【副作用说明】：删除磁盘文件。
    func remove(relativePath: String) async throws

    /// 【业务意图】：以「原图 + 缩略图」分级方式保存单页文档影像，返回含原图及缩略图相对路径的分页引用。
    /// 【边界条件】：`data` 不能为空；缩略图通过 `ImageIO` 下采样并校正 EXIF 方向，非位图数据安全回退。
    /// 【副作用说明】：在 `originals/` 与 `thumbnails/` 子目录写盘并预热内存 LRU 缩略图缓存。
    func savePageImage(
        data: Data,
        fileExtension: String,
        sortOrder: Int,
        caption: String
    ) async throws -> DocumentPageReference

    /// 【业务意图】：加载指定文档页的缩略图（优先命中内存 LRU 缓存，缺失时读盘或由原图自动重建）。
    /// 【边界条件】：拦截路径穿越；原图与缩略图均不存在时抛出 `HearthError.documentStorageFailure`。
    /// 【副作用说明】：缓存未命中时触发读盘或缩略图重建写盘。
    func loadThumbnail(for page: DocumentPageReference) async throws -> Data

    /// 【业务意图】：删除指定文档页对应的原图、缩略图磁盘文件与内存缓存。
    /// 【边界条件】：文件缺失时幂等忽略。
    /// 【副作用说明】：删除磁盘文件并清理缓存。
    func removePage(_ page: DocumentPageReference) async throws

    /// 【业务意图】：遍历文档金库沙盒根目录，统计原图/缩略图/其他文件分级占用容量与件数。
    /// 【边界条件】：根目录尚未创建时安全返回全 0 统计。
    /// 【副作用说明】：只读目录枚举。
    func computeStorageStats() async throws -> DocumentStorageStats

    /// 【业务意图】：清理沙盒中未被任何持久化文档索引引用的孤儿文件（如撤销/替换后残留或意外中断遗留文件）。
    /// 【边界条件】：保留所有出现在 `referencedRelativePaths` 中的文件。
    /// 【副作用说明】：从沙盒删除未被引用的物理文件并清理内存缩略图缓存。
    func purgeOrphanFiles(referencedRelativePaths: Set<String>) async throws -> OrphanCleanupReport
}
