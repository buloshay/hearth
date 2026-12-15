@preconcurrency import AVFoundation
import Foundation

/// 【职责说明】：基于 `AVAudioEngine` 与多节点轮转播放池的低延迟合成音效池，实现 0 外部音频文件的工业机械声学反馈。
/// 【设计模式】：对象池模式 (Object Pool) + 策略模式 (Strategy) + 降级容错。
/// 【设计原则】：遵循单一职责原则(SRP)与里氏替换原则(LSP)，所有硬件异常均安全捕获并静默降级，保证模拟器与真机永不闪退。
@MainActor
public final class LowLatencySynthesizedAudioPool: IAudioFeedbackPool, @unchecked Sendable {
    /// 是否开启音效。
    public private(set) var isEnabled: Bool
    /// 主输出音量（`0.0...1.0`）。
    public private(set) var masterVolume: Float

    private let synthesizer: MechanicalWaveformSynthesizer
    private let polyphonyCount: Int
    private var engine: AVAudioEngine?
    private var playerNodes: [AVAudioPlayerNode] = []
    private var nextNodeIndex: Int = 0
    private var bufferCache: [SoundCue: AVAudioPCMBuffer] = [:]
    private var isEngineConfigured: Bool = false
    private var audioHardwareUnavailable: Bool = false

    /// 【业务意图】：构造低延迟合成音效池，延迟音频会话激活到首次预热或播放阶段。
    /// 【边界条件】：`polyphonyCount` 钳位在 `1...8` 之间以支撑滑块连续棘轮音效叠加。
    /// 【副作用说明】：仅分配轻量配置属性，不在 `init` 阶段抢占设备音频通道。
    public init(
        isEnabled: Bool = true,
        masterVolume: Float = 0.72,
        polyphonyCount: Int = 4,
        synthesizer: MechanicalWaveformSynthesizer = MechanicalWaveformSynthesizer()
    ) {
        self.isEnabled = isEnabled
        self.masterVolume = min(max(0.0, masterVolume), 1.0)
        self.polyphonyCount = min(max(1, polyphonyCount), 8)
        self.synthesizer = synthesizer
    }

    /// 【业务意图】：设置全局音效开关；关闭时即时停止在播节点。
    /// 【边界条件】：不卸载缓存以便即时恢复。
    /// 【副作用说明】：停止活动中的 `AVAudioPlayerNode`。
    public func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        if !enabled {
            for node in playerNodes where node.isPlaying {
                node.stop()
            }
        }
    }

    /// 【业务意图】：设置并安全钳位主音量增益。
    /// 【边界条件】：取值范围 `0.0...1.0`。
    /// 【副作用说明】：更新混音音量标记，并同步在播节点增益。
    public func setMasterVolume(_ volume: Float) {
        let clamped = min(max(0.0, volume), 1.0)
        masterVolume = clamped
        for node in playerNodes {
            node.volume = clamped
        }
    }

    /// 【业务意图】：预先将全部 `SoundCue` 合成为内存 `AVAudioPCMBuffer`，保证首次点击零首帧卡顿。
    /// 【边界条件】：重复调用幂等；若硬件初始化失败则标记不可用并静默退避。
    /// 【副作用说明】：配置 `.ambient`（混音）音频会话与 `AVAudioEngine`。
    public func preloadAll() {
        guard !audioHardwareUnavailable else { return }
        ensureEngineAndBuffersReady()
    }

    /// 【业务意图】：从轮转播放节点池选取空闲节点低延迟播放指定机械音效。
    /// 【边界条件】：关闭状态、`masterVolume <= 0` 或硬件不可用时立即空返回，不抛异常。
    /// 【副作用说明】：调度 `AVAudioPCMBuffer` 至活跃音频输出。
    public func play(_ cue: SoundCue, volumeScale: Float = 1.0) {
        guard isEnabled, masterVolume > 0.001, !audioHardwareUnavailable else { return }
        ensureEngineAndBuffersReady()

        guard let engine,
              let buffer = bufferCache[cue],
              !playerNodes.isEmpty else {
            return
        }

        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                return
            }
        }

        let node = playerNodes[nextNodeIndex % playerNodes.count]
        nextNodeIndex = (nextNodeIndex + 1) % playerNodes.count

        let effectiveVolume = min(max(0.0, masterVolume * volumeScale), 1.0)
        node.volume = effectiveVolume
        if node.isPlaying {
            node.stop()
        }
        node.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        node.play()
    }

    /// 【业务意图】：按需初始化 `AVAudioSession`、`AVAudioEngine`、多节点池与全套波形缓存。
    /// 【边界条件】：任何异常均捕获后设置 `audioHardwareUnavailable = true`，确保应用稳定性。
    /// 【副作用说明】：启动底层混音节点图。
    private func ensureEngineAndBuffersReady() {
        guard !isEngineConfigured, !audioHardwareUnavailable else { return }

        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: synthesizer.sampleRate,
            channels: 1,
            interleaved: false
        ) else {
            audioHardwareUnavailable = true
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true, options: [])

            let audioEngine = AVAudioEngine()
            var nodes: [AVAudioPlayerNode] = []
            nodes.reserveCapacity(polyphonyCount)

            for _ in 0..<polyphonyCount {
                let node = AVAudioPlayerNode()
                node.volume = masterVolume
                audioEngine.attach(node)
                audioEngine.connect(node, to: audioEngine.mainMixerNode, format: format)
                nodes.append(node)
            }

            audioEngine.prepare()
            try audioEngine.start()

            var cache: [SoundCue: AVAudioPCMBuffer] = [:]
            for cue in SoundCue.allCases {
                let samples = synthesizer.synthesizeSamples(for: cue)
                if let buffer = makePCMBuffer(from: samples, format: format) {
                    cache[cue] = buffer
                }
            }

            self.engine = audioEngine
            self.playerNodes = nodes
            self.bufferCache = cache
            self.isEngineConfigured = true
        } catch {
            audioHardwareUnavailable = true
            isEngineConfigured = false
        }
    }

    /// 【业务意图】：将单声道浮点数组拷贝写入 `AVAudioPCMBuffer`。
    /// 【边界条件】：采样数组为空时返回 `nil`。
    /// 【副作用说明】：在堆上分配单缓冲音频帧内存。
    private func makePCMBuffer(from samples: [Float], format: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard !samples.isEmpty else { return nil }
        let frameCount = AVAudioFrameCount(samples.count)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            return nil
        }
        buffer.frameLength = frameCount
        guard let channelData = buffer.floatChannelData?[0] else {
            return nil
        }
        samples.withUnsafeBufferPointer { source in
            guard let baseAddress = source.baseAddress else { return }
            channelData.update(from: baseAddress, count: samples.count)
        }
        return buffer
    }
}
