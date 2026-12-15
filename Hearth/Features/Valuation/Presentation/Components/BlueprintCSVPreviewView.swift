import SwiftUI

/// 【职责说明】：工业蓝图网格风格的 CSV 电子表格内嵌预览视图，支持横向与纵向滚动核验表头及行明细。
/// 【设计模式】：复合视图组件模式 (Composite Component)。
/// 【设计原则】：遵循单一职责原则(SRP)。
public struct BlueprintCSVPreviewView: View {
    @Environment(\.hearthTheme) private var theme

    private let csvData: Data

    /// 【业务意图】：注入 CSV 原始字节流构造表格预览视图。
    /// 【边界条件】：自动剥离 UTF-8 BOM 并最多渲染前 60 行以保证 120Hz 滚动流畅。
    /// 【副作用说明】：纯内存解析渲染。
    public init(csvData: Data) {
        self.csvData = csvData
    }

    /// 【业务意图】：渲染带规格角标、表头冻结合格线与斑马纹的数据预览表格。
    /// 【边界条件】：空数据集展示友好占位条。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let parsed = AssetInventoryCSVExporter.parsePreviewRows(from: csvData, maxRows: 60)

        VStack(alignment: .leading, spacing: spacing.xs) {
            HStack(spacing: spacing.xs) {
                TechnicalBadge("UTF-8 BOM // \(parsed.headers.count) COLS", tone: .patina, showsDot: true)
                TechnicalBadge("\(parsed.totalRowCount) ROWS", tone: .copper)
                Spacer()
                Text("横向滑动查全列")
                    .font(typo.microStamp)
                    .foregroundStyle(colors.mutedInk)
            }

            if parsed.headers.isEmpty {
                BlueprintEmptyStateView(
                    figureCode: "CSV-00",
                    systemImage: "tablecells",
                    title: "CSV 内容为空",
                    message: "当前未包含可预览的数据列。"
                )
            } else {
                ScrollView([.horizontal, .vertical], showsIndicators: true) {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        // 表头行
                        HStack(spacing: 0) {
                            ForEach(Array(parsed.headers.enumerated()), id: \.offset) { colIdx, header in
                                Text(header)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(colors.blueprintInk)
                                    .lineLimit(1)
                                    .frame(width: columnWidth(for: colIdx), alignment: .leading)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 8)
                                    .background(colors.blueprintInk.opacity(0.08))
                                    .overlay(alignment: .trailing) {
                                        Rectangle()
                                            .fill(colors.hairlineBorder)
                                            .frame(width: 0.5)
                                    }
                            }
                        }
                        .overlay(alignment: .bottom) {
                            Rectangle()
                                .fill(colors.hearthCopper.opacity(0.6))
                                .frame(height: 1)
                        }

                        // 数据行
                        ForEach(Array(parsed.rows.enumerated()), id: \.offset) { rowIdx, row in
                            HStack(spacing: 0) {
                                ForEach(0..<parsed.headers.count, id: \.self) { colIdx in
                                    let cell = colIdx < row.count ? row[colIdx] : ""
                                    Text(cell)
                                        .font(typo.technicalCode)
                                        .foregroundStyle(colIdx == 13 || colIdx == 15 ? colors.hearthCopper : colors.blueprintInk)
                                        .lineLimit(1)
                                        .frame(width: columnWidth(for: colIdx), alignment: .leading)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 7)
                                        .background(rowIdx % 2 == 1 ? colors.vellumSurface : colors.draftingCanvas)
                                        .overlay(alignment: .trailing) {
                                            Rectangle()
                                                .fill(colors.hairlineBorder.opacity(0.5))
                                                .frame(width: 0.5)
                                        }
                                }
                            }
                            .overlay(alignment: .bottom) {
                                Rectangle()
                                    .fill(colors.hairlineBorder.opacity(0.5))
                                    .frame(height: 0.5)
                            }
                        }
                    }
                }
                .background(colors.draftingCanvas)
                .clipShape(RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: spacing.cardRadius, style: .continuous)
                        .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                )
            }
        }
    }

    private func columnWidth(for index: Int) -> CGFloat {
        switch index {
        case 0: return 74
        case 1: return 148
        case 5: return 118
        case 22: return 190
        default: return 102
        }
    }
}
