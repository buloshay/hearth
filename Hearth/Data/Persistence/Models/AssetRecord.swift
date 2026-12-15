import Foundation
import SwiftData

/// 【职责说明】：家庭资产的 SwiftData 持久化模型，所有枚举以 `String`、标签与照片列表以 JSON 标量落库，兼容 CloudKit 且避免谓词查询异常。
/// 【设计模式】：数据映射器模式 (Data Mapper) 的存储记录载体。
/// 【设计原则】：遵循单一职责原则(SRP)，严禁在模型内编写折旧或业务流转逻辑。
@Model
public final class AssetRecord {
    /// 资产唯一标识。
    public var id: UUID = UUID()
    /// 所属房间标识冗余字段，便于跨房间解绑或轻量查询。
    public var roomID: UUID?
    /// 物品名称。
    public var name: String = ""
    /// 品牌。
    public var brand: String = ""
    /// 型号。
    public var modelNumber: String = ""
    /// 序列号。
    public var serialNumber: String = ""
    /// 资产分类原始值。
    public var categoryRaw: String = AssetCategory.appliance.rawValue
    /// 二级细分品类。
    public var subcategory: String = ""
    /// 生命周期状态原始值。
    public var lifecycleStateRaw: String = AssetLifecycleState.inService.rawValue
    /// 购入日期。
    public var purchaseDate: Date?
    /// 购入金额（最小单位分），与币种拆分为基础标量列以保证 SwiftData 查询兼容。
    public var purchasePriceMinorUnits: Int64?
    /// 购入金额币种代码。
    public var purchaseCurrencyCode: String = "CNY"
    /// 购入渠道/门店。
    public var purchaseChannel: String = ""
    /// 订单/发票编号摘要。
    public var orderNumber: String = ""
    /// 具体存放位置。
    public var storageLocation: String = ""
    /// 预期寿命（月）。
    public var expectedLifespanMonths: Int = 60
    /// 折旧策略原始值。
    public var depreciationMethodRaw: String = DepreciationMethodKind.straightLine.rawValue
    /// 预期净残值比例。
    public var salvageRate: Double = 0.05
    /// 自定义标签集合 JSON。
    public var tagsJSON: String = "[]"
    /// 关联照片引用集合 JSON。
    public var photosJSON: String = "[]"
    /// 保修月数摘要。
    public var warrantyDurationMonths: Int?
    /// 保修到期日摘要。
    public var warrantyExpirationDate: Date?
    /// 主保修档案标识。
    public var primaryWarrantyID: UUID?
    /// 承保商与售后提示。
    public var warrantyProviderHint: String = ""
    /// 是否已归档。
    public var isArchived: Bool = false
    /// 归档时间戳。
    public var archivedAt: Date?
    /// 备注信息。
    public var notes: String = ""
    /// 创建时间。
    public var createdAt: Date = Date()
    /// 更新时间。
    public var updatedAt: Date = Date()

    /// 所属房间关系。
    public var room: RoomRecord?

    /// 挂载的维保任务列表（资产删除时保留任务但置空关联，保护维保记录）。
    @Relationship(deleteRule: .nullify, inverse: \MaintenanceTaskRecord.asset)
    public var maintenanceTasks: [MaintenanceTaskRecord]?

    /// 挂载的保修记录列表（资产删除时级联清理专属保修单）。
    @Relationship(deleteRule: .cascade, inverse: \WarrantyPersistenceRecord.asset)
    public var warranties: [WarrantyPersistenceRecord]?

    /// 挂载的文档索引列表（资产删除时保留文档归档并置空关联）。
    @Relationship(deleteRule: .nullify, inverse: \DocumentPersistenceRecord.asset)
    public var documents: [DocumentPersistenceRecord]?

    /// 【业务意图】：构造默认资产持久化记录。
    /// 【边界条件】：所有非可选存储属性均带默认值以兼容未来 CloudKit。
    /// 【副作用说明】：无副作用。
    public init(
        id: UUID = UUID(),
        roomID: UUID? = nil,
        name: String = "",
        brand: String = "",
        modelNumber: String = "",
        serialNumber: String = "",
        categoryRaw: String = AssetCategory.appliance.rawValue,
        subcategory: String = "",
        lifecycleStateRaw: String = AssetLifecycleState.inService.rawValue,
        purchaseDate: Date? = nil,
        purchasePriceMinorUnits: Int64? = nil,
        purchaseCurrencyCode: String = "CNY",
        purchaseChannel: String = "",
        orderNumber: String = "",
        storageLocation: String = "",
        expectedLifespanMonths: Int = 60,
        depreciationMethodRaw: String = DepreciationMethodKind.straightLine.rawValue,
        salvageRate: Double = 0.05,
        tagsJSON: String = "[]",
        photosJSON: String = "[]",
        warrantyDurationMonths: Int? = nil,
        warrantyExpirationDate: Date? = nil,
        primaryWarrantyID: UUID? = nil,
        warrantyProviderHint: String = "",
        isArchived: Bool = false,
        archivedAt: Date? = nil,
        notes: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.roomID = roomID
        self.name = name
        self.brand = brand
        self.modelNumber = modelNumber
        self.serialNumber = serialNumber
        self.categoryRaw = categoryRaw
        self.subcategory = subcategory
        self.lifecycleStateRaw = lifecycleStateRaw
        self.purchaseDate = purchaseDate
        self.purchasePriceMinorUnits = purchasePriceMinorUnits
        self.purchaseCurrencyCode = purchaseCurrencyCode
        self.purchaseChannel = purchaseChannel
        self.orderNumber = orderNumber
        self.storageLocation = storageLocation
        self.expectedLifespanMonths = expectedLifespanMonths
        self.depreciationMethodRaw = depreciationMethodRaw
        self.salvageRate = salvageRate
        self.tagsJSON = tagsJSON
        self.photosJSON = photosJSON
        self.warrantyDurationMonths = warrantyDurationMonths
        self.warrantyExpirationDate = warrantyExpirationDate
        self.primaryWarrantyID = primaryWarrantyID
        self.warrantyProviderHint = warrantyProviderHint
        self.isArchived = isArchived
        self.archivedAt = archivedAt
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
