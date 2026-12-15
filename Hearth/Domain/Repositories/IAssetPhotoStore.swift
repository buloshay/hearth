import Foundation

/// 【职责说明】：资产实物照片沙盒存储与缩略图缓存抽象协议，隔离本地图像压缩、文件落盘与内存缓存细节。
/// 【设计模式】：适配器模式 (Adapter) / 策略模式 (Strategy)。
/// 【设计原则】：遵循接口隔离原则(ISP)与依赖倒置原则(DIP)，领域与展现层仅通过 `Data` 值类型交互。
public protocol IAssetPhotoStore: Sendable {
    /// 【业务意图】：将原始图像字节写入本地沙盒并同步生成缩略图文件，返回照片引用元信息。
    /// 【边界条件】：`imageData` 不能为空；扩展名会自动清洗非法字符；若源字节非标准图片格式则安全回退原图。
    /// 【副作用说明】：在应用私有沙盒写入原图与缩略图文件，并写入内存缩略图缓存。
    func savePhoto(
        imageData: Data,
        preferredExtension: String,
        caption: String,
        sortOrder: Int
    ) async throws -> AssetPhotoReference

    /// 【业务意图】：读取指定照片引用对应的原图二进制数据（用于全屏灯箱高清查看）。
    /// 【边界条件】：校验相对路径合法性，禁止路径穿越；文件缺失时抛出 `HearthError.documentStorageFailure`。
    /// 【副作用说明】：执行只读磁盘文件 I/O。
    func loadFullImageData(for photo: AssetPhotoReference) async throws -> Data

    /// 【业务意图】：读取指定照片引用对应的缩略图数据，优先命中内存缓存，未命中时读取磁盘并在必要时从原图重建。
    /// 【边界条件】：校验路径合法性；原图与缩略图均不存在时抛出 `HearthError.documentStorageFailure`。
    /// 【副作用说明】：缓存未命中时会回填内存缩略图缓存。
    func loadThumbnailData(for photo: AssetPhotoReference) async throws -> Data

    /// 【业务意图】：删除单张照片对应的原图、缩略图磁盘文件及内存缓存条目。
    /// 【边界条件】：文件已不存在时幂等忽略；路径越权时抛出异常。
    /// 【副作用说明】：移除磁盘文件与内存缓存。
    func deletePhoto(_ photo: AssetPhotoReference) async throws

    /// 【业务意图】：批量清理多张照片对应的磁盘文件与缓存。
    /// 【边界条件】：遇已缺失文件幂等跳过。
    /// 【副作用说明】：移除磁盘文件与内存缓存。
    func deletePhotos(_ photos: [AssetPhotoReference]) async throws

    /// 【业务意图】：主动释放内存缩略图缓存，响应系统内存压力或测试重置需求。
    /// 【边界条件】：不删除任何磁盘文件。
    /// 【副作用说明】：清空内存缩略图缓存字典。
    func clearMemoryThumbnailCache() async
}
