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
        let objectIDs: [AudioObjectID] = AudioObjectID.system.getArrayProperty(
            kAudioHardwarePropertyProcessObjectList
        )

        var processes: [AudioProcess] = []
        for objectID in objectIDs {
            guard let pid: pid_t = objectID.getProperty(kAudioProcessPropertyPID) else {
                continue
            }

            // Skip processes we can't resolve to a visible app
            guard let name = appName(forPID: pid) else { continue }

            let volume: Float = objectID.getProperty(kAudioProcessPropertyVolume) ?? 1.0
            let mutedRaw: UInt32 = objectID.getProperty(kAudioProcessPropertyMuted) ?? 0

            processes.append(AudioProcess(
                id: objectID,
                pid: pid,
                name: name,
                bundleID: appBundleID(forPID: pid),
                volume: volume,
                isMuted: mutedRaw != 0,
                isTapped: false,
                effectsConfig: EffectsChainConfig()
            ))
        }
        return processes
    }

    // MARK: - Per-process volume

    func getVolume(for objectID: AudioObjectID) -> Float {
        objectID.getProperty(kAudioProcessPropertyVolume) ?? 1.0
    }

    func setVolume(_ volume: Float, for objectID: AudioObjectID) {
        // CoreAudio clamps at 1.0; software boost >1.0 handled in AppAudioChain (Phase 3)
        let clamped = min(volume, 1.0)
        _ = objectID.setProperty(kAudioProcessPropertyVolume, value: clamped)
    }

    func setMuted(_ muted: Bool, for objectID: AudioObjectID) {
        let mutedInt: UInt32 = muted ? 1 : 0
        _ = objectID.setProperty(kAudioProcessPropertyMuted, value: mutedInt)
    }

    // MARK: - Helpers

    private func appName(forPID pid: pid_t) -> String? {
        NSRunningApplication(processIdentifier: pid)?.localizedName
    }

    private func appBundleID(forPID pid: pid_t) -> String? {
        NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
    }

}
