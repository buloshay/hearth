import SwiftUI

/// 【职责说明】：纯自建导航栏描述项值对象，解耦导航栏视觉控件与具体业务功能模块类型。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循依赖倒置原则(DIP)与接口隔离原则(ISP)。
public struct BlueprintTabItemDescriptor: Identifiable, Hashable, Sendable {
    /// 对应逻辑标识字符串。
    public let id: String
    /// 序号标签（例如 `"01"`）。
    public let indexCode: String
    /// 导航栏展示标题（例如 `"总览"`）。
    public let title: String
    /// SF Symbols 图标名。
    public let iconSystemName: String
    /// 可选右上角提醒计数（例如待处理预警数量）。
    public let badgeCount: Int?

    /// 【业务意图】：构建导航标签条目描述。
    /// 【边界条件】：图标名应为 iOS 17+ 可用的标准符号名。
    /// 【副作用说明】：无副作用。
    public init(
        id: String,
        indexCode: String,
        title: String,
        iconSystemName: String,
        badgeCount: Int? = nil
    ) {
        self.id = id
        self.indexCode = indexCode
        self.title = title
        self.iconSystemName = iconSystemName
        self.badgeCount = badgeCount
    }
}

/// 【职责说明】：纯自建「工业蓝图 × 温暖家居」底部机械游标导航栏，彻底替代系统默认 `TabView` 灰色栏。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)，可容纳任意数量已注册 Tab 条目。
public struct BlueprintTabBar: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var cursorNamespace

    private let items: [BlueprintTabItemDescriptor]
    private let selectedID: String
    private let onSelect: (String) -> Void

    /// 【业务意图】：构造自定义底部工程游标导航栏。
    /// 【边界条件】：`items` 建议包含 4~5 个标签以保持 iPhone 竖屏最佳单手触达面积。
    /// 【副作用说明】：点击项通过 `onSelect` 回调外发，不直接修改外部状态。
    public init(
        items: [BlueprintTabItemDescriptor],
        selectedID: String,
        onSelect: @escaping (String) -> Void
    ) {
        self.items = items
        self.selectedID = selectedID
        self.onSelect = onSelect
    }

    /// 【业务意图】：渲染带顶部刻度线、等宽序号角标、警示计数器与弹簧铜色定位游标的底部导航区。
    /// 【边界条件】：自动适配底部 Home Indicator 安全区与系统减弱动态效果。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()

        VStack(spacing: 0) {
            Rectangle()
                .fill(colors.hairlineBorder)
                .frame(height: spacing.technicalStrokeWidth)

            HStack(spacing: spacing.xxs) {
                ForEach(items) { item in
                    let isSelected = item.id == selectedID
                    Button {
                        if !isSelected {
                            onSelect(item.id)
                        }
                    } label: {
                        VStack(spacing: 3) {
                            ZStack(alignment: .top) {
                                if isSelected {
                                    RoundedRectangle(cornerRadius: 1.5)
                                        .fill(colors.hearthCopper)
                                        .frame(width: 24, height: 2.5)
                                        .blueprintSharedElement(id: "TabCursor", in: cursorNamespace)
                                } else {
                                    Color.clear.frame(width: 24, height: 2.5)
                                }
                            }
                            .padding(.bottom, 2)

                            HStack(spacing: 3) {
                                Text(item.indexCode)
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundStyle(isSelected ? colors.hearthCopper : colors.mutedInk.opacity(0.7))

                                ZStack(alignment: .topTrailing) {
                                    Image(systemName: item.iconSystemName)
                                        .font(.system(size: 14, weight: isSelected ? .semibold : .regular))
                                        .foregroundStyle(isSelected ? colors.hearthCopper : colors.mutedInk)

                                    if let badge = item.badgeCount, badge > 0 {
                                        Circle()
                                            .fill(colors.redPencilAlert)
                                            .frame(width: 6, height: 6)
                                            .offset(x: 4, y: -2)
                                    }
                                }
                            }

                            Text(item.title)
                                .font(typo.tabLabel)
                                .fontWeight(isSelected ? .semibold : .regular)
                                .foregroundStyle(isSelected ? colors.blueprintInk : colors.mutedInk)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, spacing.xs)
                        .background(
                            RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                                .fill(isSelected ? colors.hearthCopperWash : Color.clear)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("tab.\(item.id)")
                    .accessibilityLabel("\(item.indexCode) \(item.title)")
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
            }
            .padding(.horizontal, spacing.sm)
            .padding(.top, spacing.xxs)
            .padding(.bottom, spacing.xs)
        }
        .background(colors.vellumSurface.opacity(0.96).ignoresSafeArea(edges: .bottom))
        .decorated(by: theme.makeElevationDecorator(level: .floating))
        .animation(motion.cursorGlide.animation(reduceMotion: reduceMotion), value: selectedID)
    }
}
