import Foundation

/// 【职责说明】：文档库输入校验与规范化器，保障文档标题、备注、MIME 类型及二进制载荷体积符合安全边界。
/// 【设计模式】：无状态领域校验器 (Stateless Domain Validator)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum DocumentVaultValidator {
    /// 单份文档二进制载荷体积上限（50 MB）。
    public static let maxBinarySizeBytes: Int64 = 50 * 1024 * 1024

    /// 【业务意图】：校验文档元信息与归档输入字段是否合法，并输出清洗后的标准化标题与备注。
    /// 【边界条件】：
    /// - 标题去除首尾空白后不能为空且不得超过 120 字；
    /// - 备注长度不得超过 500 字。
    /// 【副作用说明】：纯内存校验，无外部副作用。
    public static func validateMetadata(
        title: String,
        notes: String
    ) throws -> (cleanTitle: String, cleanNotes: String) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else {
            throw HearthError.invalidInput(field: "文档标题", reason: "标题不能为空。")
        }
        guard cleanTitle.count <= 120 else {
            throw HearthError.invalidInput(field: "文档标题", reason: "标题长度不能超过 120 个字符。")
        }

        let cleanNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanNotes.count <= 500 else {
            throw HearthError.invalidInput(field: "归档备注", reason: "备注长度不能超过 500 个字符。")
        }
        return (cleanTitle, cleanNotes)
    }

    /// 【业务意图】：校验即将写入沙盒金库的二进制载荷是否合法（非空且未超限）。
    /// 【边界条件】：允许范围 `1 ... 50 MB`。
    /// 【副作用说明】：纯计算校验，无磁盘写入。
    public static func validateBinaryPayload(data: Data, fileExtension: String) throws -> String {
        guard !data.isEmpty else {
            throw HearthError.invalidInput(field: "文档原件", reason: "不能归档空文件。")
        }
        guard Int64(data.count) <= maxBinarySizeBytes else {
            throw HearthError.invalidInput(field: "文档原件", reason: "单份文件体积不能超过 50 MB。")
        }
        let cleanedExt = fileExtension
            .lowercased()
            .filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
        return cleanedExt.isEmpty ? "bin" : cleanedExt
    }

    /// 【业务意图】：根据文件扩展名与提示 MIME 类型推导出规范 MIME 字符串。
    /// 【边界条件】：未知类型回落 `"application/octet-stream"`。
    /// 【副作用说明】：无副作用。
    public static func normalizedMIMEType(fileExtension: String, hintMIME: String?) -> String {
        if let hintMIME, !hintMIME.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return hintMIME.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }
        switch fileExtension.lowercased() {
        case "pdf": return "application/pdf"
        case "jpg", "jpeg": return "image/jpeg"
        case "png": return "image/png"
        case "heic": return "image/heic"
        default: return "application/octet-stream"
        }
    }

    /// 【业务意图】：校验自定义分类名称长度上限，返回去空白后的字符串。
    /// 【边界条件】：允许空字符串（表示使用系统预设分类）；非空时最多 24 个字符。
    /// 【副作用说明】：纯内存校验。
    public static func validateCustomCategory(_ raw: String) throws -> String {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count <= 24 else {
            throw HearthError.invalidInput(field: "自定义分类", reason: "分类名称不能超过 24 个字符。")
        }
        return cleaned
    }

    /// 【业务意图】：规范化文档标签列表（去空白、保序去重、单项限 24 字、总量限 12 个）。
    /// 【边界条件】：空白项自动过滤，大小写保留首个出现形态。
    /// 【副作用说明】：纯内存计算。
    public static func normalizeTags(_ rawTags: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in rawTags {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let clipped = String(trimmed.prefix(24))
            let dedupKey = clipped.lowercased()
            if !seen.contains(dedupKey) {
                seen.insert(dedupKey)
                result.append(clipped)
            }
            if result.count >= 12 {
                break
            }
        }
        return result
    }

    /// 【业务意图】：将文档到期提前提醒天数钳位到合法范围（`0...180` 天）。
    /// 【边界条件】：负数归 0，大于 180 截断为 180。
    /// 【副作用说明】：纯内存计算。
    public static func validateReminderLeadDays(_ days: Int) -> Int {
        min(max(0, days), 180)
    }
}
