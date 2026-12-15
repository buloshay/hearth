import Foundation
import SwiftData

/// 【职责说明】：家庭房间的 SwiftData 持久化数据模型，支持空间层级、自定义图标与语义色标，严格遵循 CloudKit 迁移前瞻约束。
/// 【设计模式】：数据映射器模式 (Data Mapper) 的存储记录载体。
/// 【设计原则】：遵循单一职责原则(SRP)，仅承担本地 ORM 持久化，不向领域层泄露。
@Model
public final class RoomRecord {
    /// 房间唯一标识（禁止使用 `@Attribute(.unique)` 以兼容未来 CloudKit 同步）。
    public var id: UUID = UUID()
    /// 父级空间唯一标识（标量列，支持有限深度空间树且兼容未来 CloudKit）。
    public var parentRoomID: UUID?
    /// 房间名称。
    public var name: String = ""
    /// 楼层或区域标签。
    public var floorLabel: String = "1F"
    /// 可选房间面积（平方米）。
    public var areaSquareMeters: Double?
    /// 房间分类原始字符串。
    public var categoryRaw: String = RoomCategory.livingRoom.rawValue
    /// 自定义图标 SF Symbol 名称（为空时回退分类默认图标）。
    public var iconSystemName: String = ""
    /// 房间色标原始值。
    public var accentToneRaw: String = RoomAccentTone.copper.rawValue
    /// 排序权重。
    public var sortOrder: Int = 0
    /// 空间备注。
    public var notes: String = ""
    /// 创建时间。
    public var createdAt: Date = Date()
    /// 更新时间。
    public var updatedAt: Date = Date()

    /// 房间下关联的资产列表（删除房间时将资产的房间引用置空，防止误删资产台账）。
    @Relationship(deleteRule: .nullify, inverse: \AssetRecord.room)
    public var assets: [AssetRecord]?

    /// 【业务意图】：构造默认房间持久化记录。
    /// 【边界条件】：所有非可选字段均具备默认值，满足 CloudKit 约束。
    /// 【副作用说明】：无副作用。
    public init(
        id: UUID = UUID(),
        parentRoomID: UUID? = nil,
        name: String = "",
        floorLabel: String = "1F",
        areaSquareMeters: Double? = nil,
        categoryRaw: String = RoomCategory.livingRoom.rawValue,
        iconSystemName: String = "",
        accentToneRaw: String = RoomAccentTone.copper.rawValue,
        sortOrder: Int = 0,
        notes: String = "",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.parentRoomID = parentRoomID
        self.name = name
        self.floorLabel = floorLabel
        self.areaSquareMeters = areaSquareMeters
        self.categoryRaw = categoryRaw
        self.iconSystemName = iconSystemName
        self.accentToneRaw = accentToneRaw
        self.sortOrder = sortOrder
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
