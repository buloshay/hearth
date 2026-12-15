import SwiftUI

/// 【职责说明】：系统设置框架页视图，涵盖开放式蓝图皮肤切换、明暗外观、触觉策略族/音效调节、示例数据运维与未来业务规划槽位。
/// 【设计模式】：复合视图组件模式 (Composite Component) + 抽象主题工厂注册消费端。
/// 【设计原则】：遵循开闭原则(OCP)与单一职责原则(SRP)，主题列表完全从 `BlueprintThemeRegistry` 动态生成。
public struct SettingsFrameworkView: View {
    @Environment(\.hearthTheme) private var theme
    @Environment(\.hearthSensory) private var sensory
    @Environment(\.dismiss) private var dismiss

    private let container: AppDependencyContainer

    @State private var hasSampleLoaded: Bool = false
    @State private var dialogSpec: BlueprintDialogSpec?
    @State private var actionSheetSpec: BlueprintActionSheetSpec?

    /// 【业务意图】：构造设置框架页。
    /// 【边界条件】：保留通知排期、保险估值导出与 CloudKit 同步占位说明卡，待对应业务迭代接入。
    /// 【副作用说明】：实时读写 `ThemeStore` 与 `SensoryFeedbackCoordinator` 持久化偏好。
    public init(container: AppDependencyContainer) {
        self.container = container
    }

    /// 【业务意图】：渲染自定义返航栏、外观主题卡、多感官引擎调校卡与本地运维卡。
    /// 【边界条件】：隐藏系统导航条以保持蓝图一体性。
    /// 【副作用说明】：无直接破坏性写入（清理数据需经 `BlueprintDialog` 二次确认）。
    public var body: some View {
        let colors = theme.makeColors()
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

                    TechnicalBadge("SETTINGS // FRAMEWORK", tone: .neutral)
                }

                BlueprintPageHeader(
                    sheetCode: "CFG-01 // SYSTEM PREFERENCES",
                    title: "系统设置与视觉调校",
                    subtitle: "开放式蓝图皮肤注册中心 · Taptic 触觉策略族 · 合成声学缓冲池",
                    statusCode: container.themeStore.activeFactory.themeID.uppercased(),
                    statusTone: .copper
                )

                // 卡 1：明暗与开放主题注册表
                BlueprintCard(
                    figureCode: "THM-REG",
                    title: "视觉皮肤与明暗外观",
                    badgeText: "\(container.themeStore.availableFactories.count) THEMES",
                    badgeTone: .brass
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        BlueprintSegmentedControl(
                            options: AppearanceMode.allCases.map {
                                BlueprintSegmentOption(value: $0, code: $0.technicalCode, title: $0.displayName)
                            },
                            selection: Binding(
                                get: { container.themeStore.appearanceMode },
                                set: { container.themeStore.selectAppearanceMode($0) }
                            )
                        )

                        ForEach(container.themeStore.availableFactories, id: \.themeID) { factory in
                            themeOptionRow(factory: factory, colors: colors, spacing: spacing)
                        }
                    }
                }

                // 卡 2：多感官策略引擎调校
                BlueprintCard(
                    figureCode: "SNS-ENG",
                    title: "多感官引擎（触觉 & 声学）",
                    badgeText: container.sensoryCoordinator.hapticProfile.technicalCode,
                    badgeTone: .patina
                ) {
                    VStack(alignment: .leading, spacing: spacing.sm) {
                        BlueprintToggleSwitch(
                            code: "HAP",
                            title: "启用 Taptic 触觉反馈",
                            subtitle: "控件按压、滑块棘轮与任务确认震动",
                            isOn: Binding(
                                get: { container.sensoryCoordinator.isHapticsEnabled },
                                set: { container.sensoryCoordinator.isHapticsEnabled = $0 }
                            )
                        )

                        BlueprintSegmentedControl(
                            options: HapticProfileKind.allCases.map {
                                BlueprintSegmentOption(value: $0, code: $0.technicalCode, title: $0.displayName)
                            },
                            selection: Binding(
                                get: { container.sensoryCoordinator.hapticProfile },
                                set: { container.sensoryCoordinator.hapticProfile = $0 }
                            )
                        )

                        BlueprintToggleSwitch(
                            code: "SFX",
                            title: "启用低延迟机械合成音效",
                            subtitle: "基于本地数学波形合成，零音频素材依赖",
                            isOn: Binding(
                                get: { container.sensoryCoordinator.isSoundEnabled },
                                set: { container.sensoryCoordinator.isSoundEnabled = $0 }
                            )
                        )

                        BlueprintSlider(
                            code: "VOL",
                            title: "机械反馈音效主音量",
                            value: Binding(
                                get: { Double(container.sensoryCoordinator.masterVolume * 100) },
                                set: { container.sensoryCoordinator.masterVolume = Float($0 / 100.0) }
                            ),
                            in: 0...100,
                            step: 5,
                            unitLabel: "%"
                        )

                        TactileActionButton(
                            code: "AUD-TST",
                            title: "试听全组机械声学反馈",
                            systemImage: "speaker.wave.2",
                            variant: .blueprintOutline,
                            size: .compact
                        ) {
                            presentSoundPreviewSheet()
                        }
                    }
                }

                // 卡 3：样本控制与引导重置
                BlueprintCard(
                    figureCode: "OPS-DAT",
                    title: "数据样本与引导管理",
                    badgeText: hasSampleLoaded ? "SEEDED" : "EMPTY",
                    badgeTone: hasSampleLoaded ? .patina : .neutral
                ) {
                    VStack(spacing: spacing.xs) {
                        TactileActionButton(
                            code: "SEED",
                            title: "重新装载/校准中国家庭示范数据",
                            systemImage: "tray.and.arrow.down",
                            variant: .primaryCopper
                        ) {
                            Task { @MainActor in
                                let report = try? await container.sampleDataSeeder.loadSampleData()
                                container.experienceState.isDemoBannerDismissed = false
                                container.experienceState.markDataChanged()
                                hasSampleLoaded = true
                                container.toastCenter.show(
                                    code: "SEED",
                                    message: "已校准写入 \(report?.totalRecordsCount ?? 0) 条示例记录",
                                    tone: .success
                                )
                            }
                        }

                        TactileActionButton(
                            code: "CLR",
                            title: "清空预置示例数据",
                            systemImage: HearthSymbolCatalog.Action.clear,
                            variant: .destructiveAlert,
                            isDisabled: !hasSampleLoaded,
                            sensoryEvent: .warning
                        ) {
                            dialogSpec = BlueprintDialogSpec(
                                code: "PURGE",
                                title: "确认清空预置示范记录？",
                                message: "将精准清除预置的 5 间房、8 资产、6 维保、5 保修与 4 文档索引，各 Tab 将回到空状态引导界面。",
                                confirmTitle: "确认清除",
                                confirmCode: "CLR",
                                isDestructive: true
                            ) {
                                Task { @MainActor in
                                    let report = try? await container.sampleDataSeeder.clearSampleData()
                                    container.experienceState.markDataChanged()
                                    hasSampleLoaded = false
                                    container.toastCenter.show(
                                        code: "CLEAR",
                                        message: "已清除 \(report?.totalRecordsCount ?? 0) 条示例记录",
                                        tone: .warning
                                    )
                                }
                            }
                        }

                        TactileActionButton(
                            code: "OB-RST",
                            title: "重播首启 Onboarding 引导流程",
                            systemImage: "arrow.counterclockwise",
                            variant: .ghostInk,
                            size: .compact
                        ) {
                            container.experienceState.isShowingOnboardingReplay = true
                        }
                    }
                }

                // 卡 4：后续版本功能槽位占位
                BlueprintCard(
                    figureCode: "ROADMAP",
                    title: "后续模块预留接口（框架占位）",
                    badgeText: "PHASE 3+",
                    badgeTone: .neutral
                ) {
                    VStack(spacing: 0) {
                        BlueprintListCell(
                            systemImage: "bell.badge",
                            title: "本地维保到期通知排程",
                            subtitle: "接入 UNUserNotificationCenter 提前 7/30 天推送",
                            badgeText: "规划中",
                            badgeTone: .neutral,
                            showsChevron: false
                        )
                        BlueprintListCell(
                            systemImage: "doc.richtext",
                            title: "家庭资产清单与保险估值 PDF 导出",
                            subtitle: "输出带工程图纸风格的汇总估值清单",
                            badgeText: "规划中",
                            badgeTone: .neutral,
                            showsChevron: false
                        )
                        BlueprintListCell(
                            systemImage: "icloud",
                            title: "私有 iCloud / CloudKit 多端加密同步",
                            subtitle: "SwiftData Schema 已完成全前瞻约束兼容",
                            badgeText: "已就绪底座",
                            badgeTone: .patina,
                            showsChevron: false,
                            showsDivider: false
                        )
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
        .blueprintDialog(item: $dialogSpec)
        .blueprintActionSheet(item: $actionSheetSpec)
        .task {
            hasSampleLoaded = (try? await container.sampleDataSeeder.hasSampleDataLoaded()) ?? false
        }
    }

    private func themeOptionRow(
        factory: any IBlueprintThemeFactory,
        colors: BlueprintColorTokens,
        spacing: BlueprintSpacingTokens
    ) -> some View {
        let isSelected = factory.themeID == container.themeStore.activeThemeID
        let typo = theme.makeTypography()

        return Button {
            sensory.emit(.toggleSwitch)
            container.themeStore.selectTheme(id: factory.themeID)
            container.toastCenter.show(
                code: "SKIN",
                message: "已启用「\(factory.displayName)」主题工厂",
                tone: .info
            )
        } label: {
            HStack(spacing: spacing.sm) {
                HStack(spacing: 3) {
                    ForEach(Array(factory.previewSwatches.prefix(3).enumerated()), id: \.offset) { _, swatch in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(swatch)
                            .frame(width: 12, height: 24)
                            .overlay(
                                RoundedRectangle(cornerRadius: 2)
                                    .strokeBorder(colors.hairlineBorder, lineWidth: 0.5)
                            )
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(factory.displayName)
                        .font(typo.bodyStrong)
                        .foregroundStyle(colors.blueprintInk)
                    Text(factory.subtitle)
                        .font(typo.captionText)
                        .foregroundStyle(colors.mutedInk)
                        .lineLimit(1)
                }

                Spacer()

                if isSelected {
                    TechnicalBadge("ACTIVE", tone: .copper, showsDot: true)
                }
            }
            .padding(spacing.sm)
            .background(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .fill(isSelected ? colors.hearthCopperWash : colors.recessedSurface.opacity(0.45))
            )
            .overlay(
                RoundedRectangle(cornerRadius: spacing.controlRadius, style: .continuous)
                    .strokeBorder(
                        isSelected ? colors.hearthCopper : colors.hairlineBorder,
                        lineWidth: isSelected ? spacing.technicalStrokeWidth : spacing.hairlineWidth
                    )
            )
        }
        .buttonStyle(MechanicalPressButtonStyle())
    }

    private func presentSoundPreviewSheet() {
        actionSheetSpec = BlueprintActionSheetSpec(
            sheetCode: "AUDIO-LAB",
            title: "低延迟机械声学波形试听",
            message: "所有提示音均由 MechanicalWaveformSynthesizer 实时合成，零版权依赖。",
            actions: [
                BlueprintSheetAction(
                    code: "CLK",
                    title: "机械按键脉冲 (mechanicalClick)",
                    systemImage: "hand.tap",
                    role: .standard,
                    dismissOnTap: false
                ) {
                    container.sensoryCoordinator.emit(.buttonTap)
                },
                BlueprintSheetAction(
                    code: "CHM",
                    title: "铜铃完成和弦 (taskChime)",
                    systemImage: "bell",
                    role: .primary,
                    dismissOnTap: false
                ) {
                    container.sensoryCoordinator.emit(.taskComplete)
                },
                BlueprintSheetAction(
                    code: "ALT",
                    title: "临期预警双脉冲 (alertPing)",
                    systemImage: "exclamationmark.triangle",
                    role: .destructive,
                    dismissOnTap: false
                ) {
                    container.sensoryCoordinator.emit(.warning)
                }
            ]
        )
    }
}
