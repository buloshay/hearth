import SwiftUI
import UIKit

/// 【职责说明】：基于 `UIImagePickerController` 的工业蓝图相机拍摄适配器，用于直接拍摄发票、保修单与装修图纸并回调压缩 JPEG 字节流。
/// 【设计模式】：适配器模式 (Adapter / UIViewControllerRepresentable)。
/// 【设计原则】：遵循单一职责原则(SRP)与 Swift 6 `@MainActor` 隔离规范。
public struct BlueprintCameraCaptureSheet: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss

    private let onCapture: @MainActor (Data) -> Void

    /// 【业务意图】：构造相机拍照采集模态控制器。
    /// 【边界条件】：调用前应先检查 `UIImagePickerController.isSourceTypeAvailable(.camera)`。
    /// 【副作用说明】：激活系统相机取景器。
    public init(onCapture: @escaping @MainActor (Data) -> Void) {
        self.onCapture = onCapture
    }

    /// 【业务意图】：创建相机选择器实例。
    /// 【边界条件】：配置 `.camera` 来源与协调器委托。
    /// 【副作用说明】：创建 UIKit `UIImagePickerController`。
    public func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    /// 【业务意图】：SwiftUI 状态更新时保持现有控制器不变。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    /// 【业务意图】：构造 `@MainActor` 委托协调器。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public func makeCoordinator() -> Coordinator {
        Coordinator(onCapture: onCapture, dismiss: dismiss)
    }

    /// 【职责说明】：处理相机拍照完成与取消回调的 `@MainActor` 协调器。
    /// 【设计模式】：委托协调器 (Delegate Coordinator)。
    /// 【设计原则】：遵循单一职责原则(SRP)。
    @MainActor
    public final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let onCapture: @MainActor (Data) -> Void
        private let dismiss: DismissAction

        init(onCapture: @escaping @MainActor (Data) -> Void, dismiss: DismissAction) {
            self.onCapture = onCapture
            self.dismiss = dismiss
        }

        public func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage,
               let data = image.jpegData(compressionQuality: 0.88) {
                onCapture(data)
            }
            dismiss()
        }

        public func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            dismiss()
        }
    }
}
