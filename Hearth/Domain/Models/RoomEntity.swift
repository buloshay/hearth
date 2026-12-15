import Foundation

/// 【职责说明】：家庭空间分类枚举，用于房间维度的结构化归档与蓝图分区标示。
/// 【设计模式】：领域值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum RoomCategory: String, CaseIterable, Codable, Sendable {
    /// 客厅 / 起居区。
    case livingRoom
    /// 厨房 / 烹饪区。
    case kitchen
    /// 卧室 / 休息区。
    case bedroom
    /// 卫浴 / 洗漱区。
    case bathroom
    /// 阳台 / 设备间 / 储藏室。
    case utility
    /// 车库 / 车位（覆盖家庭车辆维保场景）。
    case garage
    /// 书房 / 工作区。
    case study
    /// 其他自定义空间。
    case other
}

/// 【职责说明】：家庭房间蓝图语义色标枚举，用于在设计系统令牌内映射房间标识色而不硬编码十六进制色值。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循开闭原则(OCP)与单一职责原则(SRP)。
public enum RoomAccentTone: String, CaseIterable, Codable, Sendable, Identifiable {
    /// 炉火暖铜。
    case copper
    /// 普鲁士蓝墨。
    case blueprint
    /// 陈旧黄铜。
    case brass
    /// 氧化铜绿。
    case patina
    /// 石板灰蓝。
    case slate
    /// 红铅笔警示红（适合高危配电/燃气机房）。
    case alert

    /// 唯一标识。
    public var id: String { rawValue }

    /// 【业务意图】：返回色标的中文展示名称。
    /// 【边界条件】：覆盖全部分支。
    /// 【副作用说明】：无副作用。
    public var displayName: String {
        switch self {
        case .copper: return "炉火暖铜"
        case .blueprint: return "普鲁士蓝"
        case .brass: return "陈旧黄铜"
        case .patina: return "氧化铜绿"
        case .slate: return "石板灰蓝"
        case .alert: return "红铅笔红"
        }
    }

    /// 【业务意图】：返回色标的工程短码标识。
    /// 【边界条件】：覆盖全部分支。
    /// 【副作用说明】：无副作用。
    public var shortCode: String {
        switch self {
        case .copper: return "COP"
        case .blueprint: return "BLU"
        case .brass: return "BRS"
        case .patina: return "PAT"
        case .slate: return "SLT"
        case .alert: return "ALT"
        }
    }
}

/// 【职责说明】：家庭房间领域实体，作为物品空间定位、层级嵌套与维保巡检的聚合锚点。
/// 【设计模式】：领域实体 (Domain Entity)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，与 SwiftData 存储实现彻底解耦。
public struct RoomEntity: Identifiable, Hashable, Codable, Sendable {
    /// 房间全局唯一标识。
    public let id: UUID
    /// 父级空间标识（为空表示顶级空间/楼层区域，支持有限深度嵌套）。
    public var parentRoomID: UUID?
    /// 房间名称（例如“主卫”、“北阳台”）。
    public var name: String
    /// 楼层或区域编号标签（例如“1F”、“B1”）。
    public var floorLabel: String
    /// 房间面积（平方米），可选。
    public var areaSquareMeters: Double?
    /// 房间功能分类。
    public var category: RoomCategory
    /// 自定义 SF Symbols 图标名（为空时自动回退所属分类默认图标）。
    public var iconSystemName: String
    /// 蓝图色标语义键。
    public var accentTone: RoomAccentTone
    /// 蓝图列表展示排序权重。
    public var sortOrder: Int
    /// 空间备注（例如水电总阀位置、墙面材质）。
    public var notes: String
    /// 创建时间戳。
    public let createdAt: Date
    /// 最近修改时间戳。
    public var updatedAt: Date

    /// 【业务意图】：构建一条完整的家庭房间领域实体，新增层级/图标/色标字段均提供默认值以兼容历史构造调用。
    /// 【边界条件】：`areaSquareMeters` 为非正数时交由 `RoomHierarchyPolicy` 校验；`parentRoomID` 不可指向自身或形成环。
    /// 【副作用说明】：纯内存值类型构造，无副作用。
    public init(
        id: UUID,
        name: String,
        floorLabel: String = "1F",
        areaSquareMeters: Double? = nil,
        category: RoomCategory = .livingRoom,
        sortOrder: Int = 0,
        notes: String = "",
        createdAt: Date,
        updatedAt: Date,
        parentRoomID: UUID? = nil,
        iconSystemName: String = "",
        accentTone: RoomAccentTone = .copper
    ) {
        self.id = id
        self.parentRoomID = parentRoomID
        self.name = name
        self.floorLabel = floorLabel
        self.areaSquareMeters = areaSquareMeters
        self.category = category
        self.iconSystemName = iconSystemName
        self.accentTone = accentTone
        self.sortOrder = sortOrder
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// 【业务意图】：获取有效的房间图标名；若未指定自定义图标则按领域分类映射回退。
    /// 【边界条件】：若与 `RoomCategory` 默认图标分离时需与 `HearthSymbolCatalog` 保持一致。
    /// 【副作用说明】：纯计算属性，无副作用。
    public var resolvedIconSystemName: String {
        let trimmed = iconSystemName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }
        switch category {
        case .livingRoom: return "sofa"
        case .kitchen: return "sink"
        case .bedroom: return "bed.double"
        case .bathroom: return "shower"
        case .utility: return "washer"
        case .garage: return "car"
        case .study: return "deskclock"
        case .other: return "square.dashed"
        }
    }
}
