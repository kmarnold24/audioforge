// RecordingSession.swift — Phase 2
// Records audio from a tapped process to a file via AVAudioFile

import AVFAudio
import Foundation

class RecordingSessionManager {
    static let shared = RecordingSessionManager()

    private var sessions: [UUID: ActiveSession] = [:]

    struct ActiveSession {
        let file: AVAudioFile
        let processID: AudioObjectID
        let startedAt: Date
    }

    func startRecording(processID: AudioObjectID,
                        format: AVAudioFormat,
                        outputURL: URL) throws -> UUID {
        // TODO Phase 2:
        // let settings = format.settings (or override with AAC settings)
        // let file = try AVAudioFile(forWriting: outputURL, settings: settings)
        // Hook into AppAudioChain's engine tap → write buffers to file
        // Return session UUID
        let id = UUID()
        print("[RecordingSession] start for process \(processID) → \(outputURL.lastPathComponent)")
        return id
    }

    func stopRecording(sessionID: UUID) {
        // TODO Phase 2: close AVAudioFile, remove session
        sessions.removeValue(forKey: sessionID)
    }
}
