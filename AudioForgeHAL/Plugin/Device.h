// Device.h — Virtual audio device state and configuration

#ifndef AudioForgeHAL_Device_h
#define AudioForgeHAL_Device_h

#include <CoreAudio/AudioServerPlugIn.h>
#include "RingBuffer.h"
#include <atomic>
#include <mutex>

struct AudioForgeDevice {
    // Identity
    CFStringRef         deviceName;
    CFStringRef         deviceUID;
    CFStringRef         deviceModelUID;
    CFStringRef         manufacturer;

    // Format
    Float64             sampleRate;
    UInt32              channelCount;
    UInt32              bufferFrameSize;

    // IO state
    std::atomic<UInt32> ioClientCount;
    std::atomic<bool>   isRunning;

    // Timing
    std::atomic<UInt64> tickCount;    // incremented each IO cycle
    UInt64              anchorHostTime;
    Float64             anchorSampleTime;

    // Ring buffer for receiving audio from main app via XPC
    AudioRingBuffer*    ringBuffer;

    // Volume
    Float32             masterVolume;
    bool                masterMute;

    AudioForgeDevice()
        : deviceName(CFSTR("AudioForge Virtual"))
        , deviceUID(CFSTR("com.mccanalytics.audioforge.virtual-device"))
        , deviceModelUID(CFSTR("com.mccanalytics.audioforge.model"))
        , manufacturer(CFSTR("AudioForge"))
        , sampleRate(44100.0)
        , channelCount(2)
        , bufferFrameSize(512)
        , ioClientCount(0)
        , isRunning(false)
        , tickCount(0)
        , anchorHostTime(0)
        , anchorSampleTime(0)
        , ringBuffer(nullptr)
        , masterVolume(1.0f)
        , masterMute(false)
    {
        ringBuffer = new AudioRingBuffer(65536, channelCount);
    }

    ~AudioForgeDevice() {
        delete ringBuffer;
    }
};

#endif // AudioForgeHAL_Device_h
