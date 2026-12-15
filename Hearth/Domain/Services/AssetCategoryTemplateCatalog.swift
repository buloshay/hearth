import Foundation

/// 【职责说明】：家庭物品录入预设分类模板模型，用于新建物品时一键预填细分品类、设计寿命、折旧算法、建议标签及典型存放位置。
/// 【设计模式】：原型模式 (Prototype) / 模板目录值对象。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public struct AssetEntryTemplate: Identifiable, Hashable, Sendable {
    /// 模板唯一编码（例如 `"TPL-RO"`）。
    public let id: String
    /// 所属主分类。
    public let category: AssetCategory
    /// 二级细分品类名称。
    public let subcategory: String
    /// 模板展示标题。
    public let title: String
    /// 建议物品名称占位示例。
    public let suggestedNamePlaceholder: String
    /// 建议预期使用寿命（月）。
    public let expectedLifespanMonths: Int
    /// 建议折旧策略。
    public let depreciationMethod: DepreciationMethodKind
    /// 建议净残值底线比例。
    public let salvageRate: Double
    /// 建议常规保修月数。
    public let warrantyDurationMonths: Int
    /// 建议存放位置提示。
    public let suggestedStorageLocation: String
    /// 建议默认标签集合。
    public let suggestedTags: [String]
    /// 维保注意事项提示文本。
    public let maintenanceNoteHint: String

    /// 【业务意图】：构建一条资产录入预填模板。
    /// 【边界条件】：寿命与保修月数非负，残值率钳位在 `0.0...0.5`。
    /// 【副作用说明】：无副作用。
    public init(
        id: String,
        category: AssetCategory,
        subcategory: String,
        title: String,
        suggestedNamePlaceholder: String,
        expectedLifespanMonths: Int,
        depreciationMethod: DepreciationMethodKind,
        salvageRate: Double,
        warrantyDurationMonths: Int,
        suggestedStorageLocation: String,
        suggestedTags: [String],
        maintenanceNoteHint: String
    ) {
        self.id = id
        self.category = category
        self.subcategory = subcategory
        self.title = title
        self.suggestedNamePlaceholder = suggestedNamePlaceholder
        self.expectedLifespanMonths = max(1, expectedLifespanMonths)
        self.depreciationMethod = depreciationMethod
        self.salvageRate = min(max(0.0, salvageRate), 0.5)
        self.warrantyDurationMonths = max(0, warrantyDurationMonths)
        self.suggestedStorageLocation = suggestedStorageLocation
        self.suggestedTags = suggestedTags
        self.maintenanceNoteHint = maintenanceNoteHint
    }
}

/// 【职责说明】：预置家庭资产分类模板目录，覆盖中国家庭八大品类高频设备与耐用品。
/// 【设计模式】：静态原型目录工厂 (Catalog Prototype Factory)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public enum AssetCategoryTemplateCatalog {
    /// 全量预置录入模板清单。
    public static let allTemplates: [AssetEntryTemplate] = [
        AssetEntryTemplate(
            id: "TPL-HVAC-AC",
            category: .homeSystem,
            subcategory: "中央/分体空调",
            title: "空调机组",
            suggestedNamePlaceholder: "例如：客厅中央风管机 / 主卧壁挂空调",
            expectedLifespanMonths: 120,
            depreciationMethod: .straightLine,
            salvageRate: 0.08,
            warrantyDurationMonths: 72,
            suggestedStorageLocation: "吊顶检修口 / 飘窗外机位",
            suggestedTags: ["大宗基建", "季节巡检"],
            maintenanceNoteHint: "每季度清洁回风口滤网，入夏前检查冷凝水排水管。"
        ),
        AssetEntryTemplate(
            id: "TPL-SYS-RO",
            category: .homeSystem,
            subcategory: "反渗透净水器",
            title: "净水设备",
            suggestedNamePlaceholder: "例如：厨下反渗透净水器 1000G",
            expectedLifespanMonths: 72,
            depreciationMethod: .straightLine,
            salvageRate: 0.05,
            warrantyDurationMonths: 12,
            suggestedStorageLocation: "厨房水槽下柜左侧",
            suggestedTags: ["耗材滤芯", "涉水设备"],
            maintenanceNoteHint: "关注 PPC 复合滤芯与 RO 膜到期日，更换后冲洗排空。"
        ),
        AssetEntryTemplate(
            id: "TPL-APP-FRIDGE",
            category: .appliance,
            subcategory: "变频冰箱",
            title: "冰箱冷柜",
            suggestedNamePlaceholder: "例如：嵌入式十字四门变频冰箱",
            expectedLifespanMonths: 108,
            depreciationMethod: .straightLine,
            salvageRate: 0.08,
            warrantyDurationMonths: 36,
            suggestedStorageLocation: "厨房嵌入柜预留位",
            suggestedTags: ["长期通电", "核心家电"],
            maintenanceNoteHint: "每半年清理底部散热格栅灰尘并检查门封条气密性。"
        ),
        AssetEntryTemplate(
            id: "TPL-APP-WASHER",
            category: .appliance,
            subcategory: "洗烘一体/热泵烘干",
            title: "洗烘护理机",
            suggestedNamePlaceholder: "例如：热泵洗烘护理一体机",
            expectedLifespanMonths: 84,
            depreciationMethod: .decliningBalance,
            salvageRate: 0.06,
            warrantyDurationMonths: 36,
            suggestedStorageLocation: "阳台设备间洗烘塔",
            suggestedTags: ["高频使用", "涉水设备"],
            maintenanceNoteHint: "每次烘干清理门圈双层绒毛网，定期冲洗冷凝器翅片。"
        ),
        AssetEntryTemplate(
            id: "TPL-APP-COFFEE",
            category: .appliance,
            subcategory: "意式咖啡机",
            title: "厨房小家电",
            suggestedNamePlaceholder: "例如：双加热块半自动咖啡机",
            expectedLifespanMonths: 60,
            depreciationMethod: .doubleDeclining,
            salvageRate: 0.05,
            warrantyDurationMonths: 12,
            suggestedStorageLocation: "餐边柜咖啡角台面",
            suggestedTags: ["定期除垢"],
            maintenanceNoteHint: "建议注入过滤软水，每 60 天执行一次锅炉除垢程序。"
        ),
        AssetEntryTemplate(
            id: "TPL-ELC-MAC",
            category: .electronics,
            subcategory: "工作站/笔电",
            title: "数码计算设备",
            suggestedNamePlaceholder: "例如：MacBook Pro 16 英寸工作站",
            expectedLifespanMonths: 48,
            depreciationMethod: .doubleDeclining,
            salvageRate: 0.12,
            warrantyDurationMonths: 24,
            suggestedStorageLocation: "书房主桌面扩展坞",
            suggestedTags: ["高值数码", "便携资产"],
            maintenanceNoteHint: "定期检查电池循环次数与重要数据 Time Machine 备份。"
        ),
        AssetEntryTemplate(
            id: "TPL-ELC-NAS",
            category: .electronics,
            subcategory: "NAS / 网络路由",
            title: "家庭网络中枢",
            suggestedNamePlaceholder: "例如：四盘位私有云 NAS 与 UPS",
            expectedLifespanMonths: 60,
            depreciationMethod: .decliningBalance,
            salvageRate: 0.10,
            warrantyDurationMonths: 36,
            suggestedStorageLocation: "弱电箱旁静音机柜",
            suggestedTags: ["7x24运行", "家庭基建"],
            maintenanceNoteHint: "每季度查看硬盘 SMART 健康度及 UPS 电池自检状态。"
        ),
        AssetEntryTemplate(
            id: "TPL-FUR-SOFA",
            category: .furniture,
            subcategory: "实木/真皮大件家具",
            title: "客厅大件家具",
            suggestedNamePlaceholder: "例如：北美黑胡桃木餐桌 / 全青皮沙发",
            expectedLifespanMonths: 144,
            depreciationMethod: .straightLine,
            salvageRate: 0.15,
            warrantyDurationMonths: 24,
            suggestedStorageLocation: "客厅主起居区",
            suggestedTags: ["耐用品", "木作皮护"],
            maintenanceNoteHint: "每半年擦涂木蜡油或真皮护理乳，避免阳光直射干裂。"
        ),
        AssetEntryTemplate(
            id: "TPL-VEH-EV",
            category: .vehicle,
            subcategory: "家用乘用车",
            title: "家庭汽车",
            suggestedNamePlaceholder: "例如：家庭纯电/混动 SUV",
            expectedLifespanMonths: 120,
            depreciationMethod: .doubleDeclining,
            salvageRate: 0.18,
            warrantyDurationMonths: 48,
            suggestedStorageLocation: "地下车库固定车位",
            suggestedTags: ["大宗交通", "年检保险"],
            maintenanceNoteHint: "按里程核对轮胎换位、空调滤芯及动力蓄电池健康巡检。"
        ),
        AssetEntryTemplate(
            id: "TPL-BOT-PLANT",
            category: .botanical,
            subcategory: "大型室内观叶绿植",
            title: "室内大型绿植",
            suggestedNamePlaceholder: "例如：客厅大型琴叶榕 / 百年橄榄树",
            expectedLifespanMonths: 60,
            depreciationMethod: .none,
            salvageRate: 0.20,
            warrantyDurationMonths: 0,
            suggestedStorageLocation: "南向采光飘窗角落",
            suggestedTags: ["活体养护", "周期浇灌"],
            maintenanceNoteHint: "记录换盆配土日期与季节性防虫喷药周期。"
        ),
        AssetEntryTemplate(
            id: "TPL-TOOL-DRILL",
            category: .tool,
            subcategory: "电动检修工具",
            title: "工具与应急包",
            suggestedNamePlaceholder: "例如：无刷锂电冲击钻套装 / 应急消防包",
            expectedLifespanMonths: 96,
            depreciationMethod: .straightLine,
            salvageRate: 0.10,
            warrantyDurationMonths: 24,
            suggestedStorageLocation: "阳台工具洞洞板二层",
            suggestedTags: ["应急备用", "工具墙"],
            maintenanceNoteHint: "锂电池长期存放需维持 50% 电量，每半年补充电一次。"
        ),
        AssetEntryTemplate(
            id: "TPL-OTHER-GEN",
            category: .other,
            subcategory: "其他家庭资产",
            title: "通用自定义建档",
            suggestedNamePlaceholder: "例如：收藏级工艺品 / 户外露营装备",
            expectedLifespanMonths: 60,
            depreciationMethod: .straightLine,
            salvageRate: 0.05,
            warrantyDurationMonths: 12,
            suggestedStorageLocation: "储藏间整理箱",
            suggestedTags: ["自定义"],
            maintenanceNoteHint: "可记录购入发票编号与存放箱体编号以便后续快速检索。"
        )
    ]

    /// 【业务意图】：按主分类筛选关联模板；若无精确匹配则安全返回全部或通用模板。
    /// 【边界条件】：始终保证返回至少一条有效模板。
    /// 【副作用说明】：无副作用。
    public static func templates(for category: AssetCategory) -> [AssetEntryTemplate] {
        let matched = allTemplates.filter { $0.category == category }
        if !matched.isEmpty {
            return matched
        }
        return Array(allTemplates.suffix(1))
    }

    /// 【业务意图】：获取指定分类的首推默认模板，用于一键填充初始值。
    /// 【边界条件】：总是返回非空模板对象。
    /// 【副作用说明】：无副作用。
    public static func defaultTemplate(for category: AssetCategory) -> AssetEntryTemplate {
        templates(for: category).first ?? allTemplates[0]
    }
}
