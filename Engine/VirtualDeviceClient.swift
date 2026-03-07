// VirtualDeviceClient.swift — Phase 4
// XPC client that talks to the AudioForgeHAL plugin to manage virtual devices
// and send audio data into the virtual device's ring buffer

import AVFAudio
import CoreAudio
import Foundation

class VirtualDeviceClient: ObservableObject {
    static let shared = VirtualDeviceClient()

    @Published private(set) var isConnected = false
    @Published private(set) var virtualDeviceID: AudioObjectID?

    private var connection: NSXPCConnection?

    // MARK: - Connect to HAL plugin XPC

    func connect() {
        guard connection == nil else { return }

        let conn = NSXPCConnection(machServiceName: AudioForgeConstants.xpcServiceName, options: [])
        conn.remoteObjectInterface = NSXPCInterface(with: AudioForgeXPCProtocol.self)

        conn.invalidationHandler = { [weak self] in
            DispatchQueue.main.async {
                self?.isConnected = false
                self?.connection = nil
            }
        }

        conn.interruptionHandler = { [weak self] in
            DispatchQueue.main.async {
                self?.isConnected = false
            }
        }

        conn.resume()
        connection = conn

        // Verify connection with ping
        ping { [weak self] success in
            DispatchQueue.main.async {
                self?.isConnected = success
                if success {
                    self?.findVirtualDevice()
                    print("[VirtualDeviceClient] Connected to HAL plugin")
                } else {
                    print("[VirtualDeviceClient] Ping failed — plugin may not be installed")
                }
            }
        }
    }

    func disconnect() {
        connection?.invalidate()
        connection = nil
        isConnected = false
    }

    // MARK: - XPC calls

    func createVirtualDevice(name: String, uid: String, completion: @escaping (Bool) -> Void) {
        guard let proxy = proxy() else {
            completion(false)
            return
        }
        proxy.createVirtualDevice(uid: uid, name: name) { success in
            DispatchQueue.main.async {
                if success {
                    self.findVirtualDevice()
                }
                completion(success)
            }
        }
    }

    func destroyVirtualDevice(uid: String, completion: @escaping (Bool) -> Void) {
        guard let proxy = proxy() else {
            completion(false)
            return
        }
        proxy.destroyVirtualDevice(uid: uid) { success in
            DispatchQueue.main.async {
                if success {
                    self.virtualDeviceID = nil
                }
                completion(success)
            }
        }
    }

    /// Send a buffer of audio to the virtual device's ring buffer via XPC.
    func sendAudio(_ buffer: AVAudioPCMBuffer) {
        guard let proxy = proxy() else { return }
        guard let floatData = buffer.floatChannelData else { return }

        let frameCount = buffer.frameLength
        let channelCount = buffer.format.channelCount

        // Interleave channels into a single Data blob
        let sampleCount = Int(frameCount) * Int(channelCount)
        var interleaved = [Float](repeating: 0, count: sampleCount)

        for frame in 0..<Int(frameCount) {
            for ch in 0..<Int(channelCount) {
                interleaved[frame * Int(channelCount) + ch] = floatData[ch][frame]
            }
        }

        let data = Data(bytes: &interleaved, count: sampleCount * MemoryLayout<Float>.size)
        proxy.sendAudioBuffer(data, frameCount: UInt32(frameCount), channelCount: UInt32(channelCount)) { _ in }
    }

    // MARK: - Ping

    func ping(completion: @escaping (Bool) -> Void) {
        guard let proxy = proxy() else {
            completion(false)
            return
        }
        proxy.ping { success in
            completion(success)
        }
    }

    // MARK: - Find virtual device in CoreAudio

    /// After plugin is installed and coreaudiod restarted, find the virtual device by UID.
    func findVirtualDevice() {
        let devices: [AudioObjectID] = AudioObjectID.system.getArrayProperty(
            kAudioHardwarePropertyDevices
        )

        for deviceID in devices {
            if let uid: CFString = deviceID.getProperty(kAudioDevicePropertyDeviceUID) {
                if uid as String == AudioForgeConstants.virtualDeviceUID {
                    virtualDeviceID = deviceID
                    return
                }
            }
        }
        virtualDeviceID = nil
    }

    // MARK: - Helpers

    private func proxy() -> AudioForgeXPCProtocol? {
        connection?.remoteObjectProxyWithErrorHandler { error in
            print("[VirtualDeviceClient] XPC error: \(error)")
        } as? AudioForgeXPCProtocol
    }
}
