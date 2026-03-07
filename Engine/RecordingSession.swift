// RecordingSession.swift — Phase 2
// Records audio from a tapped process to a file via AVAudioFile

import AVFAudio
import Foundation

@available(macOS 14.2, *)
class RecordingSessionManager: ObservableObject {
    static let shared = RecordingSessionManager()

    @Published private(set) var activeSessions: [UUID: ActiveSession] = [:]

    struct ActiveSession {
        let id: UUID
        let processID: AudioObjectID
        let processName: String
        let outputURL: URL
        let startedAt: Date
        var format: RecordingFormat
    }

    // MARK: - Start recording

    /// Installs a tap on the AppAudioChain's engine to capture audio to a file.
    func startRecording(processID: AudioObjectID,
                        processName: String,
                        format: RecordingFormat,
                        outputURL: URL) throws -> UUID {
        guard let chain = TapManager.shared.chain(forProcessID: processID) else {
            throw RecordingError.noTapActive
        }

        let sessionID = UUID()

        // Get the engine's output format for the recording file
        let audioFormat = chain.engine.mainMixerNode.outputFormat(forBus: 0)

        // Create the output file with appropriate settings
        let settings = recordingSettings(for: format, sourceFormat: audioFormat)
        let file = try AVAudioFile(forWriting: outputURL, settings: settings)

        // Install a tap on the main mixer to capture all processed audio
        chain.engine.mainMixerNode.installTap(onBus: 0, bufferSize: 4096, format: audioFormat) { buffer, _ in
            do {
                try file.write(from: buffer)
            } catch {
                print("[RecordingSession] Write error: \(error)")
            }
        }

        let session = ActiveSession(
            id: sessionID,
            processID: processID,
            processName: processName,
            outputURL: outputURL,
            startedAt: Date(),
            format: format
        )
        activeSessions[sessionID] = session

        print("[RecordingSession] Started recording \(processName) → \(outputURL.lastPathComponent)")
        return sessionID
    }

    // MARK: - Stop recording

    func stopRecording(sessionID: UUID) {
        guard let session = activeSessions.removeValue(forKey: sessionID) else { return }

        // Remove the tap from the engine
        if let chain = TapManager.shared.chain(forProcessID: session.processID) {
            chain.engine.mainMixerNode.removeTap(onBus: 0)
        }

        print("[RecordingSession] Stopped recording \(session.processName), file: \(session.outputURL.path)")
    }

    // MARK: - Recording settings

    private func recordingSettings(for format: RecordingFormat, sourceFormat: AVAudioFormat) -> [String: Any] {
        let sampleRate = sourceFormat.sampleRate
        let channels = sourceFormat.channelCount

        switch format {
        case .aac:
            return [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: sampleRate,
                AVNumberOfChannelsKey: channels,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
                AVEncoderBitRateKey: 256_000,
            ]
        case .wav:
            return [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: sampleRate,
                AVNumberOfChannelsKey: channels,
                AVLinearPCMBitDepthKey: 24,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false,
            ]
        case .aiff:
            return [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: sampleRate,
                AVNumberOfChannelsKey: channels,
                AVLinearPCMBitDepthKey: 24,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: true,
                AVLinearPCMIsNonInterleaved: false,
            ]
        }
    }

    // MARK: - Query

    func isRecording(processID: AudioObjectID) -> Bool {
        activeSessions.values.contains { $0.processID == processID }
    }

    func session(for processID: AudioObjectID) -> ActiveSession? {
        activeSessions.values.first { $0.processID == processID }
    }
}

// MARK: - Errors

enum RecordingError: LocalizedError {
    case noTapActive
    case fileCreationFailed

    var errorDescription: String? {
        switch self {
        case .noTapActive: return "No audio tap is active for this process. Enable tap first."
        case .fileCreationFailed: return "Failed to create recording file."
        }
    }
}
