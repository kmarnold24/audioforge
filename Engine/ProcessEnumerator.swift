// ProcessEnumerator.swift — Lists all running processes producing audio via CoreAudio
// Phase 1 implementation target

import CoreAudio
import AppKit
import Foundation

// MARK: - Process Enumerator

class ProcessEnumerator {
    static let shared = ProcessEnumerator()

    /// Returns all CoreAudio process objects with metadata.
    /// Filters out system/daemon processes with no visible name.
    func enumerate() -> [AudioProcess] {
        // TODO: Implement using kAudioHardwarePropertyProcessObjectList
        //
        // Step 1: Get array of AudioObjectIDs for all audio processes
        //
        // var propertyAddress = AudioObjectPropertyAddress(
        //     mSelector: kAudioHardwarePropertyProcessObjectList,
        //     mScope: kAudioObjectPropertyScopeGlobal,
        //     mElement: kAudioObjectPropertyElementMain
        // )
        // var dataSize: UInt32 = 0
        // AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject),
        //                                &propertyAddress, 0, nil, &dataSize)
        // let count = Int(dataSize) / MemoryLayout<AudioObjectID>.size
        // var objectIDs = [AudioObjectID](repeating: 0, count: count)
        // AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject),
        //                            &propertyAddress, 0, nil, &dataSize, &objectIDs)
        //
        // Step 2: For each objectID, get kAudioProcessPropertyPID
        // Step 3: Map PID → NSRunningApplication → name + icon
        // Step 4: Get kAudioProcessPropertyVolume for current volume
        // Step 5: Filter out processes with no app name (system daemons)

        // Placeholder for Phase 1 development:
        return mockProcesses()
    }

    // MARK: - Per-process volume

    func getVolume(for objectID: AudioObjectID) -> Float {
        // TODO: AudioObjectGetPropertyData with kAudioProcessPropertyVolume
        return 1.0
    }

    func setVolume(_ volume: Float, for objectID: AudioObjectID) {
        // TODO: AudioObjectSetPropertyData with kAudioProcessPropertyVolume
        // Note: volume > 1.0 may not be honored by CoreAudio directly;
        // software boost via AppAudioChain (Phase 3) handles >1.0 range
        var vol = min(volume, 1.0)  // CoreAudio clamps at 1.0; boost handled in engine
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyVolume,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectSetPropertyData(objectID, &propertyAddress, 0, nil,
                                   UInt32(MemoryLayout<Float>.size), &vol)
    }

    func setMuted(_ muted: Bool, for objectID: AudioObjectID) {
        // TODO: kAudioProcessPropertyMuted
        var mutedInt: UInt32 = muted ? 1 : 0
        var propertyAddress = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyMuted,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectSetPropertyData(objectID, &propertyAddress, 0, nil,
                                   UInt32(MemoryLayout<UInt32>.size), &mutedInt)
    }

    // MARK: - Helpers

    private func appName(forPID pid: pid_t) -> String? {
        NSRunningApplication(processIdentifier: pid)?.localizedName
    }

    private func appBundleID(forPID pid: pid_t) -> String? {
        NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
    }

    // MARK: - Mock data (remove after Phase 1 CoreAudio impl)

    private func mockProcesses() -> [AudioProcess] {
        [
            AudioProcess(id: 1001, pid: 1234, name: "Spotify",
                        bundleID: "com.spotify.client", volume: 1.0,
                        isMuted: false, isTapped: false,
                        effectsConfig: EffectsChainConfig()),
            AudioProcess(id: 1002, pid: 5678, name: "Google Chrome",
                        bundleID: "com.google.Chrome", volume: 0.8,
                        isMuted: false, isTapped: false,
                        effectsConfig: EffectsChainConfig()),
            AudioProcess(id: 1003, pid: 9012, name: "Vox",
                        bundleID: "com.coppertino.Vox", volume: 1.0,
                        isMuted: false, isTapped: false,
                        effectsConfig: EffectsChainConfig()),
        ]
    }
}
