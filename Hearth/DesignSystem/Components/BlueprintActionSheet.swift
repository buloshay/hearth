import SwiftUI

/// 【职责说明】：底部动作面板单条操作描述模型。
/// 【设计模式】：命令描述值对象 (Command Descriptor)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintSheetAction: Identifiable, Sendable {
    /// 操作极性角色。
    public enum Role: Sendable {
        /// 普通蓝图操作。
        case standard
        /// 高亮推荐铜色操作。
        case primary
        /// 红铅笔警示破坏性操作。
        case destructive
    }

    /// 唯一标识。
    public let id: UUID
    /// 等宽前缀编码。
    public let code: String
    /// 主标题。
    public let title: String
    /// 副说明文字。
    public let subtitle: String?
    /// SF Symbols 图标名。
    public let systemImage: String
    /// 语义角色。
    public let role: Role
    /// 点击后是否自动收起抽屉。
    public let dismissOnTap: Bool
    /// 动作回调。
    public let handler: @MainActor @Sendable () -> Void

    /// 【业务意图】：构造一条底部工程动作面板的选项描述。
    /// 【边界条件】：回调闭包要求 `@MainActor @Sendable` 以适配 Swift 6 严格并发。
    /// 【副作用说明】：无副作用。
    public init(
        id: UUID = UUID(),
        code: String,
        title: String,
        subtitle: String? = nil,
        systemImage: String,
        role: Role = .standard,
        dismissOnTap: Bool = true,
        handler: @escaping @MainActor @Sendable () -> Void
    ) {
        self.id = id
        self.code = code
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.role = role
        self.dismissOnTap = dismissOnTap
        self.handler = handler
    }
}

/// 【职责说明】：底部工程动作面板规格对象，替代系统默认 `confirmationDialog` 灰色表单。
/// 【设计模式】：规格对象 (Specification) + 装饰器模式消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与开闭原则(OCP)。
public struct BlueprintActionSheetSpec: Identifiable, Sendable {
    /// 唯一标识。
    public let id: UUID
    /// 工程图号标签。
    public let sheetCode: String
    /// 面板衬线标题。
    public let title: String
    /// 面板说明文字。
    public let message: String?
    /// 动作清单。
    public let actions: [BlueprintSheetAction]
    /// 取消按钮文案。
    public let cancelTitle: String

    /// 【业务意图】：构建底部工程动作面板规格。
    /// 【边界条件】：建议动作条目不超过 6 项以保障单屏可读性。
    /// 【副作用说明】：无副作用。
    public init(
        id: UUID = UUID(),
        sheetCode: String,
        title: String,
        message: String? = nil,
        actions: [BlueprintSheetAction],
        cancelTitle: String = "收起面板"
    ) {
        self.id = id
        self.sheetCode = sheetCode
        self.title = title
        self.message = message
        self.actions = actions
        self.cancelTitle = cancelTitle
    }
}

/// 【职责说明】：纯自建工程硫酸纸底部动作面板容器，支持弹簧进出、下拉手势关闭、门栓拖拽柄及四角定位线。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 装饰器宿主。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintActionSheetModifier: ViewModifier {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Binding private var item: BlueprintActionSheetSpec?
    @State private var dragOffsetY: CGFloat = 0

    /// 【业务意图】：绑定可选 `BlueprintActionSheetSpec` 构造底部抽屉宿主。
    /// 【边界条件】：非空时覆盖当前视图并阻断底层背景点击。
    /// 【副作用说明】：弹出时触发 `.sheetOpen` 触觉与阻尼滑音。
    public init(item: Binding<BlueprintActionSheetSpec?>) {
        self._item = item
    }

    /// 【业务意图】：在目标视图上叠加半透明暗幕与硫酸纸动作面板。
    /// 【边界条件】：支持点击遮罩或向下拖动超过 72pt 自动收起。
    /// 【副作用说明】：操作执行前按配置自动收起面板。
    public func body(content: Content) -> some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()

        ZStack(alignment: .bottom) {
            content

            if let spec = item {
                colors.scrimOverlay
                    .ignoresSafeArea()
                    .onTapGesture {
                        dismissSheet()
                    }
                    .transition(.opacity)
                    .zIndex(940)

                VStack(alignment: .leading, spacing: spacing.sm) {
                    // 门栓抓取柄
                    HStack {
                        Spacer()
                        RoundedRectangle(cornerRadius: 2)
                            .fill(colors.mutedInk.opacity(0.45))
                            .frame(width: 40, height: 4)
                        Spacer()
                    }
                    .padding(.top, spacing.xs)

                    HStack(spacing: spacing.xs) {
                        TechnicalBadge(spec.sheetCode, tone: .copper)
                        Spacer()
                        Button {
                            dismissSheet()
                        } label: {
                            Image(systemName: HearthSymbolCatalog.Action.close)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(colors.mutedInk)
                                .frame(width: 30, height: 30)
                                .background(colors.recessedSurface)
                                .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("关闭面板")
                    }

                    Text(spec.title)
                        .font(typo.sectionTitle)
                        .foregroundStyle(colors.blueprintInk)

                    if let message = spec.message, !message.isEmpty {
                        Text(message)
                            .font(typo.captionText)
                            .foregroundStyle(colors.mutedInk)
                    }

                    Rectangle()
                        .fill(colors.hairlineBorder)
                        .frame(height: spacing.hairlineWidth)

                    VStack(spacing: spacing.xs) {
                        ForEach(spec.actions) { action in
                            actionRow(action, colors: colors, typo: typo, spacing: spacing)
                        }
                    }

                    TactileActionButton(
                        code: "ESC",
                        title: spec.cancelTitle,
                        systemImage: "chevron.down",
                        variant: .ghostInk,
                        size: .compact
                    ) {
                        dismissSheet()
                    }
                    .padding(.top, spacing.xxs)
                }
                .padding(.horizontal, spacing.md)
                .padding(.bottom, spacing.lg)
                .background(
                    UnevenRoundedRectangle(
                        topLeadingRadius: spacing.sheetRadius,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: spacing.sheetRadius,
                        style: .continuous
                    )
                    .fill(colors.elevatedVellum)
                    .ignoresSafeArea(edges: .bottom)
                )
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: spacing.sheetRadius,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: spacing.sheetRadius,
                        style: .continuous
                    )
                    .strokeBorder(colors.hairlineBorder, lineWidth: spacing.technicalStrokeWidth)
                    .ignoresSafeArea(edges: .bottom)
                )
                .decorated(by: theme.makeElevationDecorator(level: .modal))
                .offset(y: max(0, dragOffsetY))
                .gesture(
                    DragGesture(minimumDistance: 6)
                        .onChanged { value in
                            dragOffsetY = max(0, value.translation.height)
                        }
                        .onEnded { value in
                            if value.translation.height > 72 {
                                dismissSheet()
                            } else {
                                withAnimation(motion.drawerSpring.animation(reduceMotion: reduceMotion)) {
                                    dragOffsetY = 0
                                }
                            }
                        }
                )
                .transition(BlueprintTransitions.blueprintSheetSlide(reduceMotion: reduceMotion))
                .zIndex(950)
                .onAppear {
                    dragOffsetY = 0
                    sensory.emit(.sheetOpen)
                }
            }
        }
        .animation(motion.drawerSpring.animation(reduceMotion: reduceMotion), value: item?.id)
    }

    /// 渲染单行动作项。
    private func actionRow(
        _ action: BlueprintSheetAction,
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let variant: TactileActionButton.Variant
        let event: SensoryInteractionEvent
        switch action.role {
        case .standard:
            variant = .blueprintOutline
            event = .buttonTap
        case .primary:
            variant = .primaryCopper
            event = .primaryAction
        case .destructive:
            variant = .destructiveAlert
            event = .destructive
        }

        return TactileActionButton(
            code: action.code,
            title: action.subtitle.map { "\(action.title) · \($0)" } ?? action.title,
            systemImage: action.systemImage,
            variant: variant,
            sensoryEvent: event
        ) {
            if action.dismissOnTap {
                item = nil
            }
            action.handler()
        }
    }

    private func dismissSheet() {
        sensory.emit(.buttonTap)
        dragOffsetY = 0
        item = nil
    }
}

public extension View {
    /// 【业务意图】：挂载自建底部工程动作面板。
    /// 【边界条件】：通过可选 `BlueprintActionSheetSpec` 绑定驱动显隐。
    /// 【副作用说明】：显示时阻断下方背景手势。
    func blueprintActionSheet(item: Binding<BlueprintActionSheetSpec?>) -> some View {
        modifier(BlueprintActionSheetModifier(item: item))
    }
}
