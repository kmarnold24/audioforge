// Constants.swift — Shared identifiers used by both app and HAL plugin
// TODO: Replace com.yourname with your actual bundle ID prefix

import Foundation

enum AudioForgeConstants {
    static let appBundleID          = "com.yourname.audioforge"
    static let halPluginBundleID    = "com.yourname.audioforge.hal"
    static let xpcServiceName       = "com.yourname.audioforge.hal-xpc"
    static let halInstallPath       = "/Library/Audio/Plug-Ins/HAL/AudioForge.driver"
    static let halBundleName        = "AudioForge.driver"
    static let virtualDeviceName    = "AudioForge Virtual"
    static let virtualDeviceUID     = "com.yourname.audioforge.virtual-device"
}
