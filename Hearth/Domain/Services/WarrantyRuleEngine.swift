import Foundation

/// 【职责说明】：保修期规则实体，定义按资产品类与品牌（法定整机三包 + 核心部件 + 默认延保建议 + 售后主体）匹配的保修标准。
/// 【设计模式】：规则值对象 (Rule Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public struct WarrantyRule: Identifiable, Hashable, Codable, Sendable {
    /// 规则唯一标识。
    public let id: UUID
    /// 规则工程编码（如 `RULE-CAT-APPLIANCE` 或 `RULE-BRAND-DAIKIN`）。
    public var code: String
    /// 适用的资产主品类。
    public var category: AssetCategory
    /// 品牌关键字匹配模式（空字符串代表品类法定通用规则；非空则对资产 `brand`/`name` 执行大小写不敏感匹配）。
    public var brandPattern: String
    /// 法定或原厂标准整机保修月数。
    public var statutoryMonths: Int
    /// 核心部件专项质保月数（仅作条款参考，例如压缩机/电机 60~120 个月）。
    public var coreComponentMonths: Int
    /// 默认建议延保月数（0 表示无默认延保）。
    public var defaultExtendedMonths: Int
    /// 建议承保方/官方售后名称。
    public var defaultProviderName: String
    /// 建议售后客服热线。
    public var defaultSupportContact: String
    /// 保障范围摘要说明。
    public var coverageSummary: String
    /// 是否属于系统内置法定/品牌规则（`false` 表示用户自定义覆盖规则）。
    public var isBuiltIn: Bool

    /// 【业务意图】：构造一条保修期推算规则。
    /// 【边界条件】：月数均钳位为非负整数。
    /// 【副作用说明】：纯内存构造。
    public init(
        id: UUID,
        code: String,
        category: AssetCategory,
        brandPattern: String = "",
        statutoryMonths: Int,
        coreComponentMonths: Int = 0,
        defaultExtendedMonths: Int = 0,
        defaultProviderName: String = "",
        defaultSupportContact: String = "",
        coverageSummary: String = "",
        isBuiltIn: Bool = true
    ) {
        self.id = id
        self.code = code
        self.category = category
        self.brandPattern = brandPattern
        self.statutoryMonths = max(0, statutoryMonths)
        self.coreComponentMonths = max(0, coreComponentMonths)
        self.defaultExtendedMonths = max(0, defaultExtendedMonths)
        self.defaultProviderName = defaultProviderName
        self.defaultSupportContact = defaultSupportContact
        self.coverageSummary = coverageSummary
        self.isBuiltIn = isBuiltIn
    }

    /// 规则总建议月数（法定整机 + 默认延保）。
    public var totalRecommendedMonths: Int {
        statutoryMonths + defaultExtendedMonths
    }
}

/// 【职责说明】：保修规则引擎针对某件资产或草稿推算出的规则匹配与日期结果快照。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyRuleResolution: Equatable, Sendable {
    /// 最终命中的规则。
    public let matchedRule: WarrantyRule
    /// 有效起保日期（凭证日期优先于购入日）。
    public let effectiveStartDate: Date
    /// 法定/原厂基础保修截止日。
    public let statutoryExpirationDate: Date
    /// 叠加延保后的最终截止日。
    public let finalExpirationDate: Date
    /// 最终采用的基础保修月数。
    public let statutoryMonths: Int
    /// 最终采用的延保月数。
    public let extendedMonths: Int
    /// 是否命中品牌特例规则（否则为品类法定通用规则）。
    public let isBrandMatched: Bool
    /// 是否由用户自定义覆盖了推荐月数或自定义规则库生效。
    public let isCustomOverride: Bool

    /// 【业务意图】：构造规则解析结果快照。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public init(
        matchedRule: WarrantyRule,
        effectiveStartDate: Date,
        statutoryExpirationDate: Date,
        finalExpirationDate: Date,
        statutoryMonths: Int,
        extendedMonths: Int,
        isBrandMatched: Bool,
        isCustomOverride: Bool
    ) {
        self.matchedRule = matchedRule
        self.effectiveStartDate = effectiveStartDate
        self.statutoryExpirationDate = statutoryExpirationDate
        self.finalExpirationDate = finalExpirationDate
        self.statutoryMonths = max(0, statutoryMonths)
        self.extendedMonths = max(0, extendedMonths)
        self.isBrandMatched = isBrandMatched
        self.isCustomOverride = isCustomOverride
    }
}

/// 【职责说明】：保修规则目录抽象协议，隔离内置法定/品牌规则与用户自定义覆盖规则持久化实现。
/// 【设计模式】：仓储/目录策略接口 (Catalog Interface)。
/// 【设计原则】：遵循接口隔离原则(ISP)与依赖倒置原则(DIP)。
public protocol IWarrantyRuleCatalog: Sendable {
    /// 【业务意图】：返回当前生效的全量规则列表（用户自定义覆盖优先排序）。
    /// 【边界条件】：始终包含内置品类基线。
    /// 【副作用说明】：只读查询。
    func allRules() -> [WarrantyRule]

    /// 【业务意图】：仅返回用户手工新增或覆盖的自定义规则列表。
    /// 【边界条件】：无自定义时返回空数组。
    /// 【副作用说明】：只读查询。
    func customRules() -> [WarrantyRule]

    /// 【业务意图】：按品类与品牌匹配优先级最高的单条保修规则。
    /// 【边界条件】：优先级为：自定义品牌规则 > 自定义品类规则 > 内置品牌规则 > 内置品类法定规则。
    /// 【副作用说明】：只读匹配。
    func resolveRule(forCategory category: AssetCategory, brand: String) -> WarrantyRule

    /// 【业务意图】：保存或覆盖一条用户自定义保修规则。
    /// 【边界条件】：自动标记 `isBuiltIn = false`；相同 `(category, brandPattern)` 若编码一致则幂等更新。
    /// 【副作用说明】：写入本地规则配置存储。
    func saveCustomRule(_ rule: WarrantyRule) throws

    /// 【业务意图】：删除指定的用户自定义规则，恢复内置默认推算。
    /// 【边界条件】：内置基线规则不可删除，未命中则静默忽略。
    /// 【副作用说明】：更新本地规则存储。
    func deleteCustomRule(id: UUID) throws

    /// 【业务意图】：清空所有用户自定义规则覆盖，全部还原为内置中国三包与品牌标准。
    /// 【边界条件】：幂等操作。
    /// 【副作用说明】：清理自定义规则持久化键。
    func resetCustomOverrides() throws
}

/// 【职责说明】：内置中国家庭耐用品法定三包与主流品牌保修规则目录（覆盖 8 大品类 + 14 个主流品牌）。
/// 【设计模式】：原型目录工厂 (Catalog Prototype Factory)。
/// 【设计原则】：遵循单一职责原则(SRP)与纯领域隔离。
public enum BuiltInWarrantyRuleCatalog {
    /// 内置全部法定及品牌默认规则集合（22 条）。
    public static let rules: [WarrantyRule] = [
        // 8 大品类法定三包/行业基准规则
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000001")!,
            code: "RULE-CAT-APPLIANCE",
            category: .appliance,
            brandPattern: "",
            statutoryMonths: 12,
            coreComponentMonths: 36,
            defaultExtendedMonths: 0,
            defaultProviderName: "品牌官方整机三包售后",
            coverageSummary: "国家新三包标准：家用电器整机质保 1 年，压缩机/电机/磁控管等主要部件 3 年。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000002")!,
            code: "RULE-CAT-HOMESYS",
            category: .homeSystem,
            brandPattern: "",
            statutoryMonths: 24,
            coreComponentMonths: 36,
            defaultExtendedMonths: 0,
            defaultProviderName: "水电暖通工程原厂售后",
            coverageSummary: "全屋新风/净水/采暖主机质保 2 年，阀体与核心换热器/水箱 3 年；耗材滤芯不在保。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000003")!,
            code: "RULE-CAT-ELECTRONICS",
            category: .electronics,
            brandPattern: "",
            statutoryMonths: 12,
            coreComponentMonths: 24,
            defaultExtendedMonths: 0,
            defaultProviderName: "数码设备原厂联保",
            coverageSummary: "国家微型计算机与消费电子三包：整机 1 年，主板/屏幕/内存等主要部件 2 年。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000004")!,
            code: "RULE-CAT-FURNITURE",
            category: .furniture,
            brandPattern: "",
            statutoryMonths: 12,
            coreComponentMonths: 24,
            defaultExtendedMonths: 0,
            defaultProviderName: "家居品牌官方质保",
            coverageSummary: "家居家具及灯具标准质保 1 年（五金件及结构承重部件 2 年），人为磕碰除外。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000005")!,
            code: "RULE-CAT-VEHICLE",
            category: .vehicle,
            brandPattern: "",
            statutoryMonths: 36,
            coreComponentMonths: 96,
            defaultExtendedMonths: 0,
            defaultProviderName: "厂商整车质保中心",
            coverageSummary: "家用车辆及电助力三包最低 3 年整车质保，动力电池/电驱系统按厂家里程与年限并行。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000006")!,
            code: "RULE-CAT-BOTANICAL",
            category: .botanical,
            brandPattern: "",
            statutoryMonths: 0,
            coreComponentMonths: 0,
            defaultExtendedMonths: 0,
            defaultProviderName: "无原厂保修（活体/养护品）",
            coverageSummary: "绿植活体及花盆基质常规无商业保修（智能养护花盆硬件按电子设备另计）。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000007")!,
            code: "RULE-CAT-TOOL",
            category: .tool,
            brandPattern: "",
            statutoryMonths: 12,
            coreComponentMonths: 12,
            defaultExtendedMonths: 0,
            defaultProviderName: "工具品牌官方联保",
            coverageSummary: "电动/应急工具主机及锂电芯保修 1 年，碳刷与刀头等易损配件除外。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000008")!,
            code: "RULE-CAT-OTHER",
            category: .other,
            brandPattern: "",
            statutoryMonths: 12,
            coreComponentMonths: 12,
            defaultExtendedMonths: 0,
            defaultProviderName: "官方售后服务商",
            coverageSummary: "常规消费品默认 12 个月质量三包保障。"
        ),

        // 14 条主流品牌特例规则
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000101")!,
            code: "RULE-BRAND-DAIKIN",
            category: .homeSystem,
            brandPattern: "大金",
            statutoryMonths: 36,
            coreComponentMonths: 72,
            defaultExtendedMonths: 0,
            defaultProviderName: "大金空调官方售后",
            defaultSupportContact: "400-820-1081",
            coverageSummary: "大金中央风管机/VRV 整机质保 3 年，变频压缩机核心部件 6 年。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000102")!,
            code: "RULE-BRAND-GREE",
            category: .appliance,
            brandPattern: "格力",
            statutoryMonths: 120,
            coreComponentMonths: 120,
            defaultExtendedMonths: 0,
            defaultProviderName: "格力电器官方十年包修",
            defaultSupportContact: "400-836-5315",
            coverageSummary: "格力家用空调享十年免费包修政策（含整机与压缩机，非工程机）。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000103")!,
            code: "RULE-BRAND-MIDEA",
            category: .appliance,
            brandPattern: "美的",
            statutoryMonths: 72,
            coreComponentMonths: 72,
            defaultExtendedMonths: 0,
            defaultProviderName: "美的官方全国联保",
            defaultSupportContact: "400-889-9315",
            coverageSummary: "美的主力大家电整机六年包修（部分厨电小家电以机身保修卡为准）。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000104")!,
            code: "RULE-BRAND-HAIER",
            category: .appliance,
            brandPattern: "海尔",
            statutoryMonths: 36,
            coreComponentMonths: 120,
            defaultExtendedMonths: 0,
            defaultProviderName: "海尔智家官方售后",
            defaultSupportContact: "400-699-9999",
            coverageSummary: "海尔/卡萨帝大家电整机 3 年包修，直驱电机/变频压缩机 10 年质保。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000105")!,
            code: "RULE-BRAND-BOSCH",
            category: .appliance,
            brandPattern: "博世",
            statutoryMonths: 36,
            coreComponentMonths: 120,
            defaultExtendedMonths: 0,
            defaultProviderName: "博世家电官方售后",
            defaultSupportContact: "400-885-5888",
            coverageSummary: "博世冰洗厨电整机质保 3 年，BLDC 无刷电机及变频压缩机保修 10 年。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000106")!,
            code: "RULE-BRAND-SIEMENS",
            category: .appliance,
            brandPattern: "西门子",
            statutoryMonths: 36,
            coreComponentMonths: 120,
            defaultExtendedMonths: 0,
            defaultProviderName: "西门子家电官方售后",
            defaultSupportContact: "400-889-9999",
            coverageSummary: "西门子厨卫/冰洗整机 3 年免费质保，核心电机与压缩机 10 年。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000107")!,
            code: "RULE-BRAND-RINNAI",
            category: .homeSystem,
            brandPattern: "林内",
            statutoryMonths: 36,
            coreComponentMonths: 60,
            defaultExtendedMonths: 0,
            defaultProviderName: "上海林内官方保修",
            defaultSupportContact: "400-699-0606",
            coverageSummary: "林内燃气热水器/采暖炉整机 3 年质保（含无氧铜水箱与比例阀）。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000108")!,
            code: "RULE-BRAND-ANGEL",
            category: .homeSystem,
            brandPattern: "安吉尔",
            statutoryMonths: 15,
            coreComponentMonths: 36,
            defaultExtendedMonths: 0,
            defaultProviderName: "安吉尔官方售后",
            defaultSupportContact: "400-700-3339",
            coverageSummary: "安吉尔净饮水设备水泵与电控 15 个月质保，复合/RO 滤芯属耗材不在保。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000109")!,
            code: "RULE-BRAND-PANASONIC",
            category: .homeSystem,
            brandPattern: "松下",
            statutoryMonths: 36,
            coreComponentMonths: 60,
            defaultExtendedMonths: 0,
            defaultProviderName: "松下环境系统官方售后",
            defaultSupportContact: "400-810-0781",
            coverageSummary: "松下新风系统/热交换器主机保修 3 年，风道施工接口按安装合同另计。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000110")!,
            code: "RULE-BRAND-BREVILLE",
            category: .appliance,
            brandPattern: "铂富",
            statutoryMonths: 12,
            coreComponentMonths: 24,
            defaultExtendedMonths: 0,
            defaultProviderName: "铂富授权经销商质保",
            defaultSupportContact: "400-920-1778",
            coverageSummary: "铂富意式咖啡机加热块与高压水泵质保 1 年，水垢堵塞与密封圈损耗除外。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000111")!,
            code: "RULE-BRAND-APPLE",
            category: .electronics,
            brandPattern: "Apple",
            statutoryMonths: 12,
            coreComponentMonths: 24,
            defaultExtendedMonths: 0,
            defaultProviderName: "Apple 官方有限保修",
            defaultSupportContact: "400-666-8800",
            coverageSummary: "Apple 硬件整机保修 1 年（中国大陆台式/便携设备主要部件 2 年，AppleCare+ 可延至 3 年）。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000112")!,
            code: "RULE-BRAND-DYSON",
            category: .appliance,
            brandPattern: "戴森",
            statutoryMonths: 24,
            coreComponentMonths: 24,
            defaultExtendedMonths: 0,
            defaultProviderName: "戴森官方客服中心",
            defaultSupportContact: "400-920-2808",
            coverageSummary: "戴森吸尘器/净化风扇官方 2 年整机质保（电池耗材及滤网除外）。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000113")!,
            code: "RULE-BRAND-XIAOMI",
            category: .electronics,
            brandPattern: "小米",
            statutoryMonths: 12,
            coreComponentMonths: 24,
            defaultExtendedMonths: 0,
            defaultProviderName: "小米官方售后服务",
            defaultSupportContact: "400-100-5678",
            coverageSummary: "小米/米家智能设备整机质保 1 年，支持官方商城订单自动关联电子保卡。"
        ),
        WarrantyRule(
            id: UUID(uuidString: "60000000-0000-4000-8000-000000000114")!,
            code: "RULE-BRAND-SONY",
            category: .electronics,
            brandPattern: "索尼",
            statutoryMonths: 12,
            coreComponentMonths: 36,
            defaultExtendedMonths: 0,
            defaultProviderName: "索尼中国官方维修站",
            defaultSupportContact: "400-810-9000",
            coverageSummary: "索尼数码及电视整机 1 年质保（电视液晶屏幕主要部件 3 年质保）。"
        )
    ]

    /// 兜底通用规则（确保任意输入总能稳定匹配）。
    public static let fallbackRule = rules.first { $0.category == .other && $0.brandPattern.isEmpty }!
}

/// 【职责说明】：基于 `UserDefaults` 的保修规则目录实现，在内置法定/品牌规则上叠加用户自定义覆盖并线程安全读写。
/// 【设计模式】：适配器 / 仓储模式 (Repository & Adapter)。
/// 【设计原则】：遵循单一职责原则(SRP)、里氏替换原则(LSP)与开闭原则(OCP)。
public final class UserDefaultsWarrantyRuleCatalog: IWarrantyRuleCatalog, @unchecked Sendable {
    private let userDefaults: UserDefaults
    private let storageKey: String
    private let lock = NSLock()
    private var cachedCustomRules: [WarrantyRule]

    /// 【业务意图】：构造可持久化自定义保修覆盖规则的规则目录。
    /// 【边界条件】：测试环境可注入独立 `UserDefaults(suiteName:)` 实现零污染隔离。
    /// 【副作用说明】：从 `UserDefaults` 反序列化已有自定义规则。
    public init(
        userDefaults: UserDefaults = .standard,
        storageKey: String = "hearth.warranty.customRules.v1"
    ) {
        self.userDefaults = userDefaults
        self.storageKey = storageKey
        self.cachedCustomRules = Self.loadCustomRules(from: userDefaults, key: storageKey)
    }

    public func allRules() -> [WarrantyRule] {
        lock.lock()
        let custom = cachedCustomRules
        lock.unlock()
        return custom + BuiltInWarrantyRuleCatalog.rules
    }

    public func customRules() -> [WarrantyRule] {
        lock.lock()
        let custom = cachedCustomRules
        lock.unlock()
        return custom
    }

    public func resolveRule(forCategory category: AssetCategory, brand: String) -> WarrantyRule {
        let trimmedBrand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        lock.lock()
        let custom = cachedCustomRules
        lock.unlock()

        // 1. 用户自定义品牌规则
        if !trimmedBrand.isEmpty,
           let customBrand = custom.first(where: { rule in
               rule.category == category &&
                   !rule.brandPattern.isEmpty &&
                   trimmedBrand.localizedCaseInsensitiveContains(rule.brandPattern)
           }) {
            return customBrand
        }
        // 2. 用户自定义品类规则
        if let customCategory = custom.first(where: { $0.category == category && $0.brandPattern.isEmpty }) {
            return customCategory
        }
        // 3. 内置品牌规则
        if !trimmedBrand.isEmpty,
           let builtInBrand = BuiltInWarrantyRuleCatalog.rules.first(where: { rule in
               rule.category == category &&
                   !rule.brandPattern.isEmpty &&
                   trimmedBrand.localizedCaseInsensitiveContains(rule.brandPattern)
           }) {
            return builtInBrand
        }
        // 4. 若品类精确不匹配但品牌全局匹配（如“大金”挂在家电品类下），回退全局品牌规则
        if !trimmedBrand.isEmpty,
           let anyCategoryBrand = (custom + BuiltInWarrantyRuleCatalog.rules).first(where: { rule in
               !rule.brandPattern.isEmpty &&
                   trimmedBrand.localizedCaseInsensitiveContains(rule.brandPattern)
           }) {
            return anyCategoryBrand
        }
        // 5. 内置品类法定基线
        if let builtInCategory = BuiltInWarrantyRuleCatalog.rules.first(where: { $0.category == category && $0.brandPattern.isEmpty }) {
            return builtInCategory
        }
        return BuiltInWarrantyRuleCatalog.fallbackRule
    }

    public func saveCustomRule(_ rule: WarrantyRule) throws {
        let normalizedBrand = rule.brandPattern.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedCode = rule.code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedCode.isEmpty else {
            throw HearthError.invalidInput(field: "规则编码", reason: "自定义保修规则编码不能为空")
        }
        guard rule.statutoryMonths >= 0,
              rule.defaultExtendedMonths >= 0,
              rule.totalRecommendedMonths <= 600 else {
            throw HearthError.invalidInput(field: "保修月数", reason: "规则保修总月数需在 0 至 600 个月之间")
        }

        var normalized = rule
        normalized.code = trimmedCode
        normalized.brandPattern = normalizedBrand
        normalized.defaultProviderName = rule.defaultProviderName.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.defaultSupportContact = rule.defaultSupportContact.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.coverageSummary = rule.coverageSummary.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.isBuiltIn = false

        lock.lock()
        if let idx = cachedCustomRules.firstIndex(where: { $0.id == normalized.id }) {
            cachedCustomRules[idx] = normalized
        } else if let sameSlotIdx = cachedCustomRules.firstIndex(where: {
            $0.category == normalized.category &&
                $0.brandPattern.caseInsensitiveCompare(normalized.brandPattern) == .orderedSame
        }) {
            cachedCustomRules[sameSlotIdx] = normalized
        } else {
            cachedCustomRules.insert(normalized, at: 0)
        }
        let snapshot = cachedCustomRules
        lock.unlock()

        try persist(snapshot)
    }

    public func deleteCustomRule(id: UUID) throws {
        lock.lock()
        cachedCustomRules.removeAll { $0.id == id }
        let snapshot = cachedCustomRules
        lock.unlock()
        try persist(snapshot)
    }

    public func resetCustomOverrides() throws {
        lock.lock()
        cachedCustomRules.removeAll()
        lock.unlock()
        userDefaults.removeObject(forKey: storageKey)
    }

    private func persist(_ rules: [WarrantyRule]) throws {
        do {
            let encoder = JSONEncoder()
            let data = try encoder.encode(rules)
            userDefaults.set(data, forKey: storageKey)
        } catch {
            throw HearthError.persistenceFailure(reason: "保存自定义保修规则失败：\(error.localizedDescription)")
        }
    }

    private static func loadCustomRules(from userDefaults: UserDefaults, key: String) -> [WarrantyRule] {
        guard let data = userDefaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode([WarrantyRule].self, from: data) else {
            return []
        }
        return decoded
    }
}

/// 【职责说明】：保修规则引擎，结合资产的品类、品牌、购入/凭证日期与自定义覆盖配置自动推算保修期与截止日。
/// 【设计模式】：策略引擎 / 门面 (Strategy Engine & Facade)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct WarrantyRuleEngine: Sendable {
    /// 保修规则目录抽象接口。
    public let catalog: any IWarrantyRuleCatalog
    private let calendar: Calendar

    /// 【业务意图】：注入规则目录与公历实例构造保修规则引擎。
    /// 【边界条件】：默认使用标准公历。
    /// 【副作用说明】：无立即副作用。
    public init(
        catalog: any IWarrantyRuleCatalog = UserDefaultsWarrantyRuleCatalog(),
        calendar: Calendar = Calendar(identifier: .gregorian)
    ) {
        self.catalog = catalog
        self.calendar = calendar
    }

    /// 【业务意图】：针对指定资产或凭证基准日自动解析最佳保修规则并推算原厂与延保截止日期。
    /// 【边界条件】：
    /// - 凭证日期 `receiptDate` 非空时优先作为起保基准日，其次取 `asset.purchaseDate`，再其次取 `fallbackDate`；
    /// - 当存在手工覆盖月数 `customDurationMonths` 时优先使用手工月数并标记 `isCustomOverride = true`。
    /// 【副作用说明】：纯只读计算。
    public func resolve(
        for asset: AssetEntity?,
        receiptDate: Date? = nil,
        customDurationMonths: Int? = nil,
        customExtendedMonths: Int? = nil,
        fallbackDate: Date = Date()
    ) -> WarrantyRuleResolution {
        let category = asset?.category ?? .other
        let brand = asset?.brand ?? ""
        let rule = catalog.resolveRule(forCategory: category, brand: brand)

        let effectiveStart = receiptDate ?? asset?.purchaseDate ?? fallbackDate
        let assetSpecifiedMonths = asset?.warrantyDurationMonths
        let statutoryMonths = max(0, customDurationMonths ?? assetSpecifiedMonths ?? rule.statutoryMonths)
        let extendedMonths = max(0, customExtendedMonths ?? rule.defaultExtendedMonths)

        let statutoryExpiration = WarrantyExpirationCalculator.calculateExpirationDate(
            from: effectiveStart,
            totalMonths: statutoryMonths,
            calendar: calendar
        )
        let finalExpiration = WarrantyExpirationCalculator.calculateExpirationDate(
            from: effectiveStart,
            totalMonths: statutoryMonths + extendedMonths,
            calendar: calendar
        )

        let isCustomOverride = !rule.isBuiltIn ||
            (customDurationMonths != nil && customDurationMonths != rule.statutoryMonths)

        return WarrantyRuleResolution(
            matchedRule: rule,
            effectiveStartDate: effectiveStart,
            statutoryExpirationDate: statutoryExpiration,
            finalExpirationDate: finalExpiration,
            statutoryMonths: statutoryMonths,
            extendedMonths: extendedMonths,
            isBrandMatched: !rule.brandPattern.isEmpty,
            isCustomOverride: isCustomOverride
        )
    }
}
