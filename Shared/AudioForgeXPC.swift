// AudioForgeXPC.swift — XPC protocol between main app and HAL plugin
// Both targets import this. Main app = client, HAL plugin = server.

import Foundation

@objc protocol AudioForgeXPCProtocol {
    // Main app → HAL: send PCM buffer to write into virtual device ring buffer
    // bufferData: raw interleaved Float32 PCM
    // frameCount: number of frames
    // channelCount: 1 or 2
    func sendAudioBuffer(_ bufferData: Data, frameCount: UInt32, channelCount: UInt32, reply: @escaping (Bool) -> Void)

    // Main app → HAL: create or destroy a named virtual device
    func createVirtualDevice(uid: String, name: String, reply: @escaping (Bool) -> Void)
    func destroyVirtualDevice(uid: String, reply: @escaping (Bool) -> Void)

    // Ping
    func ping(reply: @escaping (Bool) -> Void)
}
