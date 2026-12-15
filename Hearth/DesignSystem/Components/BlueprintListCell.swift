import SwiftUI

/// 【职责说明】：工程清单列表单元格组件，提供图纸索引编码、图标铭牌、主副标题、尾部读数/印章及虚线底分隔。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，统一替换系统默认 `List` 单元格外观。
public struct BlueprintListCell: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let indexCode: String?
    private let systemImage: String?
    private let title: String
    private let subtitle: String?
    private let metaCode: String?
    private let trailingValue: String?
    private let badgeText: String?
    private let badgeTone: TechnicalBadge.Tone
    private let showsChevron: Bool
    private let showsDivider: Bool
    private let onTap: (() -> Void)?

    /// 【业务意图】：构造一条结构化蓝图列表条目。
    /// 【边界条件】：所有附属元素均为可选；`onTap` 非空时激活阻尼按压反馈与感官调度。
    /// 【副作用说明】：点击触发感官反馈并执行外部回调。
    public init(
        indexCode: String? = nil,
        systemImage: String? = nil,
        title: String,
        subtitle: String? = nil,
        metaCode: String? = nil,
        trailingValue: String? = nil,
        badgeText: String? = nil,
        badgeTone: TechnicalBadge.Tone = .neutral,
        showsChevron: Bool = true,
        showsDivider: Bool = true,
        onTap: (() -> Void)? = nil
    ) {
        self.indexCode = indexCode
        self.systemImage = systemImage
        self.title = title
        self.subtitle = subtitle
        self.metaCode = metaCode
        self.trailingValue = trailingValue
        self.badgeText = badgeText
        self.badgeTone = badgeTone
        self.showsChevron = showsChevron
        self.showsDivider = showsDivider
        self.onTap = onTap
    }

    /// 【业务意图】：渲染单元格结构并按需绑定交互按钮。
    /// 【边界条件】：最小行高保证移动端 48pt 以上易点按区域。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let motion = theme.makeMotion()
        if let onTap {
            Button {
                sensory.emit(.buttonTap)
                onTap()
            } label: {
                rowContent
            }
            .buttonStyle(
                MechanicalPressButtonStyle(
                    springAnimation: motion.mechanicalSnap.animation(reduceMotion: reduceMotion)
                )
            )
        } else {
            rowContent
        }
    }

    @ViewBuilder
    private var rowContent: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: spacing.sm) {
                if let systemImage {
                    ZStack {
                        RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                            .fill(colors.recessedSurface.opacity(0.8))
                        RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                            .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                        Image(systemName: systemImage)
                            .font(.system(size: BlueprintIconScale.compact.rawValue, weight: .semibold))
                            .foregroundStyle(colors.blueprintInk)
                    }
                    .frame(width: 34, height: 34)
                } else if let indexCode {
                    Text(indexCode)
                        .font(typo.technicalCode)
                        .foregroundStyle(colors.hearthCopper)
                        .frame(minWidth: 32)
                        .padding(.vertical, 6)
                        .background(colors.hearthCopperWash)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(typo.bodyStrong)
                        .foregroundStyle(colors.blueprintInk)
                        .lineLimit(1)

                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(typo.captionText)
                            .foregroundStyle(colors.mutedInk)
                            .lineLimit(1)
                    }

                    if let metaCode, !metaCode.isEmpty {
                        Text(metaCode)
                            .font(typo.microStamp)
                            .foregroundStyle(colors.mutedInk.opacity(0.85))
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: spacing.xs)

                VStack(alignment: .trailing, spacing: 4) {
                    if let trailingValue, !trailingValue.isEmpty {
                        Text(trailingValue)
                            .font(typo.monoBody)
                            .fontWeight(.semibold)
                            .foregroundStyle(colors.blueprintInk)
                            .lineLimit(1)
                    }
                    if let badgeText {
                        TechnicalBadge(badgeText, tone: badgeTone)
                    }
                }

                if showsChevron && onTap != nil {
                    Image(systemName: HearthSymbolCatalog.Action.chevronRight)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(colors.mutedInk)
                }
            }
            .padding(.vertical, spacing.sm)
            .frame(minHeight: 48)
            .contentShape(Rectangle())

            if showsDivider {
                Canvas { context, size in
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: 0.5))
                    path.addLine(to: CGPoint(x: size.width, y: 0.5))
                    context.stroke(
                        path,
                        with: .color(colors.hairlineBorder),
                        style: StrokeStyle(lineWidth: spacing.hairlineWidth, dash: [4, 3])
                    )
                }
                .frame(height: 1)
            }
        }
    }
}
