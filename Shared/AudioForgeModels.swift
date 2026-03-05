// AudioForgeModels.swift — Shared between main app and HAL plugin targets
// TODO: Both targets import this file. Keep it free of AppKit/UIKit imports.

import CoreAudio
import Foundation

// MARK: - Audio Process

struct AudioProcess: Identifiable, Hashable {
    let id: AudioObjectID       // CoreAudio process object ID
    let pid: pid_t
    let name: String
    let bundleID: String?
    // NOTE: Icon fetched in main app only, not shared to HAL plugin
    var volume: Float           // 0.0 – 2.0  (>1.0 = software boost)
    var isMuted: Bool
    var isTapped: Bool
    var effectsConfig: EffectsChainConfig
}

// MARK: - Routing

struct AudioRoute: Identifiable {
    let id: UUID
    var label: String
    var sourceProcess: AudioObjectID?   // nil = system mix
    var sourceDevice: AudioDeviceID?
    var destinationDevice: AudioDeviceID
    var effectsConfig: EffectsChainConfig
    var isActive: Bool
}

// MARK: - Effects

struct EffectsChainConfig: Hashable {
    var eqBands: [EQBand] = EQBand.defaults
    var compressorEnabled: Bool = false
    var compressorThreshold: Float = -20.0  // dB
    var compressorRatio: Float = 4.0
    var gainBoost: Float = 1.0              // multiplier; 1.0 = unity, >1.0 = boost
}

struct EQBand: Identifiable, Hashable {
    let id: Int                 // 0-9
    var frequency: Float        // Hz
    var gain: Float             // dB, -24 to +24
    var bandwidth: Float        // octaves
    var filterType: EQFilterType
    var isEnabled: Bool

    static let defaults: [EQBand] = [
        EQBand(id: 0, frequency: 32,    gain: 0, bandwidth: 1.0, filterType: .lowShelf,  isEnabled: true),
        EQBand(id: 1, frequency: 64,    gain: 0, bandwidth: 1.0, filterType: .parametric, isEnabled: true),
        EQBand(id: 2, frequency: 125,   gain: 0, bandwidth: 1.0, filterType: .parametric, isEnabled: true),
        EQBand(id: 3, frequency: 250,   gain: 0, bandwidth: 1.0, filterType: .parametric, isEnabled: true),
        EQBand(id: 4, frequency: 500,   gain: 0, bandwidth: 1.0, filterType: .parametric, isEnabled: true),
        EQBand(id: 5, frequency: 1000,  gain: 0, bandwidth: 1.0, filterType: .parametric, isEnabled: true),
        EQBand(id: 6, frequency: 2000,  gain: 0, bandwidth: 1.0, filterType: .parametric, isEnabled: true),
        EQBand(id: 7, frequency: 4000,  gain: 0, bandwidth: 1.0, filterType: .parametric, isEnabled: true),
        EQBand(id: 8, frequency: 8000,  gain: 0, bandwidth: 1.0, filterType: .parametric, isEnabled: true),
        EQBand(id: 9, frequency: 16000, gain: 0, bandwidth: 1.0, filterType: .highShelf, isEnabled: true),
    ]
}

enum EQFilterType: String, CaseIterable, Hashable {
    case lowShelf, parametric, highShelf, lowPass, highPass
}

// MARK: - Recording

struct RecordingSession: Identifiable {
    let id: UUID
    let sourceProcess: AudioObjectID
    var outputURL: URL
    var isRecording: Bool
    var duration: TimeInterval
    var fileFormat: RecordingFormat
}

enum RecordingFormat: String, CaseIterable {
    case aac = "m4a"
    case wav = "wav"
    case aiff = "aiff"
}
