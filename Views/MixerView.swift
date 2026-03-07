// MixerView.swift — Per-app volume faders + EQ (SoundSource equivalent)
// Phase 1: volume sliders
// Phase 3: expandable EQ panel, compressor toggle, gain boost per app

import SwiftUI
import AppKit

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
                                    if #available(macOS 14.2, *) {
                                        appState.toggleTap(for: process)
                                    }
                                },
                                onExpandToggle: {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        expandedProcessID = expandedProcessID == process.id ? nil : process.id
                                    }
                                },
                                onEffectsChange: { config in
                                    appState.setEffectsConfig(config, for: process)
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
    let onEffectsChange: (EffectsChainConfig) -> Void

    @State private var localVolume: Float

    init(process: AudioProcess,
         isExpanded: Bool,
         onVolumeChange: @escaping (Float) -> Void,
         onMuteToggle: @escaping (Bool) -> Void,
         onTapToggle: @escaping (Bool) -> Void,
         onExpandToggle: @escaping () -> Void,
         onEffectsChange: @escaping (EffectsChainConfig) -> Void) {
        self.process = process
        self.isExpanded = isExpanded
        self.onVolumeChange = onVolumeChange
        self.onMuteToggle = onMuteToggle
        self.onTapToggle = onTapToggle
        self.onExpandToggle = onExpandToggle
        self.onEffectsChange = onEffectsChange
        _localVolume = State(initialValue: process.volume)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Main row
            HStack(spacing: 12) {
                // App icon
                Group {
                    if let icon = NSRunningApplication(processIdentifier: process.pid)?.icon {
                        Image(nsImage: icon)
                            .resizable()
                            .frame(width: 28, height: 28)
                    } else {
                        Image(systemName: "app.fill")
                            .frame(width: 28, height: 28)
                            .foregroundStyle(.secondary)
                    }
                }

                // App name
                VStack(alignment: .leading, spacing: 2) {
                    Text(process.name)
                        .font(.system(size: 13, weight: .medium))
                    Text("PID \(process.pid)")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
                .frame(width: 130, alignment: .leading)

                // Volume slider (0-200%)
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

                // Volume label — highlight when boosted
                Text(String(format: "%.0f%%", localVolume * 100))
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(localVolume > 1.0 ? .orange : .primary)
                    .frame(width: 44, alignment: .trailing)

                // Mute button
                Button(action: { onMuteToggle(!process.isMuted) }) {
                    Image(systemName: process.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .foregroundStyle(process.isMuted ? .red : .secondary)
                }
                .buttonStyle(.plain)

                // Tap button
                Button(action: { onTapToggle(!process.isTapped) }) {
                    Image(systemName: process.isTapped ? "record.circle.fill" : "record.circle")
                        .foregroundStyle(process.isTapped ? .red : .secondary)
                }
                .buttonStyle(.plain)
                .help("Tap audio stream")

                // EQ expand toggle
                Button(action: onExpandToggle) {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Effects chain")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)

            // Effects panel
            if isExpanded {
                EQPanelView(config: process.effectsConfig, isTapped: process.isTapped, onChange: onEffectsChange)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .padding(.horizontal, 8)
    }
}

// MARK: - EQ Panel (Phase 3)

struct EQPanelView: View {
    @State private var config: EffectsChainConfig
    let isTapped: Bool
    let onChange: (EffectsChainConfig) -> Void

    init(config: EffectsChainConfig, isTapped: Bool, onChange: @escaping (EffectsChainConfig) -> Void) {
        _config = State(initialValue: config)
        self.isTapped = isTapped
        self.onChange = onChange
    }

    var body: some View {
        VStack(spacing: 12) {
            if !isTapped {
                // EQ requires an active tap to process audio through AVAudioEngine
                HStack {
                    Image(systemName: "info.circle")
                        .foregroundStyle(.secondary)
                    Text("Enable tap to use EQ and effects")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            } else {
                // 10-band EQ
                VStack(spacing: 4) {
                    Text("EQUALIZER")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .tracking(1.5)

                    HStack(spacing: 6) {
                        ForEach(0..<config.eqBands.count, id: \.self) { i in
                            EQBandSlider(band: $config.eqBands[i]) {
                                onChange(config)
                            }
                        }
                    }
                    .frame(height: 120)
                }

                Divider()

                // Compressor + Boost controls
                HStack(spacing: 24) {
                    // Compressor
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle(isOn: Binding(
                            get: { config.compressorEnabled },
                            set: { v in
                                config.compressorEnabled = v
                                onChange(config)
                            }
                        )) {
                            Text("Compressor")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .toggleStyle(.switch)
                        .controlSize(.small)

                        if config.compressorEnabled {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Threshold")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.tertiary)
                                    HStack(spacing: 4) {
                                        Slider(
                                            value: Binding(
                                                get: { Double(config.compressorThreshold) },
                                                set: { v in
                                                    config.compressorThreshold = Float(v)
                                                    onChange(config)
                                                }
                                            ),
                                            in: -60...0
                                        )
                                        .frame(width: 100)
                                        Text("\(Int(config.compressorThreshold)) dB")
                                            .font(.system(size: 10, design: .monospaced))
                                            .frame(width: 42, alignment: .trailing)
                                    }
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Ratio")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.tertiary)
                                    HStack(spacing: 4) {
                                        Slider(
                                            value: Binding(
                                                get: { Double(config.compressorRatio) },
                                                set: { v in
                                                    config.compressorRatio = Float(v)
                                                    onChange(config)
                                                }
                                            ),
                                            in: 1...20
                                        )
                                        .frame(width: 80)
                                        Text("\(String(format: "%.1f", config.compressorRatio)):1")
                                            .font(.system(size: 10, design: .monospaced))
                                            .frame(width: 36, alignment: .trailing)
                                    }
                                }
                            }
                        }
                    }

                    Spacer()

                    // Gain boost
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("BOOST")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.tertiary)
                            .tracking(1.5)

                        HStack(spacing: 4) {
                            Slider(
                                value: Binding(
                                    get: { Double(config.gainBoost) },
                                    set: { v in
                                        config.gainBoost = Float(v)
                                        onChange(config)
                                    }
                                ),
                                in: 0.0...3.0,
                                step: 0.05
                            )
                            .frame(width: 100)

                            Text(String(format: "%.0f%%", config.gainBoost * 100))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(config.gainBoost > 1.0 ? .orange : .primary)
                                .frame(width: 44, alignment: .trailing)
                        }
                    }
                }

                // Reset button
                HStack {
                    Spacer()
                    Button("Reset EQ") {
                        config = EffectsChainConfig()
                        onChange(config)
                    }
                    .font(.system(size: 10))
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
            }
        }
        .padding(10)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

// MARK: - Single EQ Band Vertical Slider

struct EQBandSlider: View {
    @Binding var band: EQBand
    let onChanged: () -> Void

    var body: some View {
        VStack(spacing: 2) {
            // Gain value
            Text(band.gain == 0 ? "0" : String(format: "%+.0f", band.gain))
                .font(.system(size: 8, design: .monospaced))
                .foregroundStyle(band.gain == 0 ? .tertiary : (band.gain > 0 ? .orange : .blue))
                .frame(width: 28)

            // Vertical slider
            GeometryReader { geo in
                let range: ClosedRange<Float> = -24...24
                let normalized = CGFloat((band.gain - range.lowerBound) / (range.upperBound - range.lowerBound))
                let thumbY = geo.size.height * (1 - normalized)

                ZStack(alignment: .top) {
                    // Track
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.secondary.opacity(0.2))
                        .frame(width: 3)
                        .frame(maxHeight: .infinity)
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)

                    // Center line (0 dB)
                    Rectangle()
                        .fill(Color.secondary.opacity(0.4))
                        .frame(width: 12, height: 1)
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)

                    // Thumb
                    RoundedRectangle(cornerRadius: 2)
                        .fill(band.gain == 0 ? Color.secondary : (band.gain > 0 ? Color.orange : Color.blue))
                        .frame(width: 16, height: 8)
                        .position(x: geo.size.width / 2, y: thumbY)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let fraction = 1 - (value.location.y / geo.size.height)
                            let clamped = max(0, min(1, fraction))
                            let newGain = range.lowerBound + Float(clamped) * (range.upperBound - range.lowerBound)
                            // Snap to 0 when close
                            band.gain = abs(newGain) < 1.5 ? 0 : round(newGain)
                            onChanged()
                        }
                )
            }

            // Frequency label
            Text(frequencyLabel(band.frequency))
                .font(.system(size: 7))
                .foregroundStyle(.secondary)
                .frame(width: 28)
        }
    }

    private func frequencyLabel(_ freq: Float) -> String {
        if freq >= 1000 {
            return "\(Int(freq / 1000))k"
        }
        return "\(Int(freq))"
    }
}
