import SwiftUI
import UIKit

/// 【职责说明】：蓝图相框式实物照片缩略图展示组件，异步从 `AssetsLedgerViewModel` 读取内存缓存或沙盒文件，支持四角铜标装饰与加载占位。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 代理缓存消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct AssetPhotoPlateView: View {
    @Environment(\.hearthTheme) private var theme

    private let photo: AssetPhotoReference
    private let viewModel: AssetsLedgerViewModel
    private let width: CGFloat
    private let height: CGFloat
    private let showsCaption: Bool
    private let onTap: (() -> Void)?

    @State private var uiImage: UIImage?
    @State private var isFailed: Bool = false

    /// 【业务意图】：构造带工程相框的实物照片缩略图视图。
    /// 【边界条件】：读取失败时展示安全工程矢量占位，不抛出异常中断渲染。
    /// 【副作用说明】：挂载时异步触发缩略图磁盘/缓存加载。
    public init(
        photo: AssetPhotoReference,
        viewModel: AssetsLedgerViewModel,
        width: CGFloat = 112,
        height: CGFloat = 88,
        showsCaption: Bool = true,
        onTap: (() -> Void)? = nil
    ) {
        self.photo = photo
        self.viewModel = viewModel
        self.width = width
        self.height = height
        self.showsCaption = showsCaption
        self.onTap = onTap
    }

    /// 【业务意图】：渲染照片画框、异步解码位图与可选图注角标。
    /// 【边界条件】：自适应亮暗模式描边与骨架状态。
    /// 【副作用说明】：`.task(id: photo.id)` 异步解码图片。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        let frameView = VStack(alignment: .leading, spacing: 4) {
            ZStack {
                RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                    .fill(colors.recessedSurface)

                if let uiImage {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                } else if isFailed {
                    VStack(spacing: 4) {
                        Image(systemName: HearthSymbolCatalog.Action.photo)
                            .font(.system(size: 18, weight: .light))
                            .foregroundStyle(colors.mutedInk)
                        Text("MISSING")
                            .font(typo.microStamp)
                            .foregroundStyle(colors.mutedInk)
                    }
                } else {
                    BlueprintSkeletonBlock(height: height)
                }
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: spacing.sharpRadius + 2, style: .continuous)
                    .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
            )
            .overlay(alignment: .topLeading) {
                Text(String(format: "#%02d", photo.sortOrder + 1))
                    .font(typo.microStamp)
                    .foregroundStyle(colors.inverseInk)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(colors.blueprintInk.opacity(0.76))
                    .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
                    .padding(4)
            }

            if showsCaption && !photo.caption.isEmpty {
                Text(photo.caption)
                    .font(typo.microStamp)
                    .foregroundStyle(colors.mutedInk)
                    .lineLimit(1)
                    .frame(width: width, alignment: .leading)
            }
        }

        Group {
            if let onTap {
                Button(action: onTap) {
                    frameView
                }
                .buttonStyle(MechanicalPressButtonStyle())
            } else {
                frameView
            }
        }
        .task(id: photo.id) {
            if let data = await viewModel.loadThumbnailData(for: photo),
               let decoded = UIImage(data: data) {
                uiImage = decoded
                isFailed = false
            } else {
                isFailed = true
            }
        }
    }
}

/// 【职责说明】：全屏工程图纸灯箱照片预览视图，读取高清原图并支持双指缩放观摩与快捷删除。
/// 【设计模式】：模态灯箱预览视图 (Lightbox Preview)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct AssetPhotoLightboxView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let photo: AssetPhotoReference
    private let assetTitle: String
    private let viewModel: AssetsLedgerViewModel
    private let onDelete: (() -> Void)?

    @State private var fullImage: UIImage?
    @State private var isLoading: Bool = true

    /// 【业务意图】：构造全屏实物照片灯箱预览层。
    /// 【边界条件】：传入 `onDelete` 时在底部呈现删除按钮。
    /// 【副作用说明】：挂载时从沙盒读取高清原图。
    public init(
        photo: AssetPhotoReference,
        assetTitle: String,
        viewModel: AssetsLedgerViewModel,
        onDelete: (() -> Void)? = nil
    ) {
        self.photo = photo
        self.assetTitle = assetTitle
        self.viewModel = viewModel
        self.onDelete = onDelete
    }

    /// 【业务意图】：渲染灯箱顶部栏、高清图像画布及元信息脚注。
    /// 【边界条件】：原图加载失败时安全提示占位。
    /// 【副作用说明】：异步解码原图二进制。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        VStack(spacing: spacing.md) {
            BlueprintModalHeader(
                sheetCode: String(format: "FIG.IMG-%02d", photo.sortOrder + 1),
                title: assetTitle,
                subtitle: photo.caption.isEmpty ? "实物归档高清原图" : photo.caption,
                onDismiss: { dismiss() }
            )
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.sm)

            ZStack {
                RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous)
                    .fill(colors.vellumSurface)

                if let fullImage {
                    Image(uiImage: fullImage)
                        .resizable()
                        .scaledToFit()
                        .padding(spacing.sm)
                } else if isLoading {
                    BlueprintSkeletonBlock(height: 260)
                        .padding(spacing.lg)
                } else {
                    BlueprintEmptyStateView(
                        figureCode: "IMG-ERR",
                        systemImage: HearthSymbolCatalog.Action.photo,
                        title: "无法读取高清照片原件",
                        message: "该图片文件可能已被移动或损坏。"
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .decorated(by: theme.makeFrameDecorator())
            .padding(.horizontal, spacing.md)

            HStack {
                Text("PATH: \(photo.relativeStoragePath)")
                    .font(typo.microStamp)
                    .foregroundStyle(colors.mutedInk)
                    .lineLimit(1)

                Spacer()

                Text(ByteCountFormatter.string(fromByteCount: photo.byteSize, countStyle: .file))
                    .font(typo.technicalCode)
                    .foregroundStyle(colors.blueprintInk)
            }
            .padding(.horizontal, spacing.md)

            if let onDelete {
                TactileActionButton(
                    code: "DEL",
                    title: "从该资产中移除此照片",
                    systemImage: HearthSymbolCatalog.Action.clear,
                    variant: .destructiveAlert,
                    size: .regular
                ) {
                    sensory.emit(.destructive)
                    dismiss()
                    onDelete()
                }
                .padding(.horizontal, spacing.md)
            }
        }
        .padding(.bottom, spacing.lg)
        .task(id: photo.id) {
            if let fullData = await viewModel.loadFullImageData(for: photo),
               let decoded = UIImage(data: fullData) {
                fullImage = decoded
            } else if let thumbData = await viewModel.loadThumbnailData(for: photo),
                      let decoded = UIImage(data: thumbData) {
                fullImage = decoded
            }
            isLoading = false
        }
    }
}
