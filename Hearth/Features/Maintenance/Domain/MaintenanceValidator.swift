import Foundation

/// 【职责说明】：维保计划、打卡记录与方案模板的领域输入校验及金额精确解析工具。
/// 【设计模式】：无状态领域校验策略 (Stateless Validator)。
/// 【设计原则】：遵循单一职责原则(SRP)与纯领域隔离原则（零 UI/持久化依赖）。
public enum MaintenanceValidator {
    /// 允许的周期步长上限（例如 365 天或 365 个月）。
    public static let maxRecurrenceInterval: Int = 365
    /// 允许的提前提醒天数上限。
    public static let maxLeadDays: Int = 90
    /// 允许的预计/实际工时上限（分钟，24 小时）。
    public static let maxDurationMinutes: Int = 1_440
    /// 允许的单次维保花费上限（人民币分，约 100 万元）。
    public static let maxCostMinorUnits: Int64 = 100_000_000

    /// 【业务意图】：校验维保计划实体字段完整性与数值合法边界。
    /// 【边界条件】：标题非空且 ≤ 80 字，步长 `1...365`，提前天数 `0...90`，工时 `1...1440`。
    /// 【副作用说明】：校验不通过抛出 `HearthError.invalidInput`。
    public static func validateTask(_ task: MaintenanceTaskEntity) throws {
        let trimmedTitle = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else {
            throw HearthError.invalidInput(field: "维保计划名称", reason: "计划名称不能为空。")
        }
        guard trimmedTitle.count <= 80 else {
            throw HearthError.invalidInput(field: "维保计划名称", reason: "计划名称长度不能超过 80 个字符。")
        }
        guard (1...maxRecurrenceInterval).contains(task.recurrenceRule.interval) else {
            throw HearthError.invalidInput(field: "周期间隔", reason: "周期步长需在 1 至 \(maxRecurrenceInterval) 之间。")
        }
        guard (0...maxLeadDays).contains(task.reminderLeadDays) else {
            throw HearthError.invalidInput(field: "提前提醒天数", reason: "提前提醒天数需在 0 至 \(maxLeadDays) 天之间。")
        }
        guard (1...maxDurationMinutes).contains(task.estimatedDurationMinutes) else {
            throw HearthError.invalidInput(field: "预计耗时", reason: "预计耗时需在 1 至 \(maxDurationMinutes) 分钟之间。")
        }
    }

    /// 【业务意图】：校验维保方案模板字段合法性。
    /// 【边界条件】：编码与标题均非空，默认步长/工时/提前量在安全范围内。
    /// 【副作用说明】：校验失败抛出 `HearthError.invalidInput`。
    public static func validateTemplate(_ template: MaintenanceTemplateEntity) throws {
        let trimmedCode = template.code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedCode.isEmpty else {
            throw HearthError.invalidInput(field: "模板编码", reason: "模板编码不能为空。")
        }
        let trimmedTitle = template.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else {
            throw HearthError.invalidInput(field: "模板名称", reason: "模板名称不能为空。")
        }
        guard trimmedTitle.count <= 80 else {
            throw HearthError.invalidInput(field: "模板名称", reason: "模板名称长度不能超过 80 个字符。")
        }
        guard (1...maxRecurrenceInterval).contains(template.defaultRecurrenceRule.interval) else {
            throw HearthError.invalidInput(field: "默认周期步长", reason: "步长需在 1 至 \(maxRecurrenceInterval) 之间。")
        }
        guard (0...maxLeadDays).contains(template.reminderLeadDays) else {
            throw HearthError.invalidInput(field: "默认提前提醒", reason: "提前提醒天数需在 0 至 \(maxLeadDays) 天之间。")
        }
        guard (1...maxDurationMinutes).contains(template.estimatedDurationMinutes) else {
            throw HearthError.invalidInput(field: "预计工时", reason: "预计工时需在 1 至 \(maxDurationMinutes) 分钟之间。")
        }
    }

    /// 【业务意图】：将输入的维保花费文本按 `Decimal` 定点数精确解析为整数“分”单位 `MonetaryAmount`。
    /// 【边界条件】：空白字符串返回 `nil`；拒绝负数、非法符号与超上限金额。
    /// 【副作用说明】：纯计算解析，格式错误抛出 `HearthError.invalidInput`。
    public static func parseCostAmount(
        from rawText: String,
        currencyCode: String = "CNY"
    ) throws -> MonetaryAmount? {
        let cleaned = rawText
            .replacingOccurrences(of: "¥", with: "")
            .replacingOccurrences(of: "￥", with: "")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "，", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleaned.isEmpty else {
            return nil
        }

        let allowed = CharacterSet(charactersIn: "0123456789.-")
        guard cleaned.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            throw HearthError.invalidInput(field: "维保费用", reason: "请输入有效的数字费用（如 149 或 149.50）。")
        }

        let dotCount = cleaned.filter { $0 == "." }.count
        guard dotCount <= 1, cleaned != ".", cleaned != "-", cleaned != "-." else {
            throw HearthError.invalidInput(field: "维保费用", reason: "费用格式不正确。")
        }

        guard let decimal = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")) else {
            throw HearthError.invalidInput(field: "维保费用", reason: "无法解析费用数值。")
        }

        guard decimal >= 0 else {
            throw HearthError.invalidInput(field: "维保费用", reason: "维保费用不能为负数。")
        }

        var scaled = decimal * Decimal(100)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)

        guard rounded <= Decimal(maxCostMinorUnits) else {
            throw HearthError.invalidInput(field: "维保费用", reason: "单次维保费用超出允许上限。")
        }

        let minorUnits = NSDecimalNumber(decimal: rounded).int64Value
        return MonetaryAmount(minorUnits: minorUnits, currencyCode: currencyCode)
    }

    /// 【业务意图】：解析工时输入文本（分钟），空串返回 `nil`。
    /// 【边界条件】：允许范围 `1...maxDurationMinutes`。
    /// 【副作用说明】：无效格式或越界抛出 `HearthError.invalidInput`。
    public static func parseOptionalDurationMinutes(from rawText: String) throws -> Int? {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard let value = Int(trimmed), (1...maxDurationMinutes).contains(value) else {
            throw HearthError.invalidInput(field: "实际耗时", reason: "请输入 1 至 \(maxDurationMinutes) 之间的整数分钟数。")
        }
        return value
    }

    /// 【业务意图】：把多行或逗号分隔的清单步骤/工具耗材文本规范化为去重有序的非空字符串数组。
    /// 【边界条件】：自动剥离空白行。
    /// 【副作用说明】：无副作用。
    public static func parseLines(from rawText: String, splitCommas: Bool = false) -> [String] {
        let separatorSet = splitCommas
            ? CharacterSet(charactersIn: "\n,，、;；")
            : CharacterSet.newlines
        var result: [String] = []
        for piece in rawText.components(separatedBy: separatorSet) {
            let trimmed = piece.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && !result.contains(trimmed) {
                result.append(trimmed)
            }
        }
        return result
    }
}
