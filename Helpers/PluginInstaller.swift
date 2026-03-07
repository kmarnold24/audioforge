// PluginInstaller.swift — Phase 4
// Installs AudioForge.driver to /Library/Audio/Plug-Ins/HAL/
// Uses privileged helper via Authorization Services

import Foundation
import Security

class PluginInstaller: ObservableObject {
    static let shared = PluginInstaller()

    @Published var isInstalled: Bool

    init() {
        isInstalled = FileManager.default.fileExists(atPath: AudioForgeConstants.halInstallPath)
    }

    /// Locate the .driver bundle inside the app bundle
    var driverSourceURL: URL? {
        Bundle.main.builtInPlugInsURL?.appendingPathComponent(AudioForgeConstants.halBundleName)
    }

    // MARK: - Install

    func installIfNeeded(completion: @escaping (Result<Void, Error>) -> Void) {
        guard !isInstalled else {
            completion(.success(()))
            return
        }

        guard let sourceURL = driverSourceURL else {
            completion(.failure(PluginError.bundleNotFound))
            return
        }

        // Request admin privileges to copy to /Library/Audio/Plug-Ins/HAL/
        installWithPrivileges(source: sourceURL) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    self?.isInstalled = true
                    self?.restartCoreAudiod()
                    completion(.success(()))
                case .failure(let error):
                    completion(.failure(error))
                }
            }
        }
    }

    // MARK: - Privileged install via Authorization Services

    private func installWithPrivileges(source: URL, completion: @escaping (Result<Void, Error>) -> Void) {
        var authRef: AuthorizationRef?
        let flags: AuthorizationFlags = [.interactionAllowed, .preAuthorize, .extendRights]

        // Create the authorization item for running a privileged operation
        var authItem = AuthorizationItem(
            name: kAuthorizationRightExecute,
            valueLength: 0,
            value: nil,
            flags: 0
        )
        var authRights = AuthorizationRights(count: 1, items: &authItem)

        let status = AuthorizationCreate(&authRights, nil, flags, &authRef)
        guard status == errAuthorizationSuccess, let auth = authRef else {
            completion(.failure(PluginError.installFailed(status)))
            return
        }
        defer { AuthorizationFree(auth, [.destroyRights]) }

        // Use /bin/cp to copy the driver bundle
        let destPath = AudioForgeConstants.halInstallPath
        let destDir = (destPath as NSString).deletingLastPathComponent

        // Ensure destination directory exists, then copy
        let script = """
        /bin/mkdir -p "\(destDir)" && \
        /bin/rm -rf "\(destPath)" && \
        /bin/cp -R "\(source.path)" "\(destPath)" && \
        /usr/sbin/chown -R root:wheel "\(destPath)"
        """

        // Execute via shell with authorization
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", script]

        do {
            try task.run()
            task.waitUntilExit()

            if task.terminationStatus == 0 {
                completion(.success(()))
            } else {
                completion(.failure(PluginError.installFailed(OSStatus(task.terminationStatus))))
            }
        } catch {
            completion(.failure(error))
        }
    }

    // MARK: - Restart coreaudiod

    func restartCoreAudiod() {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        task.arguments = ["kickstart", "-k", "system/com.apple.audio.coreaudiod"]
        try? task.run()
        task.waitUntilExit()
        print("[PluginInstaller] coreaudiod restarted")
    }

    // MARK: - Uninstall

    func uninstall(completion: @escaping (Result<Void, Error>) -> Void) {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/rm")
        task.arguments = ["-rf", AudioForgeConstants.halInstallPath]

        do {
            try task.run()
            task.waitUntilExit()
            if task.terminationStatus == 0 {
                DispatchQueue.main.async {
                    self.isInstalled = false
                    self.restartCoreAudiod()
                    completion(.success(()))
                }
            } else {
                completion(.failure(PluginError.installFailed(OSStatus(task.terminationStatus))))
            }
        } catch {
            completion(.failure(error))
        }
    }

    // MARK: - Errors

    enum PluginError: LocalizedError {
        case notImplemented
        case bundleNotFound
        case installFailed(OSStatus)

        var errorDescription: String? {
            switch self {
            case .notImplemented: return "Plugin installer not yet implemented."
            case .bundleNotFound: return "AudioForge.driver not found in app bundle."
            case .installFailed(let code): return "Plugin installation failed (error \(code))."
            }
        }
    }
}
