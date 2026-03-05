// CoreAudioExtensions.swift — Swift-friendly wrappers for CoreAudio C APIs
// Reduces boilerplate throughout the engine layer

import CoreAudio
import Foundation

// MARK: - AudioObjectPropertyAddress convenience

extension AudioObjectPropertyAddress {
    init(_ selector: AudioObjectPropertySelector,
         scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
         element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain) {
        self.init(mSelector: selector, mScope: scope, mElement: element)
    }
}

// MARK: - Generic property getter/setter

extension AudioObjectID {

    func getProperty<T>(_ selector: AudioObjectPropertySelector,
                        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> T? {
        var address = AudioObjectPropertyAddress(selector, scope: scope)
        var size = UInt32(MemoryLayout<T>.size)
        var value = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<T>.alignment)
        defer { value.deallocate() }
        let err = AudioObjectGetPropertyData(self, &address, 0, nil, &size, value)
        guard err == noErr else { return nil }
        return value.load(as: T.self)
    }

    func setProperty<T>(_ selector: AudioObjectPropertySelector, value: T,
                        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> OSStatus {
        var address = AudioObjectPropertyAddress(selector, scope: scope)
        var val = value
        return AudioObjectSetPropertyData(self, &address, 0, nil,
                                          UInt32(MemoryLayout<T>.size), &val)
    }

    func getArrayProperty<T>(_ selector: AudioObjectPropertySelector,
                             scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> [T] {
        var address = AudioObjectPropertyAddress(selector, scope: scope)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(self, &address, 0, nil, &size) == noErr,
              size > 0 else { return [] }
        let count = Int(size) / MemoryLayout<T>.size
        let buffer = UnsafeMutablePointer<T>.allocate(capacity: count)
        defer { buffer.deallocate() }
        guard AudioObjectGetPropertyData(self, &address, 0, nil, &size, buffer) == noErr else { return [] }
        return Array(UnsafeBufferPointer(start: buffer, count: count))
    }
}

// MARK: - System object convenience

let AudioSystemObject = AudioObjectID(kAudioObjectSystemObject)

extension AudioObjectID {
    static var system: AudioObjectID { AudioObjectID(kAudioObjectSystemObject) }
}
