import Foundation

/// 【职责说明】：家庭文档库归档类型枚举（说明书、发票、保单、合同、实物照片等）。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum DocumentKind: String, CaseIterable, Codable, Sendable {
    /// 产品使用/安装说明书（PDF 或扫描件）。
    case manual
    /// 购置发票与付款凭证。
    case invoice
    /// 保修凭证与延保协议。
    case warrantyPolicy
    /// 家庭保险保单与承保明细。
    case insurancePolicy
    /// 装修/维保/家政服务合同。
    case contract
    /// 装修图纸、水电走线图与施工平面图。
    case renovationDrawing
    /// 实物照片、铭牌序列号照片或现场检修照。
    case photo
    /// 其他归档文件。
    case other

    /// 【业务意图】：返回用于工程角标与图表编号的短码。
    /// 【边界条件】：覆盖 `DocumentKind` 全部分支。
    /// 【副作用说明】：无副作用。
    public var shortCode: String {
        switch self {
        case .manual: return "MAN"
        case .invoice: return "INV"
        case .warrantyPolicy: return "WRT"
        case .insurancePolicy: return "INS"
        case .contract: return "CTR"
        case .renovationDrawing: return "DWG"
        case .photo: return "IMG"
        case .other: return "DOC"
        }
    }

    /// 【业务意图】：返回用于界面的中文类型名称。
    /// 【边界条件】：覆盖 `DocumentKind` 全部分支。
    /// 【副作用说明】：无副作用。
    public var displayName: String {
        switch self {
        case .manual: return "说明书"
        case .invoice: return "购置发票"
        case .warrantyPolicy: return "保修凭证"
        case .insurancePolicy: return "家庭保单"
        case .contract: return "服务合同"
        case .renovationDrawing: return "装修图纸"
        case .photo: return "现场照片"
        case .other: return "其他附件"
        }
    }
}

/// 【职责说明】：文档多页影像中的单页引用值对象，记录原图相对路径、缩略图相对路径、页序、字节大小与页注。
/// 【设计模式】：值对象模式 (Value Object DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct DocumentPageReference: Identifiable, Hashable, Codable, Sendable {
    /// 页唯一标识。
    public let id: UUID
    /// 原图在文档金库沙盒中的相对路径（如 `originals/<uuid>.jpg`）。
    public var originalRelativePath: String
    /// 缩略图在文档金库沙盒中的相对路径（如 `thumbnails/<uuid>-thumb.jpg`）。
    public var thumbnailRelativePath: String
    /// 从 0 开始的页码序号。
    public var sortOrder: Int
    /// 原图字节体积。
    public var byteSize: Int64
    /// 单页图片 MIME 类型（默认 `image/jpeg`）。
    public var mimeType: String
    /// 单页备注说明（可选）。
    public var caption: String
    /// 创建时间戳。
    public let createdAt: Date

    /// 【业务意图】：构造单页文档影像引用。
    /// 【边界条件】：`sortOrder` 与 `byteSize` 均钳位为非负整数。
    /// 【副作用说明】：纯内存值对象构造。
    public init(
        id: UUID = UUID(),
        originalRelativePath: String,
        thumbnailRelativePath: String,
        sortOrder: Int,
        byteSize: Int64,
        mimeType: String = "image/jpeg",
        caption: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.originalRelativePath = originalRelativePath
        self.thumbnailRelativePath = thumbnailRelativePath
        self.sortOrder = max(0, sortOrder)
        self.byteSize = max(0, byteSize)
        self.mimeType = mimeType
        self.caption = caption
        self.createdAt = createdAt
    }
}

/// 【职责说明】：文档可选到期日评估结果枚举，供列表徽章、临期筛选与本地通知排程共用。
/// 【设计模式】：值对象状态枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum DocumentExpirationStatus: Equatable, Sendable {
    /// 未设置到期日（长期有效存档，如说明书、装修图纸）。
    case none
    /// 仍在有效期内且距离到期超过预警窗口。
    case valid(daysRemaining: Int)
    /// 即将到期（处于提醒预警窗口内）。
    case expiringSoon(daysRemaining: Int)
    /// 已超过到期日。
    case expired(daysOverdue: Int)

    /// 是否需要关注预警（临期或已过期）。
    public var needsAttention: Bool {
        switch self {
        case .expiringSoon, .expired: return true
        case .none, .valid: return false
        }
    }
}

/// 【职责说明】：家庭文档库元信息领域实体，与沙盒内实际二进制文件分离存储以保持查询轻量化。
/// 【设计模式】：领域实体 (Domain Entity)。
/// 【设计原则】：遵循单一职责原则(SRP)与接口隔离原则(ISP)，元数据与二进制文件读写职责分离。
public struct DocumentRecordEntity: Identifiable, Hashable, Codable, Sendable {
    /// 文档记录唯一标识。
    public let id: UUID
    /// 关联资产标识（可选）。
    public var linkedAssetID: UUID?
    /// 关联保修记录标识（可选）。
    public var linkedWarrantyID: UUID?
    /// 关联维保执行日志标识（可选，归档时自动回写 `MaintenanceLogEntity.attachmentDocumentIDs`）。
    public var linkedMaintenanceLogID: UUID?
    /// 文档可读标题（例如“西门子洗碗机电子发票”）。
    public var title: String
    /// 文档归档分类。
    public var documentType: DocumentKind
    /// 自定义分类名称（可选；非空时优先展示）。
    public var customCategory: String
    /// 相对于文档安全沙盒根目录的文件路径（严禁绝对路径；手动纯元数据建档时可为空）。
    public var relativeStoragePath: String
    /// 文件 MIME 类型（例如 `"application/pdf"`, `"image/jpeg"`）。
    public var mimeType: String
    /// 文件字节大小（多页影像时为各页累计或原件总字节）。
    public var fileSizeBytes: Int64
    /// 可选 SHA-256 校验摘要，用于后续备份完整性验证。
    public var checksumSHA256: String?
    /// 文档归档备注（例如发票号、保单条款要点、放置说明）。
    public var notes: String
    /// 文档签发/开票/生效日期（用于时间线分组与检索排序）。
    public var issueDate: Date
    /// 可选文档到期日期（如保单到期日、合同截止日）。
    public var expirationDate: Date?
    /// 是否启用到期本地提醒。
    public var isExpirationReminderEnabled: Bool
    /// 到期提醒提前天数（默认 30 天）。
    public var reminderLeadDays: Int
    /// 到期提醒触发小时（0...23）。
    public var reminderHour: Int
    /// 到期提醒触发分钟（0...59）。
    public var reminderMinute: Int
    /// 文档自定义标签集合。
    public var tags: [String]
    /// 多页连续采集影像引用列表。
    public var pages: [DocumentPageReference]
    /// 凭证实际归档日期（用于兼容既有归档时间展示与排序）。
    public var archivedDate: Date
    /// 创建时间戳。
    public let createdAt: Date
    /// 最近一次更新时间戳。
    public var updatedAt: Date

    /// 【业务意图】：返回对外展示的生效分类名称（自定义分类优先于系统枚举名称）。
    /// 【边界条件】：空白字符串视为未设置自定义分类。
    /// 【副作用说明】：纯计算属性。
    public var effectiveCategoryName: String {
        let trimmed = customCategory.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? documentType.displayName : trimmed
    }

    /// 【业务意图】：返回按 `sortOrder` 升序排列的多页影像数组。
    /// 【边界条件】：空数组时返回空数组。
    /// 【副作用说明】：纯计算属性。
    public var orderedPages: [DocumentPageReference] {
        pages.sorted {
            if $0.sortOrder != $1.sortOrder {
                return $0.sortOrder < $1.sortOrder
            }
            return $0.createdAt < $1.createdAt
        }
    }

    /// 【业务意图】：统计当前文档包含的影像/文件页数（多页图按 `pages.count` 计；单文件按 1 计；纯手动建档记 0）。
    /// 【边界条件】：优先识别多页影像数组。
    /// 【副作用说明】：纯计算属性。
    public var pageCount: Int {
        if !pages.isEmpty {
            return pages.count
        }
        return relativeStoragePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0 : 1
    }

    /// 【业务意图】：判断当前文档是否采用多页影像载体归档（包含 1 页及以上通过影像分级存储的页面）。
    /// 【边界条件】：`pages` 非空且非 PDF 主原件时视为多页影像模式。
    /// 【副作用说明】：纯计算属性。
    public var isMultiPageImage: Bool {
        !pages.isEmpty && !isPDF
    }

    /// 【业务意图】：判断当前文档是否为无实体附件的纯手动建档记录。
    /// 【边界条件】：`pages` 为空且 `relativeStoragePath` 为空时返回 `true`。
    /// 【副作用说明】：纯计算属性。
    public var isManualMetadataOnly: Bool {
        pages.isEmpty && relativeStoragePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// 【业务意图】：收集当前文档索引引用的全部沙盒相对路径（主路径 + 所有分页原图与缩略图路径），供孤儿文件清理比对。
    /// 【边界条件】：排除 `samples/` 前缀与空字符串。
    /// 【副作用说明】：纯计算属性。
    public var allReferencedRelativePaths: Set<String> {
        var paths = Set<String>()
        let mainPath = relativeStoragePath.trimmingCharacters(in: .whitespacesAndNewlines)
        if !mainPath.isEmpty && !mainPath.hasPrefix("samples/") {
            paths.insert(mainPath)
        }
        for page in pages {
            if !page.originalRelativePath.isEmpty && !page.originalRelativePath.hasPrefix("samples/") {
                paths.insert(page.originalRelativePath)
            }
            if !page.thumbnailRelativePath.isEmpty && !page.thumbnailRelativePath.hasPrefix("samples/") {
                paths.insert(page.thumbnailRelativePath)
            }
        }
        return paths
    }

    /// 【业务意图】：计算指定基准日下的文档到期状态（无到期日 / 有效 / 临期 / 已过期）。
    /// 【边界条件】：按公历自然日起点比较，消除时分秒边界偏差。
    /// 【副作用说明】：纯计算方法。
    public func expirationStatus(
        asOf referenceDate: Date,
        leadDays overrideLeadDays: Int? = nil,
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) -> DocumentExpirationStatus {
        guard let expirationDate else {
            return .none
        }
        let startRef = calendar.startOfDay(for: referenceDate)
        let startExp = calendar.startOfDay(for: expirationDate)
        let diffDays = calendar.dateComponents([.day], from: startRef, to: startExp).day ?? 0
        if diffDays < 0 {
            return .expired(daysOverdue: abs(diffDays))
        }
        let windowDays = max(0, overrideLeadDays ?? reminderLeadDays)
        if diffDays <= windowDays {
            return .expiringSoon(daysRemaining: diffDays)
        }
        return .valid(daysRemaining: diffDays)
    }

    /// 【业务意图】：判断当前文档是否为 PDF 原件。
    /// 【边界条件】：同时检查 MIME 类型与存储路径扩展名。
    /// 【副作用说明】：纯计算属性。
    public var isPDF: Bool {
        mimeType.lowercased().contains("pdf")
            || relativeStoragePath.lowercased().hasSuffix(".pdf")
    }

    /// 【业务意图】：判断当前文档是否为图片原件（JPEG/PNG/HEIC 或多页影像集）。
    /// 【边界条件】：同时检查 `image/` MIME 前缀、常见图像扩展名及 `pages` 是否非空。
    /// 【副作用说明】：纯计算属性。
    public var isImage: Bool {
        if !pages.isEmpty {
            return true
        }
        let lowerMime = mimeType.lowercased()
        let lowerPath = relativeStoragePath.lowercased()
        return lowerMime.hasPrefix("image/")
            || lowerPath.hasSuffix(".jpg")
            || lowerPath.hasSuffix(".jpeg")
            || lowerPath.hasSuffix(".png")
            || lowerPath.hasSuffix(".heic")
    }

    /// 【业务意图】：推导用于临时分享与导出的标准文件扩展名。
    /// 【边界条件】：未识别类型回落 `"bin"`。
    /// 【副作用说明】：纯计算属性。
    public var fileExtensionHint: String {
        let pathExt = (relativeStoragePath as NSString).pathExtension.lowercased()
        if !pathExt.isEmpty {
            return pathExt
        }
        let lowerMime = mimeType.lowercased()
        if lowerMime.contains("pdf") { return "pdf" }
        if lowerMime.contains("png") { return "png" }
        if lowerMime.contains("heic") { return "heic" }
        if lowerMime.contains("jpeg") || lowerMime.contains("jpg") { return "jpg" }
        if !pages.isEmpty { return "jpg" }
        return "bin"
    }

    /// 【业务意图】：构建一条家庭文档库索引元信息实体（扩展字段置于末尾带默认值以保证全链路向后兼容）。
    /// 【边界条件】：`fileSizeBytes` 钳位为非负整数；缺省 `archivedDate`/`updatedAt`/`issueDate` 自动回落 `createdAt`。
    /// 【副作用说明】：纯内存构造，不触碰文件系统。
    public init(
        id: UUID,
        linkedAssetID: UUID? = nil,
        linkedWarrantyID: UUID? = nil,
        title: String,
        documentType: DocumentKind,
        relativeStoragePath: String,
        mimeType: String,
        fileSizeBytes: Int64,
        checksumSHA256: String? = nil,
        createdAt: Date,
        linkedMaintenanceLogID: UUID? = nil,
        notes: String = "",
        archivedDate: Date? = nil,
        updatedAt: Date? = nil,
        customCategory: String = "",
        issueDate: Date? = nil,
        expirationDate: Date? = nil,
        isExpirationReminderEnabled: Bool = true,
        reminderLeadDays: Int = 30,
        reminderHour: Int = 9,
        reminderMinute: Int = 0,
        tags: [String] = [],
        pages: [DocumentPageReference] = []
    ) {
        let resolvedArchived = archivedDate ?? createdAt
        self.id = id
        self.linkedAssetID = linkedAssetID
        self.linkedWarrantyID = linkedWarrantyID
        self.linkedMaintenanceLogID = linkedMaintenanceLogID
        self.title = title
        self.documentType = documentType
        self.customCategory = customCategory
        self.relativeStoragePath = relativeStoragePath
        self.mimeType = mimeType
        self.fileSizeBytes = max(0, fileSizeBytes)
        self.checksumSHA256 = checksumSHA256
        self.notes = notes
        self.issueDate = issueDate ?? resolvedArchived
        self.expirationDate = expirationDate
        self.isExpirationReminderEnabled = isExpirationReminderEnabled
        self.reminderLeadDays = min(max(0, reminderLeadDays), 180)
        self.reminderHour = min(max(0, reminderHour), 23)
        self.reminderMinute = min(max(0, reminderMinute), 59)
        self.tags = tags
        self.pages = pages.sorted { $0.sortOrder < $1.sortOrder }
        self.archivedDate = resolvedArchived
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }
}
