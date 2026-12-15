import Foundation
import SwiftUI
import XCTest
@testable import Hearth

/// 【职责说明】：验证第 2 步交付的设计系统令牌、开放式主题工厂注册中心、多感官协调器、机械音频合成池、Toast、示例数据装载及全局搜索。
/// 【设计模式】：契约与行为验证测试套件 (Unit Verification Suite)。
/// 【设计原则】：遵循单一职责原则(SRP)与测试隔离原则（采用独立临时 `UserDefaults` 与纯内存仓储）。
final class DesignSystemAndShellTests: XCTestCase {
    private var activeSuites: [String] = []

    override func tearDown() {
        for suite in activeSuites {
            UserDefaults.standard.removePersistentDomain(forName: suite)
        }
        activeSuites.removeAll()
        super.tearDown()
    }

    private func makeIsolatedDefaults() -> UserDefaults {
        let suite = "com.hearth.tests.isolated.\(UUID().uuidString)"
        activeSuites.append(suite)
        return UserDefaults(suiteName: suite)!
    }

    /// 【业务意图】：验证主题注册中心默认提供 3 套主题，支持按 OCP 动态注册新主题工厂并持久化 `ThemeStore` 状态。
    /// 【边界条件】：验证传入未注册 ID 时安全拒绝且回退默认主题。
    /// 【副作用说明】：写入隔离 `UserDefaults` 测试域，测试结束后清除。
    @MainActor
    func testThemeRegistryOpenClosedExtensionAndStorePersistence() {
        let defaults = makeIsolatedDefaults()
        let registry = BlueprintThemeRegistry()

        XCTAssertEqual(registry.allFactories.count, 3)
        XCTAssertNotNil(registry.factory(forID: "industrial.warm"))
        XCTAssertNotNil(registry.factory(forID: "cyanotype.midnight"))
        XCTAssertNotNil(registry.factory(forID: "studio.timber"))

        // 遵循开闭原则注册第四套自定义主题
        let customTheme = MockCustomBlueprintThemeFactory()
        registry.register(customTheme)
        XCTAssertEqual(registry.allFactories.count, 4)
        XCTAssertEqual(registry.factory(forID: customTheme.themeID)?.displayName, "极夜荧光测试皮肤")

        let store = ThemeStore(registry: registry, userDefaults: defaults)
        XCTAssertEqual(store.activeThemeID, "industrial.warm")
        XCTAssertFalse(store.selectTheme(id: "nonexistent.theme"))
        XCTAssertEqual(store.activeThemeID, "industrial.warm")

        XCTAssertTrue(store.selectTheme(id: customTheme.themeID))
        store.selectAppearanceMode(.dark)

        // 重建存储器校验持久化恢复
        let reloadedStore = ThemeStore(registry: registry, userDefaults: defaults)
        XCTAssertEqual(reloadedStore.activeThemeID, customTheme.themeID)
        XCTAssertEqual(reloadedStore.appearanceMode, .dark)
        XCTAssertEqual(reloadedStore.appearanceMode.preferredColorScheme, .dark)
    }

    /// 【业务意图】：校验弹簧动效参数库、阴影海拔规格与符号目录覆盖完整性。
    /// 【边界条件】：开启 `reduceMotion` 时弹簧应平滑收敛而不变形或返回无效时长。
    /// 【副作用说明】：纯内存计算验证。
    func testMotionTokensElevationAndSymbolCatalogIntegrity() {
        let motion = BlueprintMotionTokens.industrialWarm
        XCTAssertGreaterThan(motion.mechanicalSnap.response, 0)
        XCTAssertGreaterThan(motion.cursorGlide.dampingFraction, 0)
        XCTAssertLessThanOrEqual(motion.drawerSpring.dampingFraction, 1.0)
        _ = motion.mechanicalSnap.animation(reduceMotion: false)
        _ = motion.mechanicalSnap.animation(reduceMotion: true)

        let elevation = BlueprintElevationTokens.industrialWarm
        XCTAssertEqual(elevation.shadow(for: .flat).radius, 0)
        XCTAssertGreaterThan(elevation.shadow(for: .modal).radius, elevation.shadow(for: .drafted).radius)

        for roomCategory in RoomCategory.allCases {
            XCTAssertFalse(HearthSymbolCatalog.symbol(for: roomCategory).isEmpty)
            XCTAssertFalse(HearthSymbolCatalog.label(for: roomCategory).isEmpty)
        }
        for assetCategory in AssetCategory.allCases {
            XCTAssertFalse(HearthSymbolCatalog.symbol(for: assetCategory).isEmpty)
            XCTAssertFalse(HearthSymbolCatalog.label(for: assetCategory).isEmpty)
        }
        for docKind in DocumentKind.allCases {
            XCTAssertFalse(HearthSymbolCatalog.symbol(for: docKind).isEmpty)
            XCTAssertFalse(HearthSymbolCatalog.label(for: docKind).isEmpty)
        }
    }

    /// 【业务意图】：验证机械波形合成器为所有 `SoundCue` 产出非空有效采样且幅度严格限幅在 `[-1.0, 1.0]`。
    /// 【边界条件】：采样数大于 100 且包含非零有效信号能量。
    /// 【副作用说明】：纯数学合成验证。
    func testMechanicalWaveformSynthesizerProducesBoundedSamples() {
        let synthesizer = MechanicalWaveformSynthesizer(sampleRate: 44_100)
        for cue in SoundCue.allCases {
            let samples = synthesizer.synthesizeSamples(for: cue)
            XCTAssertGreaterThan(samples.count, 100, "音效 \(cue.rawValue) 采样过短")
            let maxAbs = samples.map { abs($0) }.max() ?? 0
            XCTAssertGreaterThan(maxAbs, 0.01, "音效 \(cue.rawValue) 不能为全静音")
            XCTAssertLessThanOrEqual(maxAbs, 1.0, "音效 \(cue.rawValue) 超出数字音频满刻度")
        }
    }

    /// 【业务意图】：验证多感官协调器（触觉开关、音效开关、策略族切换与音量钳位）及安全音频池封装。
    /// 【边界条件】：关闭开关时不得派发到 Spy；开启时按当前选定策略族调度。
    /// 【副作用说明】：写入并清理隔离 `UserDefaults`。
    @MainActor
    func testSensoryCoordinatorRoutingAndAudioPoolClamp() {
        let defaults = makeIsolatedDefaults()
        let mechSpy = HapticSpy()
        let gentleSpy = HapticSpy()
        let audioSpy = AudioPoolSpy()

        let coordinator = SensoryFeedbackCoordinator(
            strategies: [
                .mechanicalCrisp: mechSpy,
                .gentle: gentleSpy,
                .silent: NoOpHapticFeedbackStrategy()
            ],
            audioPool: audioSpy,
            userDefaults: defaults,
            defaultHapticsEnabled: true,
            defaultSoundEnabled: true,
            defaultProfile: .mechanicalCrisp,
            defaultVolume: 0.8
        )

        coordinator.emit(.primaryAction)
        XCTAssertEqual(mechSpy.cues, [.blueprintSnap])
        XCTAssertEqual(audioSpy.playedCues.map(\.0), [.mechanicalClick])

        // 切换触觉策略族并验证路由
        coordinator.hapticProfile = .gentle
        coordinator.triggerHaptic(.toggleFlip)
        XCTAssertEqual(gentleSpy.cues, [.toggleFlip])

        // 关闭开关屏蔽反馈
        coordinator.isHapticsEnabled = false
        coordinator.isSoundEnabled = false
        coordinator.emit(.taskComplete)
        XCTAssertEqual(mechSpy.cues.count, 1)
        XCTAssertEqual(audioSpy.playedCues.count, 1)

        // 音量越界钳位
        coordinator.masterVolume = 1.8
        XCTAssertEqual(coordinator.masterVolume, 1.0, accuracy: 0.001)
        coordinator.masterVolume = -0.3
        XCTAssertEqual(coordinator.masterVolume, 0.0, accuracy: 0.001)

        // 验证真实音频池对象在测试模拟器环境下构造与静音调用安全不崩溃
        let realPool = LowLatencySynthesizedAudioPool(isEnabled: false, masterVolume: 0.5)
        realPool.setMasterVolume(2.0)
        XCTAssertEqual(realPool.masterVolume, 1.0, accuracy: 0.001)
        realPool.play(.dialTick)
    }

    /// 【业务意图】：验证 `BlueprintToastCenter` 展示、覆盖替换与手动关闭逻辑。
    /// 【边界条件】：主线程测试。
    /// 【副作用说明】：无副作用。
    @MainActor
    func testToastCenterShowReplaceAndDismiss() {
        let center = BlueprintToastCenter(sensoryBridge: .silent)
        XCTAssertNil(center.currentToast)

        center.show(code: "T-1", message: "第一条工程提示", tone: .info, duration: 5.0)
        XCTAssertEqual(center.currentToast?.code, "T-1")

        center.show(code: "T-2", message: "第二条覆盖提示", tone: .success, duration: 5.0)
        XCTAssertEqual(center.currentToast?.code, "T-2")

        center.dismissCurrent()
        XCTAssertNil(center.currentToast)
    }

    /// 【业务意图】：验证示例数据装载幂等性、精确清空样本且保留用户自建记录，以及全局检索引擎精确过滤。
    /// 【边界条件】：基于全内存 SwiftData 仓储运行。
    /// 【副作用说明】：写入内存数据库并在测试作用域结束后销毁。
    @MainActor
    func testSampleDataSeederIdempotencyAndSelectiveClearAndSearch() async throws {
        let fixedNow = Date(timeIntervalSince1970: 1_765_000_000)
        let container = try AppDependencyContainer.makeInMemoryForTesting(
            clock: FixedClock(fixedDate: fixedNow)
        )

        let initiallyLoaded = try await container.sampleDataSeeder.hasSampleDataLoaded()
        XCTAssertFalse(initiallyLoaded)

        // 首次装载
        let firstReport = try await container.sampleDataSeeder.loadSampleData()
        XCTAssertEqual(firstReport.roomsCount, 5)
        XCTAssertEqual(firstReport.assetsCount, 8)
        XCTAssertEqual(firstReport.tasksCount, 6)
        XCTAssertEqual(firstReport.warrantiesCount, 5)
        XCTAssertEqual(firstReport.documentsCount, 4)

        let loadedFlag = try await container.sampleDataSeeder.hasSampleDataLoaded()
        XCTAssertTrue(loadedFlag)

        // 幂等重复装载不得产生多余记录
        _ = try await container.sampleDataSeeder.loadSampleData()
        let snapshotAfterDoubleSeed = try await container.sampleDataSeeder.fetchCurrentSnapshot()
        XCTAssertEqual(snapshotAfterDoubleSeed.rooms.count, 5)
        XCTAssertEqual(snapshotAfterDoubleSeed.assets.count, 8)

        // 验证全局搜索引擎关键字与范围过滤
        let searchEngine = GlobalSearchEngine()
        let purifierHits = searchEngine.search(query: "净水器", scope: .assets, in: snapshotAfterDoubleSeed)
        XCTAssertEqual(purifierHits.count, 1)
        XCTAssertEqual(purifierHits.first?.code, "AST")

        let warrantyHits = searchEngine.search(query: "大金", scope: .warranties, in: snapshotAfterDoubleSeed)
        XCTAssertEqual(warrantyHits.count, 1)

        // 额外插入一条用户自建房间，确保 clearSampleData 绝不误删它
        let userRoom = RoomEntity(
            id: UUID(),
            name: "地下影音室",
            floorLabel: "B1",
            category: .study,
            createdAt: fixedNow,
            updatedAt: fixedNow
        )
        try await container.roomRepository.save(userRoom)

        let clearReport = try await container.sampleDataSeeder.clearSampleData()
        XCTAssertEqual(clearReport.roomsCount, 5)
        XCTAssertEqual(clearReport.assetsCount, 8)

        let remainingRooms = try await container.roomRepository.fetchAll()
        XCTAssertEqual(remainingRooms.count, 1)
        XCTAssertEqual(remainingRooms.first?.id, userRoom.id)
        let afterClearFlag = try await container.sampleDataSeeder.hasSampleDataLoaded()
        XCTAssertFalse(afterClearFlag)
    }

    /// 【业务意图】：验证 `AppExperienceState` 首次引导完成标志持久化与重置能力。
    /// 【边界条件】：隔离测试偏好域。
    /// 【副作用说明】：写入隔离偏好。
    @MainActor
    func testExperienceStateOnboardingPersistence() {
        let defaults = makeIsolatedDefaults()
        let state = AppExperienceState(userDefaults: defaults)
        XCTAssertFalse(state.hasCompletedOnboarding)

        state.markOnboardingCompleted()
        XCTAssertTrue(state.hasCompletedOnboarding)

        let reloaded = AppExperienceState(userDefaults: defaults)
        XCTAssertTrue(reloaded.hasCompletedOnboarding)

        reloaded.resetOnboardingState()
        XCTAssertFalse(reloaded.hasCompletedOnboarding)
    }
}

/// 【职责说明】：自定义主题测试桩，验证主题抽象工厂注册中心的 OCP 扩展性。
/// 【设计模式】：测试桩 (Test Stub)。
/// 【设计原则】：遵循开闭原则(OCP)。
private struct MockCustomBlueprintThemeFactory: IBlueprintThemeFactory {
    let themeID: String = "custom.neon.test"
    let themeName: String = "CustomNeonTest"
    let displayName: String = "极夜荧光测试皮肤"

    func makeColors() -> BlueprintColorTokens { .cyanotypeMidnight }
    func makeTypography() -> BlueprintTypographyTokens { .industrialWarm }
    func makeSpacing() -> BlueprintSpacingTokens { .industrialWarm }
    @MainActor func makeCanvasGridDecorator() -> BlueprintGridDecorator {
        BlueprintGridDecorator(canvasColor: .black, gridColor: .gray)
    }
    @MainActor func makeFrameDecorator() -> ArchitecturalFrameDecorator {
        ArchitecturalFrameDecorator(strokeColor: .gray, cornerAccentColor: .orange)
    }
}

/// 【职责说明】：触觉策略测试间谍，记录调用过的 `HapticCue` 序列。
/// 【设计模式】：测试间谍 (Test Spy)。
/// 【设计原则】：遵循单一职责原则(SRP)。
@MainActor
private final class HapticSpy: IHapticFeedbackStrategy, @unchecked Sendable {
    var cues: [HapticCue] = []
    func trigger(_ cue: HapticCue) {
        cues.append(cue)
    }
}

/// 【职责说明】：音频池测试间谍，记录播放过的 `SoundCue` 与缩放音量。
/// 【设计模式】：测试间谍 (Test Spy)。
/// 【设计原则】：遵循单一职责原则(SRP)。
@MainActor
private final class AudioPoolSpy: IAudioFeedbackPool, @unchecked Sendable {
    var isEnabled: Bool = true
    var masterVolume: Float = 0.7
    var playedCues: [(SoundCue, Float)] = []

    func setEnabled(_ enabled: Bool) { isEnabled = enabled }
    func setMasterVolume(_ volume: Float) { masterVolume = volume }
    func preloadAll() {}
    func play(_ cue: SoundCue, volumeScale: Float) {
        playedCues.append((cue, volumeScale))
    }
}
