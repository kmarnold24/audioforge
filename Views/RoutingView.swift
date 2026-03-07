// RoutingView.swift — Visual patch bay for audio routing (Loopback equivalent)
// Phase 4: Full routing UI with source/destination connections

import SwiftUI
import CoreAudio

struct RoutingView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var pluginInstaller = PluginInstaller.shared
    @StateObject private var virtualDevice = VirtualDeviceClient.shared
    @State private var showInstallAlert = false
    @State private var installError: String?

    var body: some View {
        VStack(spacing: 0) {
            if !pluginInstaller.isInstalled {
                pluginNotInstalledView
            } else if !virtualDevice.isConnected {
                connectingView
            } else {
                routingPatchBay
            }
        }
        .navigationTitle("Routing")
        .onAppear {
            if pluginInstaller.isInstalled {
                virtualDevice.connect()
            }
        }
    }

    // MARK: - Plugin not installed

    private var pluginNotInstalledView: some View {
        VStack(spacing: 16) {
            Image(systemName: "puzzlepiece.extension")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)

            Text("HAL Plugin Required")
                .font(.title2)
                .fontWeight(.medium)

            Text("AudioForge needs to install a virtual audio driver to enable routing.\nThis requires administrator privileges.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .font(.system(size: 13))

            Button("Install Audio Driver") {
                pluginInstaller.installIfNeeded { result in
                    switch result {
                    case .success:
                        virtualDevice.connect()
                    case .failure(let error):
                        installError = error.localizedDescription
                        showInstallAlert = true
                    }
                }
            }
            .buttonStyle(.borderedProminent)

            if let error = installError {
                Text(error)
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .alert("Installation Failed", isPresented: $showInstallAlert) {
            Button("OK") {}
        } message: {
            Text(installError ?? "Unknown error")
        }
    }

    // MARK: - Connecting

    private var connectingView: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.large)
            Text("Connecting to audio driver...")
                .foregroundStyle(.secondary)

            Button("Retry") {
                virtualDevice.connect()
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Routing Patch Bay

    private var routingPatchBay: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("SOURCES")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .tracking(1.5)
                    .frame(maxWidth: .infinity)

                Text("DESTINATIONS")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .tracking(1.5)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 8)

            Divider()

            ScrollView {
                HStack(alignment: .top, spacing: 0) {
                    // Sources column
                    VStack(spacing: 4) {
                        Section {
                            ForEach(appState.audioProcesses.filter { $0.isTapped }) { process in
                                RoutingSourceRow(
                                    name: process.name,
                                    subtitle: "Tapped",
                                    icon: "app.fill",
                                    isConnected: routeExists(source: process.id)
                                ) {
                                    addRoute(sourceProcessID: process.id)
                                }
                            }
                        } header: {
                            sectionHeader("Tapped Processes")
                        }

                        Section {
                            ForEach(inputDevices, id: \.self) { deviceID in
                                let name = deviceName(deviceID) ?? "Unknown"
                                RoutingSourceRow(
                                    name: name,
                                    subtitle: "Input Device",
                                    icon: "mic.fill",
                                    isConnected: routeExists(sourceDevice: deviceID)
                                ) {
                                    addRoute(sourceDeviceID: deviceID)
                                }
                            }
                        } header: {
                            sectionHeader("Input Devices")
                        }
                    }
                    .frame(maxWidth: .infinity)

                    Divider()

                    // Destinations column
                    VStack(spacing: 4) {
                        Section {
                            if let vdID = virtualDevice.virtualDeviceID {
                                RoutingDestRow(
                                    name: AudioForgeConstants.virtualDeviceName,
                                    subtitle: "Virtual",
                                    icon: "hifispeaker.fill",
                                    isActive: true
                                )
                            }
                        } header: {
                            sectionHeader("Virtual Devices")
                        }

                        Section {
                            ForEach(outputDevices, id: \.self) { deviceID in
                                let name = deviceName(deviceID) ?? "Unknown"
                                RoutingDestRow(
                                    name: name,
                                    subtitle: "Output Device",
                                    icon: "speaker.wave.2.fill",
                                    isActive: false
                                )
                            }
                        } header: {
                            sectionHeader("Output Devices")
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(16)
            }

            // Active routes
            if !appState.audioRoutes.isEmpty {
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    Text("ACTIVE ROUTES")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .tracking(1.5)

                    ForEach(appState.audioRoutes) { route in
                        HStack {
                            Image(systemName: "arrow.right")
                                .font(.system(size: 10))
                                .foregroundStyle(.green)
                            Text(route.label)
                                .font(.system(size: 12))
                            Spacer()
                            Button(action: { appState.removeRoute(route.id) }) {
                                Image(systemName: "xmark.circle")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.3))
            }

            // Toolbar
            Divider()
            HStack {
                Button(action: { virtualDevice.findVirtualDevice() }) {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()

                if pluginInstaller.isInstalled {
                    Circle()
                        .fill(virtualDevice.isConnected ? .green : .red)
                        .frame(width: 8, height: 8)
                    Text(virtualDevice.isConnected ? "Driver connected" : "Driver disconnected")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    // MARK: - Helpers

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 9, weight: .medium))
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
            .padding(.bottom, 2)
    }

    private var inputDevices: [AudioObjectID] {
        let devices: [AudioObjectID] = AudioObjectID.system.getArrayProperty(kAudioHardwarePropertyDevices)
        return devices.filter { device in
            let inputStreams: [AudioObjectID] = device.getArrayProperty(
                kAudioDevicePropertyStreams, scope: kAudioDevicePropertyScopeInput
            )
            return !inputStreams.isEmpty
        }
    }

    private var outputDevices: [AudioObjectID] {
        let devices: [AudioObjectID] = AudioObjectID.system.getArrayProperty(kAudioHardwarePropertyDevices)
        return devices.filter { device in
            let outputStreams: [AudioObjectID] = device.getArrayProperty(
                kAudioDevicePropertyStreams, scope: kAudioDevicePropertyScopeOutput
            )
            return !outputStreams.isEmpty
        }
    }

    private func deviceName(_ deviceID: AudioObjectID) -> String? {
        if let name: CFString = deviceID.getProperty(kAudioObjectPropertyName) {
            return name as String
        }
        return nil
    }

    private func routeExists(source processID: AudioObjectID) -> Bool {
        appState.audioRoutes.contains { $0.sourceProcess == processID }
    }

    private func routeExists(sourceDevice deviceID: AudioObjectID) -> Bool {
        appState.audioRoutes.contains { $0.sourceDevice == deviceID }
    }

    private func addRoute(sourceProcessID: AudioObjectID) {
        guard let destID = virtualDevice.virtualDeviceID else { return }
        let processName = appState.audioProcesses.first { $0.id == sourceProcessID }?.name ?? "Process"
        let route = AudioRoute(
            id: UUID(),
            label: "\(processName) → \(AudioForgeConstants.virtualDeviceName)",
            sourceProcess: sourceProcessID,
            sourceDevice: nil,
            destinationDevice: destID,
            effectsConfig: EffectsChainConfig(),
            isActive: true
        )
        appState.addRoute(route)
    }

    private func addRoute(sourceDeviceID: AudioObjectID) {
        guard let destID = virtualDevice.virtualDeviceID else { return }
        let name = deviceName(sourceDeviceID) ?? "Device"
        let route = AudioRoute(
            id: UUID(),
            label: "\(name) → \(AudioForgeConstants.virtualDeviceName)",
            sourceProcess: nil,
            sourceDevice: sourceDeviceID,
            destinationDevice: destID,
            effectsConfig: EffectsChainConfig(),
            isActive: true
        )
        appState.addRoute(route)
    }
}

// MARK: - Source Row

struct RoutingSourceRow: View {
    let name: String
    let subtitle: String
    let icon: String
    let isConnected: Bool
    let onConnect: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .frame(width: 20)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .font(.system(size: 12, weight: .medium))
                Text(subtitle)
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            Button(action: onConnect) {
                Image(systemName: isConnected ? "checkmark.circle.fill" : "plus.circle")
                    .foregroundStyle(isConnected ? .green : .blue)
            }
            .buttonStyle(.plain)
            .disabled(isConnected)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

// MARK: - Destination Row

struct RoutingDestRow: View {
    let name: String
    let subtitle: String
    let icon: String
    let isActive: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .frame(width: 20)
                .foregroundStyle(isActive ? .green : .secondary)

            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .font(.system(size: 12, weight: .medium))
                Text(subtitle)
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }

            Spacer()

            if isActive {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}
