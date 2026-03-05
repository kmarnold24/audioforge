// MixerView.swift — Per-app volume faders + EQ (SoundSource equivalent)
// Phase 1: volume sliders
// Phase 3: expand AppAudioRow to show EQ panel

import SwiftUI

struct MixerView: View {
    @EnvironmentObject var appState: AppState
    @State private var expandedProcessID: AudioObjectID? = nil

    var body: some View {
        VStack(spacing: 0) {
            if appState.audioProcesses.isEmpty {
                ContentUnavailableView(
                    "No Audio Processes",
                    systemImage: "waveform.slash",
                    description: Text("Apps producing audio will appear here.")
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 1) {
                        ForEach(appState.audioProcesses) { process in
                            AppAudioRow(
                                process: process,
                                isExpanded: expandedProcessID == process.id,
                                onVolumeChange: { appState.setVolume($0, for: process) },
                                onMuteToggle: { appState.setMuted($0, for: process) },
                                onTapToggle: { _ in
                                    // TODO Phase 2: appState.startTap / stopTap
                                },
                                onExpandToggle: {
                                    expandedProcessID = expandedProcessID == process.id ? nil : process.id
                                }
                            )
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
        }
        .navigationTitle("Mixer")
    }
}

// MARK: - App Row

struct AppAudioRow: View {
    let process: AudioProcess
    let isExpanded: Bool
    let onVolumeChange: (Float) -> Void
    let onMuteToggle: (Bool) -> Void
    let onTapToggle: (Bool) -> Void
    let onExpandToggle: () -> Void

    @State private var localVolume: Float

    init(process: AudioProcess,
         isExpanded: Bool,
         onVolumeChange: @escaping (Float) -> Void,
         onMuteToggle: @escaping (Bool) -> Void,
         onTapToggle: @escaping (Bool) -> Void,
         onExpandToggle: @escaping () -> Void) {
        self.process = process
        self.isExpanded = isExpanded
        self.onVolumeChange = onVolumeChange
        self.onMuteToggle = onMuteToggle
        self.onTapToggle = onTapToggle
        self.onExpandToggle = onExpandToggle
        _localVolume = State(initialValue: process.volume)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Main row
            HStack(spacing: 12) {
                // App icon
                // TODO: fetch real NSImage via NSRunningApplication(processIdentifier: process.pid)?.icon
                Image(systemName: "app.fill")
                    .frame(width: 28, height: 28)
                    .foregroundStyle(.secondary)

                // App name
                VStack(alignment: .leading, spacing: 2) {
                    Text(process.name)
                        .font(.system(size: 13, weight: .medium))
                    Text("PID \(process.pid)")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
                .frame(width: 130, alignment: .leading)

                // Volume slider (0–200%)
                Slider(
                    value: Binding(
                        get: { Double(localVolume) },
                        set: { v in
                            localVolume = Float(v)
                            onVolumeChange(Float(v))
                        }
                    ),
                    in: 0...2.0,
                    step: 0.01
                )

                // Volume label
                Text(String(format: "%.0f%%", localVolume * 100))
                    .font(.system(size: 12, design: .monospaced))
                    .frame(width: 44, alignment: .trailing)

                // Mute button
                Button(action: { onMuteToggle(!process.isMuted) }) {
                    Image(systemName: process.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .foregroundStyle(process.isMuted ? .red : .secondary)
                }
                .buttonStyle(.plain)

                // Tap button (Phase 2)
                Button(action: { onTapToggle(!process.isTapped) }) {
                    Image(systemName: process.isTapped ? "record.circle.fill" : "record.circle")
                        .foregroundStyle(process.isTapped ? .red : .secondary)
                }
                .buttonStyle(.plain)
                .help("Tap audio stream")

                // EQ expand toggle (Phase 3)
                Button(action: onExpandToggle) {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)

            // EQ Panel (Phase 3 — leave stub)
            if isExpanded {
                EQPanelView(config: process.effectsConfig) { newConfig in
                    // TODO Phase 3: appState.setEffectsConfig(newConfig, for: process)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
        }
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .padding(.horizontal, 8)
    }
}

// MARK: - EQ Panel Stub (Phase 3)

struct EQPanelView: View {
    let config: EffectsChainConfig
    let onChange: (EffectsChainConfig) -> Void

    var body: some View {
        // TODO Phase 3: Full 10-band EQ with AVAudioUnitEQ
        HStack {
            ForEach(config.eqBands) { band in
                VStack(spacing: 4) {
                    // TODO: vertical slider per band
                    Text("\(Int(band.frequency))Hz")
                        .font(.system(size: 8))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(height: 80)
        .overlay(
            Text("EQ — Phase 3")
                .font(.caption)
                .foregroundStyle(.secondary)
        )
    }
}
