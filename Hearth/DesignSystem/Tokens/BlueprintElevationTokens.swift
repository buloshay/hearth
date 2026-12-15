import CoreGraphics

/// 【职责说明】：定义工程制图层级阴影深度等级，区分平铺底图、标准图板卡片、浮起控件与模态弹窗层级。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum BlueprintElevationLevel: String, CaseIterable, Sendable {
    /// 贴合底图，零投影。
    case flat
    /// 标准制图卡片层（克制微弱硬阴影）。
    case drafted
    /// 悬停或交互高亮控件层。
    case lifted
    /// 悬浮导航栏与 Toast 浮层。
    case floating
    /// 居中模态对话框与底部工程抽屉层。
    case modal
}

/// 【职责说明】：阴影几何投影规格值对象，封装透明倍率、模糊半径与偏移向量。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintShadowSpec: Hashable, Sendable {
    /// 相对于 `colors.elevationShadow` 的透明强度倍率。
    public let opacityMultiplier: Double
    /// 阴影模糊扩散半径（pt）。
    public let radius: CGFloat
    /// 水平偏移量（pt）。
    public let offsetX: CGFloat
    /// 垂直偏移量（pt）。
    public let offsetY: CGFloat

    /// 【业务意图】：构造投影规格对象。
    /// 【边界条件】：`radius` 与 `opacityMultiplier` 均钳位为非负值。
    /// 【副作用说明】：无副作用。
    public init(opacityMultiplier: Double, radius: CGFloat, offsetX: CGFloat, offsetY: CGFloat) {
        self.opacityMultiplier = max(0, opacityMultiplier)
        self.radius = max(0, radius)
        self.offsetX = offsetX
        self.offsetY = offsetY
    }
}

/// 【职责说明】：纸张肌理与制图机械边框材质参数集合。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintMaterialSpec: Hashable, Sendable {
    /// 纸张纤维斜纹透明强度（`0.0...0.15`）。
    public let paperGrainOpacity: Double
    /// 蓝图背景方格线宽（pt）。
    public let gridLineWidth: CGFloat
    /// 卡片四角 L 形定位准星臂长（pt）。
    public let cornerTickLength: CGFloat
    /// 金属/胶木控件外框内嵌缝隙宽度（pt）。
    public let bezelInset: CGFloat

    /// 【业务意图】：构造材质物理参数规范。
    /// 【边界条件】：参数自动钳位至合理视觉区间。
    /// 【副作用说明】：无副作用。
    public init(
        paperGrainOpacity: Double = 0.028,
        gridLineWidth: CGFloat = 0.75,
        cornerTickLength: CGFloat = 8,
        bezelInset: CGFloat = 2
    ) {
        self.paperGrainOpacity = min(max(0, paperGrainOpacity), 0.15)
        self.gridLineWidth = max(0.5, gridLineWidth)
        self.cornerTickLength = min(max(4, cornerTickLength), 16)
        self.bezelInset = max(0, bezelInset)
    }
}

/// 【职责说明】：汇总各海拔层级阴影规格与图纸材质规范的设计令牌家族。
/// 【设计模式】：抽象工厂模式 (Abstract Factory) 的质感与海拔产品族。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public struct BlueprintElevationTokens: Sendable {
    /// 各海拔对应的阴影映射字典。
    public let shadows: [BlueprintElevationLevel: BlueprintShadowSpec]
    /// 纸张与金属材质参数。
    public let material: BlueprintMaterialSpec

    /// 【业务意图】：构造阴影与材质令牌集合。
    /// 【边界条件】：若某层级未在字典声明，读取时安全回退零投影。
    /// 【副作用说明】：无副作用。
    public init(
        shadows: [BlueprintElevationLevel: BlueprintShadowSpec],
        material: BlueprintMaterialSpec = BlueprintMaterialSpec()
    ) {
        self.shadows = shadows
        self.material = material
    }

    /// 【业务意图】：按海拔等级查询对应投影规格。
    /// 【边界条件】：缺失键时安全返回零阴影。
    /// 【副作用说明】：纯字典查询，无副作用。
    public func shadow(for level: BlueprintElevationLevel) -> BlueprintShadowSpec {
        shadows[level] ?? BlueprintShadowSpec(opacityMultiplier: 0, radius: 0, offsetX: 0, offsetY: 0)
    }

    /// 【业务意图】：默认「工业蓝图 × 温暖家居」阴影与材质方案（制图板风格，克制清晰不浮夸）。
    /// 【边界条件】：无前置条件。
    /// 【副作用说明】：无副作用。
    public static let industrialWarm = BlueprintElevationTokens(
        shadows: [
            .flat: BlueprintShadowSpec(opacityMultiplier: 0.0, radius: 0, offsetX: 0, offsetY: 0),
            .drafted: BlueprintShadowSpec(opacityMultiplier: 0.45, radius: 4, offsetX: 0, offsetY: 2),
            .lifted: BlueprintShadowSpec(opacityMultiplier: 0.72, radius: 8, offsetX: 0, offsetY: 4),
            .floating: BlueprintShadowSpec(opacityMultiplier: 0.95, radius: 14, offsetX: 0, offsetY: 6),
            .modal: BlueprintShadowSpec(opacityMultiplier: 1.25, radius: 22, offsetX: 0, offsetY: 12)
        ],
        material: BlueprintMaterialSpec(
            paperGrainOpacity: 0.028,
            gridLineWidth: 0.75,
            cornerTickLength: 8,
            bezelInset: 2
        )
    )
}
