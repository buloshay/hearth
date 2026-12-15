import Foundation

/// 【职责说明】：家庭资产核心分类枚举，覆盖家电、基础设施、交通工具及家居耐用品。
/// 【设计模式】：领域值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public enum AssetCategory: String, CaseIterable, Codable, Sendable {
    /// 大型家用电器（空调、冰箱、洗衣机、热水器、油烟机）。
    case appliance
    /// 家庭水电暖通系统（净水器、新风、地暖锅炉）。
    case homeSystem
    /// 电子与数码设备。
    case electronics
    /// 家具与灯具。
    case furniture
    /// 家庭车辆与出行装备。
    case vehicle
    /// 家庭绿植与园艺设备。
    case botanical
    /// 工具与应急设备。
    case tool
    /// 其他资产。
    case other
}

/// 【职责说明】：资产折旧算法选择标识，用于驱动对应的折旧计算策略实例。
/// 【设计模式】：策略模式 (Strategy) 的选择键。
/// 【设计原则】：遵循开闭原则(OCP)。
public enum DepreciationMethodKind: String, CaseIterable, Codable, Sendable, Identifiable {
    /// 直线平均折旧（适合家具、大家电）。
    case straightLine
    /// 定率余额递减折旧（按固定月度几何递减率平滑衰减至残值底线，适合耐用品与设备）。
    case decliningBalance
    /// 双倍余额递减折旧（加速折旧，适合数码电子、车辆）。
    case doubleDeclining
    /// 零折旧 / 保值估算（适合特定固定资产或参考标品）。
    case none

    /// 唯一标识。
    public var id: String { rawValue }

    /// 【业务意图】：返回折旧策略中文名称。
    /// 【边界条件】：覆盖全部枚举分支。
    /// 【副作用说明】：无副作用。
    public var displayName: String {
        switch self {
        case .straightLine: return "直线平均折旧"
        case .decliningBalance: return "定率递减折旧"
        case .doubleDeclining: return "双倍余额递减"
        case .none: return "零折旧保值"
        }
    }

    /// 【业务意图】：返回工程图号短码。
    /// 【边界条件】：用于卡片角标与曲线选择器。
    /// 【副作用说明】：无副作用。
    public var shortCode: String {
        switch self {
        case .straightLine: return "SLN"
        case .decliningBalance: return "FRD"
        case .doubleDeclining: return "DDB"
        case .none: return "HOLD"
        }
    }
}

/// 【职责说明】：家庭资产/物品核心领域实体，承载台账信息、存放位置、照片集、购入信息、序列号、折旧基线、保修摘要与归档状态。
/// 【设计模式】：领域实体 (Domain Entity)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，全字段均为值类型且线程安全。
public struct AssetEntity: Identifiable, Hashable, Codable, Sendable {
    /// 资产全局唯一标识。
    public let id: UUID
    /// 所属房间标识（可为空，表示待分配位置或移动物品）。
    public var roomID: UUID?
    /// 物品名称（例如“客厅中央空调内机”）。
    public var name: String
    /// 品牌名称。
    public var brand: String
    /// 型号编码。
    public var modelNumber: String
    /// 出厂序列号（S/N），用于保修与防伪核验。
    public var serialNumber: String
    /// 资产主分类。
    public var category: AssetCategory
    /// 二级细分品类（例如“中央空调”、“反渗透净水器”）。
    public var subcategory: String
    /// 当前资产生命周期状态。
    public var lifecycleState: AssetLifecycleState
    /// 购入或安装日期。
    public var purchaseDate: Date?
    /// 购入含税价格（以分为单位的精确值对象）。
    public var purchasePrice: MonetaryAmount?
    /// 购入渠道或门店名称（例如“京东自营”、“红星美凯龙”）。
    public var purchaseChannel: String
    /// 订单号或发票号码摘要。
    public var orderNumber: String
    /// 房间内具体存放位置描述（例如“水槽下柜左侧”、“玄关吊顶检修口”）。
    public var storageLocation: String
    /// 预期经济使用寿命（月数，默认 60 个月）。
    public var expectedLifespanMonths: Int
    /// 所选折旧计算策略标识。
    public var depreciationMethod: DepreciationMethodKind
    /// 预期净残值比例（0.0 ~ 0.5，默认 5%）。
    public var salvageRate: Double
    /// 自定义标签集合。
    public var tags: [String]
    /// 关联的实物照片引用集合（存储原图与缩略图受控相对路径）。
    public var photos: [AssetPhotoReference]
    /// 保修时长摘要（月数，用于录入预览与快速核对，正式保修单据由保修模块托管）。
    public var warrantyDurationMonths: Int?
    /// 保修到期日摘要（可选显式指定，未指定时可结合 `purchaseDate` 与 `warrantyDurationMonths` 推算）。
    public var warrantyExpirationDate: Date?
    /// 关联的主保修档案唯一标识（供保修模块挂钩）。
    public var primaryWarrantyID: UUID?
    /// 承保商或售后渠道提示（例如“大金官方售后 400-820-1081”）。
    public var warrantyProviderHint: String
    /// 是否已归档（归档资产保留历史估值与凭证但默认从日常活跃列表收起）。
    public var isArchived: Bool
    /// 归档时间戳。
    public var archivedAt: Date?
    /// 补充说明与维护注意事项。
    public var notes: String
    /// 创建时间戳。
    public let createdAt: Date
    /// 最近修改时间戳。
    public var updatedAt: Date

    /// 【业务意图】：构建一条家庭资产台账领域实体，新增扩展字段均提供默认值以兼容既有构造调用。
    /// 【边界条件】：`expectedLifespanMonths` 钳位为非负整数；`salvageRate` 钳位在 `0.0...0.5`。
    /// 【副作用说明】：纯内存值类型构造，无持久化副作用。
    public init(
        id: UUID,
        roomID: UUID? = nil,
        name: String,
        brand: String = "",
        modelNumber: String = "",
        serialNumber: String = "",
        category: AssetCategory = .appliance,
        lifecycleState: AssetLifecycleState = .inService,
        purchaseDate: Date? = nil,
        purchasePrice: MonetaryAmount? = nil,
        expectedLifespanMonths: Int = 60,
        depreciationMethod: DepreciationMethodKind = .straightLine,
        notes: String = "",
        createdAt: Date,
        updatedAt: Date,
        subcategory: String = "",
        purchaseChannel: String = "",
        orderNumber: String = "",
        storageLocation: String = "",
        salvageRate: Double = 0.05,
        tags: [String] = [],
        photos: [AssetPhotoReference] = [],
        warrantyDurationMonths: Int? = nil,
        warrantyExpirationDate: Date? = nil,
        primaryWarrantyID: UUID? = nil,
        warrantyProviderHint: String = "",
        isArchived: Bool = false,
        archivedAt: Date? = nil
    ) {
        self.id = id
        self.roomID = roomID
        self.name = name
        self.brand = brand
        self.modelNumber = modelNumber
        self.serialNumber = serialNumber
        self.category = category
        self.subcategory = subcategory
        self.lifecycleState = lifecycleState
        self.purchaseDate = purchaseDate
        self.purchasePrice = purchasePrice
        self.purchaseChannel = purchaseChannel
        self.orderNumber = orderNumber
        self.storageLocation = storageLocation
        self.expectedLifespanMonths = max(0, expectedLifespanMonths)
        self.depreciationMethod = depreciationMethod
        self.salvageRate = min(max(0.0, salvageRate), 0.5)
        self.tags = tags
        self.photos = photos.sorted { $0.sortOrder < $1.sortOrder }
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

    /// 【业务意图】：返回按 `sortOrder` 升序排列的实物照片集合。
    /// 【边界条件】：同序时保持创建时间升序。
    /// 【副作用说明】：无副作用。
    public var orderedPhotos: [AssetPhotoReference] {
        photos.sorted { lhs, rhs in
            if lhs.sortOrder != rhs.sortOrder {
                return lhs.sortOrder < rhs.sortOrder
            }
            return lhs.createdAt < rhs.createdAt
        }
    }

    /// 【业务意图】：获取首张封面实物照片引用。
    /// 【边界条件】：无照片时返回 `nil`。
    /// 【副作用说明】：无副作用。
    public var coverPhoto: AssetPhotoReference? {
        orderedPhotos.first
    }

    /// 【业务意图】：根据当前保修摘要字段推算近似保修截止日期（仅作台账快速参考，精确状态以保修模块记录为准）。
    /// 【边界条件】：若显式填写了 `warrantyExpirationDate` 则直接返回；否则基于 `purchaseDate + warrantyDurationMonths` 推算。
    /// 【副作用说明】：无副作用。
    public func inferredWarrantyExpirationDate(calendar: Calendar = Calendar(identifier: .gregorian)) -> Date? {
        if let warrantyExpirationDate {
            return warrantyExpirationDate
        }
        guard let purchaseDate, let months = warrantyDurationMonths, months > 0 else {
            return nil
        }
        return calendar.date(byAdding: .month, value: months, to: purchaseDate)
    }
}
