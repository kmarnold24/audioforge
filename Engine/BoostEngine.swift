// BoostEngine.swift — System-wide gain control
// Phase 3: Applies a master gain multiplier to the default output device
// This works independently of per-app taps — it adjusts the hardware output volume
// beyond 100% using CoreAudio's per-process volume (for the system mix)
// and provides a software gain stage for tapped processes via their AppAudioChains.

import AVFAudio
import CoreAudio
import Foundation

@available(macOS 14.2, *)
class BoostEngine: ObservableObject {
    static let shared = BoostEngine()

    @Published var masterGain: Float = 1.0 {
        didSet { applyMasterGain() }
    }

    @Published var limiterEnabled: Bool = true

    // A master AVAudioEngine that all per-app chains can route through
    // before hitting the real output. This allows a final limiter stage.
    let masterEngine = AVAudioEngine()
    private let limiterNode: AVAudioUnitEffect
    private let masterGainNode = AVAudioMixerNode()

    private init() {
        // Set up a dynamics processor as a limiter on the master bus
        let desc = AudioComponentDescription(
            componentType: kAudioUnitType_Effect,
            componentSubType: kAudioUnitSubType_DynamicsProcessor,
            componentManufacturer: kAudioUnitManufacturer_Apple,
            componentFlags: 0,
            componentFlagsMask: 0
        )
        limiterNode = AVAudioUnitEffect(audioComponentDescription: desc)
        setupMasterChain()
    }

    private func setupMasterChain() {
        masterEngine.attach(masterGainNode)
        masterEngine.attach(limiterNode)

        let format = masterEngine.outputNode.outputFormat(forBus: 0)
        masterEngine.connect(masterGainNode, to: limiterNode, format: format)
        masterEngine.connect(limiterNode, to: masterEngine.mainMixerNode, format: format)

        // Configure limiter: aggressive settings to prevent harsh clipping
        configureLimiter()
    }

    private func configureLimiter() {
        let au = limiterNode.audioUnit
        // Threshold at -1 dB (brick-wall style)
        AudioUnitSetParameter(au, 0, kAudioUnitScope_Global, 0, -1.0, 0)
        // High ratio for limiting
        AudioUnitSetParameter(au, 5, kAudioUnitScope_Global, 0, 40.0, 0)
        // Fast attack
        AudioUnitSetParameter(au, 6, kAudioUnitScope_Global, 0, 0.001, 0)
        // Medium release
        AudioUnitSetParameter(au, 7, kAudioUnitScope_Global, 0, 0.05, 0)
    }

    func start() {
        do {
            try masterEngine.start()
        } catch {
            print("[BoostEngine] Failed to start: \(error)")
        }
    }

    func stop() {
        masterEngine.stop()
    }

    // MARK: - Apply gain to all active tapped chains

    private func applyMasterGain() {
        masterGainNode.outputVolume = masterGain

        // Also update limiter bypass state
        limiterNode.auAudioUnit.shouldBypassEffect = !limiterEnabled
    }

    /// Applies boost to a non-tapped process via CoreAudio volume.
    /// CoreAudio clamps at 1.0, so boost >1.0 only works for tapped processes
    /// through their AppAudioChain gain node.
    func applyBoostToProcess(_ processID: AudioObjectID, boost: Float) {
        if let chain = TapManager.shared.chain(forProcessID: processID) {
            // Tapped process: use software gain (no limit)
            chain.outputVolume = boost
        } else {
            // Non-tapped: CoreAudio volume (clamped to 1.0)
            ProcessEnumerator.shared.setVolume(min(boost, 1.0), for: processID)
        }
    }
}
