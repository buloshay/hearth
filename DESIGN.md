# Hearth · 家档 — 原创设计系统规范（DESIGN.md）

> **设计语言**：「工业蓝图 × 温暖家居」（Industrial Blueprint × Warm Home）  
> **技术基线**：纯 SwiftUI（iOS 17+ / Swift 6 严格并发），零第三方 UI 组件库、零位图版权素材、零外部音频素材。

---

## 一、设计语言定位与原则

「Hearth · 家档」将家庭视为一套需要长期测绘、巡检与妥善保存的精密系统。视觉语言刻意回避千篇一律的系统白底圆角列表与默认灰色控件，融合两层质感：

1. **工业蓝图（Industrial Blueprint）**：24pt 制图方格底纹、十字定位准星、四角 L 形角标线、`0.75pt` 极细结构线、`SHEET A-01` 等宽图号铭牌、机械拨杆与游标刻度尺。
2. **温暖家居（Warm Home）**：亚麻工程纸与硫酸描图纸底色、温暖衬线标题、暖陶土铜强调焦点、陈旧黄铜估值色与氧化铜绿健康标。

---

## 二、设计令牌（Design Tokens）总表

### 1. 色彩令牌与内置三套主题（`BlueprintColorTokens`）

所有颜色均通过 `BlueprintColorTokens.adaptiveColor(...)` 随系统 `UIUserInterfaceStyle` 实时自适应，严禁在业务视图中硬编码十六进制色值。

| 语义令牌 | 角色说明 | 默认：亚麻暖铜 (`industrial.warm`) 亮 / 暗 | 扩展 1：经典蓝晒 (`cyanotype.midnight`) 亮 / 暗 | 扩展 2：暖木工坊 (`studio.timber`) 亮 / 暗 |
| :--- | :--- | :--- | :--- | :--- |
| `draftingCanvas` | 主画布方格底纸 | `#F4EFE6` / `#0F1C2E` | `#EBF1F7` / `#0A1524` | `#F6F0E6` / `#191613` |
| `vellumSurface` | 硫酸纸卡片表面 | `#FCF9F2` / `#16263D` | `#F7FAFD` / `#112238` | `#FDF9F3` / `#231F1B` |
| `elevatedVellum` | 抽屉/弹窗高架表面 | `#FFFDF8` / `#1B2F4A` | `#FFFFFF` / `#162C47` | `#FFFCF7` / `#2B2621` |
| `recessedSurface` | 凹槽/读数/输入底 | `#EAE3D5` / `#1D314D` | `#DCE6F1` / `#182E4A` | `#EBE1D3` / `#2D2823` |
| `blueprintInk` | 主结构墨水与正文 | `#1B365D` / `#F2ECE1` | `#123257` / `#E9F1FA` | `#2C2520` / `#F1E8DC` |
| `mutedInk` | 辅助刻度与次级文案 | `#52647A` / `#9FB1C7` | `#4A6380` / `#91A9C4` | `#6B6057` / `#AFA294` |
| `hearthCopper` | 主强调（炉火暖铜） | `#C85A32` / `#E07148` | `#1E65A6` / `#4DA3E8` | `#B84A27` / `#E06D48` |
| `agedBrass` | 次强调（陈旧黄铜） | `#B5893D` / `#D2A95B` | `#B8862D` / `#E2B65C` | `#A67B33` / `#CFA252` |
| `patinaGreen` | 健康/在保/完成态 | `#3B6E5C` / `#5EA88E` | `#2F7468` / `#55B8A6` | `#486E50` / `#70A87B` |
| `redPencilAlert` | 逾期/临期/高危警示 | `#B33A3A` / `#E06565` | `#C1403D` / `#EE726F` | `#AD3434` / `#DC6262` |
| `gridLine` | 背景方格网线 | `6.5%` / `7.5%` | `7.5%` / `8.5%` | `6.0%` / `6.5%` |
| `hairlineBorder` | `0.75pt` 极细边框 | `18%` / `22%` | `20%` / `24%` | `18%` / `22%` |

此外包含 `hearthCopperWash`、`agedBrassWash`、`patinaGreenWash`、`redPencilWash`、`inverseInk`、`scrimOverlay`、`elevationShadow`、`skeletonBase`、`skeletonHighlight`。

### 2. 排版标尺令牌（`BlueprintTypographyTokens`）

全部基于 iOS 原生 `.serif`、`.monospaced` 与 `.default` 字族构建：

| 令牌名 | 规格 | 用途 |
| :--- | :--- | :--- |
| `heroTitle` | 32pt Bold Serif | 引导主标题与全屏宣言 |
| `sheetTitle` | 26pt Semibold Serif | 图纸页眉主标题（`BlueprintPageHeader`） |
| `sectionTitle` | 17pt Semibold Serif | 蓝图卡片与抽屉/弹窗标题 |
| `cardTitle` | 16pt Semibold Serif | 次级条目标题 |
| `metricLarge` | 30pt Bold MonospacedDigit | 大尺寸仪表盘主数值 |
| `metricDisplay` | 24pt Bold MonospacedDigit | `MetricReadout` 与 `BlueprintProgressRing` 中心读数 |
| `bodyStrong` | 14pt Semibold Default | 列表项主标题、开关标题 |
| `bodyText` | 14pt Regular Default | 标准正文与说明 |
| `monoBody` | 13pt Regular Monospaced | 序列号、路径、尾部金额读数 |
| `captionText` | 12pt Regular Default | 副标题与辅助说明 |
| `technicalCode` | 11pt Medium Monospaced | `SHEET A-01`、`FIG.01`、状态印章 |
| `tabLabel` | 11pt Medium Default | 底部 `BlueprintTabBar` 导航标签 |
| `microStamp` | 10pt Bold Monospaced | 芯片前缀码、旋钮/滑块微标 |

### 3. 间距、圆角、阴影与材质规范（`BlueprintSpacingTokens` & `BlueprintElevationTokens`）

- **4pt 工程模数**：`xxs = 4`、`xs = 8`、`sm = 12`、`md = 16`、`lg = 24`、`xl = 32`、`xxl = 44`
- **背景蓝图网格**：`blueprintMajorGrid = 24pt`、`blueprintMinorGrid = 6pt`
- **描边线宽**：`hairlineWidth = 0.75pt`、`technicalStrokeWidth = 1.25pt`
- **几何圆角（克制硬朗）**：`sharpRadius = 2pt`、`cardRadius = 6pt`、`controlRadius = 8pt`、`sheetRadius = 14pt`、`pillRadius = 999pt`
- **最小触控热区**：`minTouchTarget = 44pt`
- **海拔阴影层级（`BlueprintElevationLevel`）**：`.flat`（0）、`.drafted`（radius 4 / y 2）、`.lifted`（radius 8 / y 4）、`.floating`（radius 14 / y 6）、`.modal`（radius 22 / y 12）
- **材质规范（`BlueprintMaterialSpec`）**：`paperGrainOpacity = 0.028`、`gridLineWidth = 0.75`、`cornerTickLength = 8`、`bezelInset = 2`

### 4. 图标与图形语言规范（`BlueprintIconographyTokens`）

- **统一尺度（`BlueprintIconScale`）**：`micro (11pt)`、`compact (14pt)`、`standard (18pt)`、`feature (24pt)`、`hero (34pt)`
- **语义符号目录（`HearthSymbolCatalog`）**：集中映射 `RoomCategory`、`AssetCategory`、`DocumentKind`、`MaintenanceTaskState`、`WarrantyCoverageState` 与通用动作图标及中文标签。
- **纯矢量图元**：`BlueprintCrosshairMark`（十字准星靶标）、`BlueprintDraftingHouseIllustration`（带尺寸标高线与炉火节点脉冲的建筑房屋蓝图剖面）。

---

## 三、视觉装饰器（Decorators）

所有装饰器实现 `IViewDecorator`（`ViewModifier`），支持通过 `.decorated(by:)` 链式叠加：

| 装饰器 | 职责 |
| :--- | :--- |
| `BlueprintGridDecorator` | 底层全屏 `Canvas` 绘制 24pt 方格底纹与 96pt 十字定位点 |
| `ArchitecturalFrameDecorator` | `0.75pt` 卡片边框 + 四角暖铜 L 形准星角标 |
| `WarmPaperGrainDecorator` | `14pt` 间距斜向轻量化纤维纸纹叠加（不拦截点击） |
| `BlueprintElevationDecorator` | 根据 `BlueprintElevationLevel` 映射克制工程投影 |

---

## 四、自建非标控件清单与用法

设计系统共提供 **22 个纯自建控件**（全部读取 `@Environment(\.hearthTheme)` 与 `@Environment(\.hearthSensory)`，内置阻尼动效与触觉/声学挂点）：

| 编号 | 组件名称 | 类别 | 核心特性与用法要点 |
| :---: | :--- | :--- | :--- |
| 01 | `TactileActionButton` | 按钮 | 支持 `.primaryCopper` / `.blueprintOutline` / `.ghostInk` / `.destructiveAlert` 与 `.compact` / `.regular` / `.large` |
| 02 | `BlueprintCard` | 卡片 | 带图号铭牌、`TechnicalBadge`、纸纹与四角定位框，支持 `onTap` 阻尼按压态 |
| 03 | `BlueprintListCell` | 列表单元格 | 左图号/图标槽、主副标题、`metaCode`、尾部数值/印章与虚线底分隔 |
| 04 | `BlueprintSegmentedControl` | 分段控件 | 泛型 `SelectionValue`，共享几何滑动游标块 + `.tabSwitch` 感官反馈 |
| 05 | `BlueprintToggleSwitch` | 机械开关 | I/O 刻度拨杆外框 + 三道防滑纹金属滑块 + `.toggleSwitch` 咔哒声效与震动 |
| 06 | `BlueprintSlider` | 游标滑块 | 24 分度尺 `Canvas` + 准星滑块，跨格触发 `.dialStep` 棘轮微响与震动 |
| 07 | `BlueprintRotaryKnob` | 精密旋钮 | 270° 径向刻度 + 滚花金属指针，支持拖拽微调、跨格棘轮反馈与双击归零 |
| 08 | `BlueprintProgressRing` | 进度环 | 12 分度点 + 虚线参考轨 + `gaugeSweep` 扫描圆弧 + 等宽中心读数 |
| 09 | `BlueprintLinearGauge` | 线性仪表 | 10 等分分格条 + 红铅笔警戒阈值线 + 语义极性填充 |
| 10 | `TechnicalBadge` | 工程印章徽章 | `.neutral` / `.copper` / `.patina` / `.brass` / `.alert`，支持虚线框、图标与脉冲圆点 |
| 11 | `BlueprintTagChip` | 筛选标签芯片 | 等宽编号 + 图标 + 选中铜色反色 + 阻尼回弹 |
| 12 | `BlueprintEmptyStateView` | 空状态缺省页 | 十字准星矢量插图 + 虚线图框 + 主/次 `TactileActionButton` 引导 |
| 13 | `BlueprintSkeletonBlock` / `Card` / `List` | 骨架屏 | 自适应脉冲呼吸占位，支持系统 `Reduce Motion` 静止降级 |
| 14 | `BlueprintToastBanner` & `BlueprintToastCenter` | 全局 Toast | 顶部悬浮弹出、自动计时队列替换、上滑手势快速消除 |
| 15 | `BlueprintBanner` | 页内横幅 | 左竖色条、技术角标、可选快捷行动链与收起关闭 |
| 16 | `BlueprintActionSheetModifier` | 底部动作面板 | 半透明蓝墨遮罩、门栓拖拽柄、下拉超过 72pt 消除、支持标准/主推/破坏性角色 |
| 17 | `BlueprintDialogModifier` | 工程确认对话框 | 居中双框弹窗、四角准星、缩放弹簧转场与破坏性警告震音 |
| 18 | `BlueprintSearchBar` | 自建搜索框 | 凹槽硫酸纸背景、焦距铜框切换动画、清空钮与取消按钮 |
| 19 | `BlueprintPageHeader` | 图纸页眉 | 图号行、衬线大标题、右侧工具区插槽及 `Canvas` 比例刻度分割线 |
| 20 | `BlueprintTabBar` | 底部导航栏 | 等宽序号 `01..04`、铜色共享元素游标与红点警示角标 |
| 21 | `MetricReadout` | 指标读数器 | 等宽数字不抖动、`unit` 角标与趋势 `footnote` |
| 22 | `BlueprintPullToRefreshScrollView` | 下拉刷新容器 | 自动预留底部安全区并在刷新结束时触发 `.refreshComplete` 锁定反馈 |

### 典型组合示例

```swift
BlueprintCard(figureCode: "FIG.01", title: "示例校准面板", badgeText: "LIVE", badgeTone: .patina) {
    VStack(spacing: 12) {
        BlueprintToggleSwitch(code: "SW", title: "开启感官反馈", isOn: $enabled)
        BlueprintSlider(code: "SLD", title: "主音量", value: $volume, in: 0...100, step: 5, unitLabel: "%")
        TactileActionButton(code: "OK", title: "保存标定", systemImage: "checkmark.seal", variant: .primaryCopper) {
            toastCenter.show(code: "SAVED", message: "参数已锁定", tone: .success)
        }
    }
}
```

---

## 五、动效与多感官反馈规范

### 1. 弹簧参数库（`BlueprintMotionTokens`）

| 场景 | `response` | `dampingFraction` | 减弱动态降级 |
| :--- | :---: | :---: | :--- |
| `mechanicalSnap`（按钮/芯片/开关） | `0.22` | `0.72` | `easeInOut(0.16s)` |
| `cursorGlide`（Tab/分段/步骤滑动） | `0.28` | `0.78` | `easeInOut(0.16s)` |
| `drawerSpring`（底部面板/对话框） | `0.36` | `0.84` | `easeInOut(0.16s)` |
| `dialDetent`（旋钮/滑块棘轮） | `0.16` | `0.68` | `easeInOut(0.16s)` |
| `gaugeSweep`（进度环/线性仪表） | `0.65` | `0.86` | `easeInOut(0.16s)` |
| `toastFloat`（顶部 Toast 弹出） | `0.32` | `0.80` | `easeInOut(0.16s)` |

所有组件均监听 `@Environment(\.accessibilityReduceMotion)`，当系统开启「减弱动态效果」时自动切换为 `.opacity` 转场或 `0.16s` 平滑收敛，避免位移眩晕。

### 2. 触觉策略族与低延迟合成音效池

- **触觉策略族（`HapticProfileKind`）**：
  - `mechanicalCrisp`：`IosHapticFeedbackStrategy`（UIKit Taptic Engine 调校）
  - `coreHapticsPrecision`：`CoreHapticsMechanicalStrategy`（`CHHapticEngine` 双瞬态锐度包络，模拟器或不支持设备自动回退 `IosHapticFeedbackStrategy`）
  - `gentle`：`GentleHapticFeedbackStrategy`
  - `silent`：`NoOpHapticFeedbackStrategy`
- **低延迟合成音效池（`LowLatencySynthesizedAudioPool`）**：
  - 通过 `MechanicalWaveformSynthesizer` 在内存中以数学衰减正弦波实时合成 8 种 `SoundCue`（18ms~180ms，44.1kHz PCM，幅值严格限幅 `[-1.0, 1.0]`），借助 4 节点轮转 `AVAudioPlayerNode` 池实现滑块/旋钮快速拖动零阻塞复音叠加。

---

## 六、开放封闭主题扩展指南（OCP）

新增一套主题皮肤无需修改任何现有控件或业务视图代码，仅需两步：

1. 新建遵循 `IBlueprintThemeFactory` 的结构体：
   ```swift
   public struct HighContrastDraftThemeFactory: IBlueprintThemeFactory {
       public let themeID = "highcontrast.draft"
       public let themeName = "HighContrastDraft"
       public let displayName = "高对比制图"
       public let subtitle = "极高墨线对比度 · 无障碍增强"
       // 实现 makeColors(), makeTypography(), makeSpacing(), makeCanvasGridDecorator(), makeFrameDecorator()
   }
   ```
2. 在组装期向 `BlueprintThemeRegistry` 注册即可自动出现在「设置页」皮肤列表中并支持持久化切换：
   ```swift
   themeRegistry.register(HighContrastDraftThemeFactory())
   ```
