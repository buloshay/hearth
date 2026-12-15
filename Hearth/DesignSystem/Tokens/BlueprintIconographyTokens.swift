import SwiftUI

/// 【职责说明】：统一工程图标尺寸标尺枚举，保证全应用 SF Symbols 与矢量徽记视觉重心一致。
/// 【设计模式】：值对象枚举 (Value Object Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum BlueprintIconScale: CGFloat, CaseIterable, Sendable {
    /// 微型技术角标图标（11pt）。
    case micro = 11
    /// 按钮/标签内紧凑图标（14pt）。
    case compact = 14
    /// 列表单元格与卡片标准图标（18pt）。
    case standard = 18
    /// 功能板块入口图标（24pt）。
    case feature = 24
    /// 空状态或首启引导主视觉图标（34pt）。
    case hero = 34
}

/// 【职责说明】：领域模型与交互动作的语义化图标目录与中文名称字典，禁止在视图层散落硬编码系统图标名。
/// 【设计模式】：目录外观 / 映射表 (Catalog Facade)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public enum HearthSymbolCatalog {
    /// 常用通用系统操作图标常量。
    public enum Action {
        public static let search = "magnifyingglass"
        public static let settings = "slider.horizontal.3"
        public static let add = "plus.square"
        public static let close = "xmark"
        public static let chevronRight = "chevron.right"
        public static let refresh = "arrow.clockwise"
        public static let clear = "trash"
        public static let check = "checkmark.seal"
        public static let alert = "exclamationmark.triangle"
        public static let info = "info.circle"
        public static let spark = "sparkles"
        public static let edit = "pencil"
        public static let photo = "photo.on.rectangle.angled"
        public static let copy = "doc.on.doc"
        public static let undo = "arrow.uturn.backward"
        public static let sort = "arrow.up.arrow.down"
        public static let filter = "line.3.horizontal.decrease.circle"
        public static let roomManage = "square.stack.3d.up"
        public static let archive = "archivebox"
        public static let tag = "tag"
    }

    /// 供新建/编辑房间选择的精选室内空间 SF Symbols 图标集。
    public static let roomIconCandidates: [String] = [
        "sofa",
        "sink",
        "bed.double",
        "shower",
        "washer",
        "car",
        "deskclock",
        "refrigerator",
        "tv",
        "lamp.floor",
        "cabinet",
        "books.vertical",
        "sun.max",
        "leaf",
        "wrench.and.screwdriver",
        "square.dashed"
    ]

    /// 【业务意图】：返回房间分类对应的标准符号名称。
    /// 【边界条件】：覆盖 `RoomCategory` 全部分支。
    /// 【副作用说明】：无副作用。
    public static func symbol(for category: RoomCategory) -> String {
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

    /// 【业务意图】：返回房间分类的中文展示名称。
    /// 【边界条件】：覆盖 `RoomCategory` 全部分支。
    /// 【副作用说明】：无副作用。
    public static func label(for category: RoomCategory) -> String {
        switch category {
        case .livingRoom: return "客厅起居"
        case .kitchen: return "厨房设备"
        case .bedroom: return "卧室静区"
        case .bathroom: return "卫浴水暖"
        case .utility: return "阳台机房"
        case .garage: return "车库车位"
        case .study: return "书房工位"
        case .other: return "其他空间"
        }
    }

    /// 【业务意图】：返回资产分类对应的标准符号名称。
    /// 【边界条件】：覆盖 `AssetCategory` 全部分支。
    /// 【副作用说明】：无副作用。
    public static func symbol(for category: AssetCategory) -> String {
        switch category {
        case .appliance: return "refrigerator"
        case .homeSystem: return "dial.medium"
        case .electronics: return "desktopcomputer"
        case .furniture: return "chair.lounge"
        case .vehicle: return "car.side"
        case .botanical: return "leaf"
        case .tool: return "wrench.and.screwdriver"
        case .other: return "cube.box"
        }
    }

    /// 【业务意图】：返回资产分类的中文展示名称。
    /// 【边界条件】：覆盖 `AssetCategory` 全部分支。
    /// 【副作用说明】：无副作用。
    public static func label(for category: AssetCategory) -> String {
        switch category {
        case .appliance: return "家用电器"
        case .homeSystem: return "水电暖通"
        case .electronics: return "数码设备"
        case .furniture: return "家具灯具"
        case .vehicle: return "出行车辆"
        case .botanical: return "绿植园艺"
        case .tool: return "应急工具"
        case .other: return "其他资产"
        }
    }

    /// 【业务意图】：返回文档归档类型对应的标准符号名称。
    /// 【边界条件】：覆盖 `DocumentKind` 全部分支。
    /// 【副作用说明】：无副作用。
    public static func symbol(for kind: DocumentKind) -> String {
        switch kind {
        case .manual: return "book.closed"
        case .invoice: return "doc.plaintext"
        case .warrantyPolicy: return "shield.checkered"
        case .insurancePolicy: return "shield.lefthalf.filled"
        case .contract: return "signature"
        case .renovationDrawing: return "ruler"
        case .photo: return "camera.viewfinder"
        case .other: return "doc"
        }
    }

    /// 【业务意图】：返回文档归档类型的中文名称。
    /// 【边界条件】：覆盖 `DocumentKind` 全部分支。
    /// 【副作用说明】：无副作用。
    public static func label(for kind: DocumentKind) -> String {
        switch kind {
        case .manual: return "说明书"
        case .invoice: return "购置发票"
        case .warrantyPolicy: return "保修凭证"
        case .insurancePolicy: return "家庭保单"
        case .contract: return "服务合同"
        case .renovationDrawing: return "装修图纸"
        case .photo: return "现场照片"
        case .other: return "其他附件"
        }
    }

    /// 【业务意图】：返回维保任务状态对应的工程状态码与中文名称。
    /// 【边界条件】：覆盖 `MaintenanceTaskState` 全部分支。
    /// 【副作用说明】：无副作用。
    public static func display(for state: MaintenanceTaskState) -> (label: String, code: String) {
        switch state {
        case .scheduled: return ("已排期", "SCHED")
        case .dueSoon: return ("即将到期", "DUE SOON")
        case .overdue: return ("已逾期", "OVERDUE")
        case .completed: return ("已完成", "DONE")
        case .paused: return ("已暂停", "PAUSED")
        }
    }

    /// 【业务意图】：返回资产生命周期状态对应的中文标签。
    /// 【边界条件】：覆盖 `AssetLifecycleState` 全部分支。
    /// 【副作用说明】：无副作用。
    public static func label(for state: AssetLifecycleState) -> String {
        switch state {
        case .inService: return "在役使用"
        case .underMaintenance: return "检修维护"
        case .inStorage: return "封存闲置"
        case .retired: return "已退役"
        }
    }

    /// 【业务意图】：返回资产生命周期状态对应的蓝图印章短码与语义极性。
    /// 【边界条件】：覆盖 `AssetLifecycleState` 全部分支。
    /// 【副作用说明】：无副作用。
    public static func badgeInfo(for state: AssetLifecycleState) -> (label: String, tone: TechnicalBadge.Tone) {
        switch state {
        case .inService: return ("在役", .patina)
        case .underMaintenance: return ("待维保", .copper)
        case .inStorage: return ("封存闲置", .brass)
        case .retired: return ("已退役", .alert)
        }
    }

    /// 【业务意图】：返回保修状态对应的工程状态码与中文名称。
    /// 【边界条件】：覆盖 `WarrantyCoverageState` 全部五态分支。
    /// 【副作用说明】：无副作用。
    public static func display(for state: WarrantyCoverageState) -> (label: String, code: String) {
        switch state {
        case .active: return ("在保中", "ACTIVE")
        case .expiringSoon: return ("临期预警", "EXPIRING")
        case .expired: return ("已过期", "EXPIRED")
        case .extended: return ("延保中", "EXTENDED")
        case .noWarranty: return ("无保修", "NONE")
        }
    }

    /// 【业务意图】：返回保修保障类型对应的中文名称。
    /// 【边界条件】：覆盖 `WarrantyCoverageType` 全部分支。
    /// 【副作用说明】：无副作用。
    public static func label(for coverageType: WarrantyCoverageType) -> String {
        switch coverageType {
        case .manufacturerStandard: return "原厂整机"
        case .coreComponent: return "核心部件"
        case .extendedPlan: return "延保计划"
        case .homeInsurance: return "家财附险"
        }
    }

    /// 【业务意图】：返回保修保障类型对应的 SF Symbols 图标名。
    /// 【边界条件】：覆盖 `WarrantyCoverageType` 全部分支。
    /// 【副作用说明】：无副作用。
    public static func symbol(for coverageType: WarrantyCoverageType) -> String {
        switch coverageType {
        case .manufacturerStandard: return "shield.checkered"
        case .coreComponent: return "cpu"
        case .extendedPlan: return "shield.lefthalf.filled.badge.checkmark"
        case .homeInsurance: return "house.lodge"
        }
    }
}

/// 【职责说明】：纯矢量绘制的蓝图十字靶心准星微标，用于角标装饰与校准指示。
/// 【设计模式】：基础矢量图形组件 (Vector Graphic Primitive)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintCrosshairMark: View {
    private let color: Color
    private let size: CGFloat

    /// 【业务意图】：构造指定颜色与尺寸的十字准星标。
    /// 【边界条件】：`size` 钳位最小 `8pt`。
    /// 【副作用说明】：无副作用。
    public init(color: Color, size: CGFloat = 14) {
        self.color = color
        self.size = max(8, size)
    }

    /// 【业务意图】：绘制同心圆环与十字准星线。
    /// 【边界条件】：不拦截手势命中。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        Canvas { context, canvasSize in
            let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
            let radius = min(canvasSize.width, canvasSize.height) * 0.34
            var circle = Path()
            circle.addEllipse(in: CGRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            ))
            context.stroke(circle, with: .color(color), lineWidth: 1.0)

            var cross = Path()
            cross.move(to: CGPoint(x: center.x, y: 0))
            cross.addLine(to: CGPoint(x: center.x, y: canvasSize.height))
            cross.move(to: CGPoint(x: 0, y: center.y))
            cross.addLine(to: CGPoint(x: canvasSize.width, y: center.y))
            context.stroke(cross, with: .color(color.opacity(0.8)), lineWidth: 0.9)
        }
        .frame(width: size, height: size)
        .allowsHitTesting(false)
    }
}

/// 【职责说明】：纯矢量建筑制图房屋剖面插画，展现「工业蓝图 × 温暖家居」核心视觉隐喻，零位图版权依赖。
/// 【设计模式】：复合矢量插画组件 (Vector Illustration)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintDraftingHouseIllustration: View {
    @Environment(\.hearthTheme) private var theme
    private let animateBeacon: Bool
    @State private var pulseExpanded: Bool = false

    /// 【业务意图】：构造工程房屋平面/立面蓝图矢量插图。
    /// 【边界条件】：支持关闭脉冲动画以适配静态截图或减弱动态效果。
    /// 【副作用说明】：无副作用。
    public init(animateBeacon: Bool = true) {
        self.animateBeacon = animateBeacon
    }

    /// 【业务意图】：绘制房屋外轮廓、尺寸标注引线、炉火铜心节点与方格辅助线。
    /// 【边界条件】：自适应明暗主题色板。
    /// 【副作用说明】：启用呼吸脉冲时驱动轻量化隐式循环动画。
    public var body: some View {
        let colors = theme.makeColors()

        ZStack {
            Canvas { context, size in
                let w = size.width
                let h = size.height
                let padX = w * 0.14
                let roofPeak = CGPoint(x: w * 0.5, y: h * 0.14)
                let leftEave = CGPoint(x: padX, y: h * 0.40)
                let rightEave = CGPoint(x: w - padX, y: h * 0.40)
                let baseLeft = CGPoint(x: padX + w * 0.06, y: h * 0.84)
                let baseRight = CGPoint(x: w - padX - w * 0.06, y: h * 0.84)

                // 延伸制图辅助延长线
                var guides = Path()
                guides.move(to: CGPoint(x: padX * 0.35, y: h * 0.84))
                guides.addLine(to: CGPoint(x: w - padX * 0.35, y: h * 0.84))
                guides.move(to: CGPoint(x: w * 0.5, y: h * 0.05))
                guides.addLine(to: CGPoint(x: w * 0.5, y: h * 0.93))
                context.stroke(
                    guides,
                    with: .color(colors.hairlineBorder),
                    style: StrokeStyle(lineWidth: 0.75, dash: [4, 3])
                )

                // 建筑外墙与斜坡屋顶主线条
                var house = Path()
                house.move(to: leftEave)
                house.addLine(to: roofPeak)
                house.addLine(to: rightEave)
                house.move(to: CGPoint(x: baseLeft.x, y: leftEave.y - 4))
                house.addLine(to: baseLeft)
                house.addLine(to: baseRight)
                house.addLine(to: CGPoint(x: baseRight.x, y: rightEave.y - 4))
                context.stroke(house, with: .color(colors.blueprintInk), lineWidth: 1.75)

                // 内部房间分隔线（一楼 / 二楼 / 中心管道井）
                var interior = Path()
                let midY = h * 0.62
                interior.move(to: CGPoint(x: baseLeft.x, y: midY))
                interior.addLine(to: CGPoint(x: baseRight.x, y: midY))
                interior.move(to: CGPoint(x: w * 0.42, y: h * 0.40))
                interior.addLine(to: CGPoint(x: w * 0.42, y: h * 0.84))
                context.stroke(interior, with: .color(colors.mutedInk.opacity(0.6)), lineWidth: 1.0)

                // 右下角尺寸标高引线
                var dim = Path()
                let dimX = w - padX * 0.45
                dim.move(to: CGPoint(x: dimX, y: h * 0.40))
                dim.addLine(to: CGPoint(x: dimX, y: h * 0.84))
                dim.move(to: CGPoint(x: dimX - 4, y: h * 0.40))
                dim.addLine(to: CGPoint(x: dimX + 4, y: h * 0.40))
                dim.move(to: CGPoint(x: dimX - 4, y: h * 0.84))
                dim.addLine(to: CGPoint(x: dimX + 4, y: h * 0.84))
                context.stroke(dim, with: .color(colors.agedBrass), lineWidth: 1.0)

                // 关键节点小圆点
                for pt in [roofPeak, leftEave, rightEave, baseLeft, baseRight] {
                    let dot = Path(ellipseIn: CGRect(x: pt.x - 2.5, y: pt.y - 2.5, width: 5, height: 5))
                    context.fill(dot, with: .color(colors.blueprintInk))
                }
            }

            // 中心暖炉 Hearth 核心节点（铜色呼吸标记）
            Circle()
                .stroke(colors.hearthCopper.opacity(pulseExpanded ? 0.12 : 0.48), lineWidth: 1.5)
                .frame(width: pulseExpanded ? 36 : 22, height: pulseExpanded ? 36 : 22)
                .offset(x: -14, y: 12)

            Circle()
                .fill(colors.hearthCopper)
                .frame(width: 10, height: 10)
                .offset(x: -14, y: 12)
        }
        .onAppear {
            guard animateBeacon else { return }
            withAnimation(.easeInOut(duration: 1.9).repeatForever(autoreverses: true)) {
                pulseExpanded = true
            }
        }
    }
}
