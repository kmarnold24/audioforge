// AppAudioChain.swift — Per-app AVAudioEngine graph with EQ, compressor, gain boost
// Phase 2: basic engine + source node
// Phase 3: full EQ + compressor + boost chain

import AVFAudio
import AudioToolbox
import Foundation

class AppAudioChain {
    let processID: AudioObjectID
    let engine = AVAudioEngine()  // Public: RecordingSessionManager installs tap on mainMixerNode

    // Nodes in signal chain order
    private var sourceNode: AVAudioSourceNode?
    private let eq = AVAudioUnitEQ(numberOfBands: 10)
    private var compressor: AVAudioUnitEffect!
    private let gainNode = AVAudioMixerNode()

    private(set) var effectsConfig = EffectsChainConfig()

    var outputVolume: Float {
        get { gainNode.outputVolume }
        set { gainNode.outputVolume = newValue }  // >1.0 = boost
    }

    // MARK: - Init

    init(processID: AudioObjectID) {
        self.processID = processID
        setupCompressor()
        configureDefaultEQ()
    }

    // MARK: - Build graph

    /// Full signal chain: source → EQ → compressor → gain → mainMixer → output
    func buildGraph(sourceNode: AVAudioSourceNode) {
        self.sourceNode = sourceNode

        engine.attach(sourceNode)
        engine.attach(eq)
        engine.attach(compressor)
        engine.attach(gainNode)

        let format = engine.outputNode.outputFormat(forBus: 0)

        // source → EQ → compressor → gain → mainMixer → output
        engine.connect(sourceNode, to: eq, format: format)
        engine.connect(eq, to: compressor, format: format)
        engine.connect(compressor, to: gainNode, format: format)
        engine.connect(gainNode, to: engine.mainMixerNode, format: format)

        // Compressor starts bypassed until explicitly enabled
        compressor.auAudioUnit.shouldBypassEffect = true

        do {
            try engine.start()
        } catch {
            print("[AppAudioChain] Failed to start engine for process \(processID): \(error)")
        }
    }

    // MARK: - Apply effects config

    func applyEQConfig(_ config: EffectsChainConfig) {
        self.effectsConfig = config

        // Map EQ bands
        for band in config.eqBands {
            guard band.id < eq.bands.count else { continue }
            let avBand = eq.bands[band.id]
            avBand.frequency = band.frequency
            avBand.gain = band.gain
            avBand.bandwidth = band.bandwidth
            avBand.bypass = !band.isEnabled
            avBand.filterType = band.filterType.avFilterType
        }

        // Compressor
        compressor.auAudioUnit.shouldBypassEffect = !config.compressorEnabled
        if config.compressorEnabled {
            setCompressorParameters(threshold: config.compressorThreshold,
                                    ratio: config.compressorRatio)
        }

        // Gain boost
        outputVolume = config.gainBoost
    }

    // MARK: - Compressor setup

    private func setupCompressor() {
        var desc = AudioComponentDescription(
            componentType: kAudioUnitType_Effect,
            componentSubType: kAudioUnitSubType_DynamicsProcessor,
            componentManufacturer: kAudioUnitManufacturer_Apple,
            componentFlags: 0,
            componentFlagsMask: 0
        )
        compressor = AVAudioUnitEffect(audioComponentDescription: desc)
    }

    private func setCompressorParameters(threshold: Float, ratio: Float) {
        let au = compressor.audioUnit
        // kDynamicsProcessorParam_Threshold = 0
        // kDynamicsProcessorParam_CompressionRatio = 5
        AudioUnitSetParameter(au, 0, kAudioUnitScope_Global, 0, threshold, 0)
        AudioUnitSetParameter(au, 5, kAudioUnitScope_Global, 0, ratio, 0)
    }

    // MARK: - Default EQ config

    private func configureDefaultEQ() {
        eq.globalGain = 0
        for (i, band) in eq.bands.enumerated() {
            let defaults = EQBand.defaults
            guard i < defaults.count else { break }
            band.frequency = defaults[i].frequency
            band.gain = 0
            band.bandwidth = defaults[i].bandwidth
            band.bypass = false
            band.filterType = defaults[i].filterType.avFilterType
        }
    }

    // MARK: - Individual band control (for live slider updates)

    func setBandGain(_ gain: Float, bandIndex: Int) {
        guard bandIndex < eq.bands.count else { return }
        eq.bands[bandIndex].gain = gain
    }

    func setCompressorEnabled(_ enabled: Bool) {
        compressor.auAudioUnit.shouldBypassEffect = !enabled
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
