import SwiftUI

/// 【职责说明】：主应用根导航壳视图，负责协调首启 Onboarding 引导流、四 Tab 主工作台、全局搜索弹窗、全局 Toast 与设计系统环境注入。
/// 【设计模式】：外观模式 (Facade) + 装饰器模式消费端 + 抽象工厂消费端。
/// 【设计原则】：遵循开闭原则(OCP)与迪米特法则(LoD)，根视图不感知任何具体业务模块内部细节。
public struct RootShellView: View {
    private let container: AppDependencyContainer

    /// 【业务意图】：使用组合根容器构造应用主壳视图，默认激活首个已注册模块。
    /// 【边界条件】：即使模块列表为空也不会越界，安全回退 `.overview`。
    /// 【副作用说明】：同步 `experienceState.selectedTab` 默认页签。
    public init(container: AppDependencyContainer) {
        self.container = container
        if let initialDestination = container.featureRegistry.modules.first?.tabDestination {
            container.experienceState.selectedTab = initialDestination
        }
    }

    /// 【业务意图】：根据 `experienceState.hasCompletedOnboarding` 展示首启引导或四 Tab 工程蓝图主工作台。
    /// 【边界条件】：在顶层统一注入 `hearthTheme`、`hearthSensory`、`preferredColorScheme` 及 `blueprintToastHost`。
    /// 【副作用说明】：启动后异步预热合成音效池缓存；切换 Tab 时触发感官协调器联动。
    public var body: some View {
        let theme = container.themeStore.activeFactory
        let sensoryBridge = SensoryFeedbackBridge(coordinator: container.sensoryCoordinator)
        let motion = theme.makeMotion()

        Group {
            if !container.experienceState.hasCompletedOnboarding {
                OnboardingFlowView(
                    container: container,
                    isReplay: false,
                    onFinished: {
                        withAnimation(motion.drawerSpring.animation()) {
                            container.experienceState.markOnboardingCompleted()
                        }
                    }
                )
            } else {
                mainWorkspaceShell(theme: theme)
            }
        }
        .decorated(by: theme.makeCanvasGridDecorator())
        .blueprintToastHost(center: container.toastCenter)
        .hearthTheme(theme)
        .hearthSensory(sensoryBridge)
        .preferredColorScheme(container.themeStore.appearanceMode.preferredColorScheme)
        .fullScreenCover(
            isPresented: Binding(
                get: { container.experienceState.isShowingGlobalSearch },
                set: { container.experienceState.isShowingGlobalSearch = $0 }
            )
        ) {
            GlobalSearchFrameworkView(container: container)
                .decorated(by: theme.makeCanvasGridDecorator())
                .blueprintToastHost(center: container.toastCenter)
                .hearthTheme(theme)
                .hearthSensory(sensoryBridge)
                .preferredColorScheme(container.themeStore.appearanceMode.preferredColorScheme)
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { container.experienceState.isShowingOnboardingReplay },
                set: { container.experienceState.isShowingOnboardingReplay = $0 }
            )
        ) {
            OnboardingFlowView(
                container: container,
                isReplay: true,
                onFinished: {
                    container.experienceState.isShowingOnboardingReplay = false
                }
            )
            .decorated(by: theme.makeCanvasGridDecorator())
            .blueprintToastHost(center: container.toastCenter)
            .hearthTheme(theme)
            .hearthSensory(sensoryBridge)
            .preferredColorScheme(container.themeStore.appearanceMode.preferredColorScheme)
        }
        .sheet(
            item: Binding(
                get: { container.experienceState.pendingValuationExportKind },
                set: { container.experienceState.pendingValuationExportKind = $0 }
            )
        ) { kind in
            ValuationExportStudioSheetView(
                container: container,
                initialKind: kind,
                initialOptions: container.experienceState.pendingValuationExportOptions
            )
            .decorated(by: theme.makeCanvasGridDecorator())
            .blueprintToastHost(center: container.toastCenter)
            .hearthTheme(theme)
            .hearthSensory(sensoryBridge)
            .preferredColorScheme(container.themeStore.appearanceMode.preferredColorScheme)
        }
        .task {
            container.sensoryCoordinator.preloadAudio()
            await container.assetSensoryObserver.start()
            await container.maintenanceSensoryObserver.start()
            await container.warrantySensoryObserver.start()
            await container.documentSensoryObserver.start()
            container.installNotificationDelegateIfNeeded()
        }
    }

    /// 四 Tab 主导航工作台布局。
    private func mainWorkspaceShell(theme: any IBlueprintThemeFactory) -> some View {
        let descriptors = container.featureRegistry.makeTabDescriptors()
        let activeDestination = container.experienceState.selectedTab

        return ZStack(alignment: .bottom) {
            Group {
                if let activeModule = container.featureRegistry.module(for: activeDestination) {
                    activeModule.makeRootView(container: container)
                } else {
                    EmptyView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            BlueprintTabBar(
                items: descriptors,
                selectedID: activeDestination.rawValue,
                onSelect: { selectedRaw in
                    guard let destination = AppTabDestination(rawValue: selectedRaw) else { return }
                    container.sensoryCoordinator.emit(.tabSwitch)
                    container.experienceState.selectedTab = destination
                }
            )
        }
    }
}
