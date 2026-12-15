import SwiftUI

/// 【职责说明】：居中工程蓝图确认对话框规格模型，替代系统默认 `.alert` 白底弹窗。
/// 【设计模式】：规格对象模式 (Specification)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintDialogSpec: Identifiable, Sendable {
    /// 唯一标识。
    public let id: UUID
    /// 工程图号编码（例如 `"DLG-01"`）。
    public let code: String
    /// 弹窗衬线标题。
    public let title: String
    /// 说明正文。
    public let message: String
    /// 确认按钮标题。
    public let confirmTitle: String
    /// 确认按钮前缀编码。
    public let confirmCode: String
    /// 确认按钮是否为危险破坏性动作。
    public let isDestructive: Bool
    /// 取消按钮标题。
    public let cancelTitle: String
    /// 确认回调。
    public let onConfirm: @MainActor @Sendable () -> Void

    /// 【业务意图】：构造工程确认对话框规格。
    /// 【边界条件】：默认展示双按钮（确认 + 取消）。
    /// 【副作用说明】：无副作用。
    public init(
        id: UUID = UUID(),
        code: String,
        title: String,
        message: String,
        confirmTitle: String = "确认执行",
        confirmCode: String = "OK",
        isDestructive: Bool = false,
        cancelTitle: String = "取消",
        onConfirm: @escaping @MainActor @Sendable () -> Void
    ) {
        self.id = id
        self.code = code
        self.title = title
        self.message = message
        self.confirmTitle = confirmTitle
        self.confirmCode = confirmCode
        self.isDestructive = isDestructive
        self.cancelTitle = cancelTitle
        self.onConfirm = onConfirm
    }
}

/// 【职责说明】：居中硫酸纸蓝图确认对话框修饰器，配备四角定位标、双线边框、缩放弹簧转场及破坏性预警感官反馈。
/// 【设计模式】：装饰器模式 (Decorator / `ViewModifier`)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintDialogModifier: ViewModifier {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Binding private var item: BlueprintDialogSpec?

    /// 【业务意图】：绑定可选 `BlueprintDialogSpec` 构造居中对话框宿主。
    /// 【边界条件】：非空时以模态层形式居中显示。
    /// 【副作用说明】：展示时触发对应感官提示。
    public init(item: Binding<BlueprintDialogSpec?>) {
        self._item = item
    }

    /// 【业务意图】：渲染蓝图弹窗视图树与暗幕遮罩。
    /// 【边界条件】：支持高危状态显示红铅笔边框与警告声效。
    /// 【副作用说明】：确认后自动收起弹窗并执行 `onConfirm`。
    public func body(content: Content) -> some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()

        ZStack {
            content

            if let spec = item {
                colors.scrimOverlay
                    .ignoresSafeArea()
                    .onTapGesture {
                        sensory.emit(.buttonTap)
                        item = nil
                    }
                    .transition(.opacity)
                    .zIndex(970)

                VStack(alignment: .leading, spacing: spacing.sm) {
                    HStack {
                        TechnicalBadge(
                            spec.code,
                            tone: spec.isDestructive ? .alert : .copper,
                            showsDot: true
                        )
                        Spacer()
                        BlueprintCrosshairMark(
                            color: spec.isDestructive ? colors.redPencilAlert : colors.hearthCopper,
                            size: 16
                        )
                    }

                    Text(spec.title)
                        .font(typo.sectionTitle)
                        .foregroundStyle(colors.blueprintInk)

                    Text(spec.message)
                        .font(typo.bodyText)
                        .foregroundStyle(colors.mutedInk)
                        .fixedSize(horizontal: false, vertical: true)

                    Rectangle()
                        .fill(colors.hairlineBorder)
                        .frame(height: spacing.hairlineWidth)

                    HStack(spacing: spacing.sm) {
                        TactileActionButton(
                            code: "NO",
                            title: spec.cancelTitle,
                            systemImage: HearthSymbolCatalog.Action.close,
                            variant: .blueprintOutline,
                            size: .compact
                        ) {
                            item = nil
                        }

                        TactileActionButton(
                            code: spec.confirmCode,
                            title: spec.confirmTitle,
                            systemImage: spec.isDestructive ? HearthSymbolCatalog.Action.clear : HearthSymbolCatalog.Action.check,
                            variant: spec.isDestructive ? .destructiveAlert : .primaryCopper,
                            size: .compact,
                            sensoryEvent: spec.isDestructive ? .destructive : .primaryAction
                        ) {
                            item = nil
                            spec.onConfirm()
                        }
                    }
                }
                .padding(spacing.lg)
                .frame(maxWidth: 340)
                .background(
                    RoundedRectangle(cornerRadius: spacing.cardRadius + 2, style: .continuous)
                        .fill(colors.elevatedVellum)
                )
                .decorated(by: WarmPaperGrainDecorator(grainColor: colors.blueprintInk, opacity: 0.03))
                .decorated(by: theme.makeFrameDecorator())
                .decorated(by: theme.makeElevationDecorator(level: .modal))
                .padding(.horizontal, spacing.lg)
                .transition(BlueprintTransitions.technicalModalScale(reduceMotion: reduceMotion))
                .zIndex(980)
                .onAppear {
                    sensory.emit(spec.isDestructive ? .warning : .sheetOpen)
                }
            }
        }
        .animation(motion.drawerSpring.animation(reduceMotion: reduceMotion), value: item?.id)
    }
}

public extension View {
    /// 【业务意图】：挂载纯自建工程居中对话框。
    /// 【边界条件】：通过可选 `BlueprintDialogSpec` 绑定驱动显隐。
    /// 【副作用说明】：显示时屏蔽底层点击。
    func blueprintDialog(item: Binding<BlueprintDialogSpec?>) -> some View {
        modifier(BlueprintDialogModifier(item: item))
    }
}
