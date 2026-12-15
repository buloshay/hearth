import Foundation
import UIKit

/// 【职责说明】：导出生成后的蓝图 PDF 报表成品描述符（含报告类型、字节数据与临时分享文件 URL）。
/// 【设计模式】：值对象模式 (Value Object DTO)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct ExportedBlueprintPDFArtifact: Identifiable, Hashable, Sendable {
    /// 唯一标识。
    public let id: UUID
    /// 导出报告类型。
    public let kind: ValuationExportReportKind
    /// 展示标题。
    public let title: String
    /// 工程图号。
    public let figureCode: String
    /// PDF 原始字节数据。
    public let data: Data
    /// 系统临时目录下的可分享 `.pdf` 文件地址。
    public let fileURL: URL

    /// 【业务意图】：构造 PDF 导出成品对象。
    /// 【边界条件】：`data` 应为合法 PDF。
    /// 【副作用说明】：无副作用。
    public init(
        id: UUID = UUID(),
        kind: ValuationExportReportKind,
        title: String,
        figureCode: String,
        data: Data,
        fileURL: URL
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.figureCode = figureCode
        self.data = data
        self.fileURL = fileURL
    }
}

/// 【职责说明】：全程序化蓝图风格 A4 PDF 报表生成器，零外部图片/版权素材依赖，输出带硫酸纸底色、蓝图网格、四角铜标与多页自动分页的「家庭资产清单」、「保险估值 TCO 报告」与「投保专用保险估值报告（含凭证附件引用页）」。
/// 【设计模式】：建造者/模板渲染器 (Builder / Template Renderer)。
/// 【设计原则】：遵循单一职责原则(SRP)，仅依赖纯领域报表模型与系统 `UIKit/UIGraphicsPDFRenderer`。
public enum BlueprintReportExporter {
    private static let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
    private static let marginX: CGFloat = 36
    private static let topStartY: CGFloat = 54
    private static let bottomLimitY: CGFloat = 780

    private static let paperColor = UIColor(red: 0.957, green: 0.937, blue: 0.902, alpha: 1.0)
    private static let cardColor = UIColor(red: 0.992, green: 0.984, blue: 0.969, alpha: 0.94)
    private static let inkColor = UIColor(red: 0.106, green: 0.212, blue: 0.365, alpha: 1.0)
    private static let copperColor = UIColor(red: 0.784, green: 0.353, blue: 0.196, alpha: 1.0)
    private static let patinaColor = UIColor(red: 0.173, green: 0.435, blue: 0.353, alpha: 1.0)
    private static let mutedColor = UIColor(red: 0.322, green: 0.392, blue: 0.478, alpha: 1.0)
    private static let amberColor = UIColor(red: 0.761, green: 0.471, blue: 0.122, alpha: 1.0)
    private static let alertColor = UIColor(red: 0.725, green: 0.220, blue: 0.220, alpha: 1.0)

    /// 【业务意图】：程序化生成「家庭资产清单」PDF（兼容第 6 步简版签名）。
    /// 【边界条件】：资产为空时仍生成合法单页图纸；支持跨页自动分页。
    /// 【副作用说明】：纯内存渲染，无磁盘副作用。
    public static func generateAssetInventoryPDF(
        report: HouseholdInsuranceValuationReport,
        documentsCount: Int
    ) -> Data {
        generateAssetInventoryPDF(
            report: report,
            documentsCount: documentsCount,
            options: ValuationExportOptions(baseCurrencyCode: report.baseCurrencyCode, insuranceTier: report.insuranceTier)
        )
    }

    /// 【业务意图】：程序化生成带完整多口径、品类/保修摘要与文档引用编号的「家庭资产清单」PDF。
    /// 【边界条件】：支持多币种、零价提示与跨页自动表头重复。
    /// 【副作用说明】：纯内存渲染，无磁盘副作用。
    public static func generateAssetInventoryPDF(
        report: HouseholdInsuranceValuationReport,
        documentsCount: Int,
        options: ValuationExportOptions
    ) -> Data {
        let format = UIGraphicsPDFRendererFormat()
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)
        let dateString = formatDate(report.valuationDate)
        let docCount = max(documentsCount, report.documentReferences.count)
        let householdTitle = options.householdName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Hearth 家庭"
            : options.householdName

        return renderer.pdfData { context in
            var pageNumber = 1
            var cursorY: CGFloat = beginBlueprintPage(
                context: context,
                pageNumber: pageNumber,
                sheetCode: "INV-LIST // \(report.reportCode)",
                title: "\(householdTitle)｜家庭资产清册与估值清单",
                subtitle: "核验日期 \(dateString) · 结算币种 \(report.baseCurrencyCode) · 在册资产 \(report.includedAssetCount) 件 · 凭证 \(docCount) 份"
            )

            // 汇总 4 宫格 KPI（覆盖取得成本 / 当前残值 / 重置成本 / 建议投保）
            let kpiItems: [(String, String, UIColor)] = [
                ("ACQ // 取得成本 (\(report.baseCurrencyCode))", report.totalOriginalValue.formattedDisplay, inkColor),
                ("RESIDUAL // 当前估算残值", report.totalResidualValue.formattedDisplay, copperColor),
                ("REPLACE // 当前重置成本", report.totalReplacementCost.formattedDisplay, patinaColor),
                ("INSURE // 建议投保总额 (\(report.insuranceTier.shortCode))", report.recommendedInsuredTotal.formattedDisplay, inkColor)
            ]
            cursorY = drawSummaryGrid(context: context.cgContext, startY: cursorY, items: kpiItems)
            cursorY += 14

            // SEC-01 按房间分布
            cursorY = drawSectionTitle(
                cg: context.cgContext,
                y: cursorY,
                code: "SEC-01",
                title: "按空间资产估值与重置分布"
            )
            cursorY = drawTableHeader(
                cg: context.cgContext,
                y: cursorY,
                columns: [
                    ("空间位置", 150, .left),
                    ("件数", 46, .right),
                    ("取得成本", 98, .right),
                    ("当前残值", 98, .right),
                    ("重置成本", 98, .right),
                    ("留存", 40, .right)
                ]
            )

            if report.roomBreakdowns.isEmpty {
                cursorY = drawEmptyNotice(cg: context.cgContext, y: cursorY, text: "当前家庭台账暂无在役资产记录。")
            } else {
                for (idx, room) in report.roomBreakdowns.enumerated() {
                    if cursorY + 24 > bottomLimitY {
                        pageNumber += 1
                        cursorY = beginContinuationPage(
                            context: context,
                            pageNumber: pageNumber,
                            sheetCode: "INV-LIST // \(report.reportCode)",
                            sectionTitle: "按空间资产估值分布（续）"
                        )
                        cursorY = drawTableHeader(
                            cg: context.cgContext,
                            y: cursorY,
                            columns: [
                                ("空间位置", 150, .left),
                                ("件数", 46, .right),
                                ("取得成本", 98, .right),
                                ("当前残值", 98, .right),
                                ("重置成本", 98, .right),
                                ("留存", 40, .right)
                            ]
                        )
                    }
                    cursorY = drawTableRow(
                        cg: context.cgContext,
                        y: cursorY,
                        alternate: idx % 2 == 1,
                        cells: [
                            (room.roomName, 150, .left, inkColor),
                            ("\(room.assetCount)", 46, .right, mutedColor),
                            (room.originalTotal.formattedDisplay, 98, .right, inkColor),
                            (room.residualTotal.formattedDisplay, 98, .right, copperColor),
                            (room.replacementTotal.formattedDisplay, 98, .right, patinaColor),
                            ("\(Int((room.retentionRatio * 100).rounded()))%", 40, .right, mutedColor)
                        ]
                    )
                }
            }

            cursorY += 16
            if cursorY + 76 > bottomLimitY {
                pageNumber += 1
                cursorY = beginContinuationPage(
                    context: context,
                    pageNumber: pageNumber,
                    sheetCode: "INV-LIST // \(report.reportCode)",
                    sectionTitle: "按品类与保修状态概要"
                )
            } else {
                cursorY = drawSectionTitle(
                    cg: context.cgContext,
                    y: cursorY,
                    code: "SEC-02",
                    title: "按资产品类与保修状态概要"
                )
            }

            if !report.categoryBreakdowns.isEmpty {
                cursorY = drawTableHeader(
                    cg: context.cgContext,
                    y: cursorY,
                    columns: [
                        ("资产品类", 140, .left),
                        ("件数", 50, .right),
                        ("取得成本", 110, .right),
                        ("当前残值", 110, .right),
                        ("建议投保额", 112, .right)
                    ]
                )
                for (idx, cat) in report.categoryBreakdowns.enumerated() {
                    if cursorY + 24 > bottomLimitY {
                        pageNumber += 1
                        cursorY = beginContinuationPage(
                            context: context,
                            pageNumber: pageNumber,
                            sheetCode: "INV-LIST // \(report.reportCode)",
                            sectionTitle: "按资产品类概要（续）"
                        )
                    }
                    cursorY = drawTableRow(
                        cg: context.cgContext,
                        y: cursorY,
                        alternate: idx % 2 == 1,
                        cells: [
                            (HearthSymbolCatalog.label(for: cat.category), 140, .left, inkColor),
                            ("\(cat.assetCount)", 50, .right, mutedColor),
                            (cat.originalTotal.formattedDisplay, 110, .right, inkColor),
                            (cat.residualTotal.formattedDisplay, 110, .right, copperColor),
                            (cat.recommendedInsuredTotal.formattedDisplay, 112, .right, patinaColor)
                        ]
                    )
                }
            } else {
                cursorY = drawEmptyNotice(cg: context.cgContext, y: cursorY, text: "暂无分类汇总数据。")
            }

            cursorY += 16
            if cursorY + 70 > bottomLimitY {
                pageNumber += 1
                cursorY = beginContinuationPage(
                    context: context,
                    pageNumber: pageNumber,
                    sheetCode: "INV-LIST // \(report.reportCode)",
                    sectionTitle: "家庭资产明细清册"
                )
            } else {
                cursorY = drawSectionTitle(
                    cg: context.cgContext,
                    y: cursorY,
                    code: "SEC-03",
                    title: "家庭资产明细清册（名称 / 房间 / 品类 / 购入价 / 残值 / 保修 / 文档引用）"
                )
            }

            let inventoryColumns: [(String, CGFloat, NSTextAlignment)] = [
                ("资产名称 / 型号", 132, .left),
                ("房间 / 品类", 92, .left),
                ("购入价", 72, .right),
                ("当前残值", 72, .right),
                ("保修状态", 58, .center),
                ("文档引用", 96, .left)
            ]
            cursorY = drawTableHeader(cg: context.cgContext, y: cursorY, columns: inventoryColumns)

            if report.assetItems.isEmpty {
                _ = drawEmptyNotice(cg: context.cgContext, y: cursorY, text: "暂无资产明细可导出。")
            } else {
                for (idx, item) in report.assetItems.enumerated() {
                    if cursorY + 26 > bottomLimitY {
                        pageNumber += 1
                        cursorY = beginContinuationPage(
                            context: context,
                            pageNumber: pageNumber,
                            sheetCode: "INV-LIST // \(report.reportCode)",
                            sectionTitle: "家庭资产明细清册（续）"
                        )
                        cursorY = drawTableHeader(cg: context.cgContext, y: cursorY, columns: inventoryColumns)
                    }
                    let modelTag = item.asset.modelNumber.isEmpty ? item.asset.brand : item.asset.modelNumber
                    let titleLabel = modelTag.isEmpty ? item.asset.name : "\(item.asset.name) (\(modelTag))"
                    let roomCategory = "\(item.roomName) · \(HearthSymbolCatalog.label(for: item.asset.category))"
                    let warrantyLabel = warrantyShortLabel(item.warrantyCoverageState)
                    let docRefLabel = item.linkedDocumentTitles.isEmpty
                        ? "无"
                        : item.linkedDocumentTitles.joined(separator: "; ")

                    cursorY = drawTableRow(
                        cg: context.cgContext,
                        y: cursorY,
                        alternate: idx % 2 == 1,
                        cells: [
                            (titleLabel, 132, .left, inkColor),
                            (roomCategory, 92, .left, mutedColor),
                            (item.purchasePrice.formattedDisplay, 72, .right, inkColor),
                            (item.residualValue.formattedDisplay, 72, .right, copperColor),
                            (warrantyLabel, 58, .center, warrantyColor(item.warrantyCoverageState)),
                            (docRefLabel, 96, .left, mutedColor)
                        ]
                    )
                }
            }
        }
    }

    /// 【业务意图】：程序化生成面向家庭投保的「保险估值报告」PDF（含建议投保总额、多口径汇总、四维分布、逐件投保明细与独立凭证附件引用页）。
    /// 【边界条件】：当 `options.includeDocumentAppendix == true` 时强制另起一页渲染独立凭证附件引用索引及缺失发票预警。
    /// 【副作用说明】：纯内存渲染，无磁盘副作用。
    public static func generateInsuranceValuationReportPDF(
        report: HouseholdInsuranceValuationReport,
        documents: [DocumentRecordEntity],
        options: ValuationExportOptions = ValuationExportOptions()
    ) -> Data {
        let format = UIGraphicsPDFRendererFormat()
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)
        let dateString = formatDate(report.valuationDate)
        let householdTitle = options.householdName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Hearth 家庭"
            : options.householdName

        return renderer.pdfData { context in
            var pageNumber = 1
            var cursorY = beginBlueprintPage(
                context: context,
                pageNumber: pageNumber,
                sheetCode: "INS-VAL // \(report.reportCode)",
                title: "\(householdTitle)｜家庭财产保险估值报告",
                subtitle: "基准日 \(dateString) · 结算币种 \(report.baseCurrencyCode) · 方案：\(report.insuranceTier.displayName) · 凭证 \(max(documents.count, report.documentReferences.count)) 份"
            )

            // 投保主指标横幅（建议投保总额）
            cursorY = drawHeroInsuredBanner(
                cg: context.cgContext,
                y: cursorY,
                recommendedTotal: report.recommendedInsuredTotal.formattedDisplay,
                tierTitle: report.insuranceTier.displayName,
                tierNote: report.insuranceTier.summaryNote,
                assetCount: report.includedAssetCount,
                retentionRatio: report.retentionRatio
            )
            cursorY += 12

            // 四宫格多口径对照
            let kpiItems: [(String, String, UIColor)] = [
                ("ACQ // 取得成本总计", report.totalOriginalValue.formattedDisplay, inkColor),
                ("RESIDUAL // 当前折旧残值", report.totalResidualValue.formattedDisplay, patinaColor),
                ("REPLACE // 当前重置成本", report.totalReplacementCost.formattedDisplay, copperColor),
                ("WARRANTY // 有效保修覆盖原值", report.insuredCoveredValue.formattedDisplay, inkColor)
            ]
            cursorY = drawSummaryGrid(context: context.cgContext, startY: cursorY, items: kpiItems)
            cursorY += 10

            // 多币种折算披露（当涉及非单一基准币种时展示）
            if report.currencyBreakdowns.count > 1 || report.currencyBreakdowns.contains(where: { $0.currencyCode != report.baseCurrencyCode }) {
                cursorY = drawSectionTitle(
                    cg: context.cgContext,
                    y: cursorY,
                    code: "FX-CONV",
                    title: "多币种购置汇率折算口径披露（基准：\(report.baseCurrencyCode)）"
                )
                cursorY = drawTableHeader(
                    cg: context.cgContext,
                    y: cursorY,
                    columns: [
                        ("原币种", 80, .left),
                        ("资产件数", 70, .right),
                        ("原币种合计", 130, .right),
                        ("折算汇率", 90, .right),
                        ("折算后取得成本", 152, .right)
                    ]
                )
                for (idx, fx) in report.currencyBreakdowns.enumerated() {
                    let rateText = fx.isRecognizedCurrency ? String(format: "%.4f", fx.appliedRate) : "1.0000 (回退)"
                    cursorY = drawTableRow(
                        cg: context.cgContext,
                        y: cursorY,
                        alternate: idx % 2 == 1,
                        cells: [
                            (fx.currencyCode, 80, .left, inkColor),
                            ("\(fx.assetCount)", 70, .right, mutedColor),
                            (fx.originalTotalInSourceCurrency.formattedDisplay, 130, .right, inkColor),
                            (rateText, 90, .right, fx.isRecognizedCurrency ? patinaColor : amberColor),
                            (fx.normalizedOriginalTotal.formattedDisplay, 152, .right, copperColor)
                        ]
                    )
                }
                cursorY += 12
            }

            // 零价/赠品提醒框
            if options.includeZeroPriceNotice && report.zeroPricedAssetCount > 0 {
                let noticeText = "零价 / 赠品口径提示：本台账共有 \(report.zeroPricedAssetCount) 件资产未录入购入价或记为 0 元（含赠品/附带配件），已纳入清单计数且按 0 元计入保额，未推高重置估值。"
                cursorY = drawNoticeBanner(
                    cg: context.cgContext,
                    y: cursorY,
                    accent: amberColor,
                    text: noticeText
                )
                cursorY += 12
            }

            // 分项 1：按房间投保额分布
            if cursorY + 80 > bottomLimitY {
                pageNumber += 1
                cursorY = beginContinuationPage(
                    context: context,
                    pageNumber: pageNumber,
                    sheetCode: "INS-VAL // \(report.reportCode)",
                    sectionTitle: "按房间建议投保分布"
                )
            } else {
                cursorY = drawSectionTitle(
                    cg: context.cgContext,
                    y: cursorY,
                    code: "INS-RM",
                    title: "分项一：按空间位置建议投保分布"
                )
            }

            let roomColumns: [(String, CGFloat, NSTextAlignment)] = [
                ("空间位置", 136, .left),
                ("件数", 44, .right),
                ("当前残值", 92, .right),
                ("重置成本", 92, .right),
                ("建议投保额", 98, .right),
                ("占比", 60, .right)
            ]
            cursorY = drawTableHeader(cg: context.cgContext, y: cursorY, columns: roomColumns)
            let totalInsuredDenominator = max(1, report.recommendedInsuredTotal.minorUnits)

            if report.roomBreakdowns.isEmpty {
                cursorY = drawEmptyNotice(cg: context.cgContext, y: cursorY, text: "暂无空间分项估值数据。")
            } else {
                for (idx, room) in report.roomBreakdowns.enumerated() {
                    if cursorY + 24 > bottomLimitY {
                        pageNumber += 1
                        cursorY = beginContinuationPage(
                            context: context,
                            pageNumber: pageNumber,
                            sheetCode: "INS-VAL // \(report.reportCode)",
                            sectionTitle: "按空间位置建议投保分布（续）"
                        )
                        cursorY = drawTableHeader(cg: context.cgContext, y: cursorY, columns: roomColumns)
                    }
                    let sharePct = report.recommendedInsuredTotal.minorUnits > 0
                        ? "\(Int((Double(room.recommendedInsuredTotal.minorUnits) / Double(totalInsuredDenominator) * 100).rounded()))%"
                        : "0%"
                    cursorY = drawTableRow(
                        cg: context.cgContext,
                        y: cursorY,
                        alternate: idx % 2 == 1,
                        cells: [
                            (room.roomName, 136, .left, inkColor),
                            ("\(room.assetCount)", 44, .right, mutedColor),
                            (room.residualTotal.formattedDisplay, 92, .right, patinaColor),
                            (room.replacementTotal.formattedDisplay, 92, .right, inkColor),
                            (room.recommendedInsuredTotal.formattedDisplay, 98, .right, copperColor),
                            (sharePct, 60, .right, mutedColor)
                        ]
                    )
                }
            }

            cursorY += 14
            // 分项 2：按品类分布
            if cursorY + 80 > bottomLimitY {
                pageNumber += 1
                cursorY = beginContinuationPage(
                    context: context,
                    pageNumber: pageNumber,
                    sheetCode: "INS-VAL // \(report.reportCode)",
                    sectionTitle: "按资产品类建议投保分布"
                )
            } else {
                cursorY = drawSectionTitle(
                    cg: context.cgContext,
                    y: cursorY,
                    code: "INS-CAT",
                    title: "分项二：按资产品类建议投保分布"
                )
            }

            let catColumns: [(String, CGFloat, NSTextAlignment)] = [
                ("资产品类", 136, .left),
                ("件数", 44, .right),
                ("取得成本", 92, .right),
                ("当前残值", 92, .right),
                ("重置成本", 92, .right),
                ("建议投保额", 66, .right)
            ]
            cursorY = drawTableHeader(cg: context.cgContext, y: cursorY, columns: catColumns)
            if report.categoryBreakdowns.isEmpty {
                cursorY = drawEmptyNotice(cg: context.cgContext, y: cursorY, text: "暂无机电品类估值数据。")
            } else {
                for (idx, cat) in report.categoryBreakdowns.enumerated() {
                    if cursorY + 24 > bottomLimitY {
                        pageNumber += 1
                        cursorY = beginContinuationPage(
                            context: context,
                            pageNumber: pageNumber,
                            sheetCode: "INS-VAL // \(report.reportCode)",
                            sectionTitle: "按资产品类建议投保分布（续）"
                        )
                        cursorY = drawTableHeader(cg: context.cgContext, y: cursorY, columns: catColumns)
                    }
                    cursorY = drawTableRow(
                        cg: context.cgContext,
                        y: cursorY,
                        alternate: idx % 2 == 1,
                        cells: [
                            (HearthSymbolCatalog.label(for: cat.category), 136, .left, inkColor),
                            ("\(cat.assetCount)", 44, .right, mutedColor),
                            (cat.originalTotal.formattedDisplay, 92, .right, inkColor),
                            (cat.residualTotal.formattedDisplay, 92, .right, patinaColor),
                            (cat.replacementTotal.formattedDisplay, 92, .right, mutedColor),
                            (cat.recommendedInsuredTotal.formattedDisplay, 66, .right, copperColor)
                        ]
                    )
                }
            }

            cursorY += 14
            // 分项 3：保修状态与维保健康度风险画像
            if cursorY + 110 > bottomLimitY {
                pageNumber += 1
                cursorY = beginContinuationPage(
                    context: context,
                    pageNumber: pageNumber,
                    sheetCode: "INS-VAL // \(report.reportCode)",
                    sectionTitle: "保修状态与维保健康度风险画像"
                )
            } else {
                cursorY = drawSectionTitle(
                    cg: context.cgContext,
                    y: cursorY,
                    code: "INS-RISK",
                    title: "分项三：保修状态与维保健康度风险聚合"
                )
            }

            let riskColumns: [(String, CGFloat, NSTextAlignment)] = [
                ("风险维度 / 状态", 160, .left),
                ("资产件数", 64, .right),
                ("当前残值", 100, .right),
                ("重置成本", 100, .right),
                ("建议投保额", 98, .right)
            ]
            cursorY = drawTableHeader(cg: context.cgContext, y: cursorY, columns: riskColumns)
            var riskRowIdx = 0
            for w in report.warrantyStatusBreakdowns {
                if cursorY + 24 > bottomLimitY {
                    pageNumber += 1
                    cursorY = beginContinuationPage(
                        context: context,
                        pageNumber: pageNumber,
                        sheetCode: "INS-VAL // \(report.reportCode)",
                        sectionTitle: "保修与维保风险聚合（续）"
                    )
                    cursorY = drawTableHeader(cg: context.cgContext, y: cursorY, columns: riskColumns)
                }
                cursorY = drawTableRow(
                    cg: context.cgContext,
                    y: cursorY,
                    alternate: riskRowIdx % 2 == 1,
                    cells: [
                        ("保修 · \(warrantyFullLabel(w.state))", 160, .left, warrantyColor(w.state)),
                        ("\(w.assetCount)", 64, .right, mutedColor),
                        (w.residualTotal.formattedDisplay, 100, .right, inkColor),
                        (w.replacementTotal.formattedDisplay, 100, .right, mutedColor),
                        (w.recommendedInsuredTotal.formattedDisplay, 98, .right, copperColor)
                    ]
                )
                riskRowIdx += 1
            }
            for m in report.maintenanceHealthBreakdowns {
                if cursorY + 24 > bottomLimitY {
                    pageNumber += 1
                    cursorY = beginContinuationPage(
                        context: context,
                        pageNumber: pageNumber,
                        sheetCode: "INS-VAL // \(report.reportCode)",
                        sectionTitle: "保修与维保风险聚合（续）"
                    )
                    cursorY = drawTableHeader(cg: context.cgContext, y: cursorY, columns: riskColumns)
                }
                cursorY = drawTableRow(
                    cg: context.cgContext,
                    y: cursorY,
                    alternate: riskRowIdx % 2 == 1,
                    cells: [
                        ("维保 · \(m.tier.displayName)", 160, .left, maintenanceColor(m.tier)),
                        ("\(m.assetCount)", 64, .right, mutedColor),
                        (m.residualTotal.formattedDisplay, 100, .right, inkColor),
                        (m.replacementTotal.formattedDisplay, 100, .right, mutedColor),
                        (m.recommendedInsuredTotal.formattedDisplay, 98, .right, copperColor)
                    ]
                )
                riskRowIdx += 1
            }

            cursorY += 16
            // 逐项投保标的明细
            if cursorY + 70 > bottomLimitY {
                pageNumber += 1
                cursorY = beginContinuationPage(
                    context: context,
                    pageNumber: pageNumber,
                    sheetCode: "INS-VAL // \(report.reportCode)",
                    sectionTitle: "逐件投保标的估值明细"
                )
            } else {
                cursorY = drawSectionTitle(
                    cg: context.cgContext,
                    y: cursorY,
                    code: "INS-ITEM",
                    title: "逐件投保标的估值明细（含重置成本、建议保额与凭证引注）"
                )
            }

            let detailColumns: [(String, CGFloat, NSTextAlignment)] = [
                ("资产名称 / 型号", 128, .left),
                ("空间 / 凭证", 86, .left),
                ("取得成本", 74, .right),
                ("当前残值", 74, .right),
                ("重置成本", 78, .right),
                ("建议保额", 82, .right)
            ]
            cursorY = drawTableHeader(cg: context.cgContext, y: cursorY, columns: detailColumns)

            if report.assetItems.isEmpty {
                cursorY = drawEmptyNotice(cg: context.cgContext, y: cursorY, text: "暂无资产明细。")
            } else {
                for (idx, item) in report.assetItems.enumerated() {
                    if cursorY + 26 > bottomLimitY {
                        pageNumber += 1
                        cursorY = beginContinuationPage(
                            context: context,
                            pageNumber: pageNumber,
                            sheetCode: "INS-VAL // \(report.reportCode)",
                            sectionTitle: "逐件投保标的估值明细（续）"
                        )
                        cursorY = drawTableHeader(cg: context.cgContext, y: cursorY, columns: detailColumns)
                    }
                    let modelTag = item.asset.modelNumber.isEmpty ? item.asset.brand : item.asset.modelNumber
                    let titleLabel = modelTag.isEmpty ? item.asset.name : "\(item.asset.name) (\(modelTag))"
                    let docCodeBadge = item.attachedDocumentCount > 0 ? "\(item.attachedDocumentCount)档" : "缺凭证"
                    let locAndDoc = "\(item.roomName) · \(docCodeBadge)"

                    cursorY = drawTableRow(
                        cg: context.cgContext,
                        y: cursorY,
                        alternate: idx % 2 == 1,
                        cells: [
                            (titleLabel, 128, .left, inkColor),
                            (locAndDoc, 86, .left, item.attachedDocumentCount > 0 ? mutedColor : amberColor),
                            (item.purchasePrice.formattedDisplay, 74, .right, inkColor),
                            (item.residualValue.formattedDisplay, 74, .right, patinaColor),
                            (item.replacementCost.formattedDisplay, 78, .right, mutedColor),
                            (item.recommendedInsuredValue.formattedDisplay, 82, .right, copperColor)
                        ]
                    )
                }
            }

            // 独立附录页：凭证附件引用页
            if options.includeDocumentAppendix {
                pageNumber += 1
                cursorY = beginBlueprintPage(
                    context: context,
                    pageNumber: pageNumber,
                    sheetCode: "INS-ATT // \(report.reportCode)",
                    title: "附录：凭证附件引用索引与核验说明",
                    subtitle: "共关联索引 \(report.documentReferences.count) 份本地沙盒加密凭证 · 供投保核保与理赔举证调阅"
                )

                cursorY = drawSectionTitle(
                    cg: context.cgContext,
                    y: cursorY,
                    code: "ATT-IDX",
                    title: "家庭凭证附件引用目录（发票 / 保单 / 合同 / 图纸 / 说明书）"
                )

                let docColumns: [(String, CGFloat, NSTextAlignment)] = [
                    ("索引号", 56, .left),
                    ("凭证标题", 148, .left),
                    ("分类", 72, .left),
                    ("关联资产", 112, .left),
                    ("归档日期", 68, .center),
                    ("指纹 / 页数", 66, .right)
                ]
                cursorY = drawTableHeader(cg: context.cgContext, y: cursorY, columns: docColumns)

                if report.documentReferences.isEmpty {
                    cursorY = drawEmptyNotice(cg: context.cgContext, y: cursorY, text: "当前文档金库尚未归档发票或保单凭证。")
                } else {
                    for (idx, ref) in report.documentReferences.enumerated() {
                        if cursorY + 24 > bottomLimitY {
                            pageNumber += 1
                            cursorY = beginContinuationPage(
                                context: context,
                                pageNumber: pageNumber,
                                sheetCode: "INS-ATT // \(report.reportCode)",
                                sectionTitle: "家庭凭证附件引用目录（续）"
                            )
                            cursorY = drawTableHeader(cg: context.cgContext, y: cursorY, columns: docColumns)
                        }
                        let hashOrPages = ref.checksumPrefix.isEmpty
                            ? "\(ref.pageCount)P"
                            : "\(ref.pageCount)P · \(String(ref.checksumPrefix.prefix(6)))"
                        cursorY = drawTableRow(
                            cg: context.cgContext,
                            y: cursorY,
                            alternate: idx % 2 == 1,
                            cells: [
                                (ref.referenceCode, 56, .left, copperColor),
                                (ref.title, 148, .left, inkColor),
                                (ref.effectiveCategoryName, 72, .left, mutedColor),
                                (ref.linkedAssetName, 112, .left, inkColor),
                                (formatDate(ref.archivedDate), 68, .center, mutedColor),
                                (hashOrPages, 66, .right, patinaColor)
                            ]
                        )
                    }
                }

                // 缺少凭证的高价值资产提醒（残值 >= 2,000 基准币种单位）
                let highValueMissingDocs = report.assetItems.filter {
                    $0.attachedDocumentCount == 0 && $0.residualValue.minorUnits >= 200_000
                }
                cursorY += 14
                if !highValueMissingDocs.isEmpty && cursorY + 64 <= bottomLimitY {
                    let names = highValueMissingDocs.prefix(5).map(\.asset.name).joined(separator: "、")
                    let suffix = highValueMissingDocs.count > 5 ? " 等 \(highValueMissingDocs.count) 件" : " 共 \(highValueMissingDocs.count) 件"
                    cursorY = drawNoticeBanner(
                        cg: context.cgContext,
                        y: cursorY,
                        accent: amberColor,
                        text: "核保缺口提示：高价值资产「\(names)」\(suffix) 尚未关联电子发票或保单原件，建议在「04 文档金库」补录以提升理赔举证力。"
                    )
                    cursorY += 10
                }

                // 底部签章声明框
                if cursorY + 72 <= bottomLimitY {
                    let noteRect = CGRect(x: marginX, y: cursorY, width: pageRect.width - marginX * 2, height: 64)
                    cardColor.setFill()
                    context.cgContext.fill(noteRect)
                    context.cgContext.setStrokeColor(inkColor.withAlphaComponent(0.28).cgColor)
                    context.cgContext.stroke(noteRect)
                    let userNote = options.reportNote.trimmingCharacters(in: .whitespacesAndNewlines)
                    let extraNote = userNote.isEmpty ? "" : " 补充说明：\(userNote)。"
                    let statement = """
                    估值口径与投保声明：1) 本报告全部数据由「Hearth · 家档」本地离线计算生成；2) 折旧残值依据直线/定率递减/双倍余额/零折旧策略实时推算；3) 重置成本基于品类通胀系数估算；4) 建议投保总额采用「\(report.insuranceTier.displayName)」口径核算。\(extraNote)
                    """
                    let para = NSMutableParagraphStyle()
                    para.lineSpacing = 3
                    (statement as NSString).draw(
                        in: noteRect.insetBy(dx: 10, dy: 8),
                        withAttributes: [
                            .font: UIFont.systemFont(ofSize: 9.2, weight: .regular),
                            .foregroundColor: mutedColor,
                            .paragraphStyle: para
                        ]
                    )
                }
            }
        }
    }

    /// 【业务意图】：程序化生成「家庭保险估值与全生命周期 TCO 报告」PDF（保留第 6 步既有方法签名）。
    /// 【边界条件】：支持多页分页与空台账优雅渲染。
    /// 【副作用说明】：纯内存渲染，无磁盘副作用。
    public static func generateInsuranceTCOReportPDF(
        report: HouseholdInsuranceValuationReport
    ) -> Data {
        let format = UIGraphicsPDFRendererFormat()
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)
        let dateString = formatDate(report.valuationDate)

        return renderer.pdfData { context in
            var pageNumber = 1
            var cursorY: CGFloat = beginBlueprintPage(
                context: context,
                pageNumber: pageNumber,
                sheetCode: "INS-TCO // \(report.reportCode)",
                title: "Hearth · 家档｜家庭保险估值与 TCO 报告",
                subtitle: "估值基准日 \(dateString) · 核算口径：TCO = (购入价 − 折旧残值) + 累计维保费 + 累计报修费"
            )

            // 保险估值 & TCO 4 宫格
            let kpiItems: [(String, String, UIColor)] = [
                ("INSURANCE // 现值估值总计", report.totalResidualValue.formattedDisplay, copperColor),
                ("TCO // 全生命周期总持有成本", report.totalTCO.formattedDisplay, inkColor),
                ("MNT+RPR // 累计维保与报修", "\(report.totalMaintenanceSpend.formattedDisplay) + \(report.totalRepairSpend.formattedDisplay)", patinaColor),
                ("WARRANTY // 有效保修覆盖原值", report.insuredCoveredValue.formattedDisplay, inkColor)
            ]
            cursorY = drawSummaryGrid(context: context.cgContext, startY: cursorY, items: kpiItems)
            cursorY += 16

            // 按房间 TCO 汇总表
            cursorY = drawSectionTitle(
                cg: context.cgContext,
                y: cursorY,
                code: "TCO-RM",
                title: "按房间资产估值与全生命周期持有成本汇总"
            )
            cursorY = drawTableHeader(
                cg: context.cgContext,
                y: cursorY,
                columns: [
                    ("空间名称", 132, .left),
                    ("现值估值", 92, .right),
                    ("累计折旧", 92, .right),
                    ("维保/报修", 102, .right),
                    ("房间 TCO", 102, .right)
                ]
            )

            if report.roomBreakdowns.isEmpty {
                cursorY = drawEmptyNotice(cg: context.cgContext, y: cursorY, text: "暂无空间估值数据。")
            } else {
                for (idx, room) in report.roomBreakdowns.enumerated() {
                    if cursorY + 24 > bottomLimitY {
                        pageNumber += 1
                        cursorY = beginContinuationPage(
                            context: context,
                            pageNumber: pageNumber,
                            sheetCode: "INS-TCO // \(report.reportCode)",
                            sectionTitle: "按房间 TCO 汇总（续）"
                        )
                    }
                    let opSpend = MonetaryAmount(
                        minorUnits: room.maintenanceSpendTotal.minorUnits + room.repairSpendTotal.minorUnits,
                        currencyCode: report.baseCurrencyCode
                    )
                    cursorY = drawTableRow(
                        cg: context.cgContext,
                        y: cursorY,
                        alternate: idx % 2 == 1,
                        cells: [
                            ("\(room.roomName) (\(room.assetCount))", 132, .left, inkColor),
                            (room.residualTotal.formattedDisplay, 92, .right, patinaColor),
                            (room.depreciatedTotal.formattedDisplay, 92, .right, mutedColor),
                            (opSpend.formattedDisplay, 102, .right, inkColor),
                            (room.totalTCO.formattedDisplay, 102, .right, copperColor)
                        ]
                    )
                }
            }

            cursorY += 18
            if cursorY + 60 > bottomLimitY {
                pageNumber += 1
                cursorY = beginContinuationPage(
                    context: context,
                    pageNumber: pageNumber,
                    sheetCode: "INS-TCO // \(report.reportCode)",
                    sectionTitle: "逐件资产保险估值与 TCO 明细"
                )
            } else {
                cursorY = drawSectionTitle(
                    cg: context.cgContext,
                    y: cursorY,
                    code: "TCO-AST",
                    title: "逐件资产全生命周期 TCO 核算明细"
                )
            }

            cursorY = drawTableHeader(
                cg: context.cgContext,
                y: cursorY,
                columns: [
                    ("设备名称", 138, .left),
                    ("购入原值", 78, .right),
                    ("折旧残值", 78, .right),
                    ("维保费用", 74, .right),
                    ("报修自付", 70, .right),
                    ("TCO 合计", 82, .right)
                ]
            )

            if report.assetItems.isEmpty {
                _ = drawEmptyNotice(cg: context.cgContext, y: cursorY, text: "暂无资产 TCO 明细。")
            } else {
                for (idx, item) in report.assetItems.enumerated() {
                    if cursorY + 26 > bottomLimitY {
                        pageNumber += 1
                        cursorY = beginContinuationPage(
                            context: context,
                            pageNumber: pageNumber,
                            sheetCode: "INS-TCO // \(report.reportCode)",
                            sectionTitle: "逐件资产 TCO 明细（续）"
                        )
                        cursorY = drawTableHeader(
                            cg: context.cgContext,
                            y: cursorY,
                            columns: [
                                ("设备名称", 138, .left),
                                ("购入原值", 78, .right),
                                ("折旧残值", 78, .right),
                                ("维保费用", 74, .right),
                                ("报修自付", 70, .right),
                                ("TCO 合计", 82, .right)
                            ]
                        )
                    }
                    cursorY = drawTableRow(
                        cg: context.cgContext,
                        y: cursorY,
                        alternate: idx % 2 == 1,
                        cells: [
                            (item.asset.name, 138, .left, inkColor),
                            (item.purchasePrice.formattedDisplay, 78, .right, mutedColor),
                            (item.residualValue.formattedDisplay, 78, .right, patinaColor),
                            (item.maintenanceSpend.formattedDisplay, 74, .right, inkColor),
                            (item.repairSpend.formattedDisplay, 70, .right, inkColor),
                            (item.totalTCO.formattedDisplay, 82, .right, copperColor)
                        ]
                    )
                }
            }

            // 口径说明栏
            if cursorY + 72 <= bottomLimitY {
                cursorY += 16
                let noteRect = CGRect(x: marginX, y: cursorY, width: pageRect.width - marginX * 2, height: 56)
                cardColor.setFill()
                context.cgContext.fill(noteRect)
                context.cgContext.setStrokeColor(inkColor.withAlphaComponent(0.25).cgColor)
                context.cgContext.stroke(noteRect)
                let noteText = """
                估值说明：1) 所有金额以整数最小货币单位精确累加；2) 折旧残值依据各设备折旧算法（直线/定率/双倍余额/保值）实时计算；3) 净持有总成本 TCO = 累计折旧额 (购入价 - 残值) + 周期维保费用 + 售后报修自付费；4) 已归档退隐资产（\(report.excludedArchivedCount) 件）默认不计入在保现值。
                """
                let para = NSMutableParagraphStyle()
                para.lineSpacing = 3
                (noteText as NSString).draw(
                    in: noteRect.insetBy(dx: 10, dy: 8),
                    withAttributes: [
                        .font: UIFont.systemFont(ofSize: 9.5, weight: .regular),
                        .foregroundColor: mutedColor,
                        .paragraphStyle: para
                    ]
                )
            }
        }
    }

    /// 【业务意图】：将导出的 PDF 字节流落盘至临时目录供系统分享与 `PDFKit` 文件打开。
    /// 【边界条件】：自动创建临时子目录并清理文件名前缀非法字符。
    /// 【副作用说明】：写入临时 `.pdf` 文件。
    public static func writeTemporaryPDF(data: Data, fileNamePrefix: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("HearthValuationReports", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let safePrefix = fileNamePrefix
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: " ", with: "_")
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let fileURL = dir.appendingPathComponent("\(safePrefix)-\(formatter.string(from: Date())).pdf")
        try data.write(to: fileURL, options: [.atomic])
        return fileURL
    }

    // MARK: - 蓝图画布与表格绘制辅助

    private static func beginBlueprintPage(
        context: UIGraphicsPDFRendererContext,
        pageNumber: Int,
        sheetCode: String,
        title: String,
        subtitle: String
    ) -> CGFloat {
        context.beginPage()
        let cg = context.cgContext
        drawBlueprintCanvas(cg: cg, pageNumber: pageNumber, sheetCode: sheetCode)

        (sheetCode as NSString).draw(
            at: CGPoint(x: marginX, y: 42),
            withAttributes: [
                .font: UIFont.monospacedSystemFont(ofSize: 10, weight: .bold),
                .foregroundColor: copperColor
            ]
        )

        (title as NSString).draw(
            in: CGRect(x: marginX, y: 58, width: pageRect.width - marginX * 2, height: 30),
            withAttributes: [
                .font: UIFont.systemFont(ofSize: 18, weight: .bold),
                .foregroundColor: inkColor
            ]
        )

        (subtitle as NSString).draw(
            in: CGRect(x: marginX, y: 86, width: pageRect.width - marginX * 2, height: 22),
            withAttributes: [
                .font: UIFont.systemFont(ofSize: 10, weight: .medium),
                .foregroundColor: mutedColor
            ]
        )

        cg.setStrokeColor(inkColor.withAlphaComponent(0.28).cgColor)
        cg.setLineWidth(1.0)
        cg.move(to: CGPoint(x: marginX, y: 112))
        cg.addLine(to: CGPoint(x: pageRect.width - marginX, y: 112))
        cg.strokePath()
        return 124
    }

    private static func beginContinuationPage(
        context: UIGraphicsPDFRendererContext,
        pageNumber: Int,
        sheetCode: String,
        sectionTitle: String
    ) -> CGFloat {
        context.beginPage()
        let cg = context.cgContext
        drawBlueprintCanvas(cg: cg, pageNumber: pageNumber, sheetCode: sheetCode)
        return drawSectionTitle(cg: cg, y: topStartY, code: "CONT", title: sectionTitle)
    }

    private static func drawBlueprintCanvas(cg: CGContext, pageNumber: Int, sheetCode: String) {
        paperColor.setFill()
        cg.fill(pageRect)

        cg.setStrokeColor(inkColor.withAlphaComponent(0.07).cgColor)
        cg.setLineWidth(0.6)
        stride(from: CGFloat(0), through: pageRect.width, by: 24).forEach { x in
            cg.move(to: CGPoint(x: x, y: 0))
            cg.addLine(to: CGPoint(x: x, y: pageRect.height))
        }
        stride(from: CGFloat(0), through: pageRect.height, by: 24).forEach { y in
            cg.move(to: CGPoint(x: 0, y: y))
            cg.addLine(to: CGPoint(x: pageRect.width, y: y))
        }
        cg.strokePath()

        let frame = pageRect.insetBy(dx: 22, dy: 22)
        cg.setStrokeColor(inkColor.withAlphaComponent(0.32).cgColor)
        cg.setLineWidth(1.2)
        cg.stroke(frame)

        cg.setStrokeColor(copperColor.withAlphaComponent(0.85).cgColor)
        cg.setLineWidth(2.4)
        let corner: CGFloat = 14
        let pts: [(CGPoint, CGFloat, CGFloat)] = [
            (CGPoint(x: frame.minX, y: frame.minY), 1, 1),
            (CGPoint(x: frame.maxX, y: frame.minY), -1, 1),
            (CGPoint(x: frame.minX, y: frame.maxY), 1, -1),
            (CGPoint(x: frame.maxX, y: frame.maxY), -1, -1)
        ]
        for (pt, dx, dy) in pts {
            cg.move(to: CGPoint(x: pt.x + dx * corner, y: pt.y))
            cg.addLine(to: pt)
            cg.addLine(to: CGPoint(x: pt.x, y: pt.y + dy * corner))
        }
        cg.strokePath()

        let footerText = "HEARTH · 家档｜\(sheetCode)｜PAGE \(pageNumber)"
        (footerText as NSString).draw(
            at: CGPoint(x: marginX, y: pageRect.height - 40),
            withAttributes: [
                .font: UIFont.monospacedSystemFont(ofSize: 8.5, weight: .medium),
                .foregroundColor: mutedColor
            ]
        )
    }

    private static func drawHeroInsuredBanner(
        cg: CGContext,
        y: CGFloat,
        recommendedTotal: String,
        tierTitle: String,
        tierNote: String,
        assetCount: Int,
        retentionRatio: Double
    ) -> CGFloat {
        let width = pageRect.width - marginX * 2
        let rect = CGRect(x: marginX, y: y, width: width, height: 68)
        cardColor.setFill()
        cg.fill(rect)
        cg.setStrokeColor(copperColor.withAlphaComponent(0.75).cgColor)
        cg.setLineWidth(1.4)
        cg.stroke(rect)

        let stripeRect = CGRect(x: marginX, y: y, width: 6, height: 68)
        copperColor.setFill()
        cg.fill(stripeRect)

        ("RECOMMENDED INSURED SUM // 建议投保总额" as NSString).draw(
            at: CGPoint(x: marginX + 16, y: y + 10),
            withAttributes: [
                .font: UIFont.monospacedSystemFont(ofSize: 9, weight: .bold),
                .foregroundColor: copperColor
            ]
        )

        (recommendedTotal as NSString).draw(
            at: CGPoint(x: marginX + 16, y: y + 24),
            withAttributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 22, weight: .bold),
                .foregroundColor: inkColor
            ]
        )

        let rightInfo = "\(tierTitle) · 在册 \(assetCount) 件\n净值保留率 \(Int((retentionRatio * 100).rounded()))% · \(tierNote)"
        let para = NSMutableParagraphStyle()
        para.alignment = .right
        para.lineSpacing = 3
        (rightInfo as NSString).draw(
            in: CGRect(x: marginX + 230, y: y + 16, width: width - 244, height: 42),
            withAttributes: [
                .font: UIFont.systemFont(ofSize: 9.5, weight: .medium),
                .foregroundColor: mutedColor,
                .paragraphStyle: para
            ]
        )
        return y + 68
    }

    private static func drawNoticeBanner(
        cg: CGContext,
        y: CGFloat,
        accent: UIColor,
        text: String
    ) -> CGFloat {
        let width = pageRect.width - marginX * 2
        let rect = CGRect(x: marginX, y: y, width: width, height: 42)
        accent.withAlphaComponent(0.08).setFill()
        cg.fill(rect)
        cg.setStrokeColor(accent.withAlphaComponent(0.5).cgColor)
        cg.setLineWidth(0.9)
        cg.stroke(rect)

        let para = NSMutableParagraphStyle()
        para.lineSpacing = 2.5
        (text as NSString).draw(
            in: rect.insetBy(dx: 10, dy: 7),
            withAttributes: [
                .font: UIFont.systemFont(ofSize: 9.2, weight: .medium),
                .foregroundColor: inkColor,
                .paragraphStyle: para
            ]
        )
        return y + 42
    }

    private static func drawSummaryGrid(
        context cg: CGContext,
        startY: CGFloat,
        items: [(String, String, UIColor)]
    ) -> CGFloat {
        let totalWidth = pageRect.width - marginX * 2
        let colGap: CGFloat = 10
        let cellWidth = (totalWidth - colGap) / 2
        let cellHeight: CGFloat = 46

        for (index, item) in items.enumerated() {
            let row = index / 2
            let col = index % 2
            let x = marginX + CGFloat(col) * (cellWidth + colGap)
            let y = startY + CGFloat(row) * (cellHeight + 8)
            let rect = CGRect(x: x, y: y, width: cellWidth, height: cellHeight)

            cardColor.setFill()
            cg.fill(rect)
            cg.setStrokeColor(inkColor.withAlphaComponent(0.22).cgColor)
            cg.setLineWidth(0.8)
            cg.stroke(rect)

            (item.0 as NSString).draw(
                at: CGPoint(x: x + 10, y: y + 7),
                withAttributes: [
                    .font: UIFont.monospacedSystemFont(ofSize: 8.5, weight: .bold),
                    .foregroundColor: mutedColor
                ]
            )
            (item.1 as NSString).draw(
                in: CGRect(x: x + 10, y: y + 21, width: cellWidth - 20, height: 20),
                withAttributes: [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .bold),
                    .foregroundColor: item.2
                ]
            )
        }

        let rowsCount = (items.count + 1) / 2
        return startY + CGFloat(rowsCount) * (cellHeight + 8)
    }

    private static func drawSectionTitle(cg: CGContext, y: CGFloat, code: String, title: String) -> CGFloat {
        let text = "[\(code)] \(title)"
        (text as NSString).draw(
            at: CGPoint(x: marginX, y: y),
            withAttributes: [
                .font: UIFont.systemFont(ofSize: 12.5, weight: .bold),
                .foregroundColor: inkColor
            ]
        )
        cg.setStrokeColor(copperColor.withAlphaComponent(0.55).cgColor)
        cg.setLineWidth(1.0)
        cg.move(to: CGPoint(x: marginX, y: y + 18))
        cg.addLine(to: CGPoint(x: pageRect.width - marginX, y: y + 18))
        cg.strokePath()
        return y + 24
    }

    private static func drawTableHeader(
        cg: CGContext,
        y: CGFloat,
        columns: [(String, CGFloat, NSTextAlignment)]
    ) -> CGFloat {
        let width = pageRect.width - marginX * 2
        let rect = CGRect(x: marginX, y: y, width: width, height: 22)
        inkColor.withAlphaComponent(0.1).setFill()
        cg.fill(rect)

        var x = marginX + 4
        for (title, colWidth, alignment) in columns {
            let para = NSMutableParagraphStyle()
            para.alignment = alignment
            (title as NSString).draw(
                in: CGRect(x: x, y: y + 5, width: colWidth - 6, height: 14),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 9.2, weight: .bold),
                    .foregroundColor: inkColor,
                    .paragraphStyle: para
                ]
            )
            x += colWidth
        }
        return y + 22
    }

    private static func drawTableRow(
        cg: CGContext,
        y: CGFloat,
        alternate: Bool,
        cells: [(String, CGFloat, NSTextAlignment, UIColor)]
    ) -> CGFloat {
        let rowHeight: CGFloat = 22
        let width = pageRect.width - marginX * 2
        let rect = CGRect(x: marginX, y: y, width: width, height: rowHeight)
        if alternate {
            cardColor.setFill()
            cg.fill(rect)
        }
        cg.setStrokeColor(inkColor.withAlphaComponent(0.12).cgColor)
        cg.setLineWidth(0.5)
        cg.move(to: CGPoint(x: marginX, y: y + rowHeight))
        cg.addLine(to: CGPoint(x: pageRect.width - marginX, y: y + rowHeight))
        cg.strokePath()

        var x = marginX + 4
        for (text, colWidth, alignment, color) in cells {
            let para = NSMutableParagraphStyle()
            para.alignment = alignment
            para.lineBreakMode = .byTruncatingTail
            (text as NSString).draw(
                in: CGRect(x: x, y: y + 5, width: colWidth - 6, height: 14),
                withAttributes: [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 9.0, weight: .medium),
                    .foregroundColor: color,
                    .paragraphStyle: para
                ]
            )
            x += colWidth
        }
        return y + rowHeight
    }

    private static func drawEmptyNotice(cg: CGContext, y: CGFloat, text: String) -> CGFloat {
        (text as NSString).draw(
            at: CGPoint(x: marginX + 6, y: y + 8),
            withAttributes: [
                .font: UIFont.systemFont(ofSize: 10.5, weight: .regular),
                .foregroundColor: mutedColor
            ]
        )
        return y + 30
    }

    private static func warrantyShortLabel(_ state: WarrantyCoverageState) -> String {
        switch state {
        case .active: return "在保"
        case .expiringSoon: return "临期"
        case .expired: return "过期"
        case .extended: return "延保"
        case .noWarranty: return "无保"
        }
    }

    private static func warrantyFullLabel(_ state: WarrantyCoverageState) -> String {
        switch state {
        case .active: return "在保中"
        case .expiringSoon: return "临期预警"
        case .expired: return "已过期"
        case .extended: return "延保中"
        case .noWarranty: return "无保修"
        }
    }

    private static func warrantyColor(_ state: WarrantyCoverageState) -> UIColor {
        switch state {
        case .active, .extended: return patinaColor
        case .expiringSoon: return amberColor
        case .expired: return alertColor
        case .noWarranty: return mutedColor
        }
    }

    private static func maintenanceColor(_ tier: AssetMaintenanceHealthTier) -> UIColor {
        switch tier {
        case .healthy: return patinaColor
        case .attention: return amberColor
        case .overdue: return alertColor
        case .unscheduled: return mutedColor
        }
    }

    private static func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
