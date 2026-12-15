import SwiftUI

/// 【职责说明】：「Hearth · 家档」iOS 原生应用唯一入口，负责初始化组合根容器并挂载根导航壳。
/// 【设计模式】：组合根宿主 (Composition Root Host)。
/// 【设计原则】：遵循单一职责原则(SRP)与依赖倒置原则(DIP)，入口层不掺杂业务逻辑或持久化细节。
@main
public struct HearthApp: App {
    @State private var container: AppDependencyContainer
    private let shouldSeedDemoOnLaunch: Bool

    /// 【业务意图】：构造 SwiftUI App 入口实例；当通过 `-UITEST_MODE` 启动界面测试时自动切换至纯内存隔离容器与跳过引导态。
    /// 【边界条件】：生产环境始终走 `AppDependencyContainer.makeProduction()`。
    /// 【副作用说明】：按启动参数装配生产或测试容器。
    public init() {
        let arguments = ProcessInfo.processInfo.arguments
        let isUITestMode = arguments.contains("-UITEST_MODE")
        let shouldSeed = arguments.contains("-UITEST_SEED_DEMO")
        self.shouldSeedDemoOnLaunch = isUITestMode && shouldSeed

        if isUITestMode,
           let testContainer = try? AppDependencyContainer.makeInMemoryForTesting(defaultOnboardingCompleted: true) {
            self._container = State(initialValue: testContainer)
        } else {
            self._container = State(initialValue: AppDependencyContainer.makeProduction())
        }
    }

    /// 【业务意图】：配置主窗口场景并渲染 `RootShellView`。
    /// 【边界条件】：UI 测试模式下按需异步注入示范档案并通知视图刷新。
    /// 【副作用说明】：仅在 `-UITEST_SEED_DEMO` 模式下于内存库写入示范样本。
    public var body: some Scene {
        WindowGroup {
            RootShellView(container: container)
                .onOpenURL { url in
                    container.experienceState.handleDeepLink(url)
                }
                .task {
                    guard shouldSeedDemoOnLaunch else { return }
                    _ = try? await container.sampleDataSeeder.loadSampleData()
                    container.experienceState.markDataChanged()
                }
        }
    }
}
