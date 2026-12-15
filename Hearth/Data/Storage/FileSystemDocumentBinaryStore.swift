import Foundation
import ImageIO
import UniformTypeIdentifiers

/// 【职责说明】：基于沙盒文件系统的家庭文档二进制仓库，负责说明书 PDF、发票图片及多页扫描件的安全读写、原图/缩略图分级存储、LRU 缩略图缓存、容量统计、孤儿清理与防越权校验。
/// 【设计模式】：适配器模式 (Adapter) + 代理缓存模式 (Caching Proxy)。
/// 【设计原则】：遵循单一职责原则(SRP)与里氏替换原则(LSP)，通过 `actor` 串行保护本地文件 I/O 与缓存字典。
public actor FileSystemDocumentBinaryStore: IDocumentBinaryStore {
    private let baseDirectoryURL: URL
    private let thumbnailMaxPixelSize: Int
    private let maxCachedThumbnailCount: Int

    private var thumbnailMemoryCache: [String: Data] = [:]
    private var cacheAccessOrder: [String] = []

    /// 【业务意图】：初始化文件存储根目录，默认落盘在应用 `Application Support/HearthVault/`，支持测试注入临时目录与缩略图规格。
    /// 【边界条件】：`thumbnailMaxPixelSize` 钳位在 `96...1024`；`maxCachedThumbnailCount` 至少为 16。
    /// 【副作用说明】：纯路径配置初始化，构造时不强制触发磁盘写入。
    public init(
        baseDirectoryURL: URL = FileSystemDocumentBinaryStore.defaultVaultDirectory(),
        thumbnailMaxPixelSize: Int = 380,
        maxCachedThumbnailCount: Int = 120
    ) {
        self.baseDirectoryURL = baseDirectoryURL.standardizedFileURL
        self.thumbnailMaxPixelSize = min(max(96, thumbnailMaxPixelSize), 1024)
        self.maxCachedThumbnailCount = max(16, maxCachedThumbnailCount)
    }

    /// 【业务意图】：计算默认的应用私有文档库沙盒路径。
    /// 【边界条件】：优先解析 `.applicationSupportDirectory`，异常回退到系统临时目录子路径。
    /// 【副作用说明】：无副作用。
    public static func defaultVaultDirectory() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport.appendingPathComponent("HearthVault", isDirectory: true)
    }

    /// 【业务意图】：写入原始文档字节并返回相对于 `baseDirectoryURL` 的受控存储路径。
    /// 【边界条件】：
    /// 1. 拒绝写入空数据；
    /// 2. 自动清洗 `fileExtension` 中的点号与斜杠等非字母数字字符。
    /// 【副作用说明】：在沙盒目标目录创建目录（若缺失）并写入文件（启用完整文件保护选项）。
    public func write(data: Data, fileExtension: String) async throws -> String {
        guard !data.isEmpty else {
            throw HearthError.documentStorageFailure(reason: "拒绝写入空文档二进制内容。")
        }

        let sanitizedExt = sanitizeExtension(fileExtension, fallback: "")
        let fileName = sanitizedExt.isEmpty
            ? UUID().uuidString
            : "\(UUID().uuidString).\(sanitizedExt)"

        do {
            try FileManager.default.createDirectory(
                at: baseDirectoryURL,
                withIntermediateDirectories: true,
                attributes: nil
            )
            let fileURL = baseDirectoryURL.appendingPathComponent(fileName, isDirectory: false)
            try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
            return fileName
        } catch {
            throw HearthError.documentStorageFailure(reason: "写入本地文档失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：根据相对路径从沙盒中读取原始文档字节。
    /// 【边界条件】：拦截路径穿越攻击（如 `../` 或绝对路径）。
    /// 【副作用说明】：执行磁盘只读 I/O。
    public func read(relativePath: String) async throws -> Data {
        let fileURL = try resolvedSafeURL(for: relativePath)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw HearthError.documentStorageFailure(reason: "目标文档文件不存在：\(relativePath)")
        }
        do {
            return try Data(contentsOf: fileURL)
        } catch {
            throw HearthError.documentStorageFailure(reason: "读取本地文档失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：安全删除沙盒内对应的文档文件。
    /// 【边界条件】：若文件已被移除则幂等成功；仍严格校验路径越界。
    /// 【副作用说明】：从磁盘移除物理文件。
    public func remove(relativePath: String) async throws {
        let fileURL = try resolvedSafeURL(for: relativePath)
        removeThumbnailFromMemory(forKey: relativePath)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return
        }
        do {
            try FileManager.default.removeItem(at: fileURL)
        } catch {
            throw HearthError.documentStorageFailure(reason: "删除本地文档失败：\(error.localizedDescription)")
        }
    }

    /// 【业务意图】：以「原图 + 缩略图」分级方式保存单页文档影像，返回可落库的分页引用。
    /// 【边界条件】：拒绝空数据；当输入并非有效位图编码时安全降级以原数据作为缩略图载体。
    /// 【副作用说明】：写入 `originals/` 与 `thumbnails/` 磁盘文件（启用 `.completeFileProtection`）并预热内存 LRU 缩略图缓存。
    public func savePageImage(
        data: Data,
        fileExtension: String,
        sortOrder: Int,
        caption: String = ""
    ) async throws -> DocumentPageReference {
        guard !data.isEmpty else {
            throw HearthError.documentStorageFailure(reason: "拒绝写入空文档页面图像。")
        }

        let pageID = UUID()
        let sanitizedExt = sanitizeExtension(fileExtension, fallback: "jpg")
        let originalRelative = "originals/\(pageID.uuidString).\(sanitizedExt)"
        let thumbnailRelative = "thumbnails/\(pageID.uuidString)-thumb.jpg"

        let originalURL = try resolvedSafeURL(for: originalRelative)
        let thumbnailURL = try resolvedSafeURL(for: thumbnailRelative)

        let thumbnailData = Self.makeJPEGThumbnail(
            from: data,
            maxPixelSize: thumbnailMaxPixelSize
        ) ?? data

        do {
            try FileManager.default.createDirectory(at: originalURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: thumbnailURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: originalURL, options: [.atomic, .completeFileProtection])
            try thumbnailData.write(to: thumbnailURL, options: [.atomic, .completeFileProtection])
        } catch {
            throw HearthError.documentStorageFailure(reason: "写入文档分页影像失败：\(error.localizedDescription)")
        }

        storeThumbnailInMemory(thumbnailData, forKey: thumbnailRelative)
        let mime = sanitizedExt == "png" ? "image/png" : (sanitizedExt == "heic" ? "image/heic" : "image/jpeg")

        return DocumentPageReference(
            id: pageID,
            originalRelativePath: originalRelative,
            thumbnailRelativePath: thumbnailRelative,
            sortOrder: sortOrder,
            byteSize: Int64(data.count),
            mimeType: mime,
            caption: caption,
            createdAt: Date()
        )
    }

    /// 【业务意图】：加载指定文档页的缩略图（优先命中内存 LRU 缓存，缺失时读盘或由原图重建）。
    /// 【边界条件】：拦截路径穿越；若缩略图磁盘文件丢失但原图尚存则自动重建并写回。
    /// 【副作用说明】：缓存未命中时触发读盘或重建写入。
    public func loadThumbnail(for page: DocumentPageReference) async throws -> Data {
        let cacheKey = page.thumbnailRelativePath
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

        let originalData = try await read(relativePath: page.originalRelativePath)
        let rebuilt = Self.makeJPEGThumbnail(from: originalData, maxPixelSize: thumbnailMaxPixelSize) ?? originalData
        do {
            try FileManager.default.createDirectory(at: thumbURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try rebuilt.write(to: thumbURL, options: [.atomic, .completeFileProtection])
        } catch {
            // 重建写盘失败不阻断本次图片展示
        }
        storeThumbnailInMemory(rebuilt, forKey: cacheKey)
        return rebuilt
    }

    /// 【业务意图】：移除指定文档页的原图、缩略图物理文件与内存缓存。
    /// 【边界条件】：文件缺失幂等忽略。
    /// 【副作用说明】：删除磁盘文件与缓存。
    public func removePage(_ page: DocumentPageReference) async throws {
        if !page.originalRelativePath.isEmpty {
            try await remove(relativePath: page.originalRelativePath)
        }
        if !page.thumbnailRelativePath.isEmpty {
            try await remove(relativePath: page.thumbnailRelativePath)
        }
    }

    /// 【业务意图】：遍历沙盒金库目录，按原图、缩略图与其他文件分级统计实际磁盘占用。
    /// 【边界条件】：目录尚未创建时返回全 0 统计。
    /// 【副作用说明】：只读目录扫描。
    public func computeStorageStats() async throws -> DocumentStorageStats {
        let files = try enumerateVaultFiles()
        var totalBytes: Int64 = 0
        var originalsBytes: Int64 = 0
        var thumbnailsBytes: Int64 = 0
        var otherBytes: Int64 = 0
        var originalCount = 0
        var thumbnailCount = 0

        for file in files {
            totalBytes += file.byteSize
            if file.relativePath.hasPrefix("originals/") {
                originalsBytes += file.byteSize
                originalCount += 1
            } else if file.relativePath.hasPrefix("thumbnails/") {
                thumbnailsBytes += file.byteSize
                thumbnailCount += 1
            } else {
                otherBytes += file.byteSize
            }
        }

        return DocumentStorageStats(
            totalBytes: totalBytes,
            originalsBytes: originalsBytes,
            thumbnailsBytes: thumbnailsBytes,
            otherFilesBytes: otherBytes,
            fileCount: files.count,
            originalFileCount: originalCount,
            thumbnailFileCount: thumbnailCount
        )
    }

    /// 【业务意图】：清理沙盒内未被任何持久化文档索引引用的孤儿文件，回收本地空间。
    /// 【边界条件】：精确比对相对路径集合（标准化斜杠分隔）；保留集合内所有活跃文件。
    /// 【副作用说明】：删除孤儿磁盘文件并同步移除缓存条目。
    public func purgeOrphanFiles(referencedRelativePaths: Set<String>) async throws -> OrphanCleanupReport {
        let normalizedRefs = Set(
            referencedRelativePaths.map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        )
        let files = try enumerateVaultFiles()
        var removedPaths: [String] = []
        var reclaimedBytes: Int64 = 0

        for file in files where !normalizedRefs.contains(file.relativePath) {
            do {
                try FileManager.default.removeItem(at: file.url)
                removeThumbnailFromMemory(forKey: file.relativePath)
                removedPaths.append(file.relativePath)
                reclaimedBytes += file.byteSize
            } catch {
                throw HearthError.documentStorageFailure(reason: "清理孤儿文档文件失败：\(error.localizedDescription)")
            }
        }

        return OrphanCleanupReport(
            removedFilePaths: removedPaths.sorted(),
            reclaimedBytes: reclaimedBytes
        )
    }

    // MARK: - 内部文件枚举、ImageIO 缩略图下采样与安全路径校验

    private func enumerateVaultFiles() throws -> [(relativePath: String, url: URL, byteSize: Int64)] {
        guard FileManager.default.fileExists(atPath: baseDirectoryURL.path) else {
            return []
        }
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]
        guard let enumerator = FileManager.default.enumerator(
            at: baseDirectoryURL,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let basePath = baseDirectoryURL.path.hasSuffix("/") ? baseDirectoryURL.path : baseDirectoryURL.path + "/"
        var collected: [(String, URL, Int64)] = []
        while let item = enumerator.nextObject() as? URL {
            let stdURL = item.standardizedFileURL
            let values = try stdURL.resourceValues(forKeys: Set(keys))
            guard values.isRegularFile == true else { continue }
            guard stdURL.path.hasPrefix(basePath) else { continue }
            let relPath = String(stdURL.path.dropFirst(basePath.count))
            let size = Int64(values.fileSize ?? 0)
            collected.append((relPath, stdURL, size))
        }
        return collected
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

    /// 【业务意图】：校验相对路径合法性并拼接标准化的安全目标 URL。
    /// 【边界条件】：禁止空路径、绝对路径、路径穿越段 `..` 以及逃逸出 `baseDirectoryURL` 前缀的路径。
    /// 【副作用说明】：纯路径校验，无磁盘变更。
    private func resolvedSafeURL(for relativePath: String) throws -> URL {
        guard !relativePath.isEmpty,
              !relativePath.hasPrefix("/"),
              !relativePath.contains("..") else {
            throw HearthError.documentStorageFailure(reason: "检测到非法文档路径：\(relativePath)")
        }
        let candidate = baseDirectoryURL.appendingPathComponent(relativePath, isDirectory: false).standardizedFileURL
        let basePrefix = baseDirectoryURL.path.hasSuffix("/") ? baseDirectoryURL.path : baseDirectoryURL.path + "/"
        guard candidate.path.hasPrefix(basePrefix) else {
            throw HearthError.documentStorageFailure(reason: "文档路径超出沙盒安全范围：\(relativePath)")
        }
        return candidate
    }
}
