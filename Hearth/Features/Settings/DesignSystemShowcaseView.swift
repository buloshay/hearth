import SwiftUI

/// 【职责说明】：DesignSystem 全套非标控件交互陈列室（Showcase），按令牌、按钮、开关/滑块/旋钮、仪表、徽章/骨架/空态与浮层六大板块集中验收。
/// 【设计模式】：交互目录视图 (Living Pattern Library View)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)。
public struct DesignSystemShowcaseView: View {
    private enum DemoSegment: String, CaseIterable, Sendable {
        case first, second, third
    }

    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let container: AppDependencyContainer

    @State private var segment: DemoSegment = .first
    @State private var toggleValue: Bool = true
    @State private var sliderValue: Double = 64
    @State private var knobValue: Double = 75
    @State private var stepperValue: Int = 24
    @State private var searchText: String = ""
    @State private var selectedChipIndex: Int = 0
    @State private var showBanner: Bool = true
    @State private var actionSheetSpec: BlueprintActionSheetSpec?
    @State private var dialogSpec: BlueprintDialogSpec?

    /// 【业务意图】：构造设计系统全部自建控件的活体陈列室页面。
    /// 【边界条件】：所有交互状态均局部自洽，不影响持久化业务仓储。
    /// 【副作用说明】：仅按控件绑定触发相应触觉、声学与 Toast 预览。
    public init(container: AppDependencyContainer) {
        self.container = container
    }

    /// 【业务意图】：渲染全部自建设计令牌与 18+ 非标控件交互分组。
    /// 【边界条件】：屏蔽默认系统导航条并提供返回按钮。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()

        ScrollView {
            VStack(alignment: .leading, spacing: spacing.md) {
                HStack {
                    Button {
                        sensory.emit(.buttonTap)
                        dismiss()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.left")
                                .font(.system(size: 13, weight: .semibold))
                            Text("返回工作台")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundStyle(colors.blueprintInk)
                        .padding(.horizontal, spacing.sm)
                        .frame(minHeight: 36)
                        .background(colors.vellumSurface)
                        .clipShape(RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                                .strokeBorder(colors.hairlineBorder, lineWidth: spacing.hairlineWidth)
                        )
                    }
                    .buttonStyle(MechanicalPressButtonStyle())

                    Spacer()

                    TechnicalBadge("SHOWCASE // 18+ WIDGETS", tone: .copper, showsDot: true)
                }

                BlueprintPageHeader(
                    sheetCode: "DS-LAB // INDUSTRIAL WARMTH",
                    title: "原创设计系统陈列室",
                    subtitle: "「工业蓝图 × 温暖家居」全套自建令牌、装饰器、阻尼控件与浮层体系",
                    statusCode: container.themeStore.activeFactory.displayName,
                    statusTone: .patina
                )

                // 1. 色彩与排版令牌
                BlueprintCard(
                    figureCode: "TOK-01",
                    title: "自适应色板与排版标尺",
                    badgeText: "TOKENS",
                    badgeTone: .neutral
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        HStack(spacing: spacing.xs) {
                            swatchBlock("画布", colors.draftingCanvas, colors: colors)
                            swatchBlock("硫酸纸", colors.vellumSurface, colors: colors)
                            swatchBlock("蓝墨", colors.blueprintInk, colors: colors)
                            swatchBlock("暖铜", colors.hearthCopper, colors: colors)
                            swatchBlock("黄铜", colors.agedBrass, colors: colors)
                            swatchBlock("铜绿", colors.patinaGreen, colors: colors)
                            swatchBlock("红铅", colors.redPencilAlert, colors: colors)
                        }
                        Text("衬线标题 Serif · 等宽读数 0123456789 · 4pt 模数网格")
                            .font(typo.captionText)
                            .foregroundStyle(colors.mutedInk)
                    }
                }

                // 2. 按钮、分段与标签芯片
                BlueprintCard(
                    figureCode: "CTL-01",
                    title: "按钮变体、分段控件与筛选芯片",
                    badgeText: "INTERACTIVE",
                    badgeTone: .copper
                ) {
                    VStack(spacing: spacing.sm) {
                        TactileActionButton(code: "PRI", title: "主操作暖铜按钮 (.primaryCopper)", systemImage: "flame", variant: .primaryCopper) {}
                        TactileActionButton(code: "OUT", title: "蓝图线框按钮 (.blueprintOutline)", systemImage: "square.on.square", variant: .blueprintOutline) {}
                        TactileActionButton(code: "GST", title: "幽灵辅助按钮 (.ghostInk)", systemImage: "eye", variant: .ghostInk, size: .compact) {}
                        TactileActionButton(code: "ERR", title: "红铅笔警告按钮 (.destructiveAlert)", systemImage: "trash", variant: .destructiveAlert, size: .compact) {}

                        BlueprintSegmentedControl(
                            options: [
                                BlueprintSegmentOption(value: DemoSegment.first, code: "01", title: "分段一"),
                                BlueprintSegmentOption(value: DemoSegment.second, code: "02", title: "分段二"),
                                BlueprintSegmentOption(value: DemoSegment.third, code: "03", title: "分段三")
                            ],
                            selection: $segment
                        )

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: spacing.xs) {
                                ForEach(0..<4, id: \.self) { idx in
                                    BlueprintTagChip(
                                        code: "0\(idx + 1)",
                                        title: ["厨房水暖", "客厅空调", "阳台新风", "文档金库"][idx],
                                        isSelected: selectedChipIndex == idx
                                    ) {
                                        selectedChipIndex = idx
                                    }
                                }
                            }
                        }
                    }
                }

                // 3. 机械开关、刻度滑块、旋钮与搜索框
                BlueprintCard(
                    figureCode: "CTL-02",
                    title: "机械开关、游标滑块、旋钮与搜索栏",
                    badgeText: "MECHANICAL",
                    badgeTone: .patina
                ) {
                    VStack(spacing: spacing.md) {
                        BlueprintSearchBar(text: $searchText, code: "LAB", placeholder: "输入关键字体验焦距铜框高亮...")

                        BlueprintToggleSwitch(
                            code: "SW-A",
                            title: "工业拨杆开关 (BlueprintToggleSwitch)",
                            subtitle: "配备 I/O 刻度与机械闸刀回弹反馈",
                            isOn: $toggleValue
                        )

                        BlueprintSlider(
                            code: "SLD-A",
                            title: "游标卡尺刻度滑块",
                            value: $sliderValue,
                            in: 0...100,
                            step: 5,
                            unitLabel: "%"
                        )

                        HStack(spacing: spacing.md) {
                            BlueprintRotaryKnob(
                                code: "KNB-A",
                                title: "270° 精密旋钮（双击归 50）",
                                value: $knobValue,
                                in: 0...100,
                                step: 5,
                                defaultValue: 50,
                                unitLabel: "%"
                            )

                            Spacer()

                            BlueprintProgressRing(
                                progress: knobValue / 100.0,
                                code: "SYNC",
                                valueText: "\(Int(knobValue.rounded()))%",
                                label: "实时联动仪表",
                                tone: .copper,
                                diameter: 108
                            )
                        }

                        BlueprintLinearGauge(
                            code: "GGE-A",
                            title: "线性分格计量仪（联动滑块）",
                            valueText: "\(Int(sliderValue.rounded()))%",
                            progress: sliderValue / 100.0,
                            warningThreshold: 0.75,
                            tone: sliderValue > 75 ? .alert : .patina
                        )

                        BlueprintStepperField(
                            code: "STP-A",
                            title: "游标数字步进器 (BlueprintStepperField)",
                            value: $stepperValue,
                            in: 6...120,
                            step: 6,
                            unitLabel: "个月"
                        )
                    }
                }

                // 3.5 交互折旧曲线矢量画布
                BlueprintCard(
                    figureCode: "CHT-01",
                    title: "工程折旧曲线图 (BlueprintDepreciationChart)",
                    badgeText: "CANVAS",
                    badgeTone: .copper
                ) {
                    let sampleCurve = makeShowcaseCurvePoints()
                    BlueprintDepreciationChart(
                        primaryPoints: sampleCurve.primary,
                        comparisonPoints: sampleCurve.comparison,
                        comparisonLabel: "直线基准",
                        elapsedMonths: 18,
                        salvageRate: 0.10
                    )
                }

                // 3.6 自绘统计洞察图表组件族
                BlueprintCard(
                    figureCode: "CHT-02",
                    title: "自绘统计洞察图表组件族 (Canvas Charts)",
                    badgeText: "CHARTS",
                    badgeTone: .patina
                ) {
                    VStack(alignment: .leading, spacing: spacing.md) {
                        BlueprintConcentricHealthRings(
                            rings: [
                                BlueprintHealthRingItem(id: "m", code: "MNT", label: "维保履约", progress: 0.88, valueText: "88%", detailText: "7/8 按期", tone: .copper),
                                BlueprintHealthRingItem(id: "w", code: "WRT", label: "保修覆盖", progress: 0.75, valueText: "75%", detailText: "6/8 在保", tone: .patina),
                                BlueprintHealthRingItem(id: "d", code: "DOC", label: "文档齐备", progress: 0.62, valueText: "62%", detailText: "5/8 凭证", tone: .brass)
                            ],
                            centerScoreText: "77",
                            centerLabel: "综合健康"
                        )
                        .frame(maxWidth: .infinity)

                        BlueprintAreaTrendChart(
                            points: [
                                BlueprintAreaSeriesPoint(id: "1", xLabel: "10-01", primaryValue: 41200, secondaryValue: 46000, displayPrimary: "¥41,200", displaySecondary: "¥46,000"),
                                BlueprintAreaSeriesPoint(id: "2", xLabel: "11-01", primaryValue: 40500, secondaryValue: 46500, displayPrimary: "¥40,500", displaySecondary: "¥46,500"),
                                BlueprintAreaSeriesPoint(id: "3", xLabel: "12-01", primaryValue: 42800, secondaryValue: 48200, displayPrimary: "¥42,800", displaySecondary: "¥48,200")
                            ],
                            primaryTitle: "家庭残值",
                            secondaryTitle: "重置成本",
                            chartHeight: 126
                        )

                        BlueprintStackedBarChart(
                            groups: [
                                BlueprintBarGroup(
                                    id: "10",
                                    code: "10月",
                                    label: "10 月份支出",
                                    segments: [
                                        BlueprintBarSegment(id: "b1", code: "BUY", label: "购入", value: 3200, displayValue: "¥3,200", tone: .copper),
                                        BlueprintBarSegment(id: "m1", code: "MNT", label: "维保", value: 280, displayValue: "¥280", tone: .brass)
                                    ],
                                    totalDisplay: "¥3,480"
                                ),
                                BlueprintBarGroup(
                                    id: "11",
                                    code: "11月",
                                    label: "11 月份支出",
                                    segments: [
                                        BlueprintBarSegment(id: "b2", code: "BUY", label: "购入", value: 1800, displayValue: "¥1,800", tone: .copper),
                                        BlueprintBarSegment(id: "r2", code: "RPR", label: "维修", value: 420, displayValue: "¥420", tone: .alert)
                                    ],
                                    totalDisplay: "¥2,220"
                                )
                            ],
                            style: .verticalStacked,
                            chartHeight: 120
                        )

                        BlueprintDonutDistributionChart(
                            slices: [
                                BlueprintDonutSlice(id: "a", code: "APP", label: "家用电器", value: 24000, displayValue: "¥24,000", countText: "4 件", shareRatio: 0.60, tone: .copper),
                                BlueprintDonutSlice(id: "b", code: "DIG", label: "数码电子", value: 16000, displayValue: "¥16,000", countText: "3 件", shareRatio: 0.40, tone: .patina)
                            ],
                            centerCode: "ALL",
                            centerTotalDisplay: "¥40,000",
                            centerSubtitle: "7 件资产"
                        )
                    }
                }

                // 4. 徽章、列表单元格与骨架屏
                BlueprintCard(
                    figureCode: "CTL-03",
                    title: "工程印章徽章、列表行与骨架屏",
                    badgeText: "DATA-UI",
                    badgeTone: .brass
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: spacing.xs) {
                                TechnicalBadge("NEUTRAL", tone: .neutral, showsDot: true)
                                TechnicalBadge("COPPER", tone: .copper, showsDot: true)
                                TechnicalBadge("PATINA", tone: .patina, showsDot: true)
                                TechnicalBadge("BRASS", tone: .brass, isDashed: true)
                                TechnicalBadge("ALERT", tone: .alert, systemImage: "exclamationmark.triangle")
                            }
                        }

                        BlueprintListCell(
                            indexCode: "A-01",
                            title: "标准 BlueprintListCell 列表行",
                            subtitle: "等宽编号 + 副标题 + 尾部数值 + 印章",
                            trailingValue: "¥3,299.00",
                            badgeText: "在保",
                            badgeTone: .patina
                        ) {
                            container.toastCenter.show(code: "CELL", message: "触发列表行触觉与声学响应", tone: .info)
                        }

                        BlueprintSkeletonCard(lineCount: 2)
                    }
                }

                // 5. 浮层体系：Banner / Toast / ActionSheet / Dialog
                BlueprintCard(
                    figureCode: "OVR-04",
                    title: "浮层体系：横幅 / Toast / 抽屉 / 对话框",
                    badgeText: "OVERLAYS",
                    badgeTone: .neutral
                ) {
                    VStack(spacing: spacing.sm) {
                        if showBanner {
                            BlueprintBanner(
                                code: "BNR",
                                title: "内置蓝图提示横幅",
                                message: "支持操作链接与手动收起关闭。",
                                tone: .brass,
                                actionTitle: "演示收起",
                                onAction: { showBanner = false },
                                onDismiss: { showBanner = false }
                            )
                        } else {
                            TactileActionButton(
                                code: "BNR",
                                title: "恢复显示横幅",
                                systemImage: "rectangle.tophalf.inset.filled",
                                variant: .ghostInk,
                                size: .compact
                            ) {
                                showBanner = true
                            }
                        }

                        HStack(spacing: spacing.xs) {
                            TactileActionButton(code: "TST", title: "弹出 Toast", systemImage: "bell", variant: .blueprintOutline, size: .compact) {
                                container.toastCenter.show(
                                    code: "TOAST",
                                    message: "顶部悬浮通知支持上滑快速消除",
                                    tone: .success
                                )
                            }
                            TactileActionButton(code: "SHT", title: "底部面板", systemImage: "rectangle.bottomthird.inset.filled", variant: .blueprintOutline, size: .compact) {
                                actionSheetSpec = BlueprintActionSheetSpec(
                                    sheetCode: "LAB-SHEET",
                                    title: "自建底部工程动作面板",
                                    message: "支持门栓句柄下拉关闭与破坏性选项高亮。",
                                    actions: [
                                        BlueprintSheetAction(code: "OK", title: "主要动作示例", systemImage: "checkmark", role: .primary) {},
                                        BlueprintSheetAction(code: "DEL", title: "危险动作示例", systemImage: "trash", role: .destructive) {}
                                    ]
                                )
                            }
                        }

                        TactileActionButton(code: "DLG", title: "弹出居中蓝图确认对话框", systemImage: "macwindow", variant: .primaryCopper) {
                            dialogSpec = BlueprintDialogSpec(
                                code: "LAB-DLG",
                                title: "工程确认对话框预览",
                                message: "具备四角十字定位标线、硫酸纸底纹与阻尼缩放转场。",
                                confirmTitle: "确认效果",
                                confirmCode: "ACK"
                            ) {
                                container.toastCenter.show(code: "ACK", message: "对话框确认动作已完成", tone: .info)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.sm)
            .padding(.bottom, 108)
        }
        .scrollIndicators(.hidden)
        .decorated(by: theme.makeCanvasGridDecorator())
        .toolbar(.hidden, for: .navigationBar)
        .blueprintActionSheet(item: $actionSheetSpec)
        .blueprintDialog(item: $dialogSpec)
    }

    private func swatchBlock(_ name: String, _ color: Color, colors: BlueprintColorTokens) -> some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 3)
                .fill(color)
                .frame(height: 28)
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .strokeBorder(colors.hairlineBorder, lineWidth: 0.75)
                )
            Text(name)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(colors.mutedInk)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    /// 【业务意图】：为设计系统陈列室生成定率递减与直线折旧双曲线样例点集。
    /// 【边界条件】：基于固定基准日期构造，仅用于交互预览。
    /// 【副作用说明】：纯计算，无副作用。
    private func makeShowcaseCurvePoints() -> (primary: [DepreciationCurvePoint], comparison: [DepreciationCurvePoint]) {
        let baseDate = container.clock.now()
        let primaryStrategy = FixedRateDecliningDepreciationStrategy(salvageRatio: 0.10)
        let comparisonStrategy = StraightLineDepreciationStrategy(salvageRatio: 0.10)
        let price = MonetaryAmount.major(10_000)

        let primary = primaryStrategy.generateCurvePoints(
            purchasePrice: price,
            purchaseDate: baseDate,
            expectedLifespanMonths: 60,
            salvageRatioOverride: 0.10,
            sampleCount: 13
        )
        let comparison = comparisonStrategy.generateCurvePoints(
            purchasePrice: price,
            purchaseDate: baseDate,
            expectedLifespanMonths: 60,
            salvageRatioOverride: 0.10,
            sampleCount: 13
        )
        return (primary, comparison)
    }
}
