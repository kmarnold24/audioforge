// RecorderView.swift — Tap and record any app's audio (Audio Hijack equivalent)
// Phase 2

import SwiftUI

struct RecorderView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack {
            ContentUnavailableView(
                "Recorder — Phase 2",
                systemImage: "record.circle",
                description: Text("Select an app in the Mixer, enable tap, then record here.")
            )

            // TODO Phase 2:
            // - List tapped processes (appState.audioProcesses.filter { $0.isTapped })
            // - Record button per process → RecordingSession
            // - Output format picker (AAC / WAV / AIFF)
            // - File destination picker (NSSavePanel)
            // - Elapsed time + waveform preview
        }
        .navigationTitle("Recorder")
    }
}
