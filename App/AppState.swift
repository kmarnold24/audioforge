// AppState.swift — Global ObservableObject shared via environment
// TODO: Hook up ProcessEnumerator refresh timer
// TODO: Hook up PluginInstaller on init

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

    // MARK: - Engines (Phase 2+)

    // TODO: var tapManager: TapManager
    // TODO: var virtualDeviceClient: VirtualDeviceClient

    // MARK: - Init

    init() {
        // TODO: PluginInstaller.shared.checkInstallation { [weak self] installed in
        //     self?.isPluginInstalled = installed
        // }
        refreshProcesses()
        startRefreshTimer()
    }

    // MARK: - Process list

    func refreshProcesses() {
        // TODO: Replace with ProcessEnumerator.shared.enumerate()
        // audioProcesses = ProcessEnumerator.shared.enumerate()
    }

    private func startRefreshTimer() {
        // TODO: Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
        //     self?.refreshProcesses()
        // }
    }

    // MARK: - Volume

    func setVolume(_ volume: Float, for process: AudioProcess) {
        // TODO: CoreAudio kAudioProcessPropertyVolume setter
        // Then update local model
        if let idx = audioProcesses.firstIndex(where: { $0.id == process.id }) {
            audioProcesses[idx].volume = volume
        }
    }

    func setMuted(_ muted: Bool, for process: AudioProcess) {
        // TODO: CoreAudio mute property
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
