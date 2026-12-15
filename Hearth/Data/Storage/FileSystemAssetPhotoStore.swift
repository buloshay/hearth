import Foundation
import ImageIO
import UniformTypeIdentifiers

/// 【职责说明】：基于应用沙盒文件系统与 `ImageIO` 缩略图解码器的本地资产照片存储实现，内置内存 LRU 缩略图缓存与路径穿越防护。
/// 【设计模式】：适配器模式 (Adapter) + 代理缓存模式 (Caching Proxy)。
/// 【设计原则】：遵循单一职责原则(SRP)与里氏替换原则(LSP)，通过 `actor` 串行保护磁盘 I/O 与缓存字典。
public actor FileSystemAssetPhotoStore: IAssetPhotoStore {
    private let baseDirectoryURL: URL
    private let thumbnailMaxPixelSize: Int
    private let maxCachedThumbnailCount: Int

    private var thumbnailMemoryCache: [String: Data] = [:]
    private var cacheAccessOrder: [String] = []

    /// 【业务意图】：构造沙盒照片仓库，默认存储于 `Application Support/HearthAssetPhotos/`，支持测试注入临时目录。
    /// 【边界条件】：`thumbnailMaxPixelSize` 钳位在 `96...1024`；`maxCachedThumbnailCount` 至少为 16。
    /// 【副作用说明】：仅记录配置路径，延迟到首次写入时建目录。
    public init(
        baseDirectoryURL: URL = FileSystemAssetPhotoStore.defaultPhotoDirectory(),
        thumbnailMaxPixelSize: Int = 360,
        maxCachedThumbnailCount: Int = 120
    ) {
        self.baseDirectoryURL = baseDirectoryURL.standardizedFileURL
        self.thumbnailMaxPixelSize = min(max(96, thumbnailMaxPixelSize), 1024)
        self.maxCachedThumbnailCount = max(16, maxCachedThumbnailCount)
    }

    /// 【业务意图】：计算默认的沙盒照片根目录 URL。
    /// 【边界条件】：优先使用 `.applicationSupportDirectory`，异常回退临时目录。
    /// 【副作用说明】：无副作用。
    public static func defaultPhotoDirectory() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport.appendingPathComponent("HearthAssetPhotos", isDirectory: true)
    }

    /// 【业务意图】：保存照片原图并自动生成 JPEG 缩略图（含 EXIF 方向校正），返回可落库的照片引用。
    /// 【边界条件】：拒绝空数据；当输入并非有效位图编码时安全降级以原数据作为缩略图载体。
    /// 【副作用说明】：写入原图与缩略图磁盘文件（启用 `.completeFileProtection`）并预热内存缩略图缓存。
    public func savePhoto(
        imageData: Data,
        preferredExtension: String,
        caption: String,
        sortOrder: Int
    ) async throws -> AssetPhotoReference {
        guard !imageData.isEmpty else {
            throw HearthError.documentStorageFailure(reason: "拒绝保存空照片数据。")
        }

        let photoID = UUID()
        let sanitizedExt = sanitizeExtension(preferredExtension, fallback: "jpg")
        let originalRelative = "originals/\(photoID.uuidString).\(sanitizedExt)"
        let thumbnailRelative = "thumbnails/\(photoID.uuidString)-thumb.jpg"

        let originalURL = try resolvedSafeURL(for: originalRelative)
        let thumbnailURL = try resolvedSafeURL(for: thumbnailRelative)

        let thumbnailData = Self.makeJPEGThumbnail(
            from: imageData,
            maxPixelSize: thumbnailMaxPixelSize
        ) ?? imageData

        do {
            try ensureParentDirectory(for: originalURL)
            try ensureParentDirectory(for: thumbnailURL)
            try imageData.write(to: originalURL, options: [.atomic, .completeFileProtection])
            try thumbnailData.write(to: thumbnailURL, options: [.atomic, .completeFileProtection])
        } catch {
            throw HearthError.documentStorageFailure(reason: "写入资产照片失败：\(error.localizedDescription)")
        }

        storeThumbnailInMemory(thumbnailData, forKey: thumbnailRelative)

        return AssetPhotoReference(
            id: photoID,
            relativeStoragePath: originalRelative,
            thumbnailRelativePath: thumbnailRelative,
            caption: caption,
            sortOrder: sortOrder,
            byteSize: Int64(imageData.count),
            createdAt: Date()
        )
    }

    /// 【业务意图】：从沙盒加载高清原图字节数据。
    /// 【边界条件】：拦截 `..` 或绝对路径；文件缺失时抛出 `HearthError.documentStorageFailure`。
    /// 【副作用说明】：只读文件 I/O。
    public func loadFullImageData(for photo: AssetPhotoReference) async throws -> Data {
        let originalURL = try resolvedSafeURL(for: photo.relativeStoragePath)
        guard FileManager.default.fileExists(atPath: originalURL.path) else {
            throw HearthError.documentStorageFailure(reason: "原图文件不存在：\(photo.relativeStoragePath)")
        }
        do {
            return try Data(contentsOf: originalURL)
        } catch {
            throw HearthError.documentStorageFailure(reason: "读取原图失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：加载缩略图字节数据；优先命中内存 LRU 缓存，缺失时读取磁盘缩略图或由原图重建。
    /// 【边界条件】：若缩略图磁盘文件损坏或被系统清理但原图尚存，自动重建并写回磁盘与内存缓存。
    /// 【副作用说明】：缓存未命中时触发读盘或重建写入。
    public func loadThumbnailData(for photo: AssetPhotoReference) async throws -> Data {
        let cacheKey = photo.thumbnailRelativePath
        if let cached = readThumbnailFromMemory(forKey: cacheKey) {
            return cached
        }

        let thumbURL = try resolvedSafeURL(for: cacheKey)
        if FileManager.default.fileExists(atPath: thumbURL.path),
           let diskData = try? Data(contentsOf: thumbURL),
           !diskData.isEmpty {
            storeThumbnailInMemory(diskData, forKey: cacheKey)
            return diskData
        }

        let originalData = try await loadFullImageData(for: photo)
        let rebuilt = Self.makeJPEGThumbnail(from: originalData, maxPixelSize: thumbnailMaxPixelSize) ?? originalData
        do {
            try ensureParentDirectory(for: thumbURL)
            try rebuilt.write(to: thumbURL, options: [.atomic, .completeFileProtection])
        } catch {
            // 重建写盘失败不阻断本次图片展示
        }
        storeThumbnailInMemory(rebuilt, forKey: cacheKey)
        return rebuilt
    }

    /// 【业务意图】：删除单张照片对应的原图、缩略图磁盘文件与内存缓存。
    /// 【边界条件】：文件已缺失时幂等忽略。
    /// 【副作用说明】：删除磁盘文件并清理缓存。
    public func deletePhoto(_ photo: AssetPhotoReference) async throws {
        let originalURL = try resolvedSafeURL(for: photo.relativeStoragePath)
        let thumbURL = try resolvedSafeURL(for: photo.thumbnailRelativePath)

        removeThumbnailFromMemory(forKey: photo.thumbnailRelativePath)
        try removeFileIfExists(at: originalURL)
        try removeFileIfExists(at: thumbURL)
    }

    /// 【业务意图】：批量移除多张照片资源。
    /// 【边界条件】：依次校验路径并清理。
    /// 【副作用说明】：删除磁盘文件并清理缓存。
    public func deletePhotos(_ photos: [AssetPhotoReference]) async throws {
        for photo in photos {
            try await deletePhoto(photo)
        }
    }

    /// 【业务意图】：清空内存缩略图 LRU 缓存（不删除磁盘文件）。
    /// 【边界条件】：无。
    /// 【副作用说明】：释放内存缓冲。
    public func clearMemoryThumbnailCache() async {
        thumbnailMemoryCache.removeAll()
        cacheAccessOrder.removeAll()
    }

    /// 查询当前内存缩略图缓存命中数（主要供调试与单测观察缓存淘汰）。
    public func cachedThumbnailCount() -> Int {
        thumbnailMemoryCache.count
    }

    /// 使用 ImageIO 下采样生成带方向矫正的 JPEG 缩略图。
    private static func makeJPEGThumbnail(from sourceData: Data, maxPixelSize: Int) -> Data? {
        guard let imageSource = CGImageSourceCreateWithData(sourceData as CFData, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let cgThumbnail = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) else {
            return nil
        }

        let mutableData = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            mutableData,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else {
            return nil
        }
        let properties: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: 0.82]
        CGImageDestinationAddImage(destination, cgThumbnail, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            return nil
        }
        return mutableData as Data
    }

    private func readThumbnailFromMemory(forKey key: String) -> Data? {
        guard let data = thumbnailMemoryCache[key] else { return nil }
        cacheAccessOrder.removeAll { $0 == key }
        cacheAccessOrder.append(key)
        return data
    }

    private func storeThumbnailInMemory(_ data: Data, forKey key: String) {
        thumbnailMemoryCache[key] = data
        cacheAccessOrder.removeAll { $0 == key }
        cacheAccessOrder.append(key)
        while cacheAccessOrder.count > maxCachedThumbnailCount {
            let evicted = cacheAccessOrder.removeFirst()
            thumbnailMemoryCache.removeValue(forKey: evicted)
        }
    }

    private func removeThumbnailFromMemory(forKey key: String) {
        thumbnailMemoryCache.removeValue(forKey: key)
        cacheAccessOrder.removeAll { $0 == key }
    }

    private func sanitizeExtension(_ raw: String, fallback: String) -> String {
        let cleaned = raw
            .lowercased()
            .filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
        return cleaned.isEmpty ? fallback : cleaned
    }

    private func ensureParentDirectory(for fileURL: URL) throws {
        let dir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    private func removeFileIfExists(at url: URL) throws {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            throw HearthError.documentStorageFailure(reason: "删除照片文件失败：\(error.localizedDescription)")
        }
    }

    private func resolvedSafeURL(for relativePath: String) throws -> URL {
        guard !relativePath.isEmpty,
              !relativePath.hasPrefix("/"),
              !relativePath.contains("..") else {
            throw HearthError.documentStorageFailure(reason: "检测到非法照片路径：\(relativePath)")
        }
        let candidate = baseDirectoryURL.appendingPathComponent(relativePath, isDirectory: false).standardizedFileURL
        let basePrefix = baseDirectoryURL.path.hasSuffix("/") ? baseDirectoryURL.path : baseDirectoryURL.path + "/"
        guard candidate.path.hasPrefix(basePrefix) else {
            throw HearthError.documentStorageFailure(reason: "照片路径超出沙盒安全范围：\(relativePath)")
        }
        return candidate
    }
}
