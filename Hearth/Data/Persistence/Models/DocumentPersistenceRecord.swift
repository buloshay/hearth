import Foundation
import SwiftData

/// 【职责说明】：家庭文档库元信息的 SwiftData 持久化记录。
/// 【设计模式】：数据映射器模式 (Data Mapper) 的存储记录载体。
/// 【设计原则】：遵循单一职责原则(SRP)，仅保存轻量化索引元数据，不直接存大块二进制数据。
@Model
public final class DocumentPersistenceRecord {
    /// 文档唯一标识。
    public var id: UUID = UUID()
    /// 关联资产标识。
    public var linkedAssetID: UUID?
    /// 关联保修记录标识。
    public var linkedWarrantyID: UUID?
    /// 关联维保历史日志标识。
    public var linkedMaintenanceLogID: UUID?
    /// 文档标题。
    public var title: String = ""
    /// 文档类型原始字符串。
    public var documentTypeRaw: String = DocumentKind.other.rawValue
    /// 自定义分类名称。
    public var customCategory: String = ""
    /// 沙盒内相对存储路径。
    public var relativeStoragePath: String = ""
    /// MIME 类型。
    public var mimeType: String = "application/octet-stream"
    /// 文件体积（字节）。
    public var fileSizeBytes: Int64 = 0
    /// 可选 SHA-256 摘要。
    public var checksumSHA256: String?
    /// 归档备注。
    public var notes: String = ""
    /// 文档签发日期。
    public var issueDate: Date = Date()
    /// 可选文档到期日。
    public var expirationDate: Date?
    /// 是否启用到期提醒。
    public var isExpirationReminderEnabled: Bool = true
    /// 到期提醒提前天数。
    public var reminderLeadDays: Int = 30
    /// 到期提醒触发小时。
    public var reminderHour: Int = 9
    /// 到期提醒触发分钟。
    public var reminderMinute: Int = 0
    /// 标签列表 JSON 字符串。
    public var tagsJSON: String = "[]"
    /// 多页影像引用列表 JSON 字符串。
    public var pagesJSON: String = "[]"
    /// 凭证归档日期。
    public var archivedDate: Date = Date()
    /// 创建时间。
    public var createdAt: Date = Date()
    /// 更新时间。
    public var updatedAt: Date = Date()

    /// 所属资产对象关系。
    public var asset: AssetRecord?

    /// 【业务意图】：构造默认文档索引持久化记录。
    /// 【边界条件】：所有非可选字段均具默认值，满足 CloudKit 前瞻兼容约束。
    /// 【副作用说明】：无副作用。
    public init(
        id: UUID = UUID(),
        linkedAssetID: UUID? = nil,
        linkedWarrantyID: UUID? = nil,
        linkedMaintenanceLogID: UUID? = nil,
        title: String = "",
        documentTypeRaw: String = DocumentKind.other.rawValue,
        customCategory: String = "",
        relativeStoragePath: String = "",
        mimeType: String = "application/octet-stream",
        fileSizeBytes: Int64 = 0,
        checksumSHA256: String? = nil,
        notes: String = "",
        issueDate: Date? = nil,
        expirationDate: Date? = nil,
        isExpirationReminderEnabled: Bool = true,
        reminderLeadDays: Int = 30,
        reminderHour: Int = 9,
        reminderMinute: Int = 0,
        tagsJSON: String = "[]",
        pagesJSON: String = "[]",
        archivedDate: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        let resolvedArchived = archivedDate ?? createdAt
        self.id = id
        self.linkedAssetID = linkedAssetID
        self.linkedWarrantyID = linkedWarrantyID
        self.linkedMaintenanceLogID = linkedMaintenanceLogID
        self.title = title
        self.documentTypeRaw = documentTypeRaw
        self.customCategory = customCategory
        self.relativeStoragePath = relativeStoragePath
        self.mimeType = mimeType
        self.fileSizeBytes = fileSizeBytes
        self.checksumSHA256 = checksumSHA256
        self.notes = notes
        self.issueDate = issueDate ?? resolvedArchived
        self.expirationDate = expirationDate
        self.isExpirationReminderEnabled = isExpirationReminderEnabled
        self.reminderLeadDays = reminderLeadDays
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.tagsJSON = tagsJSON
        self.pagesJSON = pagesJSON
        self.archivedDate = resolvedArchived
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
    }
}
