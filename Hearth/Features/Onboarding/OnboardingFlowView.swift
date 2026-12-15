import SwiftUI

/// 【职责说明】：首启 Onboarding 四步工程引导流视图，集成品牌建筑蓝图插画、设计系统交互 Showcase、本地隐私与权限说明以及示例数据装载开关。
/// 【设计模式】：步骤流状态机视图 (Step-Wizard View) + 依赖注入消费端。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，通过容器协调示例装载与主题实时切换。
public struct OnboardingFlowView: View {
    private enum Step: Int, CaseIterable, Sendable {
        case manifesto = 0
        case designShowcase = 1
        case privacyAndPermissions = 2
        case sampleBootstrap = 3

        var code: String {
            switch self {
            case .manifesto: return "STEP 01/04"
            case .designShowcase: return "STEP 02/04"
            case .privacyAndPermissions: return "STEP 03/04"
            case .sampleBootstrap: return "STEP 04/04"
            }
        }
    }

    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let container: AppDependencyContainer
    private let isReplay: Bool
    private let onFinished: @MainActor () -> Void

    @State private var currentStep: Step = .manifesto
    @State private var isMovingForward: Bool = true
    @State private var showcaseKnobValue: Double = 68
    @State private var showcaseSliderValue: Double = 42
    @State private var showcaseSwitchOn: Bool = true
    @State private var shouldSeedSampleData: Bool = true
    @State private var isFinishing: Bool = false

    /// 【业务意图】：构造首启引导流程或设置页重播入口视图。
    /// 【边界条件】：重播模式下不强迫覆写已有数据，根据用户最终开关决定是否装载。
    /// 【副作用说明】：完成时按用户选择调用 `sampleDataSeeder.loadSampleData()`。
    public init(
        container: AppDependencyContainer,
        isReplay: Bool = false,
        onFinished: @escaping @MainActor () -> Void
    ) {
        self.container = container
        self.isReplay = isReplay
        self.onFinished = onFinished
    }

    /// 【业务意图】：渲染顶部工程进度刻度栏、分页引导内容及底部推进控制区。
    /// 【边界条件】：兼容各尺寸 iPhone 竖屏安全区。
    /// 【副作用说明】：无副作用。
    public var body: some View {
        let colors = theme.makeColors()
        let typo = theme.makeTypography()
        let spacing = theme.makeSpacing()
        let motion = theme.makeMotion()

        VStack(spacing: 0) {
            // 顶部蓝图进度条与跳过动作
            HStack(spacing: spacing.sm) {
                TechnicalBadge(currentStep.code, tone: .copper, showsDot: true)

                GeometryReader { proxy in
                    let ratio = CGFloat(currentStep.rawValue + 1) / CGFloat(Step.allCases.count)
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(colors.recessedSurface)
                            .frame(height: 5)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(colors.hearthCopper)
                            .frame(width: max(12, proxy.size.width * ratio), height: 5)
                            .animation(motion.cursorGlide.animation(reduceMotion: reduceMotion), value: currentStep)
                    }
                    .frame(maxHeight: .infinity)
                }
                .frame(height: 20)

                Button {
                    sensory.emit(.buttonTap)
                    onFinished()
                } label: {
                    Text(isReplay ? "关闭" : "跳过")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(colors.mutedInk)
                        .padding(.horizontal, spacing.xs)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, spacing.md)
            .padding(.top, spacing.sm)
            .padding(.bottom, spacing.xs)

            ScrollView {
                VStack(alignment: .leading, spacing: spacing.md) {
                    Group {
                        switch currentStep {
                        case .manifesto:
                            manifestoStepView(colors: colors, typo: typo, spacing: spacing)
                        case .designShowcase:
                            designShowcaseStepView(colors: colors, typo: typo, spacing: spacing)
                        case .privacyAndPermissions:
                            privacyStepView(colors: colors, typo: typo, spacing: spacing)
                        case .sampleBootstrap:
                            sampleBootstrapStepView(colors: colors, typo: typo, spacing: spacing)
                        }
                    }
                    .id(currentStep)
                    .transition(BlueprintTransitions.blueprintStepShift(forward: isMovingForward, reduceMotion: reduceMotion))
                }
                .padding(.horizontal, spacing.md)
                .padding(.vertical, spacing.sm)
            }
            .scrollIndicators(.hidden)

            // 底部推进控制栏
            VStack(spacing: spacing.xs) {
                Rectangle()
                    .fill(colors.hairlineBorder)
                    .frame(height: spacing.hairlineWidth)

                HStack(spacing: spacing.sm) {
                    if currentStep != .manifesto {
                        TactileActionButton(
                            code: "PRV",
                            title: "上一步",
                            systemImage: "arrow.left",
                            variant: .blueprintOutline,
                            size: .regular
                        ) {
                            moveStep(forward: false)
                        }
                        .frame(maxWidth: 132)
                    }

                    if currentStep != .sampleBootstrap {
                        TactileActionButton(
                            code: "NXT",
                            title: "继续下一节",
                            systemImage: "arrow.right",
                            variant: .primaryCopper,
                            size: .regular
                        ) {
                            moveStep(forward: true)
                        }
                    } else {
                        TactileActionButton(
                            code: "INIT",
                            title: isReplay ? "应用并进入工作台" : "初始化家档系统",
                            systemImage: HearthSymbolCatalog.Action.check,
                            variant: .primaryCopper,
                            size: .regular,
                            isLoading: isFinishing,
                            sensoryEvent: .taskComplete
                        ) {
                            completeOnboarding()
                        }
                    }
                }
                .padding(.horizontal, spacing.md)
                .padding(.vertical, spacing.sm)
            }
            .background(colors.vellumSurface.opacity(0.95).ignoresSafeArea(edges: .bottom))
        }
    }

    // MARK: - Step 01: 品牌宣言
    private func manifestoStepView(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        VStack(alignment: .leading, spacing: spacing.md) {
            BlueprintPageHeader(
                sheetCode: "BLUEPRINT 00 // HEARTH MANIFESTO",
                title: "Hearth · 家档",
                subtitle: "把一个家，当作一套需要持续打理的精密系统来托管",
                statusCode: "V1.0 SHELL",
                statusTone: .copper
            )

            BlueprintCard(
                figureCode: "FIG.00",
                title: "全屋系统蓝图剖面",
                badgeText: "LOCAL-FIRST",
                badgeTone: .patina
            ) {
                VStack(spacing: spacing.sm) {
                    BlueprintDraftingHouseIllustration(animateBeacon: !reduceMotion)
                        .frame(height: 170)

                    Text("工业蓝图线条与温暖家居纸张交融——从空调新风、厨下净水到每张电子发票与质保期，全部以精密档案沉淀在本机。")
                        .font(typo.bodyText)
                        .foregroundStyle(colors.blueprintInk)
                }
            }

            BlueprintCard(
                figureCode: "CAP-4",
                title: "四大托管支柱",
                badgeText: "SYSTEM",
                badgeTone: .neutral
            ) {
                VStack(spacing: 0) {
                    BlueprintListCell(
                        indexCode: "01",
                        title: "家庭资产台账",
                        subtitle: "按房间 × 物品归档，内置折旧残值估值模型",
                        showsChevron: false
                    )
                    BlueprintListCell(
                        indexCode: "02",
                        title: "周期维保提醒",
                        subtitle: "滤芯、热水器、新风与咖啡机保养排期与清单",
                        showsChevron: false
                    )
                    BlueprintListCell(
                        indexCode: "03",
                        title: "保修到期雷达",
                        subtitle: "30 天临期自动预警，售后联系方式一键触达",
                        showsChevron: false
                    )
                    BlueprintListCell(
                        indexCode: "04",
                        title: "沙盒文档金库",
                        subtitle: "说明书、发票与合同私有加密目录隔离存储",
                        showsChevron: false,
                        showsDivider: false
                    )
                }
            }
        }
    }

    // MARK: - Step 02: 设计系统交互 Showcase
    private func designShowcaseStepView(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        VStack(alignment: .leading, spacing: spacing.md) {
            BlueprintPageHeader(
                sheetCode: "SHOWCASE // DESIGN SYSTEM",
                title: "触感与机械美学",
                subtitle: "零系统默认表单，全部控件具备阻尼回弹、Taptic Engine 触觉与实时合成机械音效",
                statusCode: "18+ WIDGETS",
                statusTone: .brass
            )

            BlueprintCard(
                figureCode: "THM-3",
                title: "实时切换三套蓝图皮肤",
                badgeText: container.themeStore.activeFactory.displayName,
                badgeTone: .copper
            ) {
                VStack(alignment: .leading, spacing: spacing.sm) {
                    HStack(spacing: spacing.xs) {
                        ForEach(container.themeStore.availableFactories, id: \.themeID) { factory in
                            let selected = factory.themeID == container.themeStore.activeThemeID
                            BlueprintTagChip(
                                title: factory.displayName,
                                isSelected: selected
                            ) {
                                container.themeStore.selectTheme(id: factory.themeID)
                            }
                        }
                    }

                    BlueprintSegmentedControl(
                        options: AppearanceMode.allCases.map {
                            BlueprintSegmentOption(value: $0, code: $0.technicalCode, title: $0.displayName)
                        },
                        selection: Binding(
                            get: { container.themeStore.appearanceMode },
                            set: { container.themeStore.selectAppearanceMode($0) }
                        )
                    )
                }
            }

            BlueprintCard(
                figureCode: "MECH-1",
                title: "旋钮、滑块与仪表联动演示",
                badgeText: "SENSORY",
                badgeTone: .patina
            ) {
                VStack(spacing: spacing.md) {
                    HStack(spacing: spacing.md) {
                        BlueprintRotaryKnob(
                            code: "KNOB-A",
                            title: "旋钮校准度",
                            value: $showcaseKnobValue,
                            in: 0...100,
                            step: 5,
                            defaultValue: 68,
                            unitLabel: "%"
                        )

                        Spacer()

                        BlueprintProgressRing(
                            progress: showcaseKnobValue / 100.0,
                            code: "HEALTH",
                            valueText: "\(Int(showcaseKnobValue.rounded()))%",
                            label: "系统评分",
                            tone: showcaseKnobValue >= 60 ? .patina : .alert,
                            diameter: 108
                        )
                    }

                    BlueprintSlider(
                        code: "SLD-01",
                        title: "滤芯寿命余量标尺",
                        value: $showcaseSliderValue,
                        in: 0...100,
                        step: 5,
                        unitLabel: "%"
                    )

                    BlueprintToggleSwitch(
                        code: "SW-01",
                        title: "开启机械声学合成反馈",
                        subtitle: "即时开关内置低延迟 PCM 波形音频池",
                        isOn: Binding(
                            get: { container.sensoryCoordinator.isSoundEnabled },
                            set: { container.sensoryCoordinator.isSoundEnabled = $0 }
                        )
                    )

                    BlueprintToggleSwitch(
                        code: "SW-02",
                        title: "示例开关阻尼手感测试",
                        isOn: $showcaseSwitchOn
                    )

                    TactileActionButton(
                        code: "TST-01",
                        title: "弹出顶部蓝图 Toast 通知",
                        systemImage: "bell.badge",
                        variant: .blueprintOutline,
                        size: .compact
                    ) {
                        container.toastCenter.show(
                            code: "CALIBRATED",
                            message: "设计系统触觉、音效与弹簧阻尼链路工作正常",
                            tone: .success
                        )
                    }
                }
            }
        }
    }

    // MARK: - Step 03: 本地隐私与权限说明
    private func privacyStepView(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        VStack(alignment: .leading, spacing: spacing.md) {
            BlueprintPageHeader(
                sheetCode: "PRIVACY // LOCAL SANDBOX",
                title: "数据主权与权限说明",
                subtitle: "全部台账与发票照片由本机沙盒托管，绝不上传至第三方服务器",
                statusCode: "ZERO CLOUD",
                statusTone: .patina
            )

            BlueprintBanner(
                code: "LOCKED",
                title: "全本地离线优先承诺",
                message: "应用不收集行为埋点、不内置任何广告或第三方统计 SDK；数据完全存储在受 iOS Data Protection 保护的本地 SwiftData 与文档沙盒目录中。",
                tone: .patina
            )

            BlueprintCard(
                figureCode: "PRM-3",
                title: "后续业务按需申请的系统能力",
                badgeText: "ON DEMAND",
                badgeTone: .neutral
            ) {
                VStack(spacing: 0) {
                    BlueprintListCell(
                        systemImage: "bell.and.waves.left.and.right",
                        title: "本地维保到期通知",
                        subtitle: "仅在开启周期提醒时由本地排程，不走远程推送",
                        badgeText: "按需授权",
                        badgeTone: .neutral,
                        showsChevron: false
                    )
                    BlueprintListCell(
                        systemImage: "camera.viewfinder",
                        title: "相机与相册扫描",
                        subtitle: "仅在拍摄设备铭牌、发票或保修卡时调用",
                        badgeText: "按需授权",
                        badgeTone: .neutral,
                        showsChevron: false
                    )
                    BlueprintListCell(
                        systemImage: "waveform.path.ecg",
                        title: "Taptic Engine & 合成音效",
                        subtitle: "完全离线合成，可随时在「我的 / 设置」中细粒度关闭",
                        badgeText: "已就绪",
                        badgeTone: .patina,
                        showsChevron: false,
                        showsDivider: false
                    )
                }
            }
        }
    }

    // MARK: - Step 04: 示例数据装载开关
    private func sampleBootstrapStepView(
        colors: BlueprintColorTokens,
        typo: BlueprintTypographyTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        VStack(alignment: .leading, spacing: spacing.md) {
            BlueprintPageHeader(
                sheetCode: "SEEDER // INITIALIZE",
                title: "装载家庭示例蓝图",
                subtitle: "首次进入建议装载一套真实结构化的家庭示范档案，方便立即体验全部框架页面",
                statusCode: shouldSeedSampleData ? "WILL SEED" : "EMPTY START",
                statusTone: shouldSeedSampleData ? .copper : .neutral
            )

            BlueprintCard(
                figureCode: "DATA-01",
                title: "演示数据装载开关",
                badgeText: shouldSeedSampleData ? "推荐开启" : "空白起步",
                badgeTone: shouldSeedSampleData ? .copper : .neutral
            ) {
                VStack(alignment: .leading, spacing: spacing.sm) {
                    BlueprintToggleSwitch(
                        code: "SEED",
                        title: "装载中国家庭全屋示范数据",
                        subtitle: "随时可在「我的 -> 设置」中一键精准清空，绝不影响未来自建数据",
                        isOn: $shouldSeedSampleData
                    )

                    if shouldSeedSampleData {
                        HStack(spacing: spacing.sm) {
                            MetricReadout(code: "RM", label: "家庭空间", value: "05", unit: "ROOMS")
                            MetricReadout(code: "AST", label: "核心资产", value: "08", unit: "ITEMS", accentCopper: true)
                        }
                        HStack(spacing: spacing.sm) {
                            MetricReadout(code: "MNT", label: "维保计划", value: "06", unit: "TASKS")
                            MetricReadout(code: "DOC", label: "保修/文档", value: "09", unit: "FILES")
                        }
                    } else {
                        Text("你选择了空白初始化：进入主工作台后将呈现各模块的规范空状态图纸，后续仍可一键装载示例。")
                            .font(typo.captionText)
                            .foregroundStyle(colors.mutedInk)
                            .padding(.top, spacing.xxs)
                    }
                }
            }
        }
    }

    private func moveStep(forward: Bool) {
        let nextRaw = currentStep.rawValue + (forward ? 1 : -1)
        guard let target = Step(rawValue: nextRaw) else { return }
        let motion = theme.makeMotion()
        isMovingForward = forward
        withAnimation(motion.cursorGlide.animation(reduceMotion: reduceMotion)) {
            currentStep = target
        }
    }

    private func completeOnboarding() {
        guard !isFinishing else { return }
        isFinishing = true

        Task { @MainActor in
            defer { isFinishing = false }
            if shouldSeedSampleData {
                do {
                    let report = try await container.sampleDataSeeder.loadSampleData()
                    container.experienceState.isDemoBannerDismissed = false
                    container.experienceState.markDataChanged()
                    container.toastCenter.show(
                        code: "READY",
                        message: "已装载 \(report.roomsCount) 间房与 \(report.assetsCount) 件资产示范蓝图",
                        tone: .success
                    )
                } catch {
                    container.toastCenter.show(
                        code: "ERR",
                        message: "示例装载失败：\(error.localizedDescription)",
                        tone: .error
                    )
                }
            } else {
                container.experienceState.markDataChanged()
            }
            onFinished()
        }
    }
}
