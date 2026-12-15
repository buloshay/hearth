import Foundation
import SwiftUI
import UniformTypeIdentifiers

/// 【职责说明】：资产清单与保险估值报告生成状态机阶段枚举，为导出工作室提供细粒度进度条与阶段提示。
/// 【设计模式】：状态模式 (State Value Enum)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum ValuationExportPhase: Equatable, Sendable {
    /// 空闲待命态，尚未触发导出或待重新配置。
    case idle
    /// 阶段 1：正在收集空间、资产、维保、保修与文档索引数据。
    case preparingData(progress: Double, statusText: String)
    /// 阶段 2：正在执行多币种折算、折旧曲线与重置/投保测算。
    case calculatingValuation(progress: Double, statusText: String)
    /// 阶段 3：正在渲染工业蓝图 A4 PDF 或 UTF-8 CSV 电子表格。
    case renderingDocument(progress: Double, statusText: String)
    /// 阶段 4：导出成品生成完毕，可直接内嵌预览、分享或落盘至「文件」。
    case completed(ExportedValuationArtifact)
    /// 生成过程中发生异常。
    case failed(String)

    /// 归一化进度值（`0.0...1.0`）。
    public var progressValue: Double {
        switch self {
        case .idle:
            return 0.0
        case .preparingData(let p, _):
            return min(max(0.0, p), 1.0)
        case .calculatingValuation(let p, _):
            return min(max(0.0, p), 1.0)
        case .renderingDocument(let p, _):
            return min(max(0.0, p), 1.0)
        case .completed:
            return 1.0
        case .failed:
            return 0.0
        }
    }

    /// 当前是否处于生成流水线运行中。
    public var isRunning: Bool {
        switch self {
        case .preparingData, .calculatingValuation, .renderingDocument:
            return true
        case .idle, .completed, .failed:
            return false
        }
    }

    /// 当前阶段工程状态描述文本。
    public var statusDescription: String {
        switch self {
        case .idle:
            return "配置参数并核对下方口径后，点击生成导出物"
        case .preparingData(_, let text),
             .calculatingValuation(_, let text),
             .renderingDocument(_, let text):
            return text
        case .completed(let artifact):
            return "已就绪：\(artifact.suggestedFileName)"
        case .failed(let message):
            return "导出失败：\(message)"
        }
    }
}

/// 【职责说明】：兼容 SwiftUI 原生 `.fileExporter` 的文档包装器，支持将 PDF 或 CSV 导出成品无损保存至系统「文件」App。
/// 【设计模式】：适配器模式 (Adapter / `FileDocument`)。
/// 【设计原则】：遵循单一职责原则(SRP)与接口隔离原则(ISP)。
public struct BlueprintExportFileDocument: FileDocument, Sendable {
    /// 支持导出的系统标准内容类型（PDF 与逗号分隔文本 CSV）。
    public static var readableContentTypes: [UTType] { [.pdf, .commaSeparatedText] }

    /// 导出成品原始二进制字节。
    public let data: Data

    /// 【业务意图】：使用已生成的 PDF 或 CSV 字节流初始化文件导出文档。
    /// 【边界条件】：无。
    /// 【副作用说明】：纯内存包装。
    public init(data: Data) {
        self.data = data
    }

    /// 【业务意图】：遵循 `FileDocument` 协议从读取配置恢复字节内容。
    /// 【边界条件】：缺少常规内容时回退空字节。
    /// 【副作用说明】：无副作用。
    public init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    /// 【业务意图】：将二进制数据序列化为 `FileWrapper` 写出至用户指定的「文件」App 目标目录。
    /// 【边界条件】：不可变写出。
    /// 【副作用说明】：系统将目标数据写往用户授权的文件提供器目录。
    public func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
