import Foundation

/// 【职责说明】：全应用统一深度链接路由枚举，覆盖总览、资产台账、维保中心、保修追踪、文档金库与估值导出工作室，并同时为第 9 步快捷指令与第 10 步 WidgetKit 提供标准路由契约。
/// 【设计模式】：命令路由值对象 (Route Value Object) + 统一解析器。
/// 【设计原则】：遵循单一职责原则(SRP)与迪米特法则(LoD)，任何入口仅构造深链值对象即可安全跳转。
public enum HearthDeepLink: Equatable, Hashable, Sendable {
    /// 跳转「01 总览」驾驶舱。
    case overview
    /// 跳转「02 资产台账」主列表。
    case assetsTab
    /// 跳转「02 资产台账」并直达指定资产详情页。
    case asset(id: UUID)
    /// 跳转「03 维保」工作台。
    case maintenanceTab
    /// 跳转「03 维保」并直达指定维保任务详情页。
    case maintenanceTask(id: UUID)
    /// 跳转「03 维保」下的保修工作台并打开独立保修总览页。
    case warrantyOverview
    /// 跳转「03 维保」下的保修工作台并直达指定保修档案详情页。
    case warrantyRecord(id: UUID)
    /// 跳转「04 文档金库」主列表。
    case documentVaultTab
    /// 跳转「04 文档金库」并直达指定文档详情预览页。
    case documentRecord(id: UUID)
    /// 从任意界面唤起「资产估值与报告导出工作室」。
    case valuationExportStudio(kind: ValuationExportReportKind)

    /// 统一 URL Scheme。
    public static let scheme = "hearth"

    /// 【业务意图】：将统一深度链接路由编码为标准 `hearth://...` URL（供通知、Widget 与快捷指令使用）。
    /// 【边界条件】：始终返回合法非空 URL。
    /// 【副作用说明】：纯计算属性，无副作用。
    public var url: URL {
        let raw: String
        switch self {
        case .overview:
            raw = "\(Self.scheme)://overview"
        case .assetsTab:
            raw = "\(Self.scheme)://assets"
        case .asset(let id):
            raw = "\(Self.scheme)://asset/record/\(id.uuidString)"
        case .maintenanceTab:
            raw = "\(Self.scheme)://maintenance"
        case .maintenanceTask(let id):
            raw = "\(Self.scheme)://maintenance/task/\(id.uuidString)"
        case .warrantyOverview:
            raw = "\(Self.scheme)://warranty/overview"
        case .warrantyRecord(let id):
            raw = "\(Self.scheme)://warranty/record/\(id.uuidString)"
        case .documentVaultTab:
            raw = "\(Self.scheme)://documents"
        case .documentRecord(let id):
            raw = "\(Self.scheme)://document/record/\(id.uuidString)"
        case .valuationExportStudio(let kind):
            let kindQuery: String
            switch kind {
            case .insuranceValuationReport: kindQuery = "insurance"
            case .assetInventory: kindQuery = "inventoryPDF"
            case .assetInventoryCSV: kindQuery = "inventoryCSV"
            case .insuranceTCO: kindQuery = "insuranceTCO"
            }
            raw = "\(Self.scheme)://valuation/export?kind=\(kindQuery)"
        }
        return URL(string: raw) ?? URL(string: "hearth://overview")!
    }

    /// 【业务意图】：返回用于跨模块/测试定位的稳定 URL 字符串。
    /// 【边界条件】：无。
    /// 【副作用说明】：无副作用。
    public var urlString: String {
        url.absoluteString
    }

    /// 【业务意图】：从 `hearth://...` URL 解析出强类型 `HearthDeepLink` 路由对象。
    /// 【边界条件】：忽略 Scheme 与 Host 大小写；未知路径或非法 UUID 返回 `nil`。
    /// 【副作用说明】：无副作用。
    public init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme,
              let host = url.host?.lowercased() else {
            return nil
        }

        let segments = url.pathComponents.filter { $0 != "/" }

        switch host {
        case "overview":
            self = .overview
        case "assets":
            self = .assetsTab
        case "asset":
            guard segments.count >= 2,
                  segments[0].lowercased() == "record",
                  let id = UUID(uuidString: segments[1]) else {
                return nil
            }
            self = .asset(id: id)
        case "maintenance":
            if segments.isEmpty {
                self = .maintenanceTab
            } else if segments.count >= 2,
                      segments[0].lowercased() == "task",
                      let id = UUID(uuidString: segments[1]) {
                self = .maintenanceTask(id: id)
            } else {
                return nil
            }
        case "warranty":
            if segments.count >= 1, segments[0].lowercased() == "overview" {
                self = .warrantyOverview
            } else if segments.count >= 2,
                      segments[0].lowercased() == "record",
                      let id = UUID(uuidString: segments[1]) {
                self = .warrantyRecord(id: id)
            } else {
                return nil
            }
        case "documents":
            self = .documentVaultTab
        case "document":
            guard segments.count >= 2,
                  segments[0].lowercased() == "record",
                  let id = UUID(uuidString: segments[1]) else {
                return nil
            }
            self = .documentRecord(id: id)
        case "valuation":
            guard segments.first?.lowercased() == "export" else {
                return nil
            }
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            let kindValue = components?.queryItems?
                .first(where: { $0.name.lowercased() == "kind" })?
                .value?
                .lowercased()
            let kind: ValuationExportReportKind
            switch kindValue {
            case "inventorypdf":
                kind = .assetInventory
            case "inventorycsv":
                kind = .assetInventoryCSV
            case "insurancetco":
                kind = .insuranceTCO
            default:
                kind = .insuranceValuationReport
            }
            self = .valuationExportStudio(kind: kind)
        default:
            return nil
        }
    }
}
