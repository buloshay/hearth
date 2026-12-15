import SwiftUI

/// 【职责说明】：保修凭证与报修照片异步缩略图组件，直接复用 `WarrantyViewModel` 的沙盒缩略图缓存。
/// 【设计模式】：展示组件模式 (Presentational Component)。
/// 【设计原则】：遵循单一职责原则(SRP)与 Swift 6 并发安全。
public struct WarrantyProofPhotoPlateView: View {
    @Environment(\.hearthTheme) private var theme

    private let photo: AssetPhotoReference
    private let viewModel: WarrantyViewModel
    private let width: CGFloat
    private let height: CGFloat
    private let onTap: (() -> Void)?

    @State private var imageData: Data?

    /// 【业务意图】：构造保修/报修凭证缩略图卡片。
    /// 【边界条件】：图片缺失时渲染带图注的蓝图占位相框。
    /// 【副作用说明】：`.task(id:)` 异步读取沙盒缓存。
    public init(
        photo: AssetPhotoReference,
        viewModel: WarrantyViewModel,
        width: CGFloat = 112,
        height: CGFloat = 84,
        onTap: (() -> Void)? = nil
    ) {
        self.photo = photo
        self.viewModel = viewModel
        self.width = width
        self.height = height
        self.onTap = onTap
    }

    /// 【业务意图】：渲染凭证图像缩略图与底部说明标签。
    /// 【边界条件】：可点击触发大图查看或删除操作。
    /// 【副作用说明】：异步加载图像字节。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        Button {
            onTap?()
        } label: {
            ZStack(alignment: .bottomLeading) {
                if let imageData, let uiImage = UIImage(data: imageData) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: width, height: height)
                        .clipped()
                } else {
                    ZStack {
                        colors.recessedSurface
                        Image(systemName: HearthSymbolCatalog.Action.photo)
                            .font(.system(size: 18, weight: .light))
                            .foregroundStyle(colors.mutedInk)
                    }
                    .frame(width: width, height: height)
                }

                if !photo.caption.isEmpty {
                    Text(photo.caption)
                        .font(typo.microStamp)
                        .foregroundStyle(colors.inverseInk)
                        .lineLimit(1)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(colors.blueprintInk.opacity(0.74))
                }
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
            )
        }
        .buttonStyle(MechanicalPressButtonStyle())
        .task(id: photo.id) {
            imageData = await viewModel.loadThumbnailData(for: photo)
        }
    }
}

/// 【职责说明】：保修凭证/报修照片全屏蓝图灯箱查看器。
/// 【设计模式】：展示模态组件 (Modal Preview)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct WarrantyPhotoLightboxView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.dismiss) private var dismiss

    private let photo: AssetPhotoReference
    private let title: String
    private let viewModel: WarrantyViewModel

    @State private var originalData: Data?

    /// 【业务意图】：构造凭证原图全屏预览视图。
    /// 【边界条件】：原图加载失败时降级展示缩略图。
    /// 【副作用说明】：异步读取沙盒原图字节。
    public init(photo: AssetPhotoReference, title: String, viewModel: WarrantyViewModel) {
        self.photo = photo
        self.title = title
        self.viewModel = viewModel
    }

    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        VStack(spacing: 0) {
            BlueprintModalHeader(
                sheetCode: "PROOF-IMG",
                title: photo.caption.isEmpty ? title : photo.caption,
                subtitle: ByteCountFormatter.string(fromByteCount: photo.byteSize, countStyle: .file),
                primaryActionTitle: "关闭",
                onDismiss: { dismiss() },
                onPrimaryAction: { dismiss() }
            )
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.md)
            .padding(.bottom, spacing.xs)

            Rectangle()
                .fill(colors.hairlineBorder)
                .frame(height: spacing.hairlineWidth)

            Spacer()

            if let originalData, let uiImage = UIImage(data: originalData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
                    .padding(spacing.md)
            } else {
                VStack(spacing: spacing.sm) {
                    Image(systemName: HearthSymbolCatalog.Action.photo)
                        .font(.system(size: 36, weight: .light))
                        .foregroundStyle(colors.mutedInk)
                    Text("正在读取沙盒加密凭证原图...")
                        .font(typo.captionText)
                        .foregroundStyle(colors.mutedInk)
                }
            }

            Spacer()
        }
        .task(id: photo.id) {
            if let orig = await viewModel.loadOriginalPhotoData(for: photo) {
                originalData = orig
            } else {
                originalData = await viewModel.loadThumbnailData(for: photo)
            }
        }
    }
}
