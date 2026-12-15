import Foundation

/// 【职责说明】：完整家庭演示样本快照，包含房间、资产、维保任务、保修档案与文档索引的只读集合。
/// 【设计模式】：值对象聚合快照 (Aggregate Snapshot DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)与纯领域模型独立性。
public struct SampleHouseholdSnapshot: Sendable, Equatable {
    /// 样本房间清单。
    public let rooms: [RoomEntity]
    /// 样本资产台账清单。
    public let assets: [AssetEntity]
    /// 样本周期性维保任务清单。
    public let tasks: [MaintenanceTaskEntity]
    /// 样本保修追踪清单。
    public let warranties: [WarrantyRecordEntity]
    /// 样本文档库索引清单。
    public let documents: [DocumentRecordEntity]

    /// 【业务意图】：构造家庭演示快照集合。
    /// 【边界条件】：各集合允许为空，用于空态展示对比。
    /// 【副作用说明】：无副作用。
    public init(
        rooms: [RoomEntity],
        assets: [AssetEntity],
        tasks: [MaintenanceTaskEntity],
        warranties: [WarrantyRecordEntity],
        documents: [DocumentRecordEntity]
    ) {
        self.rooms = rooms
        self.assets = assets
        self.tasks = tasks
        self.warranties = warranties
        self.documents = documents
    }

    /// 判断当前快照是否完全为空（五个业务域均无记录）。
    public var isEmpty: Bool {
        rooms.isEmpty && assets.isEmpty && tasks.isEmpty && warranties.isEmpty && documents.isEmpty
    }
}

/// 【职责说明】：内置标准中国家庭演示数据目录，采用确定性固定 UUID 保证重复装载幂等与精准清理不误删用户未来自建记录。
/// 【设计模式】：原型目录工厂 (Catalog Prototype Factory)。
/// 【设计原则】：遵循单一职责原则(SRP)与纯 Swift 领域隔离（零 UI/SwiftData 依赖）。
public enum SampleHouseholdCatalog {
    /// 样本房间固定标识清单。
    public enum RoomID {
        public static let livingRoom = UUID(uuidString: "10000000-0000-4000-8000-000000000001")!
        public static let kitchen = UUID(uuidString: "10000000-0000-4000-8000-000000000002")!
        public static let masterBedroom = UUID(uuidString: "10000000-0000-4000-8000-000000000003")!
        public static let masterBathroom = UUID(uuidString: "10000000-0000-4000-8000-000000000004")!
        public static let utilityBalcony = UUID(uuidString: "10000000-0000-4000-8000-000000000005")!

        public static let all: [UUID] = [livingRoom, kitchen, masterBedroom, masterBathroom, utilityBalcony]
    }

    /// 样本资产固定标识清单。
    public enum AssetID {
        public static let ductAC = UUID(uuidString: "20000000-0000-4000-8000-000000000001")!
        public static let freshAirSystem = UUID(uuidString: "20000000-0000-4000-8000-000000000002")!
        public static let roWaterPurifier = UUID(uuidString: "20000000-0000-4000-8000-000000000003")!
        public static let gasWaterHeater = UUID(uuidString: "20000000-0000-4000-8000-000000000004")!
        public static let inverterFridge = UUID(uuidString: "20000000-0000-4000-8000-000000000005")!
        public static let espressoMachine = UUID(uuidString: "20000000-0000-4000-8000-000000000006")!
        public static let thermostaticShower = UUID(uuidString: "20000000-0000-4000-8000-000000000007")!
        public static let heatPumpWasherDryer = UUID(uuidString: "20000000-0000-4000-8000-000000000008")!

        public static let all: [UUID] = [
            ductAC, freshAirSystem, roWaterPurifier, gasWaterHeater,
            inverterFridge, espressoMachine, thermostaticShower, heatPumpWasherDryer
        ]
    }

    /// 样本维保任务固定标识清单。
    public enum TaskID {
        public static let replacePPFilter = UUID(uuidString: "30000000-0000-4000-8000-000000000001")!
        public static let cleanFreshAirHEPA = UUID(uuidString: "30000000-0000-4000-8000-000000000002")!
        public static let flushWasherLint = UUID(uuidString: "30000000-0000-4000-8000-000000000003")!
        public static let descaleCoffeeBoiler = UUID(uuidString: "30000000-0000-4000-8000-000000000004")!
        public static let inspectWaterHeaterFlue = UUID(uuidString: "30000000-0000-4000-8000-000000000005")!
        public static let cleanACCoils = UUID(uuidString: "30000000-0000-4000-8000-000000000006")!

        public static let all: [UUID] = [
            replacePPFilter, cleanFreshAirHEPA, flushWasherLint,
            descaleCoffeeBoiler, inspectWaterHeaterFlue, cleanACCoils
        ]
    }

    /// 样本维保历史打卡日志固定标识清单（用于展示丰富维保时间轴且不改变既有任务计数）。
    public enum MaintenanceLogID {
        public static let ppFilterPrevious = UUID(uuidString: "31000000-0000-4000-8000-000000000001")!
        public static let freshAirPrevious = UUID(uuidString: "31000000-0000-4000-8000-000000000002")!
        public static let coffeeDescalePrevious = UUID(uuidString: "31000000-0000-4000-8000-000000000003")!
        public static let washerLintPrevious = UUID(uuidString: "31000000-0000-4000-8000-000000000004")!
        public static let waterHeaterPrevious = UUID(uuidString: "31000000-0000-4000-8000-000000000005")!

        public static let all: [UUID] = [
            ppFilterPrevious, freshAirPrevious, coffeeDescalePrevious,
            washerLintPrevious, waterHeaterPrevious
        ]
    }

    /// 样本保修单固定标识清单。
    public enum WarrantyID {
        public static let acCompressor = UUID(uuidString: "40000000-0000-4000-8000-000000000001")!
        public static let purifierMain = UUID(uuidString: "40000000-0000-4000-8000-000000000002")!
        public static let waterHeaterMain = UUID(uuidString: "40000000-0000-4000-8000-000000000003")!
        public static let fridgeInverter = UUID(uuidString: "40000000-0000-4000-8000-000000000004")!
        public static let espressoPump = UUID(uuidString: "40000000-0000-4000-8000-000000000005")!

        public static let all: [UUID] = [
            acCompressor, purifierMain, waterHeaterMain, fridgeInverter, espressoPump
        ]
    }

    /// 样本文档记录固定标识清单。
    public enum DocumentID {
        public static let acReceiptInvoice = UUID(uuidString: "50000000-0000-4000-8000-000000000001")!
        public static let freshAirDuctBlueprint = UUID(uuidString: "50000000-0000-4000-8000-000000000002")!
        public static let purifierWarrantyCard = UUID(uuidString: "50000000-0000-4000-8000-000000000003")!
        public static let kitchenInspectionPhoto = UUID(uuidString: "50000000-0000-4000-8000-000000000004")!

        public static let all: [UUID] = [
            acReceiptInvoice, freshAirDuctBlueprint, purifierWarrantyCard, kitchenInspectionPhoto
        ]
    }

    /// 【业务意图】：依据参考时间点 `referenceDate` 构建一套完整的中国现代家居演示数据集。
    /// 【边界条件】：所有相对日期基于 `referenceDate` 推算，确保初次启动时“临期/逾期/在保”状态均真实鲜活。
    /// 【副作用说明】：纯内存计算构造，无数据库写入。
    public static func makeSnapshot(referenceDate: Date, calendar: Calendar = .current) -> SampleHouseholdSnapshot {
        let day: (Int) -> Date = { offset in
            calendar.date(byAdding: .day, value: offset, to: referenceDate) ?? referenceDate
        }
        let month: (Int) -> Date = { offset in
            calendar.date(byAdding: .month, value: offset, to: referenceDate) ?? referenceDate
        }

        let rooms: [RoomEntity] = [
            RoomEntity(
                id: RoomID.livingRoom,
                name: "客厅起居区",
                floorLabel: "1F-N",
                areaSquareMeters: 34.0,
                category: .livingRoom,
                sortOrder: 1,
                notes: "强弱电箱位于玄关右侧装饰画后，吊顶留有新风检修口。",
                createdAt: month(-18),
                updatedAt: referenceDate,
                accentTone: .copper
            ),
            RoomEntity(
                id: RoomID.kitchen,
                name: "厨房设备区",
                floorLabel: "1F-E",
                areaSquareMeters: 11.5,
                category: .kitchen,
                sortOrder: 2,
                notes: "燃气总阀与前置净水角阀均位于水槽下柜左侧。",
                createdAt: month(-18),
                updatedAt: referenceDate,
                accentTone: .brass
            ),
            RoomEntity(
                id: RoomID.masterBedroom,
                name: "主卧静养区",
                floorLabel: "1F-S",
                areaSquareMeters: 21.0,
                category: .bedroom,
                sortOrder: 3,
                notes: "飘窗下预留电动窗帘电源与地暖温控感温探头。",
                createdAt: month(-18),
                updatedAt: referenceDate,
                accentTone: .patina
            ),
            RoomEntity(
                id: RoomID.masterBathroom,
                name: "主卫水暖区",
                floorLabel: "1F-W",
                areaSquareMeters: 6.8,
                category: .bathroom,
                sortOrder: 4,
                notes: "零冷水回水阀接在洗手台下方角阀处。",
                createdAt: month(-18),
                updatedAt: referenceDate,
                accentTone: .blueprint
            ),
            RoomEntity(
                id: RoomID.utilityBalcony,
                name: "阳台设备间",
                floorLabel: "1F-BAL",
                areaSquareMeters: 7.2,
                category: .utility,
                sortOrder: 5,
                notes: "集中安置新风主机、洗烘塔及折叠工具墙。",
                createdAt: month(-18),
                updatedAt: referenceDate,
                accentTone: .slate
            )
        ]

        let assets: [AssetEntity] = [
            AssetEntity(
                id: AssetID.ductAC,
                roomID: RoomID.livingRoom,
                name: "客厅中央风管空调",
                brand: "大金 DAIKIN",
                modelNumber: "FDBQ71LAV1",
                serialNumber: "DK-2024-881203",
                category: .homeSystem,
                lifecycleState: .inService,
                purchaseDate: month(-18),
                purchasePrice: .major(14_800),
                expectedLifespanMonths: 120,
                depreciationMethod: .straightLine,
                notes: "回风口滤网每季度吸尘清理一次。",
                createdAt: month(-18),
                updatedAt: referenceDate,
                subcategory: "中央风管机",
                purchaseChannel: "大金华东授权旗舰店",
                orderNumber: "ORD-DK-20240618",
                storageLocation: "客厅西北侧吊顶风口内",
                salvageRate: 0.08,
                tags: ["大宗基建", "核心暖通"],
                warrantyDurationMonths: 72,
                primaryWarrantyID: WarrantyID.acCompressor,
                warrantyProviderHint: "大金空调华东服务中心 · 400-820-1081"
            ),
            AssetEntity(
                id: AssetID.freshAirSystem,
                roomID: RoomID.utilityBalcony,
                name: "全热交换新风主机",
                brand: "松下 Panasonic",
                modelNumber: "FY-25ZDP1C",
                serialNumber: "PN-FA-331094",
                category: .homeSystem,
                lifecycleState: .inService,
                purchaseDate: month(-17),
                purchasePrice: .major(6_900),
                expectedLifespanMonths: 96,
                depreciationMethod: .straightLine,
                notes: "初效过滤棉水洗晾干，高效 HEPA 半年更换。",
                createdAt: month(-17),
                updatedAt: referenceDate,
                subcategory: "全热交换新风",
                purchaseChannel: "京东自营暖通专卖",
                orderNumber: "JD-2024071209",
                storageLocation: "阳台设备间顶部检修平台",
                salvageRate: 0.06,
                tags: ["耗材滤芯", "大宗基建"],
                warrantyDurationMonths: 36,
                warrantyProviderHint: "松下环境系统官方售后 · 400-881-1315"
            ),
            AssetEntity(
                id: AssetID.roWaterPurifier,
                roomID: RoomID.kitchen,
                name: "厨下反渗透净水器 1000G",
                brand: "安吉尔 Angel",
                modelNumber: "J3480-ROB60",
                serialNumber: "AG-RO-774510",
                category: .homeSystem,
                lifecycleState: .underMaintenance,
                purchaseDate: month(-14),
                purchasePrice: .major(3_299),
                expectedLifespanMonths: 72,
                depreciationMethod: .straightLine,
                notes: "PPC 复合滤芯到期，待更换后冲洗 5 分钟。",
                createdAt: month(-14),
                updatedAt: referenceDate,
                subcategory: "反渗透净水器",
                purchaseChannel: "天猫安吉尔官方旗舰店",
                orderNumber: "TM-992014451",
                storageLocation: "厨房水槽下柜左侧",
                salvageRate: 0.05,
                tags: ["涉水设备", "耗材滤芯"],
                warrantyDurationMonths: 12,
                primaryWarrantyID: WarrantyID.purifierMain,
                warrantyProviderHint: "安吉尔官方售后 · 400-700-8888"
            ),
            AssetEntity(
                id: AssetID.gasWaterHeater,
                roomID: RoomID.kitchen,
                name: "16L 零冷水燃气热水器",
                brand: "林内 Rinnai",
                modelNumber: "RUS-16QC05",
                serialNumber: "RN-16Q-904128",
                category: .appliance,
                lifecycleState: .inService,
                purchaseDate: month(-22),
                purchasePrice: .major(4_680),
                expectedLifespanMonths: 96,
                depreciationMethod: .straightLine,
                notes: "每年冬季检查烟道防冻与进水滤网。",
                createdAt: month(-22),
                updatedAt: referenceDate,
                subcategory: "零冷水燃气热水器",
                purchaseChannel: "线下红星美凯龙林内馆",
                orderNumber: "RN-SH-20240219",
                storageLocation: "厨房北窗旁燃气立管侧",
                salvageRate: 0.06,
                tags: ["燃气涉水", "核心家电"],
                warrantyDurationMonths: 36,
                primaryWarrantyID: WarrantyID.waterHeaterMain,
                warrantyProviderHint: "上海林内官方保修 · 400-699-0606"
            ),
            AssetEntity(
                id: AssetID.inverterFridge,
                roomID: RoomID.kitchen,
                name: "嵌入式十字四门冰箱",
                brand: "博世 BOSCH",
                modelNumber: "KFN96APEAC",
                serialNumber: "BS-FR-559102",
                category: .appliance,
                lifecycleState: .inService,
                purchaseDate: month(-11),
                purchasePrice: .major(8_590),
                expectedLifespanMonths: 108,
                depreciationMethod: .straightLine,
                notes: "底部散热格栅半年除尘，门封条定期擦拭。",
                createdAt: month(-11),
                updatedAt: referenceDate,
                subcategory: "嵌入式对开门冰箱",
                purchaseChannel: "苏宁易购博世专柜",
                orderNumber: "SN-BOSCH-8812",
                storageLocation: "厨房西侧嵌入式高柜",
                salvageRate: 0.08,
                tags: ["核心家电", "长期通电"],
                warrantyDurationMonths: 48,
                primaryWarrantyID: WarrantyID.fridgeInverter,
                warrantyProviderHint: "博世家电延保服务 · 400-885-5888"
            ),
            AssetEntity(
                id: AssetID.espressoMachine,
                roomID: RoomID.kitchen,
                name: "双加热块半自动咖啡机",
                brand: "铂富 Breville",
                modelNumber: "BES878BSS",
                serialNumber: "BR-878-219044",
                category: .appliance,
                lifecycleState: .inService,
                purchaseDate: month(-15),
                purchasePrice: .major(4_490),
                expectedLifespanMonths: 60,
                depreciationMethod: .decliningBalance,
                notes: "仅限注入过滤软水，每 60 天执行一次除垢。",
                createdAt: month(-15),
                updatedAt: referenceDate,
                subcategory: "意式半自动咖啡机",
                purchaseChannel: "京东国际官方旗舰店",
                orderNumber: "JDI-20240905",
                storageLocation: "餐边柜右侧咖啡角台面",
                salvageRate: 0.08,
                tags: ["定期除垢", "高频小家电"],
                warrantyDurationMonths: 12,
                primaryWarrantyID: WarrantyID.espressoPump,
                warrantyProviderHint: "铂富授权经销商质保 · 400-920-1778"
            ),
            AssetEntity(
                id: AssetID.thermostaticShower,
                roomID: RoomID.masterBathroom,
                name: "暗装恒温花洒与增压阀组",
                brand: "汉斯格雅 Hansgrohe",
                modelNumber: "HG-27285000",
                serialNumber: "HG-SH-104432",
                category: .homeSystem,
                lifecycleState: .inService,
                purchaseDate: month(-20),
                purchasePrice: .major(2_980),
                expectedLifespanMonths: 120,
                depreciationMethod: .none,
                notes: "硅胶出水孔每月揉搓去水垢。",
                createdAt: month(-20),
                updatedAt: referenceDate,
                subcategory: "恒温卫浴五金",
                purchaseChannel: "线下卫浴建材馆",
                orderNumber: "HG-20240402",
                storageLocation: "主卫湿区东墙预埋盒",
                salvageRate: 0.15,
                tags: ["涉水设备", "五金卫浴"],
                warrantyDurationMonths: 60,
                warrantyProviderHint: "汉斯格雅中国售后 · 400-820-6660"
            ),
            AssetEntity(
                id: AssetID.heatPumpWasherDryer,
                roomID: RoomID.utilityBalcony,
                name: "热泵洗烘一体护理机",
                brand: "西门子 SIEMENS",
                modelNumber: "WN54A1X00W",
                serialNumber: "SM-WD-663218",
                category: .appliance,
                lifecycleState: .inService,
                purchaseDate: month(-10),
                purchasePrice: .major(5_699),
                expectedLifespanMonths: 84,
                depreciationMethod: .doubleDeclining,
                notes: "每次烘干清理门框双层绒毛网，每 20 次冲洗冷凝器翅片。",
                createdAt: month(-10),
                updatedAt: referenceDate,
                subcategory: "热泵洗烘护理机",
                purchaseChannel: "京东家电自营",
                orderNumber: "JD-2025021455",
                storageLocation: "阳台设备间西侧洗烘柜",
                salvageRate: 0.06,
                tags: ["高频使用", "核心家电"],
                warrantyDurationMonths: 36,
                warrantyProviderHint: "西门子家电官方售后 · 400-889-9999"
            )
        ]

        let tasks: [MaintenanceTaskEntity] = [
            MaintenanceTaskEntity(
                id: TaskID.replacePPFilter,
                assetID: AssetID.roWaterPurifier,
                roomID: RoomID.kitchen,
                title: "更换一级 PPC 复合滤芯",
                templateCode: "TPL-RO-PPC",
                state: .overdue,
                recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 6),
                nextDueDate: day(-4),
                lastCompletedAt: month(-6),
                reminderLeadDays: 7,
                checklistSteps: ["关闭厨下三通进水阀", "打开龙头泄压后旋下旧滤芯", "安装新滤芯并排空冲洗 5 分钟", "测量出水 TDS 值确认低于 25"],
                createdAt: month(-12),
                updatedAt: referenceDate,
                category: .kitchenBath,
                estimatedDurationMinutes: 20,
                guidanceNote: "更换前务必关闭进水三通并打开鹅颈龙头泄压，否则带压拧芯易溅水或损坏密封圈。",
                requiredToolsAndConsumables: ["适配 PPC 复合滤芯", "TDS 检测笔", "干毛巾"],
                isReminderEnabled: true,
                reminderHour: 9,
                reminderMinute: 0,
                notes: "上次更换后纯水 TDS 稳定在 14 ppm。"
            ),
            MaintenanceTaskEntity(
                id: TaskID.cleanFreshAirHEPA,
                assetID: AssetID.freshAirSystem,
                roomID: RoomID.utilityBalcony,
                title: "更换新风 H13 高效滤网",
                templateCode: "TPL-FA-HEPA",
                state: .dueSoon,
                recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 6),
                nextDueDate: day(5),
                lastCompletedAt: month(-6),
                reminderLeadDays: 10,
                checklistSteps: ["长按面板电源关闭主机", "打开侧门检修扣清理初效灰尘", "对准密封条箭头推入新 HEPA 滤网", "长按复位键清零计时器"],
                createdAt: month(-12),
                updatedAt: referenceDate,
                category: .homeInfra,
                estimatedDurationMinutes: 30,
                guidanceNote: "推入高效滤网时确认周边密封海绵条贴合导轨，避免未过滤空气旁通泄漏。",
                requiredToolsAndConsumables: ["原厂 H13 高效滤网", "吸尘器", "人字梯"],
                isReminderEnabled: true,
                reminderHour: 10,
                reminderMinute: 0
            ),
            MaintenanceTaskEntity(
                id: TaskID.descaleCoffeeBoiler,
                assetID: AssetID.espressoMachine,
                roomID: RoomID.kitchen,
                title: "咖啡机热块与冲煮头除垢",
                templateCode: "TPL-COF-DESCALE",
                state: .dueSoon,
                recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 2),
                nextDueDate: day(2),
                lastCompletedAt: month(-2),
                reminderLeadDays: 5,
                checklistSteps: ["水箱加入除垢片溶解至 1L", "放入反冲洗盲碗并运行除垢循环", "换清水再冲洗 2 遍水箱管路"],
                createdAt: month(-10),
                updatedAt: referenceDate,
                category: .appliance,
                estimatedDurationMinutes: 35,
                guidanceNote: "务必使用食品级除垢片并充分冲洗管路至无酸味。",
                requiredToolsAndConsumables: ["食品级除垢片", "反冲洗盲碗", "软毛冲煮头刷"],
                isReminderEnabled: true,
                reminderHour: 9,
                reminderMinute: 30
            ),
            MaintenanceTaskEntity(
                id: TaskID.flushWasherLint,
                assetID: AssetID.heatPumpWasherDryer,
                roomID: RoomID.utilityBalcony,
                title: "清洗热泵蒸发器绒毛过滤网",
                templateCode: "TPL-WD-LINT",
                state: .scheduled,
                recurrenceRule: MaintenanceRecurrenceRule(unit: .weeks, interval: 4),
                nextDueDate: day(18),
                lastCompletedAt: day(-10),
                reminderLeadDays: 3,
                checklistSteps: ["打开左下角冷凝检修盖", "软毛刷清理铝翅片表面纤维", "清水冲洗滤棉并晾干装回"],
                createdAt: month(-8),
                updatedAt: referenceDate,
                category: .appliance,
                estimatedDurationMinutes: 20,
                guidanceNote: "顺着冷凝铝翅片方向轻刷，切勿横向按压导致散热片倒伏。",
                requiredToolsAndConsumables: ["软毛翅片刷", "备用过滤海绵"],
                isReminderEnabled: true,
                reminderHour: 20,
                reminderMinute: 0
            ),
            MaintenanceTaskEntity(
                id: TaskID.inspectWaterHeaterFlue,
                assetID: AssetID.gasWaterHeater,
                roomID: RoomID.kitchen,
                title: "燃气热水器烟道与进水过滤巡检",
                templateCode: "TPL-GAS-SAFE",
                state: .scheduled,
                recurrenceRule: MaintenanceRecurrenceRule(unit: .years, interval: 1),
                nextDueDate: day(45),
                lastCompletedAt: month(-10),
                reminderLeadDays: 14,
                checklistSteps: ["目视检查排烟管接口卡箍密闭性", "泡沫水测试燃气波纹管接口", "拆下冷水过滤网清除泥沙"],
                createdAt: month(-18),
                updatedAt: referenceDate,
                category: .kitchenBath,
                estimatedDurationMinutes: 25,
                guidanceNote: "若发现燃气接头冒泡或排烟管穿墙处密封失效，立即关闭燃气总阀并报修。",
                requiredToolsAndConsumables: ["洗洁精肥皂水", "尖嘴钳", "手电筒"],
                isReminderEnabled: true,
                reminderHour: 10,
                reminderMinute: 0
            ),
            MaintenanceTaskEntity(
                id: TaskID.cleanACCoils,
                assetID: AssetID.ductAC,
                roomID: RoomID.livingRoom,
                title: "风管机回风口滤网吸尘（季节性）",
                templateCode: "TPL-AC-COIL",
                state: .paused,
                recurrenceRule: MaintenanceRecurrenceRule(unit: .months, interval: 3),
                nextDueDate: day(60),
                lastCompletedAt: month(-3),
                reminderLeadDays: 7,
                checklistSteps: ["梯子固定稳妥后开启回风百叶", "抽出尼龙滤网吸尘并中性水洗", "晾干复位并测试风速噪声"],
                createdAt: month(-14),
                updatedAt: referenceDate,
                category: .appliance,
                estimatedDurationMinutes: 25,
                guidanceNote: "换季停用期间保持暂停状态，入夏/入冬前再恢复计划提醒。",
                requiredToolsAndConsumables: ["吸尘器", "中性洗涤剂", "超细纤维布"],
                isReminderEnabled: true,
                reminderHour: 10,
                reminderMinute: 0
            )
        ]

        let warranties: [WarrantyRecordEntity] = [
            WarrantyRecordEntity(
                id: WarrantyID.purifierMain,
                assetID: AssetID.roWaterPurifier,
                providerName: "安吉尔官方售后",
                policyNumber: "AG-WRT-202509",
                coverageType: .manufacturerStandard,
                startDate: day(-347),
                durationMonths: 12,
                supportContact: "400-700-8888",
                serviceClaimNotes: "已登记首年整机质保，即将到期可联系更换密封圈巡检。",
                createdAt: month(-11),
                updatedAt: referenceDate,
                coverageScopeAndTerms: "整机涉水件、水泵、电磁阀免费上门检测更换；PP棉/RO膜等耗材滤芯除外。",
                purchaseChannel: "天猫安吉尔官方旗舰店",
                serialNumber: "AG-RO-774510",
                extendedMonths: 0,
                reminderLeadDays: 30,
                isReminderEnabled: true,
                coverageState: .expiringSoon,
                claims: [],
                receiptDate: day(-347),
                appliedRuleCode: "RULE-BRAND-ANGEL",
                orderNumber: "TM-20251226-1001",
                linkedDocumentIDs: [DocumentID.purifierWarrantyCard]
            ),
            WarrantyRecordEntity(
                id: WarrantyID.acCompressor,
                assetID: AssetID.ductAC,
                providerName: "大金空调华东服务中心",
                policyNumber: "DK-EXT-881203",
                coverageType: .coreComponent,
                startDate: month(-18),
                durationMonths: 72,
                supportContact: "400-820-1081",
                serviceClaimNotes: "压缩机核心部件六年延保凭证已电子归档。",
                createdAt: month(-18),
                updatedAt: referenceDate,
                coverageScopeAndTerms: "含直流变频压缩机、室外机主控板 6 年质保；人工高空作业费按官方价目表执行。",
                purchaseChannel: "大金华东授权旗舰店",
                serialNumber: "DK-2024-881203",
                extendedMonths: 0,
                reminderLeadDays: 30,
                isReminderEnabled: true,
                coverageState: .active,
                claims: [
                    WarrantyClaimRecordEntity(
                        id: UUID(uuidString: "41000000-0000-4000-8000-000000000001")!,
                        warrantyID: WarrantyID.acCompressor,
                        reportedAt: month(-4),
                        issueDescription: "客厅线控器偶发 E6 通讯闪烁报警",
                        resolution: "售后工程师上门紧固信号屏蔽线接头并升级主板固件，恢复正常。",
                        cost: .major(0),
                        status: .resolved,
                        serviceOrderNumber: "DK-SRV-202608",
                        createdAt: month(-4),
                        updatedAt: month(-4),
                        repairVendor: "大金华东授权服务站",
                        replacedParts: ["信号屏蔽线接头"]
                    )
                ],
                receiptDate: month(-18),
                appliedRuleCode: "RULE-BRAND-DAIKIN",
                orderNumber: "DK-HT-20250618",
                linkedDocumentIDs: [DocumentID.acReceiptInvoice]
            ),
            WarrantyRecordEntity(
                id: WarrantyID.waterHeaterMain,
                assetID: AssetID.gasWaterHeater,
                providerName: "上海林内官方保修",
                policyNumber: "RN-PRO-904128",
                coverageType: .manufacturerStandard,
                startDate: month(-22),
                durationMonths: 36,
                supportContact: "400-699-0606",
                serviceClaimNotes: "含主板与热交换器三年整机保修。",
                createdAt: month(-22),
                updatedAt: referenceDate,
                coverageScopeAndTerms: "整机三年包修（含无氧铜水箱、点火针与比例阀）；非原厂烟道或水压超标不在保。",
                purchaseChannel: "线下红星美凯龙林内馆",
                serialNumber: "RN-16Q-904128",
                extendedMonths: 0,
                reminderLeadDays: 30,
                isReminderEnabled: true,
                coverageState: .active,
                claims: [
                    WarrantyClaimRecordEntity(
                        id: UUID(uuidString: "41000000-0000-4000-8000-000000000002")!,
                        warrantyID: WarrantyID.waterHeaterMain,
                        reportedAt: month(-7),
                        issueDescription: "零冷水循环泵冷启动时伴随轻微共振异响",
                        resolution: "保内免费更换循环泵减震胶垫及止回阀总成，噪音消除。",
                        cost: .major(0),
                        status: .resolved,
                        serviceOrderNumber: "RN-SRV-202605",
                        createdAt: month(-7),
                        updatedAt: month(-7),
                        repairVendor: "林内华东直属售后中心",
                        replacedParts: ["循环泵减震胶垫", "止回阀总成"]
                    )
                ],
                receiptDate: month(-22),
                appliedRuleCode: "RULE-BRAND-RINNAI",
                orderNumber: "RSM-20250214-01"
            ),
            WarrantyRecordEntity(
                id: WarrantyID.fridgeInverter,
                assetID: AssetID.inverterFridge,
                providerName: "博世家电延保服务",
                policyNumber: "BS-COM-559102",
                coverageType: .extendedPlan,
                startDate: month(-11),
                durationMonths: 36,
                supportContact: "400-885-5888",
                serviceClaimNotes: "含压缩机及变频控制板 4 年延保（原厂 3 年 + 延保 1 年）。",
                createdAt: month(-11),
                updatedAt: referenceDate,
                coverageScopeAndTerms: "原厂 3 年质保期满后无缝衔接 12 个月延保，覆盖门封条外所有机电部件及上门费。",
                purchaseChannel: "苏宁易购博世专柜",
                serialNumber: "BS-FR-559102",
                extendedMonths: 12,
                reminderLeadDays: 30,
                isReminderEnabled: true,
                coverageState: .extended,
                claims: [],
                receiptDate: month(-11),
                appliedRuleCode: "RULE-BRAND-BOSCH",
                orderNumber: "SN-20260108-99"
            ),
            WarrantyRecordEntity(
                id: WarrantyID.espressoPump,
                assetID: AssetID.espressoMachine,
                providerName: "铂富授权经销商质保",
                policyNumber: "BR-STD-219044",
                coverageType: .manufacturerStandard,
                startDate: month(-15),
                durationMonths: 12,
                supportContact: "400-920-1778",
                serviceClaimNotes: "1 年整机保修已到期，现转入常规自主除垢保养阶段。",
                createdAt: month(-15),
                updatedAt: referenceDate,
                coverageScopeAndTerms: "加热块与高压水泵一年质保，因水垢堵塞导致的故障需自费清垢。",
                purchaseChannel: "京东国际官方旗舰店",
                serialNumber: "BR-878-219044",
                extendedMonths: 0,
                reminderLeadDays: 30,
                isReminderEnabled: true,
                coverageState: .expired,
                claims: [
                    WarrantyClaimRecordEntity(
                        id: UUID(uuidString: "41000000-0000-4000-8000-000000000003")!,
                        warrantyID: WarrantyID.espressoPump,
                        reportedAt: month(-5),
                        issueDescription: "蒸汽棒旋钮微漏冷凝水珠",
                        resolution: "寄修更换氟橡胶 O 型密封圈，往返顺丰保内免材料费（自付单程寄件垫付）。",
                        cost: .major(24),
                        status: .resolved,
                        serviceOrderNumber: "BR-CASE-4409",
                        createdAt: month(-5),
                        updatedAt: month(-5),
                        repairVendor: "铂富官方寄修中心",
                        replacedParts: ["氟橡胶 O 型密封圈"]
                    )
                ],
                receiptDate: month(-15),
                appliedRuleCode: "RULE-BRAND-BREVILLE",
                orderNumber: "TM-20251226-1001"
            )
        ]

        let documents: [DocumentRecordEntity] = [
            DocumentRecordEntity(
                id: DocumentID.acReceiptInvoice,
                linkedAssetID: AssetID.ductAC,
                linkedWarrantyID: WarrantyID.acCompressor,
                title: "大金风管机增值税电子发票",
                documentType: .invoice,
                relativeStoragePath: "samples/daikin-invoice.pdf",
                mimeType: "application/pdf",
                fileSizeBytes: 312_480,
                checksumSHA256: "SAMPLE-SHA256-DAIKIN",
                createdAt: month(-18),
                notes: "含压缩机六年延保购置凭证联",
                issueDate: month(-18),
                tags: ["增值税专票", "大宗基建"]
            ),
            DocumentRecordEntity(
                id: DocumentID.freshAirDuctBlueprint,
                linkedAssetID: AssetID.freshAirSystem,
                title: "全屋新风吊顶风管走线蓝图 PDF",
                documentType: .renovationDrawing,
                relativeStoragePath: "samples/fresh-air-duct-plan.pdf",
                mimeType: "application/pdf",
                fileSizeBytes: 1_482_900,
                checksumSHA256: "SAMPLE-SHA256-FRESHAIR",
                createdAt: month(-17),
                notes: "含主风道 PE 管径标注与检修口坐标",
                issueDate: month(-17),
                tags: ["装修图纸", "新风走线"]
            ),
            DocumentRecordEntity(
                id: DocumentID.purifierWarrantyCard,
                linkedAssetID: AssetID.roWaterPurifier,
                linkedWarrantyID: WarrantyID.purifierMain,
                title: "净水器电子质保卡与安装单",
                documentType: .warrantyPolicy,
                relativeStoragePath: "samples/angel-warranty-card.pdf",
                mimeType: "application/pdf",
                fileSizeBytes: 184_320,
                checksumSHA256: "SAMPLE-SHA256-ANGEL",
                createdAt: month(-14),
                notes: "首年整机质保凭证，即将到期可联系更换密封圈巡检",
                issueDate: day(-347),
                expirationDate: day(18),
                isExpirationReminderEnabled: true,
                reminderLeadDays: 30,
                tags: ["质保凭证", "涉水设备"]
            ),
            DocumentRecordEntity(
                id: DocumentID.kitchenInspectionPhoto,
                linkedAssetID: AssetID.gasWaterHeater,
                title: "厨下水路与燃气总阀位置铭牌照",
                documentType: .photo,
                relativeStoragePath: "samples/kitchen-valves-plate.jpg",
                mimeType: "image/jpeg",
                fileSizeBytes: 642_150,
                checksumSHA256: "SAMPLE-SHA256-KITCHEN",
                createdAt: month(-12),
                notes: "标注角阀开关方向与燃气报警联动节点",
                issueDate: month(-12),
                tags: ["设备铭牌", "水路定位"]
            )
        ]

        return SampleHouseholdSnapshot(
            rooms: rooms,
            assets: assets,
            tasks: tasks,
            warranties: warranties,
            documents: documents
        )
    }

    /// 【业务意图】：依据参考时间点生成与示范维保任务配套的 5 条历史打卡日志记录（独立查询写入，保持 `SampleHouseholdSnapshot` 既有计数不变）。
    /// 【边界条件】：使用固定 `MaintenanceLogID` 保证幂等覆盖不产生重复记录。
    /// 【副作用说明】：纯内存构建，无副作用。
    public static func makeSampleMaintenanceLogs(
        referenceDate: Date,
        calendar: Calendar = .current
    ) -> [MaintenanceLogEntity] {
        let day: (Int) -> Date = { offset in
            calendar.date(byAdding: .day, value: offset, to: referenceDate) ?? referenceDate
        }
        let month: (Int) -> Date = { offset in
            calendar.date(byAdding: .month, value: offset, to: referenceDate) ?? referenceDate
        }

        return [
            MaintenanceLogEntity(
                id: MaintenanceLogID.washerLintPrevious,
                taskID: TaskID.flushWasherLint,
                completedAt: day(-10),
                cost: .major(0),
                performerNote: "清理门框双层滤网与底部冷凝翅片棉絮，烘干风量恢复正常。",
                consumablesUsed: "清水冲洗复用原过滤海绵",
                logKind: .completed,
                durationMinutes: 18
            ),
            MaintenanceLogEntity(
                id: MaintenanceLogID.coffeeDescalePrevious,
                taskID: TaskID.descaleCoffeeBoiler,
                completedAt: month(-2),
                cost: .major(28),
                performerNote: "运行完整 2 次除垢冲洗流程，冲煮头出水水流均匀。",
                consumablesUsed: "Breville 原厂除垢片 × 1 片",
                logKind: .completed,
                durationMinutes: 30
            ),
            MaintenanceLogEntity(
                id: MaintenanceLogID.ppFilterPrevious,
                taskID: TaskID.replacePPFilter,
                completedAt: month(-6),
                cost: .major(149),
                performerNote: "自主更换一级 PPC 复合滤芯，冲洗 5 分钟后测得 TDS = 14 ppm。",
                consumablesUsed: "安吉尔原厂 PPC 复合滤芯 × 1",
                logKind: .completed,
                durationMinutes: 20
            ),
            MaintenanceLogEntity(
                id: MaintenanceLogID.freshAirPrevious,
                taskID: TaskID.cleanFreshAirHEPA,
                completedAt: month(-6),
                cost: .major(268),
                performerNote: "初效水洗后更换松下 H13 高效滤网，面板已复位计时。",
                consumablesUsed: "松下 FY-25ZDP1C H13 滤网 × 1",
                logKind: .completed,
                durationMinutes: 25
            ),
            MaintenanceLogEntity(
                id: MaintenanceLogID.waterHeaterPrevious,
                taskID: TaskID.inspectWaterHeaterFlue,
                completedAt: month(-10),
                cost: .major(0),
                performerNote: "年度燃气接口肥皂水检漏通过，冷水进水滤网已清除少量泥沙。",
                consumablesUsed: "常规工具巡检无耗材",
                logKind: .completed,
                durationMinutes: 22
            )
        ]
    }
}
