// AppAudioChain.swift — Per-app AVAudioEngine graph with EQ, compressor, gain boost
// Phase 2: basic engine + source node
// Phase 3: add EQ + compressor

import AVFAudio
import Foundation

class AppAudioChain {
    let processID: AudioObjectID
    let engine = AVAudioEngine()

    // Phase 2 nodes
    private var sourceNode: AVAudioSourceNode?
    private let gainNode = AVAudioMixerNode()

    // Phase 3 nodes
    private let eq = AVAudioUnitEQ(numberOfBands: 10)
    private var compressor: AVAudioUnitEffect?  // kAudioUnitSubType_DynamicsProcessor

    var outputVolume: Float {
        get { gainNode.outputVolume }
        set { gainNode.outputVolume = newValue }  // >1.0 = boost — user's ears, user's problem
    }

    // MARK: - Init

    init(processID: AudioObjectID) {
        self.processID = processID
        setupCompressor()
    }

    // MARK: - Build graph (call after TapManager provides sourceNode)

    func buildGraph(sourceNode: AVAudioSourceNode) {
        self.sourceNode = sourceNode

        engine.attach(sourceNode)
        engine.attach(gainNode)
        engine.attach(eq)

        // Phase 2 graph: source → gain → output
        let format = engine.outputNode.outputFormat(forBus: 0)
        engine.connect(sourceNode, to: gainNode, format: format)
        engine.connect(gainNode, to: engine.outputNode, format: format)

        // TODO Phase 3: insert EQ + compressor between source and gain
        // source → eq → compressor → gain → output

        do {
            try engine.start()
        } catch {
            print("[AppAudioChain] Failed to start engine for process \(processID): \(error)")
        }
    }

    // MARK: - EQ (Phase 3)

    func applyEQConfig(_ config: EffectsChainConfig) {
        // TODO Phase 3: map EffectsChainConfig.eqBands → eq.bands
        for band in config.eqBands {
            guard band.id < eq.bands.count else { continue }
            let avBand = eq.bands[band.id]
            avBand.frequency = band.frequency
            avBand.gain = band.gain
            avBand.bandwidth = band.bandwidth
            avBand.bypass = !band.isEnabled
            avBand.filterType = band.filterType.avFilterType
        }
        // compressor
        outputVolume = config.gainBoost
    }

    // MARK: - Compressor setup

    private func setupCompressor() {
        // TODO Phase 3:
        // var desc = AudioComponentDescription()
        // desc.componentType = kAudioUnitType_Effect
        // desc.componentSubType = kAudioUnitSubType_DynamicsProcessor
        // desc.componentManufacturer = kAudioUnitManufacturer_Apple
        // compressor = AVAudioUnitEffect(audioComponentDescription: desc)
    }

    // MARK: - Teardown

    func stop() {
        engine.stop()
        if let src = sourceNode {
            engine.detach(src)
        }
    }
}

// MARK: - EQFilterType → AVAudioUnitEQFilterType

extension EQFilterType {
    var avFilterType: AVAudioUnitEQFilterType {
        switch self {
        case .lowShelf:   return .lowShelf
        case .parametric: return .parametric
        case .highShelf:  return .highShelf
        case .lowPass:    return .lowPass
        case .highPass:   return .highPass
        }
    }
}
