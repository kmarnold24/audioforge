// RecorderView.swift — Tap and record any app's audio (Audio Hijack equivalent)
// Phase 2

import SwiftUI
import AppKit

@available(macOS 14.2, *)
struct RecorderView: View {
    @EnvironmentObject var appState: AppState

    var tappedProcesses: [AudioProcess] {
        appState.audioProcesses.filter { $0.isTapped }
    }

    var body: some View {
        VStack(spacing: 0) {
            if tappedProcesses.isEmpty {
                ContentUnavailableView(
                    "No Tapped Processes",
                    systemImage: "record.circle",
                    description: Text("Enable tap on a process in the Mixer tab to record its audio.")
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 1) {
                        ForEach(tappedProcesses) { process in
                            RecorderRow(process: process)
                        }
                    }
                    .padding(.vertical, 8)
                }
            }

            // Active recordings summary
            if !appState.activeRecordings.isEmpty {
                Divider()
                HStack {
                    Image(systemName: "record.circle.fill")
                        .foregroundStyle(.red)
                    Text("\(appState.activeRecordings.count) active recording(s)")
                        .font(.system(size: 12))
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.red.opacity(0.1))
            }
        }
        .navigationTitle("Recorder")
    }
}

// MARK: - Recorder Row

@available(macOS 14.2, *)
struct RecorderRow: View {
    let process: AudioProcess
    @EnvironmentObject var appState: AppState
    @State private var selectedFormat: RecordingFormat = .aac
    @State private var isRecording = false
    @State private var recordingStartTime: Date?
    @State private var elapsedTime: TimeInterval = 0
    @State private var timer: Timer?
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                // App icon
                if let icon = NSRunningApplication(processIdentifier: process.pid)?.icon {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: 28, height: 28)
                } else {
                    Image(systemName: "app.fill")
                        .frame(width: 28, height: 28)
                        .foregroundStyle(.secondary)
                }

                // App name
                VStack(alignment: .leading, spacing: 2) {
                    Text(process.name)
                        .font(.system(size: 13, weight: .medium))
                    if isRecording, let start = recordingStartTime {
                        Text(formatDuration(elapsedTime))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.red)
                    } else {
                        Text("Ready to record")
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                    }
                }

                Spacer()

                // Format picker
                Picker("", selection: $selectedFormat) {
                    ForEach(RecordingFormat.allCases, id: \.self) { fmt in
                        Text(fmt.rawValue.uppercased()).tag(fmt)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 160)
                .disabled(isRecording)

                // Record / Stop button
                Button(action: { isRecording ? stopRecording() : startRecording() }) {
                    Image(systemName: isRecording ? "stop.circle.fill" : "record.circle.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(isRecording ? .primary : .red)
                }
                .buttonStyle(.plain)
                .help(isRecording ? "Stop recording" : "Start recording")
            }

            if let error = errorMessage {
                Text(error)
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .padding(.horizontal, 8)
    }

    // MARK: - Actions

    private func startRecording() {
        errorMessage = nil

        // Show save panel to pick output location
        let panel = NSSavePanel()
        panel.allowedContentTypes = [selectedFormat.utType]
        panel.nameFieldStringValue = "\(process.name) - \(formattedDate()).\(selectedFormat.rawValue)"
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let sessionID = try appState.startRecording(
                processID: process.id,
                processName: process.name,
                format: selectedFormat,
                outputURL: url
            )
            isRecording = true
            recordingStartTime = Date()
            startTimer()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func stopRecording() {
        appState.stopRecording(forProcessID: process.id)
        isRecording = false
        stopTimer()
        recordingStartTime = nil
        elapsedTime = 0
    }

    // MARK: - Timer

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            if let start = recordingStartTime {
                elapsedTime = Date().timeIntervalSince(start)
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Formatting

    private func formatDuration(_ interval: TimeInterval) -> String {
        let mins = Int(interval) / 60
        let secs = Int(interval) % 60
        let tenths = Int((interval.truncatingRemainder(dividingBy: 1)) * 10)
        return String(format: "%02d:%02d.%d", mins, secs, tenths)
    }

    private func formattedDate() -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd HHmmss"
        return fmt.string(from: Date())
    }
}

// MARK: - RecordingFormat UTType helper

import UniformTypeIdentifiers

extension RecordingFormat {
    var utType: UTType {
        switch self {
        case .aac:  return .mpeg4Audio
        case .wav:  return .wav
        case .aiff: return .aiff
        }
    }
}
