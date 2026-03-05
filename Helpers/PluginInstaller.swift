// VirtualDeviceClient.swift — Phase 4
// XPC client that talks to the AudioForgeHAL plugin to manage virtual devices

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

// PluginInstaller.swift — Phase 4
// Installs AudioForge.driver to /Library/Audio/Plug-Ins/HAL/

import Foundation
import Security

class PluginInstaller {
    static let shared = PluginInstaller()

    var isInstalled: Bool {
        FileManager.default.fileExists(atPath: AudioForgeConstants.halInstallPath)
    }

    func installIfNeeded(completion: @escaping (Result<Void, Error>) -> Void) {
        guard !isInstalled else {
            completion(.success(()))
            return
        }
        // TODO Phase 4:
        // 1. Locate AudioForge.driver inside app bundle: Bundle.main.url(forResource: "AudioForge", withExtension: "driver")
        // 2. Use SMJobBless or AuthorizationExecuteWithPrivileges to copy to HAL path
        // 3. Restart coreaudiod: launchctl kickstart -k system/com.apple.audio.coreaudiod
        // 4. Call completion(.success(())) or completion(.failure(err))
        completion(.failure(PluginError.notImplemented))
    }

    enum PluginError: Error {
        case notImplemented
        case bundleNotFound
        case installFailed(OSStatus)
    }
}
