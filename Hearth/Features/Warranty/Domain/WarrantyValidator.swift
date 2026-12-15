import Foundation

/// 【职责说明】：保修档案、延保期、自定义规则与售后报修记录输入校验器，在领域服务入库前统一拦截非法数值与必填缺失。
/// 【设计模式】：无状态领域校验器 (Stateless Validator)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public enum WarrantyValidator {
    /// 单笔保修允许的最大月数上限（50 年 = 600 个月）。
    public static let maxDurationMonths: Int = 600
    /// 临期预警提前天数上限（180 天）。
    public static let maxReminderLeadDays: Int = 180

    /// 【业务意图】：校验保修记录实体合法性。
    /// 【边界条件】：
    /// - `providerName` 去除空白后不得为空；
    /// - `durationMonths` 与 `extendedMonths` 均须非负且总保障月数 `<= 600`；
    /// - `reminderLeadDays` 须在 `0...180` 之间。
    /// 【副作用说明】：纯校验函数，无外部副作用。
    public static func validateWarranty(_ warranty: WarrantyRecordEntity) throws {
        let trimmedProvider = warranty.providerName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedProvider.isEmpty {
            throw HearthError.invalidInput(field: "承保方/售后主体", reason: "承保方名称不能为空")
        }
        if warranty.durationMonths < 0 || warranty.extendedMonths < 0 {
            throw HearthError.invalidInput(field: "保障月数", reason: "保障月数不能为负数")
        }
        if warranty.totalDurationMonths > maxDurationMonths {
            throw HearthError.invalidInput(field: "保障月数", reason: "总保障月数不能超过 \(maxDurationMonths) 个月")
        }
        if warranty.reminderLeadDays < 0 || warranty.reminderLeadDays > maxReminderLeadDays {
            throw HearthError.invalidInput(field: "预警提前天数", reason: "提前预警窗口需在 0 至 \(maxReminderLeadDays) 天之间")
        }
    }

    /// 【业务意图】：校验售后报修记录字段合法性。
    /// 【边界条件】：故障问题描述不得为空；报修自付费用若提供不得为负。
    /// 【副作用说明】：纯校验函数。
    public static func validateClaim(_ claim: WarrantyClaimRecordEntity) throws {
        let trimmedIssue = claim.issueDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedIssue.isEmpty {
            throw HearthError.invalidInput(field: "故障描述", reason: "售后报修故障描述不能为空")
        }
        if let cost = claim.cost, cost.minorUnits < 0 {
            throw HearthError.invalidInput(field: "报修费用", reason: "费用不能为负数")
        }
    }

    /// 【业务意图】：校验自定义保修规则实体合法性。
    /// 【边界条件】：规则编码不能为空，且法定月数与延保月数总和不得超过上限。
    /// 【副作用说明】：纯校验函数。
    public static func validateRule(_ rule: WarrantyRule) throws {
        if rule.code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw HearthError.invalidInput(field: "规则编码", reason: "保修规则编码不能为空")
        }
        if rule.statutoryMonths < 0 || rule.defaultExtendedMonths < 0 {
            throw HearthError.invalidInput(field: "规则月数", reason: "规则保修月数不能为负数")
        }
        if rule.totalRecommendedMonths > maxDurationMonths {
            throw HearthError.invalidInput(field: "规则月数", reason: "规则总月数不能超过 \(maxDurationMonths) 个月")
        }
    }

    /// 【业务意图】：清洗并去重用户输入的更换零件字符串（支持逗号、顿号与换行分隔）。
    /// 【边界条件】：忽略空白段并保持原有出现顺序。
    /// 【副作用说明】：纯字符串处理。
    public static func parseReplacedParts(from rawText: String) -> [String] {
        let separators = CharacterSet(charactersIn: ",，、;\n")
        var seen: Set<String> = []
        var result: [String] = []
        for piece in rawText.components(separatedBy: separators) {
            let trimmed = piece.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !seen.contains(trimmed) else { continue }
            seen.insert(trimmed)
            result.append(trimmed)
        }
        return result
    }

    /// 【业务意图】：将用户输入的价格字符串（如 `"188.50"` 或 `"0"`）安全解析为最小货币单位“分”。
    /// 【边界条件】：空白字符串返回 `nil`；负数、多小数点或非数字文本抛出 `HearthError.invalidInput`。
    /// 【副作用说明】：纯字符串解析，无副作用。
    public static func parseCostAmount(from rawText: String) throws -> MonetaryAmount? {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return nil
        }
        let cleaned = trimmed
            .replacingOccurrences(of: "¥", with: "")
            .replacingOccurrences(of: ",", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let decimal = Decimal(string: cleaned), decimal >= 0 else {
            throw HearthError.invalidInput(field: "报修费用", reason: "请输入有效的非负金额数字")
        }
        var scaled = decimal * Decimal(100)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        let minorUnits = NSDecimalNumber(decimal: rounded).int64Value
        return MonetaryAmount(minorUnits: minorUnits)
    }
}
