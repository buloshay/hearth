import Foundation

/// 【职责说明】：保修保障类型枚举，区分原厂整机保修、核心部件延保及商业延保服务。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum WarrantyCoverageType: String, CaseIterable, Codable, Sendable {
    /// 原厂标准整机质保。
    case manufacturerStandard
    /// 核心部件专项质保（如压缩机/电机十年保）。
    case coreComponent
    /// 第三方/延保服务计划。
    case extendedPlan
    /// 家庭财产险或附加险保障。
    case homeInsurance
}

/// 【职责说明】：售后报修记录流转状态枚举，追踪报修工单从提交、维修到结案的生命周期。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum WarrantyClaimStatus: String, CaseIterable, Codable, Sendable, Identifiable {
    /// 已登记提交报修单，待售后受理。
    case submitted
    /// 售后检测、返厂或上门维修处理中。
    case inProgress
    /// 故障已修复或完成换新结案。
    case resolved
    /// 经检测不在保障范围内或被拒赔。
    case rejected

    /// 唯一标识。
    public var id: String { rawValue }

    /// 【业务意图】：返回面向中文界面的状态名称。
    /// 【边界条件】：覆盖全部状态分支。
    /// 【副作用说明】：无副作用。
    public var displayName: String {
        switch self {
        case .submitted: return "已提交"
        case .inProgress: return "维修中"
        case .resolved: return "已解决"
        case .rejected: return "不予理赔"
        }
    }

    /// 【业务意图】：返回蓝图技术角标短码。
    /// 【边界条件】：全大写 ASCII 短码。
    /// 【副作用说明】：无副作用。
    public var shortCode: String {
        switch self {
        case .submitted: return "OPEN"
        case .inProgress: return "WIP"
        case .resolved: return "FIXED"
        case .rejected: return "DENY"
        }
    }
}

/// 【职责说明】：单次售后报修与维修日志值实体，留痕报修日期、故障现象、维修商、更换零件、处理结果、照片与自付费用。
/// 【设计模式】：领域值实体 (Domain Entity)。
/// 【设计原则】：遵循单一职责原则(SRP)与值不可变性。
public struct WarrantyClaimRecordEntity: Identifiable, Hashable, Codable, Sendable {
    /// 报修记录唯一标识。
    public let id: UUID
    /// 所属保修记录标识。
    public let warrantyID: UUID
    /// 报修发生日期。
    public var reportedAt: Date
    /// 故障现象或问题描述。
    public var issueDescription: String
    /// 售后处理结果与维修方案说明。
    public var resolution: String
    /// 本次报修自付或核销费用（可选，人民币分单位精确存储，计入物品持有成本）。
    public var cost: MonetaryAmount?
    /// 当前报修状态。
    public var status: WarrantyClaimStatus
    /// 售后工单号或服务单编号。
    public var serviceOrderNumber: String
    /// 维修商或服务站点名称（如“大金华东授权服务站”）。
    public var repairVendor: String
    /// 本次维修更换的零件清单。
    public var replacedParts: [String]
    /// 报修现场、损坏部件或维修回执单照片引用集合。
    public var photos: [AssetPhotoReference]
    /// 创建时间戳。
    public let createdAt: Date
    /// 最近修改时间戳。
    public var updatedAt: Date

    private enum CodingKeys: String, CodingKey {
        case id
        case warrantyID
        case reportedAt
        case issueDescription
        case resolution
        case cost
        case status
        case serviceOrderNumber
        case repairVendor
        case replacedParts
        case photos
        case createdAt
        case updatedAt
    }

    /// 【业务意图】：构造一条售后报修与维修日志实体。
    /// 【边界条件】：新增扩展字段置于构造末尾带默认值以兼容既往调用；费用为空表示免费质保内维修。
    /// 【副作用说明】：纯内存构造，无副作用。
    public init(
        id: UUID,
        warrantyID: UUID,
        reportedAt: Date,
        issueDescription: String,
        resolution: String = "",
        cost: MonetaryAmount? = nil,
        status: WarrantyClaimStatus = .submitted,
        serviceOrderNumber: String = "",
        createdAt: Date,
        updatedAt: Date,
        repairVendor: String = "",
        replacedParts: [String] = [],
        photos: [AssetPhotoReference] = []
    ) {
        self.id = id
        self.warrantyID = warrantyID
        self.reportedAt = reportedAt
        self.issueDescription = issueDescription
        self.resolution = resolution
        self.cost = cost
        self.status = status
        self.serviceOrderNumber = serviceOrderNumber
        self.repairVendor = repairVendor
        self.replacedParts = replacedParts
        self.photos = photos.sorted { $0.sortOrder < $1.sortOrder }
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// 【业务意图】：安全反序列化历史报修 JSON，缺省新字段自动回退空值不报错。
    /// 【边界条件】：历史记录缺少 `repairVendor`/`replacedParts`/`photos` 时自动补默认空值。
    /// 【副作用说明】：纯反序列化构造。
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.warrantyID = try container.decode(UUID.self, forKey: .warrantyID)
        self.reportedAt = try container.decode(Date.self, forKey: .reportedAt)
        self.issueDescription = try container.decode(String.self, forKey: .issueDescription)
        self.resolution = try container.decodeIfPresent(String.self, forKey: .resolution) ?? ""
        self.cost = try container.decodeIfPresent(MonetaryAmount.self, forKey: .cost)
        self.status = try container.decodeIfPresent(WarrantyClaimStatus.self, forKey: .status) ?? .submitted
        self.serviceOrderNumber = try container.decodeIfPresent(String.self, forKey: .serviceOrderNumber) ?? ""
        self.repairVendor = try container.decodeIfPresent(String.self, forKey: .repairVendor) ?? ""
        self.replacedParts = try container.decodeIfPresent([String].self, forKey: .replacedParts) ?? []
        self.photos = (try container.decodeIfPresent([AssetPhotoReference].self, forKey: .photos) ?? [])
            .sorted { $0.sortOrder < $1.sortOrder }
        self.createdAt = try container.decode(Date.self, forKey: .createdAt)
        self.updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }
}

/// 【职责说明】：物品保修追踪领域实体，记录承保方、购入/凭证起保锚点、命中规则、延保叠加、凭证附件与多条售后报修时间轴。
/// 【设计模式】：领域实体 (Domain Entity)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct WarrantyRecordEntity: Identifiable, Hashable, Codable, Sendable {
    /// 保修记录唯一标识。
    public let id: UUID
    /// 关联的家庭资产标识。
    public let assetID: UUID
    /// 承保方/售后主体名称（例如“松下官方售后”）。
    public var providerName: String
    /// 保单号或电子保修卡编号。
    public var policyNumber: String
    /// 保修类型。
    public var coverageType: WarrantyCoverageType
    /// 保修基础起算日期（默认与关联资产购入日一致）。
    public var startDate: Date
    /// 基础保修时长（月数，例如 36 个月；0 表示无保修）。
    public var durationMonths: Int
    /// 售后客服电话或服务入口信息。
    public var supportContact: String
    /// 历史报修与理赔记录摘要备注。
    public var serviceClaimNotes: String
    /// 创建时间戳。
    public let createdAt: Date
    /// 最近修改时间戳。
    public var updatedAt: Date

    // MARK: - 扩展属性（置末带默认值，保持既往调用方兼容）

    /// 保障范围与免责条款说明（如“整机免费上门，耗材滤芯除外”）。
    public var coverageScopeAndTerms: String
    /// 购买渠道或卖家名称（如“京东自营”“品牌官方旗舰店”）。
    public var purchaseChannel: String
    /// 设备出厂序列号快照（可从资产台账自动带出并支持核对）。
    public var serialNumber: String
    /// 延保追加月数（在 `durationMonths` 基础上叠加生效）。
    public var extendedMonths: Int
    /// 临期预警提前天数窗口（默认 30 天，钳位 `0...180`）。
    public var reminderLeadDays: Int
    /// 是否启用本地临期/到期通知提醒。
    public var isReminderEnabled: Bool
    /// 每日本地提醒触发小时（0...23）。
    public var reminderHour: Int
    /// 每日本地提醒触发分钟（0...59）。
    public var reminderMinute: Int
    /// 最近一次状态机落库状态。
    public var coverageState: WarrantyCoverageState
    /// 关联的多条售后报修记录集合。
    public var claims: [WarrantyClaimRecordEntity]
    /// 发票或订单凭证日期（非空时优先作为保修期起算基准日）。
    public var receiptDate: Date?
    /// 自动匹配并应用的保修规则编码（如 `RULE-BRAND-DAIKIN`）。
    public var appliedRuleCode: String
    /// 是否由用户手工覆盖了规则推算的基础保修月数。
    public var isCustomDurationOverride: Bool
    /// 购买订单号（用于同订单多件商品批量建立保修并追溯凭证）。
    public var orderNumber: String
    /// 关联的家庭文档库文档 ID 集合（发票/电子保单原件预留挂钩）。
    public var linkedDocumentIDs: [UUID]
    /// 发票、订单截图或电子质保卡凭证照片集合。
    public var proofPhotos: [AssetPhotoReference]

    /// 【业务意图】：构建一条完整的物品保修追踪记录。
    /// 【边界条件】：`durationMonths` 与 `extendedMonths` 钳位非负；`reminderLeadDays` 钳位在 `0...180` 天。
    /// 【副作用说明】：纯内存构造，无副作用。
    public init(
        id: UUID,
        assetID: UUID,
        providerName: String,
        policyNumber: String = "",
        coverageType: WarrantyCoverageType = .manufacturerStandard,
        startDate: Date,
        durationMonths: Int,
        supportContact: String = "",
        serviceClaimNotes: String = "",
        createdAt: Date,
        updatedAt: Date,
        coverageScopeAndTerms: String = "",
        purchaseChannel: String = "",
        serialNumber: String = "",
        extendedMonths: Int = 0,
        reminderLeadDays: Int = 30,
        isReminderEnabled: Bool = true,
        reminderHour: Int = 10,
        reminderMinute: Int = 0,
        coverageState: WarrantyCoverageState = .active,
        claims: [WarrantyClaimRecordEntity] = [],
        receiptDate: Date? = nil,
        appliedRuleCode: String = "",
        isCustomDurationOverride: Bool = false,
        orderNumber: String = "",
        linkedDocumentIDs: [UUID] = [],
        proofPhotos: [AssetPhotoReference] = []
    ) {
        self.id = id
        self.assetID = assetID
        self.providerName = providerName
        self.policyNumber = policyNumber
        self.coverageType = coverageType
        self.startDate = startDate
        self.durationMonths = max(0, durationMonths)
        self.supportContact = supportContact
        self.serviceClaimNotes = serviceClaimNotes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.coverageScopeAndTerms = coverageScopeAndTerms
        self.purchaseChannel = purchaseChannel
        self.serialNumber = serialNumber
        self.extendedMonths = max(0, extendedMonths)
        self.reminderLeadDays = min(max(0, reminderLeadDays), 180)
        self.isReminderEnabled = isReminderEnabled
        self.reminderHour = min(max(0, reminderHour), 23)
        self.reminderMinute = min(max(0, reminderMinute), 59)
        self.coverageState = coverageState
        self.claims = claims
        self.receiptDate = receiptDate
        self.appliedRuleCode = appliedRuleCode
        self.isCustomDurationOverride = isCustomDurationOverride
        self.orderNumber = orderNumber
        self.linkedDocumentIDs = linkedDocumentIDs
        self.proofPhotos = proofPhotos.sorted { $0.sortOrder < $1.sortOrder }
    }

    /// 【业务意图】：返回用于保修期推算的有效起保基准日（优先采用发票/凭证日期，否则回退 `startDate`）。
    /// 【边界条件】：无副作用。
    /// 【副作用说明】：纯计算属性。
    public var effectiveStartDate: Date {
        receiptDate ?? startDate
    }

    /// 【业务意图】：计算基础保修与延保叠加后的总保障月数。
    /// 【边界条件】：始终 >= 0。
    /// 【副作用说明】：无副作用。
    public var totalDurationMonths: Int {
        durationMonths + extendedMonths
    }

    /// 【业务意图】：判断当前是否存在尚未完结的售后报修工单。
    /// 【边界条件】：仅 `.submitted` 与 `.inProgress` 视为进行中。
    /// 【副作用说明】：无副作用。
    public var hasActiveClaim: Bool {
        claims.contains { $0.status == .submitted || $0.status == .inProgress }
    }

    /// 【业务意图】：按报修时间倒序排列售后记录（同日按创建时间倒序）。
    /// 【边界条件】：无副作用。
    /// 【副作用说明】：返回新排序数组。
    public var orderedClaims: [WarrantyClaimRecordEntity] {
        claims.sorted {
            if $0.reportedAt != $1.reportedAt {
                return $0.reportedAt > $1.reportedAt
            }
            return $0.createdAt > $1.createdAt
        }
    }

    /// 【业务意图】：按排序权重返回保修凭证照片集合。
    /// 【边界条件】：无副作用。
    /// 【副作用说明】：返回排序数组。
    public var orderedProofPhotos: [AssetPhotoReference] {
        proofPhotos.sorted {
            if $0.sortOrder != $1.sortOrder {
                return $0.sortOrder < $1.sortOrder
            }
            return $0.createdAt < $1.createdAt
        }
    }

    /// 【业务意图】：汇总本保修单下所有报修记录的自付费用总和（人民币分单位整数精度，计入资产持有成本）。
    /// 【边界条件】：无费用记录时返回 0 元。
    /// 【副作用说明】：纯计算属性，无副作用。
    public var totalClaimCost: MonetaryAmount {
        let minor = claims.reduce(into: Int64(0)) { $0 += ($1.cost?.minorUnits ?? 0) }
        return MonetaryAmount(minorUnits: minor)
    }
}
