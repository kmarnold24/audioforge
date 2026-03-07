// PlugIn.cpp — AudioForge HAL Audio Server Plugin implementation
// This is loaded by coreaudiod and presents a virtual audio device to the system.
// Reference: Apple's NullAudio sample + BackgroundMusic project

#include "PlugIn.h"
#include "Device.h"
#include "Stream.h"

#include <CoreAudio/AudioServerPlugIn.h>
#include <CoreFoundation/CoreFoundation.h>
#include <mach/mach_time.h>
#include <dispatch/dispatch.h>

#pragma mark - Global State

static AudioServerPlugInHostRef gHost = nullptr;
static AudioForgeDevice         gDevice;
static AudioForgeStream         gStream;
static UInt32                   gRefCount = 0;

// Timing
static mach_timebase_info_data_t gTimebaseInfo;
static dispatch_source_t         gTimerSource = nullptr;

#pragma mark - Driver Interface VTable

static AudioServerPlugInDriverInterface gDriverInterface = {
    // padding
    nullptr,
    // IUnknown
    AudioForgeHAL_QueryInterface,
    AudioForgeHAL_AddRef,
    AudioForgeHAL_Release,
    // Driver
    AudioForgeHAL_Initialize,
    AudioForgeHAL_CreateDevice,
    AudioForgeHAL_DestroyDevice,
    AudioForgeHAL_AddDeviceClient,
    AudioForgeHAL_RemoveDeviceClient,
    AudioForgeHAL_PerformDeviceConfigurationChange,
    AudioForgeHAL_AbortDeviceConfigurationChange,
    AudioForgeHAL_HasProperty,
    AudioForgeHAL_IsPropertySettable,
    AudioForgeHAL_GetPropertyDataSize,
    AudioForgeHAL_GetPropertyData,
    AudioForgeHAL_SetPropertyData,
    AudioForgeHAL_StartIO,
    AudioForgeHAL_StopIO,
    AudioForgeHAL_GetZeroTimeStamp,
    AudioForgeHAL_WillDoIOOperation,
    AudioForgeHAL_BeginIOOperation,
    AudioForgeHAL_DoIOOperation,
    AudioForgeHAL_EndIOOperation,
};

static AudioServerPlugInDriverInterface* gDriverInterfacePtr = &gDriverInterface;
static AudioServerPlugInDriverRef gDriverRef = &gDriverInterfacePtr;

#pragma mark - Entry Point

extern "C" void* AudioForgeHAL_Create(CFAllocatorRef allocator, CFUUIDRef requestedTypeUUID) {
    CFUUIDRef driverTypeUUID = CFUUIDCreateFromString(nullptr, CFSTR(kAudioServerPlugInTypeUUID));
    if (!CFEqual(requestedTypeUUID, driverTypeUUID)) {
        CFRelease(driverTypeUUID);
        return nullptr;
    }
    CFRelease(driverTypeUUID);

    // Initialize stream
    gStream.streamID = kDevice_Stream_ObjectID;
    gStream.owningDeviceID = kDevice_ObjectID;
    gStream.isInput = false;
    gStream.startingChannel = 1;

    mach_timebase_info(&gTimebaseInfo);

    AudioForgeHAL_AddRef(gDriverRef);
    return gDriverRef;
}

#pragma mark - IUnknown

static HRESULT AudioForgeHAL_QueryInterface(void* driver, REFIID iid, LPVOID* ppv) {
    CFUUIDRef interfaceUUID = CFUUIDCreateFromUUIDBytes(nullptr, iid);
    CFUUIDRef pluginUUID = CFUUIDCreateFromString(nullptr, CFSTR(kAudioServerPlugInTypeUUID));
    CFUUIDRef iUnknownUUID = CFUUIDGetConstantUUIDWithBytes(nullptr,
        0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        0xC0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46);

    HRESULT result = E_NOINTERFACE;
    *ppv = nullptr;

    if (CFEqual(interfaceUUID, iUnknownUUID) || CFEqual(interfaceUUID, pluginUUID)) {
        AudioForgeHAL_AddRef(driver);
        *ppv = driver;
        result = S_OK;
    }

    CFRelease(interfaceUUID);
    CFRelease(pluginUUID);
    return result;
}

static ULONG AudioForgeHAL_AddRef(void* driver) {
    return ++gRefCount;
}

static ULONG AudioForgeHAL_Release(void* driver) {
    if (gRefCount > 0) --gRefCount;
    return gRefCount;
}

#pragma mark - Initialization

// Defined in XPCServer.mm
extern "C" void AudioForgeHAL_StartXPCServer();

static OSStatus AudioForgeHAL_Initialize(AudioServerPlugInDriverRef driver, AudioServerPlugInHostRef host) {
    gHost = host;

    // Start the XPC server to receive audio from the main app
    AudioForgeHAL_StartXPCServer();

    return noErr;
}

static OSStatus AudioForgeHAL_CreateDevice(AudioServerPlugInDriverRef driver, CFDictionaryRef desc,
                                           const AudioServerPlugInClientInfo* clientInfo, AudioObjectID* outDeviceID) {
    return kAudioHardwareUnsupportedOperationError;
}

static OSStatus AudioForgeHAL_DestroyDevice(AudioServerPlugInDriverRef driver, AudioObjectID deviceID) {
    return kAudioHardwareUnsupportedOperationError;
}

static OSStatus AudioForgeHAL_AddDeviceClient(AudioServerPlugInDriverRef driver, AudioObjectID deviceID,
                                               const AudioServerPlugInClientInfo* clientInfo) {
    return noErr;
}

static OSStatus AudioForgeHAL_RemoveDeviceClient(AudioServerPlugInDriverRef driver, AudioObjectID deviceID,
                                                  const AudioServerPlugInClientInfo* clientInfo) {
    return noErr;
}

static OSStatus AudioForgeHAL_PerformDeviceConfigurationChange(AudioServerPlugInDriverRef driver, AudioObjectID deviceID,
                                                                UInt64 changeAction, void* changeInfo) {
    return noErr;
}

static OSStatus AudioForgeHAL_AbortDeviceConfigurationChange(AudioServerPlugInDriverRef driver, AudioObjectID deviceID,
                                                              UInt64 changeAction, void* changeInfo) {
    return noErr;
}

#pragma mark - Helpers

static UInt64 hostTimeToNanos(UInt64 hostTime) {
    return hostTime * gTimebaseInfo.numer / gTimebaseInfo.denom;
}

static UInt64 nanosToHostTime(UInt64 nanos) {
    return nanos * gTimebaseInfo.denom / gTimebaseInfo.numer;
}

#pragma mark - Property Operations

static Boolean AudioForgeHAL_HasProperty(AudioServerPlugInDriverRef driver, AudioObjectID objectID, pid_t clientPID,
                                          const AudioObjectPropertyAddress* address) {
    switch (objectID) {
        case kPlugIn_ObjectID:
            switch (address->mSelector) {
                case kAudioObjectPropertyBaseClass:
                case kAudioObjectPropertyClass:
                case kAudioObjectPropertyOwner:
                case kAudioObjectPropertyManufacturer:
                case kAudioPlugInPropertyDeviceList:
                case kAudioPlugInPropertyTranslateUIDToDevice:
                case kAudioPlugInPropertyResourceBundle:
                    return true;
            }
            break;

        case kDevice_ObjectID:
            switch (address->mSelector) {
                case kAudioObjectPropertyBaseClass:
                case kAudioObjectPropertyClass:
                case kAudioObjectPropertyOwner:
                case kAudioObjectPropertyName:
                case kAudioObjectPropertyManufacturer:
                case kAudioDevicePropertyDeviceUID:
                case kAudioDevicePropertyModelUID:
                case kAudioDevicePropertyTransportType:
                case kAudioDevicePropertyRelatedDevices:
                case kAudioDevicePropertyClockDomain:
                case kAudioDevicePropertyDeviceIsAlive:
                case kAudioDevicePropertyDeviceIsRunning:
                case kAudioDevicePropertyDeviceCanBeDefaultDevice:
                case kAudioDevicePropertyDeviceCanBeDefaultSystemDevice:
                case kAudioDevicePropertyLatency:
                case kAudioDevicePropertyStreams:
                case kAudioObjectPropertyControlList:
                case kAudioDevicePropertySafetyOffset:
                case kAudioDevicePropertyNominalSampleRate:
                case kAudioDevicePropertyAvailableNominalSampleRates:
                case kAudioDevicePropertyZeroTimeStampPeriod:
                case kAudioDevicePropertyIcon:
                case kAudioDevicePropertyPreferredChannelsForStereo:
                case kAudioDevicePropertyPreferredChannelLayout:
                    return true;

                case kAudioDevicePropertyDeviceHasChanged:
                case kAudioDevicePropertyBufferFrameSize:
                case kAudioDevicePropertyBufferFrameSizeRange:
                    return true;
            }
            break;

        case kDevice_Stream_ObjectID:
            switch (address->mSelector) {
                case kAudioObjectPropertyBaseClass:
                case kAudioObjectPropertyClass:
                case kAudioObjectPropertyOwner:
                case kAudioStreamPropertyIsActive:
                case kAudioStreamPropertyDirection:
                case kAudioStreamPropertyTerminalType:
                case kAudioStreamPropertyStartingChannel:
                case kAudioStreamPropertyLatency:
                case kAudioStreamPropertyVirtualFormat:
                case kAudioStreamPropertyPhysicalFormat:
                case kAudioStreamPropertyAvailableVirtualFormats:
                case kAudioStreamPropertyAvailablePhysicalFormats:
                    return true;
            }
            break;
    }
    return false;
}

static OSStatus AudioForgeHAL_IsPropertySettable(AudioServerPlugInDriverRef driver, AudioObjectID objectID, pid_t clientPID,
                                                  const AudioObjectPropertyAddress* address, Boolean* outIsSettable) {
    *outIsSettable = false;
    // Only buffer frame size and sample rate are settable
    if (objectID == kDevice_ObjectID) {
        if (address->mSelector == kAudioDevicePropertyBufferFrameSize ||
            address->mSelector == kAudioDevicePropertyNominalSampleRate) {
            *outIsSettable = true;
        }
    }
    return noErr;
}

static OSStatus AudioForgeHAL_GetPropertyDataSize(AudioServerPlugInDriverRef driver, AudioObjectID objectID, pid_t clientPID,
                                                   const AudioObjectPropertyAddress* address, UInt32 qualifierDataSize,
                                                   const void* qualifierData, UInt32* outDataSize) {
    switch (objectID) {
        case kPlugIn_ObjectID:
            switch (address->mSelector) {
                case kAudioObjectPropertyBaseClass:       *outDataSize = sizeof(AudioClassID); return noErr;
                case kAudioObjectPropertyClass:           *outDataSize = sizeof(AudioClassID); return noErr;
                case kAudioObjectPropertyOwner:           *outDataSize = sizeof(AudioObjectID); return noErr;
                case kAudioObjectPropertyManufacturer:    *outDataSize = sizeof(CFStringRef); return noErr;
                case kAudioPlugInPropertyDeviceList:      *outDataSize = sizeof(AudioObjectID); return noErr;
                case kAudioPlugInPropertyTranslateUIDToDevice: *outDataSize = sizeof(AudioObjectID); return noErr;
                case kAudioPlugInPropertyResourceBundle:  *outDataSize = sizeof(CFStringRef); return noErr;
            }
            break;

        case kDevice_ObjectID:
            switch (address->mSelector) {
                case kAudioObjectPropertyBaseClass:       *outDataSize = sizeof(AudioClassID); return noErr;
                case kAudioObjectPropertyClass:           *outDataSize = sizeof(AudioClassID); return noErr;
                case kAudioObjectPropertyOwner:           *outDataSize = sizeof(AudioObjectID); return noErr;
                case kAudioObjectPropertyName:            *outDataSize = sizeof(CFStringRef); return noErr;
                case kAudioObjectPropertyManufacturer:    *outDataSize = sizeof(CFStringRef); return noErr;
                case kAudioDevicePropertyDeviceUID:       *outDataSize = sizeof(CFStringRef); return noErr;
                case kAudioDevicePropertyModelUID:        *outDataSize = sizeof(CFStringRef); return noErr;
                case kAudioDevicePropertyTransportType:   *outDataSize = sizeof(UInt32); return noErr;
                case kAudioDevicePropertyRelatedDevices:  *outDataSize = sizeof(AudioObjectID); return noErr;
                case kAudioDevicePropertyClockDomain:     *outDataSize = sizeof(UInt32); return noErr;
                case kAudioDevicePropertyDeviceIsAlive:   *outDataSize = sizeof(UInt32); return noErr;
                case kAudioDevicePropertyDeviceIsRunning:  *outDataSize = sizeof(UInt32); return noErr;
                case kAudioDevicePropertyDeviceCanBeDefaultDevice:       *outDataSize = sizeof(UInt32); return noErr;
                case kAudioDevicePropertyDeviceCanBeDefaultSystemDevice: *outDataSize = sizeof(UInt32); return noErr;
                case kAudioDevicePropertyLatency:         *outDataSize = sizeof(UInt32); return noErr;
                case kAudioDevicePropertyStreams:          *outDataSize = sizeof(AudioObjectID); return noErr;
                case kAudioObjectPropertyControlList:     *outDataSize = 0; return noErr;
                case kAudioDevicePropertySafetyOffset:    *outDataSize = sizeof(UInt32); return noErr;
                case kAudioDevicePropertyNominalSampleRate: *outDataSize = sizeof(Float64); return noErr;
                case kAudioDevicePropertyAvailableNominalSampleRates: *outDataSize = sizeof(AudioValueRange); return noErr;
                case kAudioDevicePropertyZeroTimeStampPeriod: *outDataSize = sizeof(UInt32); return noErr;
                case kAudioDevicePropertyPreferredChannelsForStereo: *outDataSize = sizeof(UInt32) * 2; return noErr;
                case kAudioDevicePropertyBufferFrameSize: *outDataSize = sizeof(UInt32); return noErr;
                case kAudioDevicePropertyBufferFrameSizeRange: *outDataSize = sizeof(AudioValueRange); return noErr;
                case kAudioDevicePropertyIcon:            *outDataSize = sizeof(CFURLRef); return noErr;
            }
            break;

        case kDevice_Stream_ObjectID:
            switch (address->mSelector) {
                case kAudioObjectPropertyBaseClass:       *outDataSize = sizeof(AudioClassID); return noErr;
                case kAudioObjectPropertyClass:           *outDataSize = sizeof(AudioClassID); return noErr;
                case kAudioObjectPropertyOwner:           *outDataSize = sizeof(AudioObjectID); return noErr;
                case kAudioStreamPropertyIsActive:        *outDataSize = sizeof(UInt32); return noErr;
                case kAudioStreamPropertyDirection:       *outDataSize = sizeof(UInt32); return noErr;
                case kAudioStreamPropertyTerminalType:    *outDataSize = sizeof(UInt32); return noErr;
                case kAudioStreamPropertyStartingChannel: *outDataSize = sizeof(UInt32); return noErr;
                case kAudioStreamPropertyLatency:         *outDataSize = sizeof(UInt32); return noErr;
                case kAudioStreamPropertyVirtualFormat:   *outDataSize = sizeof(AudioStreamBasicDescription); return noErr;
                case kAudioStreamPropertyPhysicalFormat:  *outDataSize = sizeof(AudioStreamBasicDescription); return noErr;
                case kAudioStreamPropertyAvailableVirtualFormats:  *outDataSize = sizeof(AudioStreamRangedDescription); return noErr;
                case kAudioStreamPropertyAvailablePhysicalFormats: *outDataSize = sizeof(AudioStreamRangedDescription); return noErr;
            }
            break;
    }
    return kAudioHardwareUnknownPropertyError;
}

static OSStatus AudioForgeHAL_GetPropertyData(AudioServerPlugInDriverRef driver, AudioObjectID objectID, pid_t clientPID,
                                               const AudioObjectPropertyAddress* address, UInt32 qualifierDataSize,
                                               const void* qualifierData, UInt32 inDataSize, UInt32* outDataSize, void* outData) {
    // ---- Plugin properties ----
    if (objectID == kPlugIn_ObjectID) {
        switch (address->mSelector) {
            case kAudioObjectPropertyBaseClass:
                *outDataSize = sizeof(AudioClassID);
                *static_cast<AudioClassID*>(outData) = kAudioObjectClassID;
                return noErr;
            case kAudioObjectPropertyClass:
                *outDataSize = sizeof(AudioClassID);
                *static_cast<AudioClassID*>(outData) = kAudioPlugInClassID;
                return noErr;
            case kAudioObjectPropertyOwner:
                *outDataSize = sizeof(AudioObjectID);
                *static_cast<AudioObjectID*>(outData) = kAudioObjectUnknown;
                return noErr;
            case kAudioObjectPropertyManufacturer:
                *outDataSize = sizeof(CFStringRef);
                *static_cast<CFStringRef*>(outData) = gDevice.manufacturer;
                CFRetain(gDevice.manufacturer);
                return noErr;
            case kAudioPlugInPropertyDeviceList:
                *outDataSize = sizeof(AudioObjectID);
                *static_cast<AudioObjectID*>(outData) = kDevice_ObjectID;
                return noErr;
            case kAudioPlugInPropertyTranslateUIDToDevice: {
                CFStringRef uid = *static_cast<const CFStringRef*>(qualifierData);
                *outDataSize = sizeof(AudioObjectID);
                if (CFStringCompare(uid, gDevice.deviceUID, 0) == kCFCompareEqualTo) {
                    *static_cast<AudioObjectID*>(outData) = kDevice_ObjectID;
                } else {
                    *static_cast<AudioObjectID*>(outData) = kAudioObjectUnknown;
                }
                return noErr;
            }
            case kAudioPlugInPropertyResourceBundle:
                *outDataSize = sizeof(CFStringRef);
                *static_cast<CFStringRef*>(outData) = CFSTR("");
                return noErr;
        }
    }

    // ---- Device properties ----
    if (objectID == kDevice_ObjectID) {
        switch (address->mSelector) {
            case kAudioObjectPropertyBaseClass:
                *outDataSize = sizeof(AudioClassID);
                *static_cast<AudioClassID*>(outData) = kAudioObjectClassID;
                return noErr;
            case kAudioObjectPropertyClass:
                *outDataSize = sizeof(AudioClassID);
                *static_cast<AudioClassID*>(outData) = kAudioDeviceClassID;
                return noErr;
            case kAudioObjectPropertyOwner:
                *outDataSize = sizeof(AudioObjectID);
                *static_cast<AudioObjectID*>(outData) = kPlugIn_ObjectID;
                return noErr;
            case kAudioObjectPropertyName:
                *outDataSize = sizeof(CFStringRef);
                *static_cast<CFStringRef*>(outData) = gDevice.deviceName;
                CFRetain(gDevice.deviceName);
                return noErr;
            case kAudioObjectPropertyManufacturer:
                *outDataSize = sizeof(CFStringRef);
                *static_cast<CFStringRef*>(outData) = gDevice.manufacturer;
                CFRetain(gDevice.manufacturer);
                return noErr;
            case kAudioDevicePropertyDeviceUID:
                *outDataSize = sizeof(CFStringRef);
                *static_cast<CFStringRef*>(outData) = gDevice.deviceUID;
                CFRetain(gDevice.deviceUID);
                return noErr;
            case kAudioDevicePropertyModelUID:
                *outDataSize = sizeof(CFStringRef);
                *static_cast<CFStringRef*>(outData) = gDevice.deviceModelUID;
                CFRetain(gDevice.deviceModelUID);
                return noErr;
            case kAudioDevicePropertyTransportType:
                *outDataSize = sizeof(UInt32);
                *static_cast<UInt32*>(outData) = kAudioDeviceTransportTypeVirtual;
                return noErr;
            case kAudioDevicePropertyRelatedDevices:
                *outDataSize = sizeof(AudioObjectID);
                *static_cast<AudioObjectID*>(outData) = kDevice_ObjectID;
                return noErr;
            case kAudioDevicePropertyClockDomain:
                *outDataSize = sizeof(UInt32);
                *static_cast<UInt32*>(outData) = 0;
                return noErr;
            case kAudioDevicePropertyDeviceIsAlive:
                *outDataSize = sizeof(UInt32);
                *static_cast<UInt32*>(outData) = 1;
                return noErr;
            case kAudioDevicePropertyDeviceIsRunning:
                *outDataSize = sizeof(UInt32);
                *static_cast<UInt32*>(outData) = gDevice.isRunning.load() ? 1 : 0;
                return noErr;
            case kAudioDevicePropertyDeviceCanBeDefaultDevice:
                *outDataSize = sizeof(UInt32);
                *static_cast<UInt32*>(outData) = 1;
                return noErr;
            case kAudioDevicePropertyDeviceCanBeDefaultSystemDevice:
                *outDataSize = sizeof(UInt32);
                *static_cast<UInt32*>(outData) = 1;
                return noErr;
            case kAudioDevicePropertyLatency:
                *outDataSize = sizeof(UInt32);
                *static_cast<UInt32*>(outData) = 0;
                return noErr;
            case kAudioDevicePropertyStreams:
                if (address->mScope == kAudioObjectPropertyScopeGlobal ||
                    address->mScope == kAudioObjectPropertyScopeOutput) {
                    *outDataSize = sizeof(AudioObjectID);
                    *static_cast<AudioObjectID*>(outData) = kDevice_Stream_ObjectID;
                } else {
                    *outDataSize = 0;
                }
                return noErr;
            case kAudioObjectPropertyControlList:
                *outDataSize = 0;
                return noErr;
            case kAudioDevicePropertySafetyOffset:
                *outDataSize = sizeof(UInt32);
                *static_cast<UInt32*>(outData) = 0;
                return noErr;
            case kAudioDevicePropertyNominalSampleRate:
                *outDataSize = sizeof(Float64);
                *static_cast<Float64*>(outData) = gDevice.sampleRate;
                return noErr;
            case kAudioDevicePropertyAvailableNominalSampleRates: {
                *outDataSize = sizeof(AudioValueRange);
                AudioValueRange range = { gDevice.sampleRate, gDevice.sampleRate };
                *static_cast<AudioValueRange*>(outData) = range;
                return noErr;
            }
            case kAudioDevicePropertyZeroTimeStampPeriod:
                *outDataSize = sizeof(UInt32);
                *static_cast<UInt32*>(outData) = gDevice.bufferFrameSize;
                return noErr;
            case kAudioDevicePropertyPreferredChannelsForStereo:
                *outDataSize = sizeof(UInt32) * 2;
                static_cast<UInt32*>(outData)[0] = 1;
                static_cast<UInt32*>(outData)[1] = 2;
                return noErr;
            case kAudioDevicePropertyBufferFrameSize:
                *outDataSize = sizeof(UInt32);
                *static_cast<UInt32*>(outData) = gDevice.bufferFrameSize;
                return noErr;
            case kAudioDevicePropertyBufferFrameSizeRange: {
                *outDataSize = sizeof(AudioValueRange);
                AudioValueRange range = { 64, 4096 };
                *static_cast<AudioValueRange*>(outData) = range;
                return noErr;
            }
        }
    }

    // ---- Stream properties ----
    if (objectID == kDevice_Stream_ObjectID) {
        AudioStreamBasicDescription asbd = gStream.format();
        switch (address->mSelector) {
            case kAudioObjectPropertyBaseClass:
                *outDataSize = sizeof(AudioClassID);
                *static_cast<AudioClassID*>(outData) = kAudioObjectClassID;
                return noErr;
            case kAudioObjectPropertyClass:
                *outDataSize = sizeof(AudioClassID);
                *static_cast<AudioClassID*>(outData) = kAudioStreamClassID;
                return noErr;
            case kAudioObjectPropertyOwner:
                *outDataSize = sizeof(AudioObjectID);
                *static_cast<AudioObjectID*>(outData) = kDevice_ObjectID;
                return noErr;
            case kAudioStreamPropertyIsActive:
                *outDataSize = sizeof(UInt32);
                *static_cast<UInt32*>(outData) = 1;
                return noErr;
            case kAudioStreamPropertyDirection:
                *outDataSize = sizeof(UInt32);
                *static_cast<UInt32*>(outData) = 1;  // output
                return noErr;
            case kAudioStreamPropertyTerminalType:
                *outDataSize = sizeof(UInt32);
                *static_cast<UInt32*>(outData) = kAudioStreamTerminalTypeLine;
                return noErr;
            case kAudioStreamPropertyStartingChannel:
                *outDataSize = sizeof(UInt32);
                *static_cast<UInt32*>(outData) = 1;
                return noErr;
            case kAudioStreamPropertyLatency:
                *outDataSize = sizeof(UInt32);
                *static_cast<UInt32*>(outData) = 0;
                return noErr;
            case kAudioStreamPropertyVirtualFormat:
            case kAudioStreamPropertyPhysicalFormat:
                *outDataSize = sizeof(AudioStreamBasicDescription);
                *static_cast<AudioStreamBasicDescription*>(outData) = asbd;
                return noErr;
            case kAudioStreamPropertyAvailableVirtualFormats:
            case kAudioStreamPropertyAvailablePhysicalFormats: {
                *outDataSize = sizeof(AudioStreamRangedDescription);
                AudioStreamRangedDescription ranged = {};
                ranged.mFormat = asbd;
                ranged.mSampleRateRange.mMinimum = asbd.mSampleRate;
                ranged.mSampleRateRange.mMaximum = asbd.mSampleRate;
                *static_cast<AudioStreamRangedDescription*>(outData) = ranged;
                return noErr;
            }
        }
    }

    return kAudioHardwareUnknownPropertyError;
}

static OSStatus AudioForgeHAL_SetPropertyData(AudioServerPlugInDriverRef driver, AudioObjectID objectID, pid_t clientPID,
                                               const AudioObjectPropertyAddress* address, UInt32 qualifierDataSize,
                                               const void* qualifierData, UInt32 inDataSize, const void* inData) {
    if (objectID == kDevice_ObjectID) {
        switch (address->mSelector) {
            case kAudioDevicePropertyBufferFrameSize:
                gDevice.bufferFrameSize = *static_cast<const UInt32*>(inData);
                return noErr;
            case kAudioDevicePropertyNominalSampleRate:
                gDevice.sampleRate = *static_cast<const Float64*>(inData);
                return noErr;
        }
    }
    return kAudioHardwareUnknownPropertyError;
}

#pragma mark - IO Operations

static OSStatus AudioForgeHAL_StartIO(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, UInt32 clientID) {
    UInt32 prev = gDevice.ioClientCount.fetch_add(1);
    if (prev == 0) {
        gDevice.isRunning.store(true);
        gDevice.tickCount.store(0);
        gDevice.anchorHostTime = mach_absolute_time();
        gDevice.anchorSampleTime = 0;
        gDevice.ringBuffer->reset();
    }
    return noErr;
}

static OSStatus AudioForgeHAL_StopIO(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, UInt32 clientID) {
    UInt32 prev = gDevice.ioClientCount.fetch_sub(1);
    if (prev == 1) {
        gDevice.isRunning.store(false);
    }
    return noErr;
}

static OSStatus AudioForgeHAL_GetZeroTimeStamp(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, UInt32 clientID,
                                                Float64* outSampleTime, UInt64* outHostTime, UInt64* outSeed) {
    UInt64 currentTick = gDevice.tickCount.load(std::memory_order_acquire);

    // Each tick represents one buffer period
    Float64 tickSampleTime = currentTick * gDevice.bufferFrameSize;
    UInt64 tickNanos = (UInt64)(tickSampleTime / gDevice.sampleRate * 1000000000.0);
    UInt64 tickHostTime = gDevice.anchorHostTime + nanosToHostTime(tickNanos);

    *outSampleTime = tickSampleTime;
    *outHostTime = tickHostTime;
    *outSeed = currentTick;

    return noErr;
}

static OSStatus AudioForgeHAL_WillDoIOOperation(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, UInt32 clientID,
                                                 UInt32 operationID, Boolean* outWillDo, Boolean* outIsInput) {
    *outWillDo = false;
    *outIsInput = false;

    switch (operationID) {
        case kAudioServerPlugInIOOperationReadInput:
            *outWillDo = true;
            *outIsInput = true;
            break;
        case kAudioServerPlugInIOOperationWriteMix:
            // We accept mixed output from clients writing to us
            *outWillDo = true;
            *outIsInput = false;
            break;
    }
    return noErr;
}

static OSStatus AudioForgeHAL_BeginIOOperation(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, UInt32 clientID,
                                                UInt32 operationID, UInt32 ioBufferFrameSize,
                                                const AudioServerPlugInIOCycleInfo* ioCycleInfo) {
    return noErr;
}

static OSStatus AudioForgeHAL_DoIOOperation(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, AudioObjectID streamID,
                                             UInt32 clientID, UInt32 operationID, UInt32 ioBufferFrameSize,
                                             const AudioServerPlugInIOCycleInfo* ioCycleInfo, void* ioMainBuffer, void* ioSecondaryBuffer) {
    switch (operationID) {
        case kAudioServerPlugInIOOperationReadInput: {
            // Read from ring buffer into the IO buffer
            float* outBuf = static_cast<float*>(ioMainBuffer);
            gDevice.ringBuffer->read(outBuf, ioBufferFrameSize);
            break;
        }
        case kAudioServerPlugInIOOperationWriteMix: {
            // Accept audio written by clients (apps outputting to this virtual device)
            // Write it into the ring buffer so it can be read back out
            const float* inBuf = static_cast<const float*>(ioMainBuffer);
            gDevice.ringBuffer->write(inBuf, ioBufferFrameSize);
            break;
        }
    }

    // Advance tick counter
    gDevice.tickCount.fetch_add(1, std::memory_order_release);

    return noErr;
}

static OSStatus AudioForgeHAL_EndIOOperation(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, UInt32 clientID,
                                              UInt32 operationID, UInt32 ioBufferFrameSize,
                                              const AudioServerPlugInIOCycleInfo* ioCycleInfo) {
    return noErr;
}
