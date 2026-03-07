// AppState.swift — Global ObservableObject shared via environment

import SwiftUI
import Combine
import CoreAudio

@MainActor
class AppState: ObservableObject {

    // MARK: - Published state

    @Published var audioProcesses: [AudioProcess] = []
    @Published var audioRoutes: [AudioRoute] = []
    @Published var activeRecordings: [UUID: RecordingSessionManager.ActiveSession] = [:]
    @Published var isPluginInstalled: Bool = false
    @Published var selectedTab: Tab = .mixer

    private let enumerator = ProcessEnumerator.shared
    private var refreshTimer: Timer?

    // MARK: - Init

    init() {
        isPluginInstalled = PluginInstaller.shared.isInstalled
        refreshProcesses()
        startRefreshTimer()
    }

    // MARK: - Process list

    func refreshProcesses() {
        let fresh = enumerator.enumerate()
        // Preserve user-modified state (tapped, effects) for processes that are still alive
        audioProcesses = fresh.map { process in
            if let existing = audioProcesses.first(where: { $0.id == process.id }) {
                var updated = process
                updated.isTapped = existing.isTapped
                updated.effectsConfig = existing.effectsConfig
                return updated
            }
            return process
        }
    }

    private func startRefreshTimer() {
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshProcesses()
                // Sync recording state
                if #available(macOS 14.2, *) {
                    self?.activeRecordings = RecordingSessionManager.shared.activeSessions
                }
            }
        }
    }

    // MARK: - Volume

    func setVolume(_ volume: Float, for process: AudioProcess) {
        enumerator.setVolume(volume, for: process.id)
        if let idx = audioProcesses.firstIndex(where: { $0.id == process.id }) {
            audioProcesses[idx].volume = volume
        }
    }

    func setMuted(_ muted: Bool, for process: AudioProcess) {
        enumerator.setMuted(muted, for: process.id)
        if let idx = audioProcesses.firstIndex(where: { $0.id == process.id }) {
            audioProcesses[idx].isMuted = muted
        }
    }

    // MARK: - Taps (Phase 2)

    @available(macOS 14.2, *)
    func startTap(for process: AudioProcess) {
        do {
            try TapManager.shared.createTap(forProcessID: process.id, pid: process.pid)
            if let idx = audioProcesses.firstIndex(where: { $0.id == process.id }) {
                audioProcesses[idx].isTapped = true
            }
        } catch {
            print("[AppState] Failed to create tap for \(process.name): \(error)")
        }
    }

    @available(macOS 14.2, *)
    func stopTap(for process: AudioProcess) {
        // Stop any active recording first
        stopRecording(forProcessID: process.id)
        TapManager.shared.destroyTap(forProcessID: process.id)
        if let idx = audioProcesses.firstIndex(where: { $0.id == process.id }) {
            audioProcesses[idx].isTapped = false
        }
    }

    @available(macOS 14.2, *)
    func toggleTap(for process: AudioProcess) {
        if process.isTapped {
            stopTap(for: process)
        } else {
            startTap(for: process)
        }
    }

    // MARK: - Recording (Phase 2)

    @available(macOS 14.2, *)
    func startRecording(processID: AudioObjectID, processName: String,
                        format: RecordingFormat, outputURL: URL) throws -> UUID {
        let sessionID = try RecordingSessionManager.shared.startRecording(
            processID: processID,
            processName: processName,
            format: format,
            outputURL: outputURL
        )
        activeRecordings = RecordingSessionManager.shared.activeSessions
        return sessionID
    }

    func stopRecording(forProcessID processID: AudioObjectID) {
        if #available(macOS 14.2, *) {
            if let session = RecordingSessionManager.shared.session(for: processID) {
                RecordingSessionManager.shared.stopRecording(sessionID: session.id)
                activeRecordings = RecordingSessionManager.shared.activeSessions
            }
        }
    }

    // MARK: - Effects (Phase 3)

    func setEffectsConfig(_ config: EffectsChainConfig, for process: AudioProcess) {
        if let idx = audioProcesses.firstIndex(where: { $0.id == process.id }) {
            audioProcesses[idx].effectsConfig = config
        }
        // Apply to live audio chain if tapped
        if #available(macOS 14.2, *) {
            if let chain = TapManager.shared.chain(forProcessID: process.id) {
                chain.applyEQConfig(config)
            }
        }
    }

    // MARK: - Routing (Phase 4)

    func addRoute(_ route: AudioRoute) {
        audioRoutes.append(route)
    }

    func removeRoute(_ routeID: UUID) {
        audioRoutes.removeAll { $0.id == routeID }
    }

    // MARK: - Tab

    enum Tab: String, CaseIterable {
        case mixer    = "Mixer"
        case routing  = "Routing"
        case recorder = "Recorder"
    }
}
