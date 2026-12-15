import Foundation

/// 【职责说明】：资产台账输入校验与精度解析纯领域工具，负责人民币金额（分单位 `Decimal` 防浮点误差）、空间面积及标签文本清洗解析。
/// 【设计模式】：无状态领域校验策略 (Stateless Validator)。
/// 【设计原则】：遵循单一职责原则(SRP)与纯领域隔离原则（零 UI/持久化依赖）。
public enum AssetLedgerValidator {
    /// 允许的单件资产最高购置金额（分单位：约 9.99 亿元，防止 `Int64` 溢出）。
    public static let maxAllowedMinorUnits: Int64 = 99_999_999_999

    /// 【业务意图】：将用户输入的金额文本精确解析为以“分”为整数单位的 `MonetaryAmount`。
    /// 【边界条件】：
    /// - 空白文本返回 `nil`；
    /// - 自动清洗 `¥`、`￥`、空格与千分位 `,`/`，`；
    /// - 拒绝负数、科学计数法异常字符或超出 `maxAllowedMinorUnits` 的极端数值并抛出 `HearthError.invalidInput`。
    /// 【副作用说明】：纯计算校验，无副作用。
    public static func parseMonetaryAmount(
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

        // 严格只允许可选符号、数字与最多一个小数点，避免本地化或科学计数法歧义
        let allowedChars = CharacterSet(charactersIn: "0123456789.-")
        guard cleaned.unicodeScalars.allSatisfy({ allowedChars.contains($0) }) else {
            throw HearthError.invalidInput(field: "购入价格", reason: "请输入有效的数字金额（例如 5999 或 5999.50）。")
        }

        let dotCount = cleaned.filter { $0 == "." }.count
        guard dotCount <= 1, cleaned != ".", cleaned != "-", cleaned != "-." else {
            throw HearthError.invalidInput(field: "购入价格", reason: "金额格式不正确。")
        }

        guard let decimal = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")) else {
            throw HearthError.invalidInput(field: "购入价格", reason: "无法解析购入价格数值。")
        }

        guard decimal >= 0 else {
            throw HearthError.invalidInput(field: "购入价格", reason: "购入价格不能为负数。")
        }

        var scaled = decimal * Decimal(100)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)

        let maxDecimal = Decimal(maxAllowedMinorUnits)
        guard rounded <= maxDecimal else {
            throw HearthError.invalidInput(field: "购入价格", reason: "金额超出台账允许上限。")
        }

        let minorUnits = NSDecimalNumber(decimal: rounded).int64Value
        return MonetaryAmount(minorUnits: minorUnits, currencyCode: currencyCode)
    }

    /// 【业务意图】：解析可选的房间建筑面积输入（平方米）。
    /// 【边界条件】：空白文本返回 `nil`；非空时须在 `(0, 10000]` 合法区间内。
    /// 【副作用说明】：纯计算校验，无副作用。
    public static func parseOptionalArea(from rawText: String) throws -> Double? {
        let cleaned = rawText
            .replacingOccurrences(of: "㎡", with: "")
            .replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleaned.isEmpty else {
            return nil
        }

        guard let value = Double(cleaned), value.isFinite else {
            throw HearthError.invalidInput(field: "房间面积", reason: "请输入有效的数字面积。")
        }

        guard value > 0 && value <= 10_000 else {
            throw HearthError.invalidInput(field: "房间面积", reason: "房间面积需大于 0 且不超过 10,000 ㎡。")
        }

        return value
    }

    /// 【业务意图】：将整数分单位金额格式化为适合表单输入框编辑的纯数字文本（如 `5999` 或 `5999.50`）。
    /// 【边界条件】：整元时不强制补 `.00`，保留自然读感；有角分时精确输出两位小数。
    /// 【副作用说明】：纯格式化，无副作用。
    public static func editablePriceString(from amount: MonetaryAmount?) -> String {
        guard let amount else { return "" }
        if amount.minorUnits % 100 == 0 {
            return "\(amount.minorUnits / 100)"
        }
        return String(format: "%.2f", Double(amount.minorUnits) / 100.0)
    }

    /// 【业务意图】：将用户以逗号、空格或 `#` 分隔的标签文本解析为有序去重标签数组。
    /// 【边界条件】：自动过滤空串与多余 `#` 前缀。
    /// 【副作用说明】：无副作用。
    public static func parseTags(from rawText: String) -> [String] {
        let separators = CharacterSet(charactersIn: ",，、;；\n")
        let tokens = rawText.components(separatedBy: separators)
        var result: [String] = []
        for token in tokens {
            let trimmed = token
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "#"))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty && !result.contains(trimmed) {
                result.append(trimmed)
            }
        }
        return result
    }

    /// 【业务意图】：将净残值百分比（`0...50`）合法化并转为领域实体使用的 `0.0...0.5` 小数比例。
    /// 【边界条件】：越界自动钳位在 `0.0...0.5`。
    /// 【副作用说明】：无副作用。
    public static func normalizedSalvageRate(percent: Double) -> Double {
        min(max(0.0, percent / 100.0), 0.5)
    }
}
