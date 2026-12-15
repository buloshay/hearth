import SwiftUI
import UIKit

/// 【职责说明】：基于 `UIScrollView` 的高清文档影像缩放画布，支持 1.0x~4.0x 捏合缩放、双击放大/复位，并在 1.0x 倍率时平滑放行外层分页滑动。
/// 【设计模式】：适配器模式 (Adapter / UIViewRepresentable)。
/// 【设计原则】：遵循单一职责原则(SRP)与接口隔离原则(ISP)。
public struct ZoomableBlueprintImageView: UIViewRepresentable {
    private let imageData: Data

    /// 【业务意图】：传入图像字节流构建可缩放画布。
    /// 【边界条件】：无效图像数据安全渲染空白画布。
    /// 【副作用说明】：内存解码 `UIImage`。
    public init(imageData: Data) {
        self.imageData = imageData
    }

    /// 【业务意图】：创建配置双指捏合与双击手势的 `UIScrollView`。
    /// 【边界条件】：最小缩放 1.0，最大缩放 4.0。
    /// 【副作用说明】：创建 UIKit 视图与约束。
    public func makeUIView(context: Context) -> UIScrollView {
        let scrollView = UIScrollView()
        scrollView.minimumZoomScale = 1.0
        scrollView.maximumZoomScale = 4.0
        scrollView.bouncesZoom = true
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.backgroundColor = .clear
        scrollView.delegate = context.coordinator

        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.image = UIImage(data: imageData)
        scrollView.addSubview(imageView)

        NSLayoutConstraint.activate([
            imageView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            imageView.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor),
            imageView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            imageView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor)
        ])

        context.coordinator.imageView = imageView
        context.coordinator.scrollView = scrollView

        let doubleTap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleDoubleTap(_:))
        )
        doubleTap.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(doubleTap)

        return scrollView
    }

    /// 【业务意图】：当分页图像字节变化时更新视图并复位缩放倍率。
    /// 【边界条件】：无。
    /// 【副作用说明】：更新 UIKit `UIImageView.image`。
    public func updateUIView(_ scrollView: UIScrollView, context: Context) {
        if context.coordinator.lastImageData != imageData {
            context.coordinator.lastImageData = imageData
            context.coordinator.imageView?.image = UIImage(data: imageData)
            scrollView.setZoomScale(1.0, animated: false)
        }
    }

    /// 【业务意图】：构造缩放协调器。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    /// 【职责说明】：协调 `UIScrollView` 缩放目标视图及双击缩放手势。
    /// 【设计模式】：委托协调器 (Delegate Coordinator)。
    /// 【设计原则】：遵循单一职责原则(SRP)。
    @MainActor
    public final class Coordinator: NSObject, UIScrollViewDelegate {
        weak var imageView: UIImageView?
        weak var scrollView: UIScrollView?
        var lastImageData: Data?

        public func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            imageView
        }

        @objc func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
            guard let scrollView else { return }
            if scrollView.zoomScale > 1.05 {
                scrollView.setZoomScale(1.0, animated: true)
            } else {
                scrollView.setZoomScale(2.2, animated: true)
            }
        }
    }
}

/// 【职责说明】：文档多页影像交互浏览器，提供左右翻页、捏合/双击缩放、页码角标、翻页按钮与底部缩略图定位条。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct MultiPageDocumentBrowserView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory

    private let pageDataList: [Data]
    private let thumbnailDataList: [Data]
    @Binding private var currentPageIndex: Int
    private let height: CGFloat
    private let onOpenLightbox: (() -> Void)?

    /// 【业务意图】：构造多页影像浏览器。
    /// 【边界条件】：当 `thumbnailDataList` 数量不足时回落使用原图数据展示缩略图。
    /// 【副作用说明】：无副作用。
    public init(
        pageDataList: [Data],
        thumbnailDataList: [Data] = [],
        currentPageIndex: Binding<Int>,
        height: CGFloat = 320,
        onOpenLightbox: (() -> Void)? = nil
    ) {
        self.pageDataList = pageDataList
        self.thumbnailDataList = thumbnailDataList
        self._currentPageIndex = currentPageIndex
        self.height = height
        self.onOpenLightbox = onOpenLightbox
    }

    /// 【业务意图】：渲染可翻页缩放画布、页码读数、前/后翻页钮及缩略图快速切换条。
    /// 【边界条件】：单页或空页均不越界。
    /// 【副作用说明】：无持久化副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let total = max(1, pageDataList.count)
        let safeIndex = min(max(0, currentPageIndex), total - 1)

        VStack(alignment: .leading, spacing: spacing.xs) {
            ZStack(alignment: .topTrailing) {
                TabView(selection: $currentPageIndex) {
                    ForEach(Array(pageDataList.enumerated()), id: \.offset) { idx, data in
                        ZoomableBlueprintImageView(imageData: data)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .tag(idx)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .frame(height: height)
                .background(colors.recessedSurface.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                        .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                )

                HStack(spacing: 6) {
                    TechnicalBadge("P \(safeIndex + 1) / \(pageDataList.count)", tone: .copper)
                        .accessibilityIdentifier("documentDetail.pageIndicator")

                    if let onOpenLightbox {
                        Button {
                            sensory.emit(.buttonTap)
                            onOpenLightbox()
                        } label: {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(colors.inverseInk)
                                .frame(width: 28, height: 28)
                                .background(colors.blueprintInk.opacity(0.86))
                                .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))
                        }
                        .buttonStyle(MechanicalPressButtonStyle())
                        .accessibilityIdentifier("documentDetail.lightboxButton")
                    }
                }
                .padding(8)
            }

            if pageDataList.count > 1 {
                HStack(spacing: spacing.xs) {
                    Button {
                        sensory.emit(.buttonTap)
                        currentPageIndex = max(0, safeIndex - 1)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 11, weight: .semibold))
                            Text("上一页")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(safeIndex == 0 ? colors.mutedInk : colors.blueprintInk)
                        .padding(.horizontal, spacing.sm)
                        .frame(minHeight: 32)
                        .background(colors.vellumSurface)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                        )
                    }
                    .disabled(safeIndex == 0)
                    .buttonStyle(MechanicalPressButtonStyle())
                    .accessibilityIdentifier("documentDetail.prevPageButton")

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(0..<pageDataList.count, id: \.self) { idx in
                                let thumbData = idx < thumbnailDataList.count ? thumbnailDataList[idx] : pageDataList[idx]
                                Button {
                                    sensory.emit(.buttonTap)
                                    currentPageIndex = idx
                                } label: {
                                    ZStack(alignment: .bottomTrailing) {
                                        if let uiImg = UIImage(data: thumbData) {
                                            Image(uiImage: uiImg)
                                                .resizable()
                                                .scaledToFill()
                                                .frame(width: 36, height: 46)
                                                .clipped()
                                        } else {
                                            Rectangle()
                                                .fill(colors.recessedSurface)
                                                .frame(width: 36, height: 46)
                                        }
                                        Text("\(idx + 1)")
                                            .font(typo.microStamp)
                                            .foregroundStyle(colors.inverseInk)
                                            .padding(.horizontal, 3)
                                            .background(idx == safeIndex ? colors.hearthCopper : colors.blueprintInk.opacity(0.75))
                                    }
                                    .clipShape(RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: spacing.sharpRadius, style: .continuous)
                                            .strokeBorder(
                                                idx == safeIndex ? colors.hearthCopper : colors.hairlineBorder,
                                                lineWidth: idx == safeIndex ? 2 : 1
                                            )
                                    )
                                }
                                .buttonStyle(MechanicalPressButtonStyle())
                                .accessibilityIdentifier("documentDetail.pageThumb.\(idx)")
                            }
                        }
                    }

                    Button {
                        sensory.emit(.buttonTap)
                        currentPageIndex = min(pageDataList.count - 1, safeIndex + 1)
                    } label: {
                        HStack(spacing: 4) {
                            Text("下一页")
                                .font(.system(size: 12, weight: .semibold))
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundStyle(safeIndex >= pageDataList.count - 1 ? colors.mutedInk : colors.blueprintInk)
                        .padding(.horizontal, spacing.sm)
                        .frame(minHeight: 32)
                        .background(colors.vellumSurface)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                        )
                    }
                    .disabled(safeIndex >= pageDataList.count - 1)
                    .buttonStyle(MechanicalPressButtonStyle())
                    .accessibilityIdentifier("documentDetail.nextPageButton")
                }
            } else {
                Text("支持双指捏合或双击放大查看细节 · 点击右上角进入全屏灯箱")
                    .font(typo.microStamp)
                    .foregroundStyle(colors.mutedInk)
            }
        }
    }
}
