/*
 Audio.m -- CoreAudio glue code
 Copyright (C) 2019-2020 Dieter Baron
 
 This file is part of Ready, a home computer emulator for iPad.
 The authors can be contacted at <ready@tpau.group>.
 
 Redistribution and use in source and binary forms, with or without
 modification, are permitted provided that the following conditions
 are met:
 
 1. Redistributions of source code must retain the above copyright
 notice, this list of conditions and the following disclaimer.
 
 2. The names of the authors may not be used to endorse or promote
 products derived from this software without specific prior
 written permission.
 
 THIS SOFTWARE IS PROVIDED BY THE AUTHORS ``AS IS'' AND ANY EXPRESS
 OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
 WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
 ARE DISCLAIMED.  IN NO EVENT SHALL THE AUTHORS BE LIABLE FOR ANY
 DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
 DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE
 GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
 INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER
 IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR
 OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN
 IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
 */

#include "Audio.h"

#include <stdatomic.h>

// Once a second it is checked that the system still fetches sound. After this many
// checks in a row without a sign of life, the output is started again.
#define MAX_SILENT_CHECKS 2

static bool debuglog = true;

static void printOSStatus(const char *name, OSStatus status) {
    if(debuglog) {
        NSError *error = [NSError errorWithDomain:NSOSStatusErrorDomain code:status userInfo:nil];
        NSLog(@"%s:%@", name, error);
    }
}

// Audio is set up on the main thread, but can be released on any thread.
static void onMainThread(void (NS_NOESCAPE ^block)(void)) {
    if ([NSThread isMainThread]) {
        block();
    }
    else {
        dispatch_sync(dispatch_get_main_queue(), block);
    }
}

@interface Audio () {
    audio_render_callback_t _renderCallback;
    void *_userData;
    atomic_uint _renderCount;
    unsigned int _checkedCount;
    int _silentChecks;
    dispatch_source_t _watchdog;
}
@end

@implementation Audio

static OSStatus render(void *userData, AudioUnitRenderActionFlags *actionFlags, const AudioTimeStamp *audioTimeStamp, UInt32 busNumber, UInt32 numFrames, AudioBufferList *buffers) {
    __unsafe_unretained Audio *this = (__bridge Audio *)userData;
    
    atomic_fetch_add_explicit(&this->_renderCount, 1, memory_order_relaxed);
    return this->_renderCallback(this->_userData, actionFlags, audioTimeStamp, busNumber, numFrames, buffers);
}

- (instancetype)initSampleRate: (Float64)sampleRate channels: (UInt32)channels samplesPerBuffer: (UInt32)samplesPerBuffer callback: (audio_render_callback_t)renderCallback userData: (void *)userData {
    // init audio session
    __block BOOL ok = YES;
    
    _renderCallback = renderCallback;
    _userData = userData;
    
    onMainThread(^{
        BOOL success;
        NSError *error;
        _audioUnit = (AudioUnit*)calloc(1, sizeof(AudioUnit));
        success = [[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:&error];
        if(!success) {
            if(debuglog) {
                NSLog(@"AVAudioSessionCategoryPlayback %@", error);
            }
            ok = NO;
            return;
        }
        success = [[AVAudioSession sharedInstance] setPreferredIOBufferDuration:samplesPerBuffer / sampleRate error:&error];
        if(!success) {
            if(debuglog) {
                NSLog(@"setPreferredIOBufferDuration %@", error);
            }
            ok = NO;
            return;
        }
        // init audio streams
        OSStatus status = noErr;
        AudioComponentDescription componentDescription;
        componentDescription.componentType = kAudioUnitType_Output;
        componentDescription.componentSubType = kAudioUnitSubType_RemoteIO;
        componentDescription.componentManufacturer = kAudioUnitManufacturer_Apple;
        componentDescription.componentFlags = 0;
        componentDescription.componentFlagsMask = 0;
        AudioComponent component = AudioComponentFindNext(NULL, &componentDescription);
        status = AudioComponentInstanceNew(component, _audioUnit);
        if(status != noErr) {
            printOSStatus("AudioComponentInstanceNew", status);
            ok = NO;
            return;
        }
        // the stream will be set up as a 16bit signed integer interleaved stereo PCM.
        AudioStreamBasicDescription streamDescription;
        streamDescription.mSampleRate = sampleRate;
        streamDescription.mFormatID = kAudioFormatLinearPCM;
        streamDescription.mFormatFlags = kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked | kAudioFormatFlagsNativeEndian;
        streamDescription.mChannelsPerFrame = channels;
        streamDescription.mBytesPerPacket = sizeof(SInt16) * channels;
        streamDescription.mFramesPerPacket = 1;
        streamDescription.mBytesPerFrame = sizeof(SInt16) * channels;
        streamDescription.mBitsPerChannel = sizeof(SInt16) * 8;
        streamDescription.mReserved = 0;
        
        // input stream
        // (it's a bit confusing, but apparently it's called input because the samples we write in the callback are considered an input)
        status = AudioUnitSetProperty(*_audioUnit, kAudioUnitProperty_StreamFormat,
                                      kAudioUnitScope_Input, 0, &streamDescription, sizeof(streamDescription));
        if(status != noErr) {
            printOSStatus("AudioUnitSetProperty kAudioUnitProperty_StreamFormat kAudioUnitScope_Input", status);
            ok = NO;
            return;
        }
        AURenderCallbackStruct callbackStruct;
        callbackStruct.inputProc = render; // calls renderCallback
        callbackStruct.inputProcRefCon = (__bridge void *)self;
        status = AudioUnitSetProperty(*_audioUnit, kAudioUnitProperty_SetRenderCallback,
                                      kAudioUnitScope_Input, 0, &callbackStruct,
                                      sizeof(AURenderCallbackStruct));
        if(status != noErr) {
            printOSStatus("AudioUnitSetProperty kAudioUnitProperty_SetRenderCallback", status);
            ok = NO;
            return;
        }
    });
       
    if (!ok) {
        return nil;
    }
    
    _playing = NO;
    
    printf("audioOpen\n");
    
    return self;
}

- (BOOL)start {
    __block BOOL ok = YES;
    
    onMainThread(^{
        if (_playing) {
            return;
        }
        printf("audioStart\n");
        
        ok = [self startUnit];
        // even if it failed: the watchdog tries again
        _playing = YES;
        [self startWatchdog];
    });
    
    return ok;
}

- (BOOL)startUnit {
    NSError *error;
    OSStatus status;
    
    // The session has to be active before the unit is started.
    if (![[AVAudioSession sharedInstance] setActive:YES error:&error]) {
        if(debuglog) {
            NSLog(@"setActive %@", error);
        }
    }
    status = AudioUnitInitialize(*_audioUnit);
    if(status != noErr) {
        printOSStatus("AudioUnitInitialize", status);
        return NO;
    }
    status = AudioOutputUnitStart(*_audioUnit);
    if(status != noErr) {
        printOSStatus("AudioOutputUnitStart", status);
        return NO;
    }
    return YES;
}

- (void)stopUnit {
    OSStatus status = AudioOutputUnitStop(*_audioUnit);
    if(status != noErr) {
        printOSStatus("AudioOutputUnitStop", status);
    }
    status = AudioUnitUninitialize(*_audioUnit);
    if(status != noErr) {
        printOSStatus("AudioUnitUninitialize", status);
    }
}

// The emulators wait until there is room for more sound. If the output doesn't run
// (it failed to start, or a call or an alarm stopped it), they would wait forever.
- (void)startWatchdog {
    __weak Audio *weakSelf = self;
    
    _checkedCount = atomic_load(&_renderCount);
    _silentChecks = 0;
    _watchdog = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    dispatch_source_set_timer(_watchdog, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), NSEC_PER_SEC, NSEC_PER_SEC / 10);
    dispatch_source_set_event_handler(_watchdog, ^{
        [weakSelf check];
    });
    dispatch_resume(_watchdog);
}

- (void)check {
    if (!_playing) {
        return;
    }
    
    unsigned int count = atomic_load(&_renderCount);
    
    if (count != _checkedCount) {
        _checkedCount = count;
        _silentChecks = 0;
        return;
    }
    
    _silentChecks += 1;
    if (_silentChecks >= MAX_SILENT_CHECKS) {
        printf("audio output stalled, restarting\n");
        _silentChecks = 0;
        [self stopUnit];
        [self startUnit];
    }
}

// The session stays active: ending it would also stop the key click, and it fails
// while something else in the app still plays.
- (BOOL)stop {
    onMainThread(^{
        if (!_playing) {
            return;
        }
        printf("audioStop\n");
        
        _playing = NO;
        if (_watchdog != nil) {
            dispatch_source_cancel(_watchdog);
            _watchdog = nil;
        }
        [self stopUnit];
    });
    
    return YES;
}

- (void)dealloc {
    [self stop];
    printf("audioClose\n");
    if (_audioUnit != NULL) {
        if (*_audioUnit != NULL) {
            AudioComponentInstanceDispose(*_audioUnit);
        }
        free(_audioUnit);
    }
}

@end
