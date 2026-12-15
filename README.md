# Hearth · 家档

> **把一个家，当作一套需要持续打理的精密系统来托管。**

「Hearth · 家档」是一款面向 iOS（最低支持 iOS 17，iPhone 优先）的纯原生家庭维保与资产管家应用。  
视觉语言采用**原创「工业蓝图 × 温暖家居」**体系，全本地数据托管，零第三方 UI 与版权内容依赖。

设计系统规范总表请参阅：[DESIGN.md](./DESIGN.md)。

---

## 一、产品核心定位

围绕家庭基础设施与耐用资产的全生命周期，聚焦四件事：

1. **家庭资产 / 物品台账**：按「房间 × 物品」建立档案，追踪购入价、出厂序列号、说明书、实物照片、使用寿命与动态折旧残值。
2. **维保计划与提醒**：滤芯、热水器、油烟机、车辆、绿植浇灌等周期性保养任务模板化下发、作业清单核对与完成打卡。
3. **保修追踪**：依据起保日与保障月数自动推算保修期、30 天临期预警与售后报修记录留痕。
4. **家庭文档库 + 资产估值**：集中归档说明书、发票、保单与合同原件，支持一键导出家庭资产清单与保险估值报告。

---

## 二、当前工程进展与目录结构

- **第 1 步（已完成）**：工程骨架、SwiftData 仓储、`FileSystemDocumentBinaryStore`、命令/事件/状态机基元、组合根与插件注册表。
- **第 2 步（已完成）**：完整原创 `DesignSystem`（令牌、动效弹簧库、装饰器、22 个非标控件、开放式 `BlueprintThemeRegistry`）、多感官引擎（`CoreHaptics` 策略族 + 零版权数学合成低延迟音效池）、首启 Onboarding 引导流、示例数据装载/清理引擎、四个框架级真实 Tab 页、全局搜索框架页、设置框架页及设计系统陈列室。
- **第 3 步（已完成）**：核心脊柱「资产台账」模块完整落地——房间 CRUD（含最多 3 级空间层级、自定义图标与 6 套语义色标、排序重排）、物品 CRUD（含品类模板预填、4 种实时折旧曲线分析、`PhotosPicker` 多图与蓝图测绘样图生成）、响应式物品详情页（含保修评估及维保/文档后续接入点）、接入 `GlobalSearchEngine` 的搜索/筛选/排序/分组引擎、空态示例数据一键装载、全操作可撤销 Command + 领域事件多感官联动。
- **第 4 步（已完成）**：第二条脊柱「维保计划与提醒」模块完整落地——内置 26 套中国家庭高频维保方案模板库（支持自定义新建/编辑/启停/删除与恢复内置）、公历精确调度引擎（天/周/月/季度/年 + 月末锚定与平闰年 2 月 29 日边界处理）、有限状态机与逾期巡检、`CommandDispatcher` 全可撤销打卡/补录/跳过顺延/改期/暂停闭环、`UNUserNotificationCenter` 本地通知排程与深链直达（`hearth://maintenance/task/<id>`）、原创维保中心四视图工作台（今日本周待办/工程日历/多维筛选总览/模板库）以及 `AssetDetailView` 维保计划与历史费用实时联动。
- **第 5 步（已完成）**：第三条脊柱「保修追踪」完整落地——内置 22 套法定三包与品牌保修规则引擎（支持自定义品类/品牌规则覆盖、购入日与发票/凭证日期优先锚定及凭证照片关联）、五态状态机（在保/临期/已过期/延保中/无保修）与全家庭保修健康度/去重总保障价值汇总、含维修商/更换零件/照片的报修维修日志时间线（费用自动计入 `AssetHoldingCostSummary` 持有成本）、`UNUserNotificationCenter` 临期预警与深链直达（`hearth://warranty/record/<uuid>`）及临期/过期/批量事件广播、资产详情页 `WRT-01` 保修面板实装、独立保修总览页（挂载于 01 总览与 02 资产 Tab，支持五态筛选/品类分组/到期日排序）以及同订单批量建保原子命令与感官反馈闭环。
- **第 6 步（已完成）**：第四条脊柱「家庭文档库」完整落地（并理顺第 7 步估值引擎 `IHouseholdValuationEngine` 接口边界）——完整 8 类文档类型（说明书/购置发票/保修凭证/家庭保单/服务合同/装修图纸/现场照片/其他附件）+ 自定义分类 + 多标签体系、多源采集流（相机拍摄/照片库多选/文件导入 PDF·图片/多页连续蓝图扫描/手动纯元数据建档）及分页缩略图重排/删除、`FileSystemDocumentBinaryStore` 原图+缩略图分级存储（ImageIO 下采样 + 内存 LRU 缓存 + 分级容量统计 + 孤儿文件清理）、全文检索/多维筛选与时间线视图（`TL-yyyy.MM`）、详情页多页缩放浏览器（`UIScrollView` 捏合/双击缩放 + `TabView` 翻页 + 单页图片分享 + 多页合并导出 PDF）、可选到期日本地通知排程（`hearth://document/record/<uuid>`）与临期/过期领域事件广播、全可撤销 Command + 多感官反馈观察者闭环。
- **第 7 步（已完成）**：完整落地「资产估值与报告导出」——多口径估值引擎（取得成本 / 当前残值 / 重置成本 / 建议投保总额 / 全生命周期 TCO，支持 10 币种离线折算与零价/赠品边界）、四维实时聚合（房间 / 品类 / 保修 5 态去重 / 维保 4 档健康度）、带时间戳 SwiftData 估值快照落库（`ValuationSnapshotRecord`）及历史趋势查询接口（为第 8 步「01 总览仪表盘」预留 `IValuationSnapshotQueryService` 与 `HouseholdValuationOverviewDigest`）、RFC 4180 带 UTF-8 BOM「家庭资产清单 CSV」与工业蓝图 A4「家庭资产清单 PDF」+「保险估值报告 PDF（含独立凭证附件引用页与高值缺发票预警）」双格式导出、资产 Tab（`VAL-EXP`）与文档库估值工作台双入口实装（「预览 → 分阶段进度生成 → 系统分享面板 / 存至“文件”App」完整闭环）、以及快照/导出领域事件与多感官联动。
- **第 8 步（已完成）**：把「01 总览」Tab 升级为全 App 驾驶舱与统计洞察中心——沉淀纯 SwiftUI `Canvas` 原创图表组件族进设计系统层（折线面积趋势图 `BlueprintAreaTrendChart`、堆叠柱/条形对比图 `BlueprintStackedBarChart`、环形分布图 `BlueprintDonutDistributionChart`、三重同心健康度环 `BlueprintConcentricHealthRings`）；落地跨五模块总览聚合引擎 `OverviewQueryEngine` 与只读外观服务 `IOverviewQueryService`（复用第 7 步估值与快照走势口径，涵盖残值/重置/投保/TCO 口径切换、维保/保修/文档统一待办流、三环家庭健康度、购入/维保/维修三维支出分析、品类与房间结构分布、无快照实时基线回退及首次空库三步引导态）；统一全应用深链路由 `HearthDeepLink` 并在 `RootShellView` 挂载全局导出工作室抽屉；通过 `OverviewEventRefreshObserver` 订阅 5 大模块领域事件实现自动联动刷新，并预留第 9 步快捷指令与第 10 步 WidgetKit 轻量 JSON 载荷契约 `OverviewWidgetSnapshotDTO`。

```text
hearth/
├── project.yml                      # XcodeGen 工程描述文件（Swift 6 严格并发 + iOS 17+）
├── README.md                        # 架构设计文档与构建指南
├── DESIGN.md                        # 「工业蓝图 × 温暖家居」完整设计系统规范
├── Hearth/
│   ├── App/                         # 入口组装根、体验状态协调、模块注册与根导航壳
│   │   ├── HearthApp.swift
│   │   ├── AppDependencyContainer.swift
│   │   ├── AppExperienceState.swift
│   │   ├── FeatureModuleRegistry.swift
│   │   └── RootShellView.swift
│   ├── Core/                        # 跨层基础设施抽象（时钟、UUID、错误、命令、事件总线、触觉/声学契约、状态机、统一深链路由 `HearthDeepLink`）
│   │   ├── Architecture/            # IClock、IIDGenerator、HearthError、HearthDeepLink
│   │   ├── Command/
│   │   ├── Events/
│   │   ├── Sensory/
│   │   └── State/
│   ├── DesignSystem/                # 纯原创「工业蓝图 × 温暖家居」设计系统（零系统默认控件堆砌）
│   │   ├── Tokens/                  # 明暗双色板（3 套皮肤）、排版、4pt 间距、海拔材质、图标与矢量图元
│   │   ├── Motion/                  # 弹簧物理参数库、页面/模态/共享元素转场（适配 Reduce Motion）
│   │   ├── Factory/                 # IBlueprintThemeFactory、BlueprintThemeRegistry（OCP）、ThemeStore
│   │   ├── Decorators/              # Canvas 蓝图网格、四角定位框、斜纹纸肌理、海拔投影装饰器
│   │   └── Components/              # 26 个自建非标交互/表单控件 + `Charts/` 自绘 Canvas 图表族（折线面积/堆叠柱图/环形分布/同心健康环）
│   ├── Domain/                      # 纯 Swift 值类型领域层（100% 脱离 SwiftData / UIKit）
│   │   ├── Models/                  # MonetaryAmount、AssetPhotoReference、DocumentPageReference、ValuationSnapshotEntity 及领域实体
│   │   ├── Services/                # SampleDataSeeder、GlobalSearchEngine、RoomHierarchyPolicy、MaintenanceScheduleEngine、WarrantyRuleEngine、IDocumentNotificationScheduler 等
│   │   ├── States/                  # 资产生命周期、维保任务、五态保修状态机
│   │   ├── Strategies/              # 直线/定率递减/双倍余额/零折旧策略、多币种折算/重置成本/保险估值策略、公历周期与保修推算策略
│   │   ├── Events/                  # 资产/房间/维保/保修/文档及估值快照定格、删除、报告导出领域事件
│   │   └── Repositories/            # 遵循接口隔离原则(ISP)的 7 个聚合仓储与 2 个二进制/照片存储接口（共 9 个协议）
│   ├── Data/                        # 持久化、本地通知与硬件实现层
│   │   ├── Persistence/             # SwiftDataStack + @Model 记录（含 ValuationSnapshotRecord）+ Mapper + @ModelActor 仓储
│   │   ├── Notifications/           # UserNotificationMaintenanceScheduler + UserNotificationWarrantyScheduler + UserNotificationDocumentScheduler + 统一委托代理 + 内存替身
│   │   ├── Storage/                 # FileSystemDocumentBinaryStore（原图/缩略图分级+LRU缓存+容量统计+孤儿清理）+ FileSystemAssetPhotoStore + 蓝图样图生成器
│   │   └── Sensory/                 # Taptic / CoreHaptics 策略族 + 波形合成低延迟音频池 + 命令触觉适配器
│   ├── Features/                    # 垂直业务切片
│   │   ├── Onboarding/              # 4 步首启引导（蓝图宣言 / 设计系统 Showcase / 隐私权限 / 示例装载开关）
│   │   ├── Overview/                # 01 总览驾驶舱与统计洞察 (SHEET A-01)：Domain(跨五模块查询引擎/投影模型/事件观察者/Widget载荷) + Application(OverviewDashboardViewModel) + Presentation(估值卡/统一待办流/健康度三环/趋势折线/支出堆叠/分布环图/空库引导)
│   │   ├── Assets/                  # 02 资产台账 (SHEET B-02)：Domain + Application(含持有成本/保修指标) + Presentation(列表/表单/房间管理/详情含保修/维保与文档关联采集)
│   │   ├── Maintenance/             # 03 维保计划与保修中心 (SHEET C-03)：待办/日历/筛选/模板库/保修总览工作台（支持维保日志一键归档发票 PDF）
│   │   ├── Warranty/                # 保修追踪核心模块 (SHEET W-05)：Domain + Application + Presentation（支持保修单关联归档文档）
│   │   ├── DocumentVault/           # 家庭文档库 (SHEET D-04)：Domain(金库服务/可撤销命令/时间线查询/多页合并PDF/估值引擎/蓝图PDF导出器/感官观察者) + Application + Presentation
│   │   ├── Valuation/               # 资产估值快照与导出工作室 (VAL-EXP)：Domain(快照服务与趋势查询/CSV导出器/导出进度状态机与FileDocument) + Application + Presentation(导出工作室/CSV表格预览/历史趋势折线图卡)
│   │   ├── Profile/                 # 第四页签插件装配入口（指向 DocumentVaultRootView）
│   │   ├── Search/                  # 全局跨模块搜索框架页（支持资产/维保/保修/文档直达详情）
│   │   └── Settings/                # 系统设置框架页 + DesignSystem 交互陈列室
│   └── Resources/                   # Info.plist（含 `hearth://` 深链 Scheme、相机与照片库权限说明）与 Assets.xcassets
├── HearthTests/
│   ├── ArchitectureSkeletonTests.swift
│   ├── DesignSystemAndShellTests.swift
│   ├── AssetsLedgerTests.swift
│   ├── MaintenanceModuleTests.swift
│   ├── WarrantyModuleTests.swift
│   ├── DocumentVaultAndValuationTests.swift
│   ├── ValuationAndExportTests.swift
│   └── OverviewDashboardTests.swift
└── HearthUITests/
    ├── AssetLedgerFlowUITests.swift
    ├── MaintenanceFlowUITests.swift
    ├── WarrantyFlowUITests.swift
    ├── DocumentVaultFlowUITests.swift
    ├── ValuationAndExportFlowUITests.swift
    └── OverviewDashboardFlowUITests.swift
```

### 第 3 步「资产台账」模块说明与收敛记录

1. **单一连贯实现边界**：
   - **领域与编排 (`Features/Assets/Domain/`)**：`AssetLedgerService` 协调房间层级校验（`RoomHierarchyPolicy`，最多 3 级防环）、资产状态机流转、沙盒照片清理与领域事件发布；`AssetLedgerCommands` 将所有写操作（`CreateRoomCommand`、`UpdateRoomCommand`、`DeleteRoomCommand`、`ReorderRoomsCommand`、`CreateAssetCommand`、`UpdateAssetCommand`、`DeleteAssetCommand`）全部纳入 `CommandDispatcher` 撤销/重做历史栈；`AssetLedgerQueryEngine` 复用 `GlobalSearchEngine` 提供按空间/分类/全量清单三种分组浏览、多维筛选与 5 种排序策略；`AssetLedgerSensoryObserver` 订阅 8 类房间/资产领域事件并驱动主线程触觉与声学反馈。
   - **状态与视图 (`Features/Assets/Application/` & `Presentation/`)**：全部经由 `AppDependencyContainer` 单一组合根注入至 `AssetsFeatureModule` → `AssetsLedgerRootView` → `AssetsLedgerViewModel`，统一承接房间与资产 CRUD、照片沙盒缓存与固定顶栏表单/详情交互（详情页预留保修评估、维保计划与文档凭证后续步骤接入点）。
2. **本次收敛去重记录**：
   - **折旧曲线组件收敛**：删除冗余静态曲线 `AssetDepreciationCurveView.swift`，统一使用设计系统交互式 `BlueprintDepreciationChart`（支持拖动十字游标巡检、`.dialStep` 棘轮触觉与双曲线对比），并在 `DesignSystemShowcaseView` 补全 `BlueprintStepperField` 与 `BlueprintDepreciationChart` 陈列以消除未引用死代码。
   - **单元测试收敛**：将原 `AssetLedgerDomainTests.swift` 全部独特测试点（4 种折旧策略边界与全屋汇总、扩展字段仓储往返、批量操作级联清理、LRU 缩略图缓存与路径穿越拦截、ViewModel 筛选排序）合并至单一权威套件 `AssetsLedgerTests.swift`，补齐 `ReorderRoomsCommand` 撤销/重做校验并移除冗余副本。
   - **交互与命令闭环补齐**：补齐房间重排命令化（`ReorderRoomsCommand`）、主列表顶栏重做入口（`assets.redoButton`）、有空间无物品时的空态引导区分，以及详情页与编辑/管理抽屉顶栏置顶固定，防止长表单滚动遮挡保存/取消按钮；加固并新增房间创建 UI 端到端测试。

---

## 三、关键架构决策（ADR）

### 1. 数据持久化选型：SwiftData（iOS 17 原生）+ 沙盒文件系统金库

| 维度 | 决策方案 | 选型理由与权衡 |
| :--- | :--- | :--- |
| **结构化元数据** | **SwiftData**（隔离在 `Data/Persistence/`，通过 `@ModelActor` 访问） | 1. 零第三方库依赖，与 iOS 17+ / Xcode 工具链深度整合；<br>2. 领域层完全使用 `Sendable` 纯值类型结构体，通过 `PersistenceRecordMappers` 双向映射，支持未来平滑迁移。 |
| **大体积附件（PDF/照片）** | **沙盒私有目录 `FileSystemDocumentBinaryStore`** | 数据库仅存索引元信息与受控相对路径，二进制文件开启 `.completeFileProtection` 并进行路径穿越防御。 |
| **金额精度** | **`MonetaryAmount.minorUnits: Int64`** | 严格以最小货币单位（人民币“分”）整数存储，杜绝 `Double` 折旧与保险汇总精度误差。 |
| **CloudKit 预留兼容** | **Schema 前瞻约束** | 所有 `@Model` 不使用 `@Attribute(.unique)`、非可选属性均设默认值、关系均声明为可选且显式标注 `deleteRule`。 |
| **Swift 6 严格并发** | **`SWIFT_VERSION = 6.0` + `SWIFT_STRICT_CONCURRENCY = complete`** | `@ModelActor` 锁定数据库串行隔离；音频/触觉硬件引擎与主题注册表隔离在 `@MainActor`。 |

### 2. 六大设计原则与设计模式落位

- **单一职责 (SRP)**：UI 渲染（`Features/`）、视觉组件（`DesignSystem/`）、领域规则与示例投影（`Domain/`）、持久化与感官硬件实现（`Data/`）严格隔离。
- **开闭原则 (OCP)**：主壳导航通过 `IFeatureModule` + `FeatureModuleRegistry` 插件化注册；皮肤通过 `IBlueprintThemeFactory` + `BlueprintThemeRegistry` 动态注册（内置 `industrial.warm` / `cyanotype.midnight` / `studio.timber` 三套皮肤）；折旧算法通过策略字典分发。
- **里氏替换 (LSP)**：`IosHapticFeedbackStrategy`、`CoreHapticsMechanicalStrategy`、`GentleHapticFeedbackStrategy` 与 `NoOpHapticFeedbackStrategy`，以及 `LowLatencySynthesizedAudioPool` 与 `NoOpAudioFeedbackPool` 可在运行时与测试环境无缝互换。
- **接口隔离 (ISP)**：仓储接口按聚合边界细粒度拆分为 6 个协议；多感官系统拆分为 `IHapticFeedbackStrategy`、`IAudioFeedbackPool` 与 `ISensoryFeedbackCoordinator`。
- **依赖倒置 (DIP)**：`Domain` 与 `Core` 仅定义协议，`AppDependencyContainer` 作为唯一组合根完成组装。
- **迪米特法则 (LoD)**：跨模块联动通过 `IDomainEventBus`、`CommandDispatcher`、`BlueprintToastCenter` 与 `AppExperienceState` 协调，拒绝跨层直接持有。

---

## 四、工程生成、构建与测试方式

本仓库使用 **XcodeGen** 管理 `.xcodeproj`。

### 1. 生成 Xcode 工程
```bash
cd /Users/xia/mobile_project/hearth
xcodegen generate
```

### 2. 在 iOS Simulator 上编译
```bash
xcodebuild \
  -project Hearth.xcodeproj \
  -scheme Hearth \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -configuration Debug \
  CODE_SIGNING_ALLOWED=NO \
  build
```

### 3. 运行全量单元测试与 UI 测试（`ArchitectureSkeletonTests` + `DesignSystemAndShellTests` + `AssetsLedgerTests` + `MaintenanceModuleTests` + `WarrantyModuleTests` + `DocumentVaultAndValuationTests` + `ValuationAndExportTests` + `OverviewDashboardTests` + `AssetLedgerFlowUITests` + `MaintenanceFlowUITests` + `WarrantyFlowUITests` + `DocumentVaultFlowUITests` + `ValuationAndExportFlowUITests` + `OverviewDashboardFlowUITests`）
```bash
xcodebuild \
  -project Hearth.xcodeproj \
  -scheme Hearth \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  -configuration Debug \
  CODE_SIGNING_ALLOWED=NO \
  test
```

---

## 五、维保模块功能清单与后续接入点

### 1. 「维保计划与提醒」核心能力清单

| 子系统 | 已落地能力 | 核心类型 / 文件 |
| :--- | :--- | :--- |
| **维保模板库** | 内置 **26 套**模板（家电 6 / 厨卫 6 / 车辆 4 / 房屋设施 4 / 绿植 3 / 安防 3），含周期、工时、安全提示、工具耗材与标准步骤；支持自定义新建/编辑、启停开关、删除与恢复内置。 | `BuiltInMaintenanceTemplateCatalog`、`MaintenanceTemplateEntity`、`SwiftDataMaintenanceTemplateRepository`、`MaintenanceTemplateLibrarySection` |
| **周期调度与状态机** | 支持每 N 天/周/月/季度/年与自定义间隔，精确处理大小月末锚定恢复与闰年 2 月 29 日边界；5 态 FSM（`scheduled`/`dueSoon`/`overdue`/`completed`/`paused`）受控流转与逾期检测。 | `FixedIntervalRecurrenceStrategy`、`MaintenanceScheduleEngine`、`MaintenanceTaskState` |
| **打卡闭环与可撤销命令** | 模板一键下发、完成打卡（勾选步骤/耗材/费用/时长/`PhotosPicker` 照片/蓝图样图）、历史补录、跳过顺延、手动改期（+1/3/7/1月快捷偏移）、暂停恢复、删除含日志恢复，全链路通过 `CommandDispatcher` 可撤销/重做。 | `MaintenancePlanService`、`MaintenanceCommands.swift`、`MaintenanceValidator` |
| **本地通知与深链直达** | 提前量可设（1/3/7/14 天或自定义），`UNUserNotificationCenter` 排程临期+到期双提醒；点击通知通过 `hearth://maintenance/task/<uuid>` 切至维保中心并直达详情页；内置权限引导条与内存测试替身。 | `UserNotificationMaintenanceScheduler`、`MaintenanceNotificationDelegate`、`InMemoryMaintenanceNotificationScheduler` |
| **原创交互界面与联动** | 四段式维保工作台（今日本周待办/7列工程月历/资产空间品类状态多维筛选/模板库）、计划详情页与执行时间轴；`AssetDetailView` 实装关联计划、最近历史与一键推荐模板下发。 | `MaintenanceRootView`、`MaintenanceBlueprintCalendarCard`、`MaintenanceTaskDetailView`、`MaintenanceCheckInSheetView`、`AssetDetailView` |
| **事件与多感官联动** | 广播计划下发、更新、删除、打卡完成、跳过、改期、逾期检测及模板变更 8 类领域事件，`MaintenanceSensoryObserver` 联动机械震动与低延迟合成音效。 | `HearthDomainEvents.swift`、`MaintenanceSensoryObserver` |

### 2. 后续步骤消费维保事件与数据的标准化接入点

后续开发**文档库、资产估值、总览仪表盘、Widget 小组件与 CloudKit 同步**时，严禁跨层直连 `@Model`，统一通过以下领域事件与契约接口消费维保数据：

| 下游消费模块 | 订阅的维保领域事件 | 消费的领域接口 / 实体字段 | 接入方式说明 |
| :--- | :--- | :--- | :--- |
| **家庭文档库** | `MaintenanceTaskCompletedEvent`（通过 `logID` / `taskID` 关联） | `MaintenanceLogEntity.attachmentDocumentIDs`、`IMaintenanceRepository.fetchLogs(forTaskID:)` | 当用户将维修发票/保养工单 PDF 归档到文档库并关联资产或维保日志时，回写 `attachmentDocumentIDs`，实现从维保历史时间轴一键预览 PDF 原件。 |
| **资产估值与 TCO 报告** | `MaintenanceTaskCompletedEvent`（携带 `assetID` 与 `cost: MonetaryAmount?`）、`MaintenancePlanDeletedEvent` | `IMaintenanceRepository.fetchLogs(forTaskIDs:)`、`AssetsLedgerViewModel.totalMaintenanceSpend(forAssetID:)` | 结合资产折旧残值与历史维保累计耗材费用，计算每件设备「全生命周期总持有成本 (TCO = 购入价 - 残值 + 累计维保费用)」。 |
| **01 总览仪表盘** | `MaintenancePlanCreatedEvent`、`MaintenanceTaskCompletedEvent`、`MaintenancePlanOverdueDetectedEvent`、`MaintenancePlanSkippedEvent`、`MaintenancePlanRescheduledEvent` | `IMaintenanceRepository.fetchAllTasks()`、`MaintenanceQueryEngine.buildTodoBuckets`、`MaintenanceQueryEngine.summarizeMetrics` | 订阅上述事件或监听 `AppExperienceState.dataRevision` 自动重算全屋健康度评分、今日待办角标与本月维保支出卡片。 |
| **桌面 Widget / Live Activity** | `MaintenancePlanCreatedEvent`、`MaintenanceTaskCompletedEvent`、`MaintenancePlanOverdueDetectedEvent`、`MaintenancePlanRescheduledEvent` | `MaintenanceTaskEntity`（`title`、`nextDueDate`、`state`、`category`）+ `hearth://maintenance/task/<uuid>` 深链 | 在共享 App Group 容器或轻量快照 JSON 中投影最近 3 条逾期/临期维保任务；Widget 点击通过 `AppExperienceState.handleDeepLink(_:)` 直接落地到对应任务详情页。 |
| **CloudKit 同步** | —（持久化层透明同步） | `MaintenanceTaskRecord`、`MaintenanceLogRecord`、`MaintenanceTemplateRecord` | 全部新增 `@Model` 列均已满足无 `@Attribute(.unique)`、非可选字段具默认值、关系均为可选且声明 `deleteRule` 的前瞻兼容约束。 |

---

## 六、保修追踪模块功能清单与后续接入点

### 1. 「保修追踪」核心能力清单

| 子系统 | 已落地能力 | 核心类型 / 文件 |
| :--- | :--- | :--- |
| **保修规则引擎与期限推算** | 内置 **22 条**中国法定三包与主流品牌保修规则（8 大品类基线 + 14 个主流品牌特例），支持自定义品类/品牌规则覆盖、恢复默认与凭证日期（`receiptDate`）优先起算；精确处理闰日（`02-29`）、大小月末锚定、跨年与跨时区自然日计算。 | `WarrantyRuleEngine`、`BuiltInWarrantyRuleCatalog`、`UserDefaultsWarrantyRuleCatalog`、`WarrantyExpirationCalculator`、`StandardWarrantyEvaluationStrategy` |
| **五态状态机与健康度总览** | 严格五态 FSM（`active` 在保中 / `expiringSoon` 临期 / `expired` 已过期 / `extended` 延保中 / `noWarranty` 无保修）与状态迁移校验；全家庭保修健康度评分（`healthScore`）、五态计数、按资产去重总保障价值（`totalCoveredValue`）及无保修在役物品自动发现。 | `WarrantyCoverageState`、`WarrantyQueryEngine`、`WarrantyMetricsSummary`、`WarrantySummaryDashboardCard` |
| **报修与维修日志及持有成本** | 完整追踪每次报修的故障现象、维修商（`repairVendor`）、更换零件（`replacedParts`）、处理结果、工单号、自付费用及现场/回执照片（`photos`）；时间线倒序呈现；报修自付费用自动聚合进单品全生命周期持有成本（`TCO = 累计折旧 + 维保花费 + 报修维修费用`）。 | `WarrantyClaimRecordEntity`、`AssetHoldingCostSummary`、`AssetValuationSummaryService.computeHoldingCost`、`AssetsLedgerViewModel.totalRepairSpend` |
| **本地通知与领域事件广播** | 提前预警天数可设（`0...180` 天，默认 30 天），`UNUserNotificationCenter` 排程临期+到期提醒（`.noWarranty` 与 `.expired` 绝不误排）；深链 `hearth://warranty/record/<uuid>` 直达保修详情；广播临期预警（`WarrantyExpiringSoonDetectedEvent`）、正式到期（`WarrantyExpiredDetectedEvent`）与批量建保（`WarrantiesBatchCreatedEvent`）等 9 类领域事件。 | `UserNotificationWarrantyScheduler`、`WarrantyNotificationBannerCard`、`HearthDomainEvents.swift`、`WarrantySensoryObserver` |
| **原创设计系统 UI 与多入口** | `AssetDetailView` 实装保修状态卡、倒计时圆环、内嵌报修时间线与按规则一键建保；独立 `WarrantyOverviewPageView` 挂接在「01 总览」与「02 资产」Tab，支持五态筛选、按品类分组与到期日/价值排序；支持「同订单批量建保」向导流与「保修规则配置」抽屉。 | `AssetWarrantyPanelCard`、`WarrantyOverviewPageView`、`WarrantyOverviewSectionView`、`WarrantyDetailView`、`WarrantyEditorSheetView`、`WarrantyBatchRegisterSheetView`、`WarrantyClaimEditorSheetView`、`WarrantyRuleManagerSheetView` |
| **可撤销命令与多感官联动** | 单条保修 CRUD、延保办理、报修记录 CRUD 与同订单批量创建（`BatchCreateWarrantiesCommand`）全部纳入 `CommandDispatcher` 可撤销/重做历史栈；`WarrantySensoryObserver` 订阅 9 类事件驱动机械触觉与合成音效。 | `WarrantyTrackingService`、`WarrantyCommands.swift`、`WarrantySensoryObserver` |

### 2. 后续步骤消费保修数据与事件的标准化接入点

后续开发**家庭文档库、资产估值报告、桌面 Widget 小组件与 CloudKit 同步**时，严禁跨层直连 `@Model`，统一通过以下领域契约接入：

| 下游消费模块 | 订阅的保修领域事件 | 消费的领域接口 / 实体字段 | 接入方式说明 |
| :--- | :--- | :--- | :--- |
| **家庭文档库如何存凭证** | `WarrantyCreatedEvent`、`WarrantyUpdatedEvent`、`WarrantiesBatchCreatedEvent`、`DocumentArchivedEvent` | `WarrantyRecordEntity.linkedDocumentIDs`、`WarrantyRecordEntity.proofPhotos`、`WarrantyClaimRecordEntity.photos`、`DocumentRecordEntity.linkedWarrantyID`、`FileSystemDocumentBinaryStore` | 1. 发票/订单截图现已由 `FileSystemAssetPhotoStore` 加密落盘至 `proofPhotos`；<br>2. 后续文档库导入 PDF 电子发票/保单原件并调用 `FileSystemDocumentBinaryStore` 归档后，将生成的 `DocumentRecordEntity.id` 写入 `WarrantyRecordEntity.linkedDocumentIDs` 并设置 `DocumentRecordEntity.linkedWarrantyID`；<br>3. `WarrantyViewModel.linkedDocuments(for:)` 与 `WarrantyDetailView` 的 `DOC-01` 卡片自动实时展示关联文档清单，无需修改保修持久化模型。 |
| **资产估值如何消费报修成本** | `WarrantyClaimRecordedEvent`（携带 `assetID`、`cost`、`repairVendor`、`replacedPartsCount`）、`WarrantyDeletedEvent` | `WarrantyRecordEntity.totalClaimCost`、`AssetValuationSummaryService.computeHoldingCost(for:maintenanceSpend:repairSpend:asOf:)`、`AssetsLedgerViewModel.totalRepairSpend(forAssetID:)`、`AssetHoldingCostSummary` | 1. 每笔报修记录的自付维修费以 `MonetaryAmount`（人民币分整数）存储，由 `AssetsLedgerViewModel.holdingCostSummary(forAssetID:)` 实时汇总并展示在 `AssetDetailView` TCO 区块；<br>2. 后续全屋资产估值与保险导出报告直接消费 `AssetValuationSummaryService.computeHoldingCost` 与 `WarrantyQueryEngine.summarizeMetrics().totalCoveredValue`（按资产去重统计），按公式 `TCO = 累计折旧 + 累计维保费 + 累计报修费` 出表。 |
| **桌面 Widget 如何展示临期保修** | `WarrantyExpiringSoonDetectedEvent`、`WarrantyExpiredDetectedEvent`、`WarrantyExtendedEvent`、`WarrantiesBatchCreatedEvent` | `WarrantyQueryEngine.buildStatusBuckets(from:)`、`WarrantyQueryEngine.summarizeMetrics(from:uninsuredAssetCount:)`、`WarrantyEvaluatedItem`（`assetName`、`evaluation.expirationDate`、`evaluation.remainingDays`、`evaluation.coverageState`）+ `hearth://warranty/record/<uuid>` 深链 | 1. 在共享 App Group 容器写入轻量 JSON 快照时，投影 `statusBuckets.expiringSoon`（按 `remainingDays` 升序）前 3 条临期保修与 `metricsSummary.totalCoveredValue` / `healthScore`；<br>2. 小组件点击通过 `hearth://warranty/record/<uuid>` 触发 `AppExperienceState.handleDeepLink(_:)`，自动切入工作台并直达目标保修详情页。 |
| **CloudKit 同步** | —（持久化层透明同步） | `WarrantyPersistenceRecord`（含 `receiptDate`、`orderNumber`、`appliedRuleCode`、`linkedDocumentIDsJSON`、`proofPhotosJSON`、`claimsJSON`） | 全部新增列均满足无 `@Attribute(.unique)`、非可选字段具默认值、与 `AssetRecord` 关系保持可选且显式标注 `deleteRule` 的前瞻兼容约束。 |

---

## 七、家庭文档库模块功能清单与后续接入点

### 1. 「家庭文档库」核心能力清单

| 子系统 | 已落地能力 | 核心类型 / 文件 |
| :--- | :--- | :--- |
| **领域模型与持久化** | 支持 8 类预设文档类型（说明书/购置发票/保修凭证/家庭保单/服务合同/装修图纸/现场照片/其他附件）+ 自定义分类、签发日、可选到期日及提醒配置、标签集合与多页影像列表；SwiftData 全字段无损映射。 | `DocumentRecordEntity`、`DocumentKind`、`DocumentPageReference`、`DocumentExpirationStatus`、`DocumentPersistenceRecord`、`SwiftDataDocumentRepository` |
| **多源采集与多页管理** | 支持相机拍摄（`UIImagePickerController`）、照片库多选（`PhotosPicker`）、文件导入（PDF/图片）、蓝图扫描连续拍页、手动纯元数据建档，以及页序左/右调序、单页删除与资产/维保日志/保修详情一键关联归档。 | `DocumentEditorSheetView`、`BlueprintCameraCaptureSheet`、`AssetDetailView`、`MaintenanceTaskDetailView`、`WarrantyDetailView` |
| **分级沙盒存储与清理** | `originals/` + `thumbnails/` 分级目录存储、ImageIO EXIF 方向矫正下采样、内存 LRU 缩略图缓存与磁盘缺失自动重建、分级容量统计以及未引用孤儿文件精确清理（`.completeFileProtection` + 路径穿越拦截）。 | `IDocumentBinaryStore`、`FileSystemDocumentBinaryStore`、`DocumentStorageStats`、`OrphanCleanupReport` |
| **检索、筛选与时间线** | 支持标题/备注/类型/自定义分类/标签/关联资产名全文检索，按类型、关联资产、标签、维保关联与临期/过期多维筛选，支持按类型/按资产/签发年月时间线（`TL-yyyy.MM`）/全部四种分组与三种排序。 | `DocumentVaultQueryEngine`、`DocumentFilterCriteria`、`DocumentBrowseGrouping`、`DocumentVaultListSectionView` |
| **详情浏览与分享导出** | `UIScrollView` 双指捏合/双击缩放 + `TabView` 分页 + 底部缩略图定位条多页浏览器、`PDFKit` 原件全屏预览、单页图片分享、多页影像一键合并导出多页 A4 蓝图 PDF、以及点击关联资产/保修直达详情页。 | `DocumentDetailView`、`MultiPageDocumentBrowserView`、`BlueprintPDFKitView`、`BlueprintDocumentSampleGenerator` |
| **到期提醒、命令与感官** | 文档可选到期日接入 `UNUserNotificationCenter`（`hearth.document.` 隔离前缀 + `hearth://document/record/<uuid>` 深链）、临期/过期事件广播、全操作 `CommandDispatcher` 可撤销/重做及 `DocumentVaultSensoryObserver` 多感官反馈。 | `IDocumentNotificationScheduler`、`UserNotificationDocumentScheduler`、`DocumentVaultCommands`、`DocumentVaultSensoryObserver` |

### 2. 第 7 步「估值与报告导出」清晰交接边界

- `IHouseholdValuationEngine` 已从 `HouseholdValuationEngine` 抽离为纯领域协议并挂载至 `AppDependencyContainer.householdValuationEngine`，第 7 步可直接基于此接口扩展保险估值明细、导出格式与报表模板，而无需修改文档库存储与索引契约。

---

## 七、家庭文档库与资产估值模块功能清单、收敛记录与后续接入点

### 1. 第 6 步全量收敛核查记录

1. **Task 5 保修模块收敛确认**：对 `Hearth/Features/Warranty/` 全部源码与测试进行了全量符号与引用审计——`WarrantyOverviewSectionView`（可嵌入片段）与 `WarrantyOverviewPageView`（独立推送页）、`WarrantyDetailView`、`WarrantyEditorSheetView`、`WarrantyBatchRegisterSheetView`、`WarrantyClaimEditorSheetView`、`AssetWarrantyPanelCard` 均为单一职责实现，无重复符号或双写冲突文件。
2. **Overview 首版边界保留**：`Hearth/Features/Overview/Presentation/OverviewShellView.swift` 已随全工程完成编译与依赖对齐验证（不与 `RootShellView`、`WarrantyOverviewPageView` 冲突），本步按边界约束保持其首版形态不变，全面总览仪表盘留至第 7 步展开。
3. **第四 Tab 壳视图收敛**：移除过渡期占位文件 `ProfileShellView.swift`，由 `ProfileFeatureModule` 统一装配 `DocumentVaultRootView`，完整承接皮肤/感官/设置/设计系统陈列室/示例数据控制工作台，并新增「文档金库」与「估值报告」两大核心业务工作区。

### 2. 「家庭文档库 + 资产估值」核心能力清单

| 子系统 | 已落地能力 | 核心类型 / 文件 |
| :--- | :--- | :--- |
| **沙盒加密金库与元数据** | 7 大文档分类（说明书 / 购置发票 / 保修卡 / 家庭保单 / 服务合同 / 现场照片 / 其他）、标题、归档日期、备注、关联资产/保修/维保日志；二进制原件通过 `FileSystemDocumentBinaryStore` 写入沙盒并启用 `.completeFileProtection`，自动计算 `SHA-256` 校验摘要并防御路径穿越。 | `DocumentRecordEntity`、`DocumentPersistenceRecord`、`SwiftDataDocumentRepository`、`FileSystemDocumentBinaryStore`、`DocumentVaultValidator` |
| **维保与保修双向回写闭环** | 归档、编辑/替换或删除文档时，自动同步维护 `MaintenanceLogEntity.attachmentDocumentIDs` 与 `WarrantyRecordEntity.linkedDocumentIDs`；支持从 `MaintenanceTaskDetailView` 历史时间轴一键归档发票/工单 PDF 并直接点击原件预览；支持 `AssetDetailView`、`WarrantyDetailView` 与 `GlobalSearchFrameworkView`（含 `hearth://document/record/<uuid>` 深链）一键预览与归档。 | `DocumentVaultService`、`MaintenanceViewModel.attachedDocuments(for:)`、`MaintenanceTaskDetailView`、`AssetDetailView`、`WarrantyDetailView` |
| **浏览分组、预览与替换** | 支持按类型 / 按资产 / 全部三种分组、关键字搜索（含备注与关联资产名）与多维排序；内嵌及全屏 `PDFKit` 原件预览、高清图片灯箱、临时分享 `ShareLink`、原件替换、蓝图凭证样单 PDF/JPG 合成及全链路可撤销/重做命令。 | `DocumentVaultQueryEngine`、`DocumentVaultCommands.swift`、`BlueprintPDFKitView`、`DocumentDetailView`、`DocumentEditorSheetView`、`BlueprintDocumentSampleGenerator` |
| **全生命周期 TCO 估值引擎** | 消费 `AssetValuationSummaryService`、维保日志费用与保修报修自付费（严禁跨层直连 `@Model`），以人民币「分」整数精度核算全屋与分房间/分资产 `TCO = (购入价 - 折旧残值) + 累计维保费 + 报修自付`、净值保留率及有效保修覆盖原值。 | `HouseholdValuationEngine`、`HouseholdInsuranceValuationReport`、`AssetTCOValuationItem`、`RoomTCOValuationBreakdown`、`AssetValuationExportSectionView` |
| **程序化蓝图 PDF 导出** | 零外部图片或字体素材依赖，纯 `UIGraphicsPDFRenderer` 渲染工业蓝图 A4 多页「家庭资产清册与估值清单」与「家庭保险估值与 TCO 报告」，支持 `PDFKit` 即时核验预览与原生 `ShareLink` 分享，并广播 `ValuationReportExportedEvent` 驱动多感官反馈。 | `BlueprintReportExporter`、`BlueprintPDFReportPreviewSheet`、`DocumentVaultSensoryObserver`、`DocumentVaultViewModel` |

### 3. 后续步骤（第 7 步：01 总览仪表盘、统计洞察、Widget 与 CloudKit）标准化接入点

| 下游消费模块 | 订阅的领域事件 | 消费的领域服务 / 接口契约 | 接入方式说明 |
| :--- | :--- | :--- | :--- |
| **01 总览仪表盘与统计洞察** | `DocumentArchivedEvent`、`DocumentUpdatedEvent`、`DocumentDeletedEvent`、`ValuationReportExportedEvent` | `AppDependencyContainer.householdValuationEngine.buildReport(...)`、`DocumentVaultQueryEngine.summarize(documents:)`、`HouseholdInsuranceValuationReport` | 1. 总览页直接注入 `HouseholdValuationEngine`（或消费 `AppExperienceState.dataRevision` 刷新），复用全屋 `totalResidualValue`、`totalTCO`、`insuredCoveredValue` 与分房间 TCO 分布，保持与文档金库导出报表 100% 口径一致；<br>2. 统计洞察图表可直接消费 `roomBreakdowns` 与 `assetItems` 绘图，严禁在 Presentation 层另写折旧或费用加总公式。 |
| **桌面 Widget / 快捷导出** | `DocumentArchivedEvent`、`ValuationReportExportedEvent` | `DocumentVaultQueryEngine.summarize(documents:)` + `hearth://document/record/<uuid>` 深链 | 在 App Group 轻量快照中投影归档文档总数、全屋估算残值与全生命周期 TCO；点击文档卡片通过 `AppExperienceState.handleDeepLink(_:)` 跳转「04 文档金库」直达详情。 |
| **CloudKit 同步** | —（持久化层透明同步） | `DocumentPersistenceRecord`（含 `linkedMaintenanceLogID`、`notes`、`archivedDate`、`updatedAt`） | 所有新增字段均为非可选带默认值或可选字段，无 `@Attribute(.unique)` 约束；沙盒二进制原件建议后续通过 `CKAsset` 按 `relativeStoragePath` 与 `checksumSHA256` 做增量同步与完整性校验。 |

---

## 八、资产估值与报告导出模块功能清单、口径说明与第 8 步接入点

### 1. 「资产估值与报告导出」核心能力清单

| 子系统 | 已落地能力 | 核心类型 / 文件 |
| :--- | :--- | :--- |
| **多口径估值策略族** | 复用既有 4 种折旧策略，新增多币种离线折算策略（内置 CNY/USD/EUR/GBP/HKD/JPY/AUD/CAD/SGD/TWD 共 10 种主流币种及未识别币种 `1:1` 披露回退）、品类通胀重置成本估算策略及 3 档保险保障系数策略（基础现值档 / 推荐重置档 / 充裕保障档）。 | `ICurrencyNormalizationStrategy`、`StaticCurrencyNormalizationStrategy`、`IReplacementCostStrategy`、`CategoryInflationReplacementStrategy`、`IInsuranceValuationStrategy`、`StandardInsuranceValuationStrategy`、`InsuranceCoverageTier` |
| **多维度完整估值引擎** | 输出取得成本、当前残值、累计折旧、重置成本、建议投保总额、维保/报修与全生命周期 TCO，支持**按房间 / 按品类 / 按去重后保修 5 态 / 按维保 4 档健康度**四维聚合，精确处理零价/赠品及跨币种边界。 | `IHouseholdValuationEngine`、`HouseholdValuationEngine`、`HouseholdInsuranceValuationReport`、`AssetTCOValuationItem`、`ValuationDocumentReference` |
| **估值快照落库与趋势服务** | 带时间戳将全屋总额与四维分布明细持久化至 SwiftData `ValuationSnapshotRecord`；支持时间窗过滤、历史趋势走势生成、可撤销快照定格与删除命令。 | `ValuationSnapshotEntity`、`ValuationSnapshotRecord`、`SwiftDataValuationSnapshotRepository`、`ValuationSnapshotService`、`CaptureValuationSnapshotCommand`、`DeleteValuationSnapshotCommand` |
| **CSV 与蓝图 PDF 双格式导出** | 1. **家庭资产清单 CSV**：23 列完整明细、UTF-8 BOM、RFC 4180 转义与电子表格公式注入防御，支持内嵌表格预览；<br>2. **家庭资产清单 PDF** & **保险估值报告 PDF**：纯 `UIGraphicsPDFRenderer` 工业蓝图排版，含建议投保总额横幅、多币种汇率口径披露、零价提醒、四维汇总、逐件明细及**独立「凭证附件引用页」与高值缺发票预警**。 | `AssetInventoryCSVExporter`、`BlueprintReportExporter`、`ExportedValuationArtifact`、`BlueprintExportFileDocument`、`BlueprintCSVPreviewView` |
| **双入口导出工作室与进度反馈** | 实装于「02 资产」Tab（`VAL-EXP` 卡片与新建菜单）及「04 文档金库与估值」工作台，打通「实时口径预览 → 分阶段进度反馈 → 内嵌 PDF/CSV 核验 → 系统分享面板 (`ShareLink`) + 存至“文件”App (`.fileExporter`)」全流程。 | `ValuationExportStudioSheetView`、`ValuationExportStudioViewModel`、`ValuationExportPhase`、`ValuationTrendChartCard`、`AssetValuationExportSectionView`、`AssetsLedgerRootView` |
| **领域事件与感官联动** | 快照定格（`ValuationSnapshotCapturedEvent`）、快照删除（`ValuationSnapshotDeletedEvent`）与报告导出（`ValuationReportExportedEvent`）统一接入 `DocumentVaultSensoryObserver` 触发机械触觉与合成音效。 | `HearthDomainEvents.swift`、`DocumentVaultSensoryObserver` |

### 2. 核心估值口径说明

| 口径名称 | 计算规则与边界处理 |
| :--- | :--- |
| **取得成本** | 取 `asset.purchasePrice` 经 `ICurrencyNormalizationStrategy` 折算至 `baseCurrencyCode` 后的整数“分”金额；`nil` 或 `minorUnits == 0` 资产记为 `0` 并计入 `zeroPricedAssetCount`。 |
| **当前残值** | 先按资产自身 `depreciationMethod`（直线/定率递减/双倍余额/零折旧）在原币种计算残值，再折算至基准币种并钳位在 `0...取得成本` 之间。 |
| **重置成本** | 零价/赠品返回 `0`；其他资产依据 `AssetCategory` 年化价格调整率（家电 `+2%`、水暖 `+3%`、家具 `+2.5%`、数码 `-5%`、车辆 `0%` 等）按持有年数复利调整并钳位在 `0.70...1.80`。 |
| **建议投保额** | 按 `InsuranceCoverageTier` 分档核算：基础现值档 = 当前残值；推荐重置档 = 大家电/水暖/家具取重置成本、数码取 `max(残值, 0.85×重置成本)`、车辆取残值、其余取 `max(残值, 0.90×重置成本)`；充裕保障档 = 推荐重置档 × `1.10`。 |
| **保修 5 态去重优先级** | 单件资产关联多条保修时，按 `extended(延保) > active(在保) > expiringSoon(临期) > expired(过期) > noWarranty(无保)` 取唯一最高状态归入保修汇总，杜绝重复计价。 |
| **维保 4 档健康度** | 过滤已暂停任务：无活跃维保计划 → `unscheduled`；存在逾期或过期未完成计划 → `overdue`；存在临期窗口内任务 → `attention`；其余按期 → `healthy`。 |

### 3. 第 8 步「01 总览仪表盘」标准化消费接入点

第 8 步开发「01 总览仪表盘」时，**严禁在视图层自行聚合 `@Model` 或重写折旧/重置公式**，统一通过 `AppDependencyContainer` 消费以下契约：

| 消费维度 | 推荐接口 / 属性 | 订阅刷新的领域事件 | 说明 |
| :--- | :--- | :--- | :--- |
| **一站式总览摘要** | `container.valuationSnapshotQueryService.buildOverviewDigest(includeArchived:baseCurrencyCode:insuranceTier:trendRange:)` | `ValuationSnapshotCapturedEvent`、`ValuationSnapshotDeletedEvent`、`AssetRegisteredEvent`、`AssetUpdatedEvent`、`AssetDeletedEvent` | 返回 `HouseholdValuationOverviewDigest`，一次获取实时报告 `liveReport`、最近快照 `latestSnapshot`、历史走势 `trendSummary`、净残值变动 `residualChangeSinceLastSnapshot` 及未估价/未投保/维保逾期三项预警计数。 |
| **历史走势图表** | `container.valuationSnapshotQueryService.buildTrendSeries(range:referenceDate:)` | `ValuationSnapshotCapturedEvent`、`ValuationSnapshotDeletedEvent` | 返回时间升序的 `ValuationTrendSummary`（含残值、重置成本、建议投保额采样点及区间涨跌幅）。 |
| **最近快照读取** | `container.valuationSnapshotQueryService.fetchLatestSnapshot()` | `ValuationSnapshotCapturedEvent` | 用于总览卡片直接展示上次盘点时间戳与对比差额。 |

---

## 九、总览仪表盘与统计洞察模块功能清单、图表组件规范与第 9/10 步接入点

### 1. 「01 总览驾驶舱 + 统计洞察」核心能力清单

| 子系统 | 已落地能力 | 核心类型 / 文件 |
| :--- | :--- | :--- |
| **跨五模块查询引擎** | 无状态领域查询引擎串联资产、房间、维保、保修、文档与第 7 步估值摘要，严格保证各口径数值 100% 一致；支持全空库安全边界与多币种（含外币折算 CNY）精确到分。 | `OverviewQueryEngine`、`IOverviewQueryService`、`OverviewQueryService`、`OverviewDashboardProjection` |
| **驾驶舱核心卡片** | **家庭资产估值卡（`FIG.A1`）**：支持残值 / 重置成本 / 建议投保 / 全周期 TCO 四口径切换、投保档位切换、取得成本与折旧保留率展示、快照时间戳与上期差额、一键定格快照及直达导出工作室；<br>**今日/本周统一待办（`FIG.A2`）**：聚合维保逾期/今日/本周、保修临期与文档临期/过期，支持来源分段与时间窗芯片筛选，点击深链直达详情页；<br>**家庭系统健康度（`FIG.A3`）**：维保履约率/保修覆盖率/文档齐备率三重同心环仪表盘 + 综合评分 + 各模块直达入口。 | `OverviewDashboardViewModel`、`OverviewShellView`、`OverviewValuationCardView`、`OverviewTodoFeedCardView`、`OverviewHealthCardView`、`OverviewEmptyOnboardingView` |
| **统计洞察（纯自绘）** | **估值趋势图（`FIG.A4`）**：消费快照时间序列绘制残值实线面积与重置成本虚线，支持 `30D / 90D / 1Y / ALL` 时间范围切换，无快照与单点快照均自动展示实时估值基线回退引导；<br>**支出分析（`FIG.A5`）**：汇总购入支出 + 维保耗材 + 维修费用，支持 `按时间 / 按品类 / 按房间` 与 `近6月 / 近12月 / 全周期` 多维切换；<br>**结构分布（`FIG.A6`）**：品类分布与房间分布自绘环形图，全零价赠品资产自动回退件数占比。 | `OverviewTrendInsightCardView`、`OverviewExpenseInsightCardView`、`OverviewDistributionInsightCardView` |
| **事件驱动与全局深链** | 订阅五大模块共 32 类领域事件的 `OverviewEventRefreshObserver`（120ms 防抖合流自动重算），配合下拉刷新与顶栏手刷校准；统一全应用路由枚举 `HearthDeepLink` 与 `AppExperienceState.navigate(to:)` + `RootShellView` 全局导出工作室抽屉。 | `OverviewEventRefreshObserver`、`HearthDeepLink`、`AppExperienceState`、`RootShellView` |

### 2. 设计系统自绘图表组件规范（`Hearth/DesignSystem/Components/Charts/`）

严禁引入任何第三方图表库，所有图表组件必须完全基于原生 SwiftUI `Canvas` + `BlueprintColorTokens` / `BlueprintTypographyTokens` / `BlueprintSpacingTokens` / `hearthSensory` 实现，并同步陈列于 `DesignSystemShowcaseView`：

| 图表组件 | 渲染原语与视觉规范 | 交互、感官与边界兜底 | 通用值对象模型 |
| :--- | :--- | :--- | :--- |
| **`BlueprintAreaTrendChart`** | 4 档水平虚线网格、右上/右下等宽极值刻度、渐变面积填充、主折线实线 + 可选次对比虚线与 X 轴首中末标尺。 | 点击画布（`SpatialTapGesture`，不阻断纵向滚动）定位最近采样节点并触发 `.dialStep`；0 点时绘制实时基线虚线；1 点居中渲染不除零。 | `BlueprintAreaSeriesPoint`、`BlueprintChartTone` |
| **`BlueprintStackedBarChart`** | 支持 `.verticalStacked`（纵向多段堆叠柱）与 `.horizontalStacked`（横向排序分摊条），带选中高亮框与统一图例条。 | 点击柱体或分组行高亮读数条并触发 `.dialStep`；空数据或全 0 金额安全展示虚线工程空态。 | `BlueprintBarGroup`、`BlueprintBarSegment` |
| **`BlueprintDonutDistributionChart`** | 24 分度外圈刻度短线、2.4° 扇区间隙圆弧、选中切片加粗高亮与其余扇区降不透明度对比，中心自适应显示总额或选中切片占比。 | 点击右侧图例切换焦点切片并触发 `.dialStep`；所有切片金额为 0 但存在件数占比时按 `shareRatio` 绘环。 | `BlueprintDonutSlice` |
| **`BlueprintConcentricHealthRings`** | 12 分度外圈工程校准点、最多 3 层同心虚线轨道 + 渐进圆弧扫描（适配 `accessibilityReduceMotion`）与环心 `SYS-IDX` 综合分读数。 | 纯状态驱动，进度值严格钳位 `0.0...1.0` 防止越界溢出。 | `BlueprintHealthRingItem` |

### 3. 全局统一深链路由表（`HearthDeepLink`）

| 路由枚举用例 | 标准化 `hearth://` URL | 目标工作台 / 动作 |
| :--- | :--- | :--- |
| `.overview` | `hearth://overview` | 切换「01 总览」驾驶舱 |
| `.assetsTab` / `.asset(id:)` | `hearth://assets` / `hearth://asset/record/<uuid>` | 切换「02 资产台账」并按需直达资产详情 |
| `.maintenanceTab` / `.maintenanceTask(id:)` | `hearth://maintenance` / `hearth://maintenance/task/<uuid>` | 切换「03 维保」并按需直达维保任务详情 |
| `.warrantyOverview` / `.warrantyRecord(id:)` | `hearth://warranty/overview` / `hearth://warranty/record/<uuid>` | 打开独立保修总览页或直达指定保修档案详情 |
| `.documentVaultTab` / `.documentRecord(id:)` | `hearth://documents` / `hearth://document/record/<uuid>` | 切换「04 文档金库」并按需直达文档预览详情 |
| `.valuationExportStudio(kind:)` | `hearth://valuation/export?kind=insurance\|inventoryPDF\|inventoryCSV` | 在根导航壳直接弹出「资产估值与报告导出工作室」 |

### 4. 第 9 步（快捷指令 / Share Extension）与第 10 步（WidgetKit / Live Activity）接入点

第 9 步与第 10 步严禁跨层读取 SwiftData `@Model` 或在 Extension 中重写估值/待办计算逻辑，统一通过以下契约消费第 8 步总览聚合结果：

| 消费目标 | 推荐消费接口 / 载荷 | 触发刷新时机与传输方式 | 深度跳转方式 |
| :--- | :--- | :--- | :--- |
| **第 9 步：快捷指令（App Intents）** | `container.overviewQueryService.buildWidgetSnapshotPayload(baseCurrencyCode:insuranceTier:maxTodos:)` 与 `container.valuationSnapshotQueryService.buildOverviewDigest(...)` | App Intents 响应「查询我家资产值多少」「查看今日维保待办」「定格估值快照」时调用只读服务或 `CaptureValuationSnapshotCommand`，返回结构化摘要与 `OverviewWidgetSnapshotDTO`。 | 返回或打开 `HearthDeepLink` 对应 URL，由 `AppExperienceState.handleDeepLink(_:)` 完成界面直达。 |
| **第 9 步：Share Extension 快速归档** | 写入待导入队列后触发 `DocumentArchivedEvent`，或直接通过 `hearth://documents` / `hearth://document/record/<uuid>` 唤起主 App 预览。 | 宿主激活后 `OverviewEventRefreshObserver` 自动收到事件并刷新健康度「文档齐备率」与临期文档待办。 | 使用 `HearthDeepLink.documentRecord(id:)` 唤醒文档详情页。 |
| **第 10 步：桌面 Widget / 锁屏小组件** | `OverviewWidgetSnapshotDTO`（`Codable` 纯 JSON 结构：含 `totalResidualDisplay`、`recommendedInsuredDisplay`、`healthScore`、`urgentTodoCount`、`topTodos: [OverviewWidgetTodoEntry]`） | 宿主每次触发 `OverviewEventRefreshObserver` 或退到后台时，将 `buildWidgetSnapshotPayload(maxTodos: 3)` JSON 写入 App Group 共享容器并调用 `WidgetCenter.shared.reloadAllTimelines()`。 | 每张 Widget 卡片或待办行直接绑定 `entry.deepLinkURLString`（`hearth://maintenance/task/<uuid>` / `hearth://warranty/record/<uuid>` / `hearth://document/record/<uuid>` / `hearth://valuation/export?kind=insurance`），点击通过 `HearthApp.onOpenURL` → `AppExperienceState.handleDeepLink(_:)` 精准落地。 |
