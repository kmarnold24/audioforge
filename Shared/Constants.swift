// Constants.swift — Shared identifiers used by both app and HAL plugin
// TODO: Replace com.mccanalytics with your actual bundle ID prefix

import Foundation

enum AudioForgeConstants {
    static let appBundleID          = "com.mccanalytics.audioforge"
    static let halPluginBundleID    = "com.mccanalytics.audioforge.hal"
    static let xpcServiceName       = "com.mccanalytics.audioforge.hal-xpc"
    static let halInstallPath       = "/Library/Audio/Plug-Ins/HAL/AudioForge.driver"
    static let halBundleName        = "AudioForge.driver"
    static let virtualDeviceName    = "AudioForge Virtual"
    static let virtualDeviceUID     = "com.mccanalytics.audioforge.virtual-device"
}
