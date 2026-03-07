// PlugIn.h — AudioForge HAL Audio Server Plugin
// Implements AudioServerPlugInDriverInterface for virtual audio devices

#ifndef AudioForgeHAL_PlugIn_h
#define AudioForgeHAL_PlugIn_h

#include <CoreAudio/AudioServerPlugIn.h>
#include <CoreFoundation/CoreFoundation.h>

// Plugin object IDs — must be unique within this driver
enum {
    kPlugIn_ObjectID         = kAudioObjectPlugInObject,  // 1
    kDevice_ObjectID         = 2,
    kDevice_Stream_ObjectID  = 3,
};

#pragma mark - Plugin Driver Interface

// The single entry point that CoreAudio calls to get our vtable
extern "C" void* AudioForgeHAL_Create(CFAllocatorRef allocator, CFUUIDRef requestedTypeUUID);

#pragma mark - Driver Interface Methods

// IUnknown
static HRESULT AudioForgeHAL_QueryInterface(void* driver, REFIID iid, LPVOID* ppv);
static ULONG   AudioForgeHAL_AddRef(void* driver);
static ULONG   AudioForgeHAL_Release(void* driver);

// Initialization
static OSStatus AudioForgeHAL_Initialize(AudioServerPlugInDriverRef driver, AudioServerPlugInHostRef host);
static OSStatus AudioForgeHAL_CreateDevice(AudioServerPlugInDriverRef driver, CFDictionaryRef desc,
                                           const AudioServerPlugInClientInfo* clientInfo, AudioObjectID* outDeviceID);
static OSStatus AudioForgeHAL_DestroyDevice(AudioServerPlugInDriverRef driver, AudioObjectID deviceID);

// Property Operations
static OSStatus AudioForgeHAL_AddDeviceClient(AudioServerPlugInDriverRef driver, AudioObjectID deviceID,
                                               const AudioServerPlugInClientInfo* clientInfo);
static OSStatus AudioForgeHAL_RemoveDeviceClient(AudioServerPlugInDriverRef driver, AudioObjectID deviceID,
                                                  const AudioServerPlugInClientInfo* clientInfo);
static OSStatus AudioForgeHAL_PerformDeviceConfigurationChange(AudioServerPlugInDriverRef driver, AudioObjectID deviceID,
                                                                UInt64 changeAction, void* changeInfo);
static OSStatus AudioForgeHAL_AbortDeviceConfigurationChange(AudioServerPlugInDriverRef driver, AudioObjectID deviceID,
                                                              UInt64 changeAction, void* changeInfo);

static Boolean  AudioForgeHAL_HasProperty(AudioServerPlugInDriverRef driver, AudioObjectID objectID, pid_t clientPID,
                                           const AudioObjectPropertyAddress* address);
static OSStatus AudioForgeHAL_IsPropertySettable(AudioServerPlugInDriverRef driver, AudioObjectID objectID, pid_t clientPID,
                                                  const AudioObjectPropertyAddress* address, Boolean* outIsSettable);
static OSStatus AudioForgeHAL_GetPropertyDataSize(AudioServerPlugInDriverRef driver, AudioObjectID objectID, pid_t clientPID,
                                                   const AudioObjectPropertyAddress* address, UInt32 qualifierDataSize,
                                                   const void* qualifierData, UInt32* outDataSize);
static OSStatus AudioForgeHAL_GetPropertyData(AudioServerPlugInDriverRef driver, AudioObjectID objectID, pid_t clientPID,
                                               const AudioObjectPropertyAddress* address, UInt32 qualifierDataSize,
                                               const void* qualifierData, UInt32 inDataSize, UInt32* outDataSize, void* outData);
static OSStatus AudioForgeHAL_SetPropertyData(AudioServerPlugInDriverRef driver, AudioObjectID objectID, pid_t clientPID,
                                               const AudioObjectPropertyAddress* address, UInt32 qualifierDataSize,
                                               const void* qualifierData, UInt32 inDataSize, const void* inData);

// IO Operations
static OSStatus AudioForgeHAL_StartIO(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, UInt32 clientID);
static OSStatus AudioForgeHAL_StopIO(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, UInt32 clientID);
static OSStatus AudioForgeHAL_GetZeroTimeStamp(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, UInt32 clientID,
                                                Float64* outSampleTime, UInt64* outHostTime, UInt64* outSeed);
static OSStatus AudioForgeHAL_WillDoIOOperation(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, UInt32 clientID,
                                                 UInt32 operationID, Boolean* outWillDo, Boolean* outIsInput);
static OSStatus AudioForgeHAL_BeginIOOperation(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, UInt32 clientID,
                                                UInt32 operationID, UInt32 ioBufferFrameSize,
                                                const AudioServerPlugInIOCycleInfo* ioCycleInfo);
static OSStatus AudioForgeHAL_DoIOOperation(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, AudioObjectID streamID,
                                             UInt32 clientID, UInt32 operationID, UInt32 ioBufferFrameSize,
                                             const AudioServerPlugInIOCycleInfo* ioCycleInfo, void* ioMainBuffer, void* ioSecondaryBuffer);
static OSStatus AudioForgeHAL_EndIOOperation(AudioServerPlugInDriverRef driver, AudioObjectID deviceID, UInt32 clientID,
                                              UInt32 operationID, UInt32 ioBufferFrameSize,
                                              const AudioServerPlugInIOCycleInfo* ioCycleInfo);

#endif // AudioForgeHAL_PlugIn_h
