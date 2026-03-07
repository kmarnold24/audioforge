// TapManager.swift — CoreAudio Process Tap lifecycle manager
// Phase 2: Full CATap implementation
// Requires macOS 14.2+ (AudioHardwareCreateProcessTap)

import CoreAudio
import AVFAudio
import Foundation

@available(macOS 14.2, *)
class TapManager {
    static let shared = TapManager()

    // Active taps keyed by AudioObjectID (process object ID)
    private var activeTaps: [AudioObjectID: TapState] = [:]

    struct TapState {
        let tapObjectID: AudioObjectID
        let aggregateDeviceID: AudioObjectID
        let chain: AppAudioChain
    }

    // MARK: - Create tap

    /// Creates a CATap for the given process without silencing it.
    /// Builds an AVAudioEngine chain to receive the tapped audio.
    func createTap(forProcessID processID: AudioObjectID, pid: pid_t) throws {
        guard activeTaps[processID] == nil else { return }

        // 1. Create a CATapDescription targeting this process
        var tapDesc = CATapDescription(stereoMixdownOfProcesses: [pid])
        tapDesc.uuid = UUID()
        tapDesc.muteBehavior = .unmuted  // Don't silence the source app

        // 2. Create the process tap — returns a tap object ID
        var tapObjectID: AudioObjectID = kAudioObjectUnknown
        let err = AudioHardwareCreateProcessTap(&tapDesc, &tapObjectID)
        guard err == noErr else {
            throw CoreAudioError(err)
        }

        // 3. Get the aggregate device that CoreAudio created for the tap
        guard let aggregateDeviceID: AudioObjectID = tapObjectID.getProperty(
            kAudioTapPropertyDeviceAggregateID
        ) else {
            AudioHardwareDestroyProcessTap(tapObjectID)
            throw CoreAudioError(kAudioHardwareUnspecifiedError)
        }

        // 4. Get the stream format from the aggregate device
        let format = getDeviceStreamFormat(aggregateDeviceID)

        // 5. Build AVAudioEngine chain: aggregate device input → gain → main output
        let chain = AppAudioChain(processID: processID)
        let sourceNode = makeSourceNode(deviceID: aggregateDeviceID, format: format)
        chain.buildGraph(sourceNode: sourceNode)

        activeTaps[processID] = TapState(
            tapObjectID: tapObjectID,
            aggregateDeviceID: aggregateDeviceID,
            chain: chain
        )

        print("[TapManager] Created tap for PID \(pid), tapID=\(tapObjectID), aggDevice=\(aggregateDeviceID)")
    }

    // MARK: - Destroy tap

    func destroyTap(forProcessID processID: AudioObjectID) {
        guard let state = activeTaps.removeValue(forKey: processID) else { return }
        state.chain.stop()
        AudioHardwareDestroyProcessTap(state.tapObjectID)
        print("[TapManager] Destroyed tap \(state.tapObjectID)")
    }

    // MARK: - Access chain for recording / effects

    func chain(forProcessID processID: AudioObjectID) -> AppAudioChain? {
        activeTaps[processID]?.chain
    }

    // MARK: - Tap → AVAudioSourceNode bridge

    /// Creates an AVAudioSourceNode that reads from the tap's aggregate device.
    private func makeSourceNode(deviceID: AudioObjectID, format: AVAudioFormat) -> AVAudioSourceNode {
        // Set up an AudioDeviceIOProc on the aggregate device
        // to capture audio and feed it into the AVAudioEngine via a ring buffer.

        let ringBuffer = RingBuffer(capacity: 16384, channelCount: Int(format.channelCount))
        var ioProc: AudioDeviceIOProcID?

        let callback: AudioDeviceIOProc = { (device, now, inputData, inputTime, outputData, outputTime, clientData) -> OSStatus in
            guard let clientData = clientData else { return noErr }
            let ring = Unmanaged<RingBuffer>.fromOpaque(clientData).takeUnretainedValue()
            guard let bufferList = inputData?.pointee else { return noErr }

            let buffers = UnsafeBufferPointer(
                start: &UnsafeMutablePointer(mutating: inputData)!.pointee.mBuffers,
                count: Int(bufferList.mNumberBuffers)
            )

            // Write interleaved or deinterleaved samples into ring buffer
            if let buffer = buffers.first, let data = buffer.mData {
                let frameCount = Int(buffer.mDataByteSize) / MemoryLayout<Float>.size / Int(buffer.mNumberChannels)
                let samples = data.assumingMemoryBound(to: Float.self)
                ring.write(samples, frameCount: frameCount, channelCount: Int(buffer.mNumberChannels))
            }

            return noErr
        }

        let ringRetained = Unmanaged.passRetained(ringBuffer)

        AudioDeviceCreateIOProcID(deviceID, callback, ringRetained.toOpaque(), &ioProc)
        if let ioProc = ioProc {
            AudioDeviceStart(deviceID, ioProc)
        }

        return AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            let ablPointer = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let requested = Int(frameCount)
            let channels = ablPointer.count

            for ch in 0..<channels {
                guard let data = ablPointer[ch].mData else { continue }
                let floats = data.assumingMemoryBound(to: Float.self)
                // Zero-fill first, then overwrite with ring buffer data
                for i in 0..<requested {
                    floats[i] = 0
                }
            }

            // Read from ring buffer into output
            ringBuffer.read(into: ablPointer, frameCount: requested)

            return noErr
        }
    }

    // MARK: - Device format helper

    private func getDeviceStreamFormat(_ deviceID: AudioObjectID) -> AVAudioFormat {
        if let asbd: AudioStreamBasicDescription = deviceID.getProperty(
            kAudioDevicePropertyStreamFormat,
            scope: kAudioDevicePropertyScopeInput
        ) {
            if let format = AVAudioFormat(streamDescription: &UnsafeMutablePointer(mutating: [asbd]).pointee) {
                return format
            }
        }
        // Fallback: 44.1kHz stereo float
        return AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!
    }

    // MARK: - Tap status

    func isActive(processID: AudioObjectID) -> Bool {
        activeTaps[processID] != nil
    }
}

// MARK: - Lock-free ring buffer for audio thread

class RingBuffer {
    private let capacity: Int
    private let channelCount: Int
    private var buffer: [Float]
    private var writeHead: Int = 0
    private var readHead: Int = 0

    init(capacity: Int, channelCount: Int) {
        self.capacity = capacity
        self.channelCount = channelCount
        self.buffer = [Float](repeating: 0, count: capacity * channelCount)
    }

    func write(_ samples: UnsafePointer<Float>, frameCount: Int, channelCount srcChannels: Int) {
        let framesToWrite = min(frameCount, capacity)
        for i in 0..<framesToWrite {
            for ch in 0..<min(channelCount, srcChannels) {
                let idx = ((writeHead + i) % capacity) * channelCount + ch
                buffer[idx] = samples[i * srcChannels + ch]
            }
        }
        writeHead = (writeHead + framesToWrite) % capacity
    }

    func read(into ablPointer: UnsafeMutableAudioBufferListPointer, frameCount: Int) {
        let available = availableFrames
        let framesToRead = min(frameCount, available)

        for i in 0..<framesToRead {
            for ch in 0..<min(channelCount, ablPointer.count) {
                guard let data = ablPointer[ch].mData else { continue }
                let floats = data.assumingMemoryBound(to: Float.self)
                let idx = ((readHead + i) % capacity) * channelCount + ch
                floats[i] = buffer[idx]
            }
        }
        readHead = (readHead + framesToRead) % capacity
    }

    private var availableFrames: Int {
        let w = writeHead
        let r = readHead
        if w >= r {
            return w - r
        }
        return capacity - r + w
    }
}

// MARK: - Error

struct CoreAudioError: LocalizedError {
    let status: OSStatus
    init(_ status: OSStatus) { self.status = status }
    var errorDescription: String? { "CoreAudio error \(status)" }
}
