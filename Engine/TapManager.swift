// TapManager.swift — CoreAudio Process Tap lifecycle manager
// Phase 2 implementation target
// Requires macOS 14.2+ (AudioHardwareCreateProcessTap)

import CoreAudio
import AVFAudio
import Foundation

@available(macOS 14.2, *)
class TapManager {
    static let shared = TapManager()

    // Active taps keyed by AudioObjectID (process object ID)
    private var activeTaps: [AudioObjectID: AudioObjectID] = [:]  // processID → tapID
    private var tapCallbacks: [AudioObjectID: TapAudioCallback] = [:]

    typealias TapAudioCallback = (AVAudioPCMBuffer) -> Void

    // MARK: - Create tap

    /// Creates a CATap for the given process without silencing it.
    /// Calls callback on audio thread — keep it fast.
    func createTap(forProcessID processID: AudioObjectID,
                   pid: pid_t,
                   callback: @escaping TapAudioCallback) throws -> AudioObjectID {

        // TODO: Implement CATapDescription + AudioHardwareCreateProcessTap
        //
        // var tapDesc = CATapDescription(stereoMixdownOfProcesses: [pid])
        // tapDesc.uuid = UUID()
        // tapDesc.muteBehavior = .unmuted       ← IMPORTANT: don't silence source app
        // tapDesc.isMixdown = true              ← stereo mixdown
        // tapDesc.isPrivate = false
        //
        // var tapObjectID: AudioObjectID = 0
        // let err = AudioHardwareCreateProcessTap(&tapDesc, &tapObjectID)
        // guard err == noErr else { throw CoreAudioError(err) }
        //
        // activeTaps[processID] = tapObjectID
        // tapCallbacks[processID] = callback
        // return tapObjectID

        // Placeholder
        print("[TapManager] createTap for PID \(pid) — TODO: implement")
        return 0
    }

    // MARK: - Destroy tap

    func destroyTap(forProcessID processID: AudioObjectID) {
        guard let tapID = activeTaps[processID] else { return }

        // TODO: AudioHardwareDestroyProcessTap(tapID)
        activeTaps.removeValue(forKey: processID)
        tapCallbacks.removeValue(forKey: processID)
        print("[TapManager] destroyed tap \(tapID)")
    }

    // MARK: - Tap → AVAudioEngine bridge

    /// Creates an AVAudioSourceNode that pulls from the given tap.
    /// Attach this node to an AVAudioEngine graph.
    func makeSourceNode(forTapID tapID: AudioObjectID,
                        format: AVAudioFormat) -> AVAudioSourceNode {
        // TODO: Install an audio tap (IOProc) on the tap aggregate device,
        // write to a ring buffer, and drain from AVAudioSourceNode render block.
        //
        // The render block runs on the audio thread — no allocations, no ObjC.
        return AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            // TODO: fill audioBufferList from ring buffer
            return noErr
        }
    }

    // MARK: - Tap status

    func isActive(processID: AudioObjectID) -> Bool {
        activeTaps[processID] != nil
    }
}

// MARK: - Error

struct CoreAudioError: Error {
    let status: OSStatus
    init(_ status: OSStatus) { self.status = status }
}
