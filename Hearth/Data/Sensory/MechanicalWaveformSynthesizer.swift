import Foundation

/// 【职责说明】：确定性工业机械脉冲波形合成器，纯数学合成零版权的短促开关、棘轮与铜铃声学采样，无需任何外部音频素材文件。
/// 【设计模式】：策略与工厂辅助器 (Waveform Synthesizer)。
/// 【设计原则】：遵循单一职责原则(SRP)与纯函数无副作用设计，便于低延迟缓冲生成与单元测试验证。
public struct MechanicalWaveformSynthesizer: Sendable {
    /// 默认 PCM 采样率（44.1 kHz）。
    public let sampleRate: Double

    /// 【业务意图】：构造声学波形合成器。
    /// 【边界条件】：`sampleRate` 钳位为至少 `8000` Hz。
    /// 【副作用说明】：纯值类型构造，无副作用。
    public init(sampleRate: Double = 44_100) {
        self.sampleRate = max(8_000, sampleRate)
    }

    /// 【业务意图】：根据 `SoundCue` 合成对应的单声道归一化浮点采样数组。
    /// 【边界条件】：所有返回值采样均严格限制在 `[-1.0, 1.0]` 区间内，且尾端带平滑包络防止爆音（Click/Pop）。
    /// 【副作用说明】：纯内存数学计算，无 I/O 或硬件副作用。
    public func synthesizeSamples(for cue: SoundCue) -> [Float] {
        switch cue {
        case .mechanicalClick:
            return renderDualImpulse(
                duration: 0.032,
                primaryFreq: 1_550,
                secondaryFreq: 680,
                decayRate: 135,
                peakGain: 0.34
            )
        case .switchToggle:
            return renderTwoStageSwitch(
                duration: 0.048,
                firstFreq: 1_900,
                secondFreq: 980,
                secondDelay: 0.016,
                peakGain: 0.38
            )
        case .dialTick:
            return renderDualImpulse(
                duration: 0.018,
                primaryFreq: 2_450,
                secondaryFreq: 1_220,
                decayRate: 210,
                peakGain: 0.25
            )
        case .tabSlide:
            return renderDualImpulse(
                duration: 0.036,
                primaryFreq: 920,
                secondaryFreq: 1_380,
                decayRate: 120,
                peakGain: 0.26
            )
        case .taskChime:
            return renderWarmCopperChime(
                duration: 0.18,
                firstNoteFreq: 880,
                secondNoteFreq: 1_318.5,
                secondDelay: 0.055,
                peakGain: 0.32
            )
        case .alertPing:
            return renderTwoStageSwitch(
                duration: 0.095,
                firstFreq: 1_120,
                secondFreq: 840,
                secondDelay: 0.042,
                peakGain: 0.34
            )
        case .drawerOpen:
            return renderSweepPulse(
                duration: 0.065,
                startFreq: 320,
                endFreq: 640,
                peakGain: 0.24
            )
        case .refreshLock:
            return renderWarmCopperChime(
                duration: 0.11,
                firstNoteFreq: 740,
                secondNoteFreq: 1_110,
                secondDelay: 0.036,
                peakGain: 0.28
            )
        }
    }

    /// 【业务意图】：合成双频谐波瞬态衰减脉冲，模拟金属薄片或微动开关触点响应。
    /// 【边界条件】：采样数最少为 1。
    /// 【副作用说明】：无副作用。
    private func renderDualImpulse(
        duration: Double,
        primaryFreq: Double,
        secondaryFreq: Double,
        decayRate: Double,
        peakGain: Double
    ) -> [Float] {
        let count = max(1, Int((duration * sampleRate).rounded()))
        var samples = [Float](repeating: 0, count: count)
        let attackSamples = max(1, Int(0.0015 * sampleRate))

        for i in 0..<count {
            let t = Double(i) / sampleRate
            let attack = min(1.0, Double(i) / Double(attackSamples))
            let tailFade = i > count - 32 ? Double(count - i) / 32.0 : 1.0
            let envelope = exp(-decayRate * t) * attack * max(0, tailFade)
            let wave = 0.68 * sin(2.0 * .pi * primaryFreq * t) + 0.32 * sin(2.0 * .pi * secondaryFreq * t)
            samples[i] = clampSample(wave * envelope * peakGain)
        }
        return samples
    }

    /// 【业务意图】：合成两段式机械闸刀闭合声（先清脆触发，后沉稳落锁）。
    /// 【边界条件】：`secondDelay` 应小于 `duration`。
    /// 【副作用说明】：无副作用。
    private func renderTwoStageSwitch(
        duration: Double,
        firstFreq: Double,
        secondFreq: Double,
        secondDelay: Double,
        peakGain: Double
    ) -> [Float] {
        let count = max(1, Int((duration * sampleRate).rounded()))
        var samples = [Float](repeating: 0, count: count)

        for i in 0..<count {
            let t = Double(i) / sampleRate
            let tailFade = i > count - 36 ? Double(count - i) / 36.0 : 1.0
            let firstEnv = exp(-155.0 * t) * min(1.0, t / 0.001)
            let firstWave = sin(2.0 * .pi * firstFreq * t) * firstEnv * 0.72

            var secondWave = 0.0
            if t >= secondDelay {
                let dt = t - secondDelay
                let secondEnv = exp(-120.0 * dt) * min(1.0, dt / 0.0012)
                secondWave = sin(2.0 * .pi * secondFreq * dt) * secondEnv * 0.85
            }

            samples[i] = clampSample((firstWave + secondWave) * peakGain * max(0, tailFade))
        }
        return samples
    }

    /// 【业务意图】：合成温暖黄铜双音共鸣提示音，用于完成确认与下拉刷新标定完成。
    /// 【边界条件】：自动限幅避免双音叠加削波。
    /// 【副作用说明】：无副作用。
    private func renderWarmCopperChime(
        duration: Double,
        firstNoteFreq: Double,
        secondNoteFreq: Double,
        secondDelay: Double,
        peakGain: Double
    ) -> [Float] {
        let count = max(1, Int((duration * sampleRate).rounded()))
        var samples = [Float](repeating: 0, count: count)

        for i in 0..<count {
            let t = Double(i) / sampleRate
            let tailFade = i > count - 120 ? Double(count - i) / 120.0 : 1.0
            let env1 = exp(-22.0 * t) * min(1.0, t / 0.003)
            let w1 = (0.78 * sin(2.0 * .pi * firstNoteFreq * t) + 0.22 * sin(4.0 * .pi * firstNoteFreq * t)) * env1

            var w2 = 0.0
            if t >= secondDelay {
                let dt = t - secondDelay
                let env2 = exp(-18.0 * dt) * min(1.0, dt / 0.003)
                w2 = (0.80 * sin(2.0 * .pi * secondNoteFreq * dt) + 0.20 * sin(4.0 * .pi * secondNoteFreq * dt)) * env2
            }

            samples[i] = clampSample((w1 * 0.65 + w2 * 0.75) * peakGain * max(0, tailFade))
        }
        return samples
    }

    /// 【业务意图】：合成短促频移空气阻尼滑音，用于面板滑出。
    /// 【边界条件】：渐强渐弱包络消除起止爆音。
    /// 【副作用说明】：无副作用。
    private func renderSweepPulse(
        duration: Double,
        startFreq: Double,
        endFreq: Double,
        peakGain: Double
    ) -> [Float] {
        let count = max(1, Int((duration * sampleRate).rounded()))
        var samples = [Float](repeating: 0, count: count)
        var phase = 0.0

        for i in 0..<count {
            let progress = Double(i) / Double(max(1, count - 1))
            let freq = startFreq + (endFreq - startFreq) * progress
            phase += 2.0 * .pi * freq / sampleRate
            let bellEnvelope = sin(.pi * progress) * exp(-2.8 * progress)
            samples[i] = clampSample(sin(phase) * bellEnvelope * peakGain)
        }
        return samples
    }

    /// 【业务意图】：将单精度浮点采样严格钳位到数字音频安全区间 `[-1.0, 1.0]`。
    /// 【边界条件】：防止浮点溢出或削波失真。
    /// 【副作用说明】：无副作用。
    private func clampSample(_ value: Double) -> Float {
        Float(min(max(-1.0, value), 1.0))
    }
}
