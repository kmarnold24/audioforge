// Stream.h — Virtual audio stream configuration
// Describes the format and direction of audio data for the virtual device

#ifndef AudioForgeHAL_Stream_h
#define AudioForgeHAL_Stream_h

#include <CoreAudio/AudioServerPlugIn.h>

struct AudioForgeStream {
    AudioObjectID       streamID;
    AudioObjectID       owningDeviceID;
    bool                isInput;       // false = output stream
    UInt32              startingChannel;

    // The stream presents a single format: 32-bit float, interleaved stereo
    AudioStreamBasicDescription format() const {
        AudioStreamBasicDescription asbd = {};
        asbd.mSampleRate       = 44100.0;
        asbd.mFormatID         = kAudioFormatLinearPCM;
        asbd.mFormatFlags      = kAudioFormatFlagIsFloat | kAudioFormatFlagsNativeEndian | kAudioFormatFlagIsPacked;
        asbd.mBitsPerChannel   = 32;
        asbd.mChannelsPerFrame = 2;
        asbd.mFramesPerPacket  = 1;
        asbd.mBytesPerFrame    = asbd.mChannelsPerFrame * (asbd.mBitsPerChannel / 8);
        asbd.mBytesPerPacket   = asbd.mBytesPerFrame * asbd.mFramesPerPacket;
        return asbd;
    }

    AudioForgeStream()
        : streamID(0)
        , owningDeviceID(0)
        , isInput(false)
        , startingChannel(1)
    {}
};

#endif // AudioForgeHAL_Stream_h
