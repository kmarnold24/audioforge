// AppState.swift — Global ObservableObject shared via environment

import SwiftUI
import Combine
import CoreAudio

@MainActor
class AppState: ObservableObject {

    // MARK: - Published state

    @Published var audioProcesses: [AudioProcess] = []
    @Published var audioRoutes: [AudioRoute] = []
    @Published var recordingSessions: [RecordingSession] = []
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

    func startTap(for process: AudioProcess) {
        // TODO: TapManager.shared.createTap(forPID: process.pid)
    }

    func stopTap(for process: AudioProcess) {
        // TODO: TapManager.shared.destroyTap(for: process.id)
    }

    // MARK: - Tab

    enum Tab: String, CaseIterable {
        case mixer    = "Mixer"
        case routing  = "Routing"
        case recorder = "Recorder"
    }
}
