import Foundation
import SwiftData

/// 【职责说明】：保修档案的 SwiftData 持久化模型，兼容 CloudKit 前瞻规范（无唯一约束、全默认值、可选关联）。
/// 【设计模式】：数据映射器模式 (Data Mapper) 的存储记录载体。
/// 【设计原则】：遵循单一职责原则(SRP)。
@Model
public final class WarrantyPersistenceRecord {
    /// 保修记录唯一标识。
    public var id: UUID = UUID()
    /// 关联资产标识冗余字段。
    public var assetID: UUID = UUID()
    /// 承保方名称。
    public var providerName: String = ""
    /// 保单或保修卡编号。
    public var policyNumber: String = ""
    /// 保障类型原始字符串。
    public var coverageTypeRaw: String = WarrantyCoverageType.manufacturerStandard.rawValue
    /// 起保日期。
    public var startDate: Date = Date()
    /// 发票或订单凭证日期（可选，非空时作为起保锚点）。
    public var receiptDate: Date?
    /// 基础保修月数。
    public var durationMonths: Int = 12
    /// 售后联系方式。
    public var supportContact: String = ""
    /// 报修记录备注摘要。
    public var serviceClaimNotes: String = ""
    /// 保障范围与条款说明。
    public var coverageScopeAndTerms: String = ""
    /// 购买渠道或卖家名称。
    public var purchaseChannel: String = ""
    /// 购买订单号（支持同订单批量追溯）。
    public var orderNumber: String = ""
    /// 关联出厂序列号。
    public var serialNumber: String = ""
    /// 延保追加月数。
    public var extendedMonths: Int = 0
    /// 命中的保修规则编码。
    public var appliedRuleCode: String = ""
    /// 是否由用户手工覆盖规则推算月数。
    public var isCustomDurationOverride: Bool = false
    /// 临期预警提前天数（默认 30 天）。
    public var reminderLeadDays: Int = 30
    /// 是否开启本地临期/到期通知。
    public var isReminderEnabled: Bool = true
    /// 本地通知触发小时。
    public var reminderHour: Int = 10
    /// 本地通知触发分钟。
    public var reminderMinute: Int = 0
    /// 最近评估的保障状态原始字符串。
    public var coverageStateRaw: String = WarrantyCoverageState.active.rawValue
    /// 售后报修记录集合 JSON（ISO8601 时间编码）。
    public var claimsJSON: String = "[]"
    /// 关联的家庭文档库文档 UUID 列表 JSON。
    public var linkedDocumentIDsJSON: String = "[]"
    /// 发票/订单截图凭证照片集合 JSON。
    public var proofPhotosJSON: String = "[]"
    /// 创建时间。
    public var createdAt: Date = Date()
    /// 更新时间。
    public var updatedAt: Date = Date()

    /// 所属资产对象关系。
    public var asset: AssetRecord?

    /// 【业务意图】：构造默认保修持久化记录。
    /// 【边界条件】：兼容 CloudKit 无唯一约束与全默认值要求。
    /// 【副作用说明】：无副作用。
    public init(
        id: UUID = UUID(),
        assetID: UUID = UUID(),
        providerName: String = "",
        policyNumber: String = "",
        coverageTypeRaw: String = WarrantyCoverageType.manufacturerStandard.rawValue,
        startDate: Date = Date(),
        durationMonths: Int = 12,
        supportContact: String = "",
        serviceClaimNotes: String = "",
        coverageScopeAndTerms: String = "",
        purchaseChannel: String = "",
        serialNumber: String = "",
        extendedMonths: Int = 0,
        reminderLeadDays: Int = 30,
        isReminderEnabled: Bool = true,
        reminderHour: Int = 10,
        reminderMinute: Int = 0,
        coverageStateRaw: String = WarrantyCoverageState.active.rawValue,
        claimsJSON: String = "[]",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        receiptDate: Date? = nil,
        appliedRuleCode: String = "",
        isCustomDurationOverride: Bool = false,
        orderNumber: String = "",
        linkedDocumentIDsJSON: String = "[]",
        proofPhotosJSON: String = "[]"
    ) {
        self.id = id
        self.assetID = assetID
        self.providerName = providerName
        self.policyNumber = policyNumber
        self.coverageTypeRaw = coverageTypeRaw
        self.startDate = startDate
        self.receiptDate = receiptDate
        self.durationMonths = durationMonths
        self.supportContact = supportContact
        self.serviceClaimNotes = serviceClaimNotes
        self.coverageScopeAndTerms = coverageScopeAndTerms
        self.purchaseChannel = purchaseChannel
        self.orderNumber = orderNumber
        self.serialNumber = serialNumber
        self.extendedMonths = extendedMonths
        self.appliedRuleCode = appliedRuleCode
        self.isCustomDurationOverride = isCustomDurationOverride
        self.reminderLeadDays = reminderLeadDays
        self.isReminderEnabled = isReminderEnabled
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.coverageStateRaw = coverageStateRaw
        self.claimsJSON = claimsJSON
        self.linkedDocumentIDsJSON = linkedDocumentIDsJSON
        self.proofPhotosJSON = proofPhotosJSON
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
