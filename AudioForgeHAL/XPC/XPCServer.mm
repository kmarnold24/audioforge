// XPCServer.mm — Receives audio from the main AudioForge app via XPC
// Runs inside the HAL plugin (loaded by coreaudiod)
// Bridges Objective-C XPC listener with C++ ring buffer

#import <Foundation/Foundation.h>
#include "../Plugin/Device.h"
#include "../Plugin/RingBuffer.h"

// Forward declare the global device from PlugIn.cpp
extern AudioForgeDevice gDevice;

// XPC protocol matching AudioForgeXPCProtocol from the Swift side
@protocol AudioForgeXPCProtocol <NSObject>
- (void)sendAudioBuffer:(NSData *)bufferData
             frameCount:(uint32_t)frameCount
           channelCount:(uint32_t)channelCount
                  reply:(void (^)(BOOL))reply;

- (void)createVirtualDevice:(NSString *)uid
                       name:(NSString *)name
                      reply:(void (^)(BOOL))reply;

- (void)destroyVirtualDevice:(NSString *)uid
                       reply:(void (^)(BOOL))reply;

- (void)pingWithReply:(void (^)(BOOL))reply;
@end

// XPC server implementation
@interface AudioForgeXPCServer : NSObject <AudioForgeXPCProtocol, NSXPCListenerDelegate>
@property (nonatomic, strong) NSXPCListener *listener;
@end

@implementation AudioForgeXPCServer

- (instancetype)init {
    self = [super init];
    if (self) {
        // Create a Mach service listener matching the XPC service name
        _listener = [[NSXPCListener alloc] initWithMachServiceName:@"com.mccanalytics.audioforge.hal-xpc"];
        _listener.delegate = self;
    }
    return self;
}

- (void)start {
    [_listener resume];
    NSLog(@"[AudioForgeHAL] XPC server started on com.mccanalytics.audioforge.hal-xpc");
}

#pragma mark - NSXPCListenerDelegate

- (BOOL)listener:(NSXPCListener *)listener shouldAcceptNewConnection:(NSXPCConnection *)newConnection {
    // Set up the interface for the connection
    NSXPCInterface *interface = [NSXPCInterface interfaceWithProtocol:@protocol(AudioForgeXPCProtocol)];
    newConnection.exportedInterface = interface;
    newConnection.exportedObject = self;

    newConnection.invalidationHandler = ^{
        NSLog(@"[AudioForgeHAL] XPC connection invalidated");
    };

    [newConnection resume];
    return YES;
}

#pragma mark - AudioForgeXPCProtocol

- (void)sendAudioBuffer:(NSData *)bufferData
             frameCount:(uint32_t)frameCount
           channelCount:(uint32_t)channelCount
                  reply:(void (^)(BOOL))reply {
    if (!gDevice.ringBuffer || bufferData.length == 0) {
        reply(NO);
        return;
    }

    const float *samples = static_cast<const float *>(bufferData.bytes);
    uint32_t expectedBytes = frameCount * channelCount * sizeof(float);

    if (bufferData.length < expectedBytes) {
        reply(NO);
        return;
    }

    gDevice.ringBuffer->write(samples, frameCount);
    reply(YES);
}

- (void)createVirtualDevice:(NSString *)uid
                       name:(NSString *)name
                      reply:(void (^)(BOOL))reply {
    // Device already exists as a static object in the plugin.
    // In a more advanced version, this could dynamically create additional devices.
    NSLog(@"[AudioForgeHAL] createVirtualDevice: %@ (%@)", name, uid);
    reply(YES);
}

- (void)destroyVirtualDevice:(NSString *)uid
                       reply:(void (^)(BOOL))reply {
    NSLog(@"[AudioForgeHAL] destroyVirtualDevice: %@", uid);
    reply(YES);
}

- (void)pingWithReply:(void (^)(BOOL))reply {
    reply(YES);
}

@end

#pragma mark - C++ entry point (called from PlugIn.cpp Initialize)

static AudioForgeXPCServer *sXPCServer = nil;

extern "C" void AudioForgeHAL_StartXPCServer() {
    if (sXPCServer) return;
    sXPCServer = [[AudioForgeXPCServer alloc] init];
    [sXPCServer start];
}
