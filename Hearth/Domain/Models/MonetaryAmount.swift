import Foundation

/// 【职责说明】：精确货币金额值对象，以最小货币单位（如人民币“分”）存储整数，彻底消除浮点数估值误差。
/// 【设计模式】：值对象模式 (Value Object)。
/// 【设计原则】：遵循单一职责原则(SRP)，不可变且完全线程安全。
public struct MonetaryAmount: Hashable, Codable, Sendable {
    /// 以最小货币单位计量的金额整数（例如 10000 表示 100.00 元）。
    public let minorUnits: Int64
    /// ISO 4217 货币代码（默认 "CNY"）。
    public let currencyCode: String

    /// 【业务意图】：直接以最小整数单位构造金额对象。
    /// 【边界条件】：允许 0 或正负值（负值可用于差额计算），具体业务规则由调用方校验。
    /// 【副作用说明】：无副作用。
    public init(minorUnits: Int64, currencyCode: String = "CNY") {
        self.minorUnits = minorUnits
        self.currencyCode = currencyCode
    }

    /// 【业务意图】：以常规主单位（如“元”）便捷构造金额对象，内部四舍五入至分。
    /// 【边界条件】：乘以 100 后四舍五入转换为 `Int64`。
    /// 【副作用说明】：无副作用。
    public static func major(_ majorValue: Double, currencyCode: String = "CNY") -> MonetaryAmount {
        MonetaryAmount(
            minorUnits: Int64((majorValue * 100.0).rounded()),
            currencyCode: currencyCode
        )
    }

    /// 【业务意图】：零元常量便捷构造器。
    /// 【边界条件】：默认币种为 `"CNY"`。
    /// 【副作用说明】：无副作用。
    public static func zero(currencyCode: String = "CNY") -> MonetaryAmount {
        MonetaryAmount(minorUnits: 0, currencyCode: currencyCode)
    }

    /// 【业务意图】：输出适合工程蓝图数字展示的标准化文本（保留两位小数）。
    /// 【边界条件】：仅作基础格式化；复杂多币种本地化由展示层处理。
    /// 【副作用说明】：纯计算属性，无副作用。
    public var formattedDisplay: String {
        let major = Double(minorUnits) / 100.0
        let prefix = currencyCode == "CNY" ? "¥" : "\(currencyCode) "
        return String(format: "%@%.2f", prefix, major)
    }
}
