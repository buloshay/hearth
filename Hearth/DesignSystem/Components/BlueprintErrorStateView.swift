import SwiftUI

/// 【职责说明】：工程蓝图异常/加载失败诊断态视图，提供红铅笔警告图元、错误码与重试按钮。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct BlueprintErrorStateView: View {
    @Environment(\.hearthTheme) private var theme

    private let errorCode: String
    private let title: String
    private let message: String
    private let retryTitle: String
    private let onRetry: () -> Void

    /// 【业务意图】：构造工程错误诊断缺省页。
    /// 【边界条件】：始终展示主重试操作按钮。
    /// 【副作用说明】：点击重试透传至外部回调。
    public init(
        errorCode: String = "ERR-IO",
        title: String = "读取本地台账失败",
        message: String,
        retryTitle: String = "重新校准读取",
        onRetry: @escaping () -> Void
    ) {
        self.errorCode = errorCode
        self.title = title
        self.message = message
        self.retryTitle = retryTitle
        self.onRetry = onRetry
    }

    /// 【业务意图】：渲染带红铅笔警示准星与虚线框的错误提示面板。
    /// 【边界条件】：自适应明暗模式对比度。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        VStack(spacing: spacing.md) {
            ZStack {
                Circle()
                    .stroke(colors.redPencilAlert.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .frame(width: 72, height: 72)

                BlueprintCrosshairMark(color: colors.redPencilAlert.opacity(0.45), size: 62)

                Image(systemName: HearthSymbolCatalog.Action.alert)
                    .font(.system(size: BlueprintIconScale.feature.rawValue, weight: .semibold))
                    .foregroundStyle(colors.redPencilAlert)
            }

            VStack(spacing: spacing.xs) {
                TechnicalBadge(errorCode, tone: .alert, showsDot: true)

                Text(title)
                    .font(typo.sectionTitle)
                    .foregroundStyle(colors.blueprintInk)
                    .multilineTextAlignment(.center)

                Text(message)
                    .font(typo.captionText)
                    .foregroundStyle(colors.mutedInk)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            TactileActionButton(
                code: "RETRY",
                title: retryTitle,
                systemImage: HearthSymbolCatalog.Action.refresh,
                variant: .primaryCopper,
                action: onRetry
            )
        }
        .padding(spacing.lg)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous)
                .fill(colors.vellumSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous)
                .strokeBorder(colors.redPencilAlert.opacity(0.55), style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
        )
    }
}
