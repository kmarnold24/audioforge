// RingBuffer.h — Lock-free single-producer single-consumer ring buffer
// Used on the audio IO thread — NO allocations, NO locks, NO ObjC

#ifndef AudioForgeHAL_RingBuffer_h
#define AudioForgeHAL_RingBuffer_h

#include <atomic>
#include <cstring>
#include <cstdint>

class AudioRingBuffer {
public:
    AudioRingBuffer(uint32_t capacityFrames, uint32_t channelCount)
        : mCapacityFrames(capacityFrames)
        , mChannelCount(channelCount)
        , mWriteHead(0)
        , mReadHead(0)
    {
        mBuffer = new float[capacityFrames * channelCount]();
    }

    ~AudioRingBuffer() {
        delete[] mBuffer;
    }

    // Called from XPC thread (producer)
    void write(const float* data, uint32_t frameCount) {
        uint32_t writePos = mWriteHead.load(std::memory_order_relaxed);
        uint32_t samplesPerFrame = mChannelCount;

        for (uint32_t i = 0; i < frameCount; ++i) {
            uint32_t offset = (writePos % mCapacityFrames) * samplesPerFrame;
            std::memcpy(&mBuffer[offset], &data[i * samplesPerFrame], samplesPerFrame * sizeof(float));
            writePos++;
        }

        mWriteHead.store(writePos, std::memory_order_release);
    }

    // Called from IO thread (consumer)
    uint32_t read(float* outData, uint32_t frameCount) {
        uint32_t readPos = mReadHead.load(std::memory_order_relaxed);
        uint32_t writePos = mWriteHead.load(std::memory_order_acquire);
        uint32_t available = writePos - readPos;
        uint32_t toRead = (frameCount < available) ? frameCount : available;
        uint32_t samplesPerFrame = mChannelCount;

        for (uint32_t i = 0; i < toRead; ++i) {
            uint32_t offset = (readPos % mCapacityFrames) * samplesPerFrame;
            std::memcpy(&outData[i * samplesPerFrame], &mBuffer[offset], samplesPerFrame * sizeof(float));
            readPos++;
        }

        // Zero-fill remainder if we didn't have enough data
        if (toRead < frameCount) {
            std::memset(&outData[toRead * samplesPerFrame], 0,
                        (frameCount - toRead) * samplesPerFrame * sizeof(float));
        }

        mReadHead.store(readPos, std::memory_order_release);
        return toRead;
    }

    uint32_t availableFrames() const {
        return mWriteHead.load(std::memory_order_acquire) - mReadHead.load(std::memory_order_relaxed);
    }

    void reset() {
        mWriteHead.store(0, std::memory_order_relaxed);
        mReadHead.store(0, std::memory_order_relaxed);
    }

    // Non-copyable
    AudioRingBuffer(const AudioRingBuffer&) = delete;
    AudioRingBuffer& operator=(const AudioRingBuffer&) = delete;

private:
    float*               mBuffer;
    uint32_t             mCapacityFrames;
    uint32_t             mChannelCount;
    std::atomic<uint32_t> mWriteHead;
    std::atomic<uint32_t> mReadHead;
};

#endif // AudioForgeHAL_RingBuffer_h
