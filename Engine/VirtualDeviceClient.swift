// VirtualDeviceClient.swift — Phase 4
// XPC client that talks to the AudioForgeHAL plugin to manage virtual devices

import AVFAudio
import Foundation

class VirtualDeviceClient {
    static let shared = VirtualDeviceClient()
    private var connection: NSXPCConnection?

    func connect() {
        // TODO Phase 4:
        // connection = NSXPCConnection(machServiceName: AudioForgeConstants.xpcServiceName)
        // connection?.remoteObjectInterface = NSXPCInterface(with: AudioForgeXPCProtocol.self)
        // connection?.resume()
    }

    func createVirtualDevice(name: String, uid: String, completion: @escaping (Bool) -> Void) {
        // TODO Phase 4: proxy.createVirtualDevice(uid:name:reply:)
        completion(false)
    }

    func sendAudio(_ buffer: AVAudioPCMBuffer) {
        // TODO Phase 4: serialize buffer → Data → XPC → ring buffer in HAL plugin
    }
}
