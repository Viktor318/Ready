/*
 ZX81Thread.m -- EmulatorThread for ZX81 Emulator
 Copyright (C) 2026 Viktor (GitHub: Viktor318)
 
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

#import "ZX81Thread.h"

#include <pthread.h>
#include <unistd.h>

#include "zx81_ios.h"

/* Only the functions of zx81_ios.h are used here, so that the core behind them can be replaced. */

/* There is only one engine: a new machine waits until the one before it is gone. */
static pthread_mutex_t engine_lock = PTHREAD_MUTEX_INITIALIZER;

static OSStatus audio_render_callback(void *userData, AudioUnitRenderActionFlags *actionFlags, const AudioTimeStamp *audioTimeStamp, UInt32 busNumber, UInt32 numFrames, AudioBufferList *buffers) {
    zx81_ios_read_sound((int16_t *)buffers->mBuffers->mData, numFrames);
    return noErr;
}

@implementation ZX81Thread

- (void)runEmulator {
    pthread_mutex_lock(&engine_lock);
    if (zx81_ios_start() == 0) {
        [self runMachine];
        zx81_ios_stop();
    }
    pthread_mutex_unlock(&engine_lock);
}

- (void)runMachine {
    static uint32_t pixels[ZX81_IOS_WIDTH * ZX81_IOS_HEIGHT];
    const RendererSize size = {ZX81_IOS_WIDTH, ZX81_IOS_HEIGHT};
    const RendererRect screenPosition = {{32, 24}, {256, 192}};
    
    RendererImage image;
    image.data = (uint8_t *)pixels;
    image.rowSize = size.width * sizeof(pixels[0]);
    image.size = size;
    
    [self.renderer resize:size];
    self.renderer.screenPosition = screenPosition;

    if (self.programPath != nil) {
        zx81_ios_open([self.programPath fileSystemRepresentation]);
    }

    self.audio = [[Audio alloc] initSampleRate:ZX81_IOS_SOUND_RATE channels:2 samplesPerBuffer:ZX81_IOS_SOUND_RATE / 50 callback:audio_render_callback userData:NULL];
    [self.audio start];

    unsigned int serial = 0;
    unsigned int frames = zx81_ios_frames();

    while ([self.delegate handleEvents]) {
        /* The engine keeps the time, on its own thread. */
        for (int i = 0; i < 50 && zx81_ios_frames() == frames; i++) {
            usleep(2000);
        }
        frames = zx81_ios_frames();
        
        if (zx81_ios_copy_frame(pixels, &serial)) {
            [self.renderer renderRGB:&image];
        }
        [self displayImage];
        
        zx81_ios_event event;
        while ((event = zx81_ios_poll_event()) != ZX81_IOS_EVENT_NONE) {
            NSLog(@"ZX81: event %d", event);
        }
    }
    
    self.audio = nil;
    [self.renderer close];
}

@end
