import Foundation

/// 【职责说明】：资产清单与保险估值导出自定义选项配置值对象。
/// 【设计模式】：值对象模式 (Value Object DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct ValuationExportOptions: Hashable, Sendable {
    /// 报告抬头归属家庭名称（默认 `"Hearth 家庭"`）。
    public var householdName: String
    /// 是否将已归档历史资产纳入导出清单。
    public var includeArchived: Bool
    /// 统一折算结算币种代码（默认 `"CNY"`）。
    public var baseCurrencyCode: String
    /// 保险估值测算档位（默认 `.recommendedReplacement`）。
    public var insuranceTier: InsuranceCoverageTier
    /// 保险估值 PDF 是否附加独立「凭证附件引用页」。
    public var includeDocumentAppendix: Bool
    /// 存在零价或未填购入价物品时是否在报告中展示提示条。
    public var includeZeroPriceNotice: Bool
    /// 用户补充投保/留档备注。
    public var reportNote: String

    /// 【业务意图】：构造导出选项配置。
    /// 【边界条件】：缺省值遵循默认人民币、排除归档与包含凭证引用页的标准口径。
    /// 【副作用说明】：无副作用。
    public init(
        householdName: String = "Hearth 家庭",
        includeArchived: Bool = false,
        baseCurrencyCode: String = "CNY",
        insuranceTier: InsuranceCoverageTier = .recommendedReplacement,
        includeDocumentAppendix: Bool = true,
        includeZeroPriceNotice: Bool = true,
        reportNote: String = ""
    ) {
        self.householdName = householdName
        self.includeArchived = includeArchived
        self.baseCurrencyCode = baseCurrencyCode
        self.insuranceTier = insuranceTier
        self.includeDocumentAppendix = includeDocumentAppendix
        self.includeZeroPriceNotice = includeZeroPriceNotice
        self.reportNote = reportNote
    }
}

/// 【职责说明】：统一描述已导出的资产清单或保险估值成品（兼容 PDF 与 CSV 两种格式及「文件」App 落盘元数据）。
/// 【设计模式】：值对象模式 (Value Object DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct ExportedValuationArtifact: Identifiable, Hashable, Sendable {
    /// 成品唯一标识。
    public let id: UUID
    /// 导出报告类型。
    public let kind: ValuationExportReportKind
    /// 文件格式（PDF / CSV）。
    public let format: ValuationExportFileFormat
    /// 展示标题。
    public let title: String
    /// 工程图号。
    public let figureCode: String
    /// 建议落盘文件名（含扩展名）。
    public let suggestedFileName: String
    /// 原始文件字节流。
    public let data: Data
    /// 临时目录可分享文件 URL。
    public let fileURL: URL
    /// 数据行数（仅 CSV 有意义）。
    public let rowCount: Int?
    /// 页数（仅 PDF 有意义）。
    public let pageCount: Int?
    /// 生成时间戳。
    public let generatedAt: Date

    /// 【业务意图】：构造统一估值导出成品描述符。
    /// 【边界条件】：`data` 应与 `format` 匹配。
    /// 【副作用说明】：无副作用。
    public init(
        id: UUID = UUID(),
        kind: ValuationExportReportKind,
        format: ValuationExportFileFormat,
        title: String,
        figureCode: String,
        suggestedFileName: String,
        data: Data,
        fileURL: URL,
        rowCount: Int? = nil,
        pageCount: Int? = nil,
        generatedAt: Date = Date()
    ) {
        self.id = id
        self.kind = kind
        self.format = format
        self.title = title
        self.figureCode = figureCode
        self.suggestedFileName = suggestedFileName
        self.data = data
        self.fileURL = fileURL
        self.rowCount = rowCount
        self.pageCount = pageCount
        self.generatedAt = generatedAt
    }
}

/// 【职责说明】：家庭资产明细清单 RFC 4180 CSV 生成器与解析器，支持 UTF-8 BOM 防乱码、电子表格公式注入防御及双向预览解析。
/// 【设计模式】：无状态建造者 / 序列化器 (Stateless Builder & Parser)。
/// 【设计原则】：遵循单一职责原则(SRP)，仅消费纯领域估值报告模型，零第三方依赖。
public enum AssetInventoryCSVExporter {
    /// UTF-8 BOM 字节头，保证 Excel / WPS / Numbers 直接打开中文零乱码。
    public static let utf8BOM = Data([0xEF, 0xBB, 0xBF])

    /// 【业务意图】：根据结算币种动态生成 23 列标准表头。
    /// 【边界条件】：币种为空时回落 `"CNY"`。
    /// 【副作用说明】：无副作用。
    public static func headers(baseCurrencyCode: String = "CNY") -> [String] {
        let cur = baseCurrencyCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let code = cur.isEmpty ? "CNY" : cur
        return [
            "资产编号",
            "资产名称",
            "品牌",
            "型号",
            "序列号",
            "所属房间",
            "资产品类",
            "生命周期状态",
            "购入日期",
            "原币种",
            "购入原价(原币种)",
            "取得成本(\(code))",
            "折旧方式",
            "当前残值(\(code))",
            "重置成本(\(code))",
            "建议投保额(\(code))",
            "累计维保(\(code))",
            "累计报修(\(code))",
            "全生命周期TCO(\(code))",
            "保修状态",
            "维保健康度",
            "凭证数量",
            "关联文档引用"
        ]
    }

    /// 【业务意图】：将 `HouseholdInsuranceValuationReport` 渲染为带 UTF-8 BOM 的 RFC 4180 CSV 字节流。
    /// 【边界条件】：
    /// 1. 资产为空时仍输出合法表头行；
    /// 2. 所有文本单元格转义引号并防御 `=`, `+`, `-`, `@` 开头的公式注入；
    /// 3. 金额统一输出两位小数纯数字以便电子表格直接汇总。
    /// 【副作用说明】：纯内存渲染，无磁盘副作用。
    public static func generateCSVData(
        report: HouseholdInsuranceValuationReport,
        options: ValuationExportOptions = ValuationExportOptions()
    ) -> Data {
        var lines: [String] = []
        let headerCells = headers(baseCurrencyCode: report.baseCurrencyCode).map { escapeCSVCell($0, sanitizeFormula: false) }
        lines.append(headerCells.joined(separator: ","))

        let dateFormatter = DateFormatter()
        dateFormatter.calendar = Calendar(identifier: .gregorian)
        dateFormatter.locale = Locale(identifier: "zh_CN")
        dateFormatter.dateFormat = "yyyy-MM-dd"

        for (index, item) in report.assetItems.enumerated() {
            let assetCode = String(format: "AST-%03d", index + 1)
            let purchaseDateStr = item.asset.purchaseDate.map { dateFormatter.string(from: $0) } ?? "未填写"
            let rawOriginalStr = item.originalPurchaseAmount.map { formatDecimal($0.minorUnits) } ?? "0.00"
            let warrantyLabel = warrantyStateDisplayName(item.warrantyCoverageState)
            let docsText = item.linkedDocumentTitles.isEmpty ? "无" : item.linkedDocumentTitles.joined(separator: "; ")

            let rowValues: [(String, Bool)] = [
                (assetCode, false),
                (item.asset.name, true),
                (item.asset.brand.isEmpty ? "-" : item.asset.brand, true),
                (item.asset.modelNumber.isEmpty ? "-" : item.asset.modelNumber, true),
                (item.asset.serialNumber.isEmpty ? "-" : item.asset.serialNumber, true),
                (item.roomName, true),
                (HearthSymbolCatalog.label(for: item.asset.category), false),
                (HearthSymbolCatalog.label(for: item.asset.lifecycleState), false),
                (purchaseDateStr, false),
                (item.originalCurrencyCode, false),
                (rawOriginalStr, false),
                (formatDecimal(item.purchasePrice.minorUnits), false),
                (item.asset.depreciationMethod.displayName, false),
                (formatDecimal(item.residualValue.minorUnits), false),
                (formatDecimal(item.replacementCost.minorUnits), false),
                (formatDecimal(item.recommendedInsuredValue.minorUnits), false),
                (formatDecimal(item.maintenanceSpend.minorUnits), false),
                (formatDecimal(item.repairSpend.minorUnits), false),
                (formatDecimal(item.totalTCO.minorUnits), false),
                (warrantyLabel, false),
                (item.maintenanceHealthTier.displayName, false),
                ("\(item.attachedDocumentCount)", false),
                (docsText, true)
            ]

            let escaped = rowValues.map { escapeCSVCell($0.0, sanitizeFormula: $0.1) }
            lines.append(escaped.joined(separator: ","))
        }

        // 若启用备忘备注或零价说明，在末尾注释/汇总尾行写明口径
        if !options.reportNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let noteSummary = "口径备注：\(options.reportNote.trimmingCharacters(in: .whitespacesAndNewlines))"
            lines.append(escapeCSVCell(noteSummary, sanitizeFormula: true))
        }

        let bodyString = lines.joined(separator: "\r\n") + "\r\n"
        var output = utf8BOM
        if let bodyData = bodyString.data(using: .utf8) {
            output.append(bodyData)
        }
        return output
    }

    /// 【业务意图】：解析 CSV 字节流为表头与数据二维数组，供内嵌预览表格与单元测试核验使用。
    /// 【边界条件】：自动剥离 UTF-8 BOM 并正确解析双引号包裹的逗号、换行与双引号转义。
    /// 【副作用说明】：纯内存解析，无副作用。
    public static func parsePreviewRows(
        from data: Data,
        maxRows: Int = 100
    ) -> (headers: [String], rows: [[String]], totalRowCount: Int) {
        var cleanData = data
        if cleanData.starts(with: utf8BOM) {
            cleanData = cleanData.dropFirst(utf8BOM.count)
        }
        guard let rawText = String(data: cleanData, encoding: .utf8), !rawText.isEmpty else {
            return ([], [], 0)
        }

        let parsedRecords = parseRFC4180Records(rawText)
        guard let headerRow = parsedRecords.first else {
            return ([], [], 0)
        }
        let dataRows = Array(parsedRecords.dropFirst())
        let limitedRows = maxRows > 0 ? Array(dataRows.prefix(maxRows)) : []
        return (headerRow, limitedRows, dataRows.count)
    }

    /// 【业务意图】：将 CSV 字节流落盘至临时目录供系统 `ShareLink` 分享使用。
    /// 【边界条件】：自动清理文件名非法字符并创建目标临时子目录。
    /// 【副作用说明】：在临时目录写入 `.csv` 文件。
    public static func writeTemporaryCSV(data: Data, fileNamePrefix: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("HearthValuationReports", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let safePrefix = fileNamePrefix
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: " ", with: "_")
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let fileURL = dir.appendingPathComponent("\(safePrefix)-\(formatter.string(from: Date())).csv")
        try data.write(to: fileURL, options: [.atomic])
        return fileURL
    }

    // MARK: - 内部 RFC 4180 编码与解析辅助

    private static func formatDecimal(_ minorUnits: Int64) -> String {
        String(format: "%.2f", Double(minorUnits) / 100.0)
    }

    private static func warrantyStateDisplayName(_ state: WarrantyCoverageState) -> String {
        switch state {
        case .active: return "在保中"
        case .expiringSoon: return "临期预警"
        case .expired: return "已过期"
        case .extended: return "延保中"
        case .noWarranty: return "无保修"
        }
    }

    private static func escapeCSVCell(_ raw: String, sanitizeFormula: Bool) -> String {
        var value = raw
            .replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
        if sanitizeFormula, let first = value.first, "=+-@\t".contains(first) {
            value = "'" + value
        }
        let needsQuotes = value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r")
        if needsQuotes {
            let escapedQuotes = value.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escapedQuotes)\""
        }
        return value
    }

    private static func parseRFC4180Records(_ text: String) -> [[String]] {
        var records: [[String]] = []
        var currentRow: [String] = []
        var currentField = ""
        var inQuotes = false

        let scalars = Array(text.unicodeScalars)
        var i = 0
        while i < scalars.count {
            let ch = scalars[i]
            if inQuotes {
                if ch == "\"" {
                    if i + 1 < scalars.count && scalars[i + 1] == "\"" {
                        currentField.append("\"")
                        i += 2
                        continue
                    } else {
                        inQuotes = false
                    }
                } else {
                    currentField.unicodeScalars.append(ch)
                }
            } else {
                if ch == "\"" {
                    inQuotes = true
                } else if ch == "," {
                    currentRow.append(currentField)
                    currentField = ""
                } else if ch == "\r" {
                    if i + 1 < scalars.count && scalars[i + 1] == "\n" {
                        i += 1
                    }
                    currentRow.append(currentField)
                    if !(currentRow.count == 1 && currentRow[0].isEmpty) {
                        records.append(currentRow)
                    }
                    currentRow = []
                    currentField = ""
                } else if ch == "\n" {
                    currentRow.append(currentField)
                    if !(currentRow.count == 1 && currentRow[0].isEmpty) {
                        records.append(currentRow)
                    }
                    currentRow = []
                    currentField = ""
                } else {
                    currentField.unicodeScalars.append(ch)
                }
            }
            i += 1
        }

        if !currentField.isEmpty || !currentRow.isEmpty {
            currentRow.append(currentField)
            records.append(currentRow)
        }
        return records
    }
}
