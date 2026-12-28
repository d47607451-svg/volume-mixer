#import "AudioBridge.h"
#import <Foundation/Foundation.h>
#import <CoreAudio/CATapDescription.h>
#include <stdatomic.h>
#include <math.h>
#include <unistd.h>

struct HMRoute {
    AudioObjectID tap, aggregate;
    AudioDeviceIOProcID proc;
    _Atomic(float) target;
    _Atomic(uint64_t) callbacks;
    _Atomic(uint64_t) failures;
    float current, step;
};

static float clampGain(float gain) { return isfinite(gain) ? fminf(1, fmaxf(0, gain)) : 1; }
static unsigned channels(const AudioBufferList *list) {
    unsigned n = 0;
    for (unsigned b = 0; b < list->mNumberBuffers; b++) n += list->mBuffers[b].mNumberChannels;
    return n;
}
static unsigned frames(const AudioBufferList *list) {
    unsigned n = UINT32_MAX;
    for (unsigned b = 0; b < list->mNumberBuffers; b++) {
        const AudioBuffer *buf = &list->mBuffers[b];
        if (!buf->mData || !buf->mNumberChannels) return 0;
        unsigned f = buf->mDataByteSize / (sizeof(float) * buf->mNumberChannels);
        if (f < n) n = f;
    }
    return n == UINT32_MAX ? 0 : n;
}
bool HMRender(const AudioBufferList *input, AudioBufferList *output, float target, float *current, float step) {
    for (unsigned b = 0; b < output->mNumberBuffers; b++)
        if (output->mBuffers[b].mData) memset(output->mBuffers[b].mData, 0, output->mBuffers[b].mDataByteSize);
    if (channels(input) != channels(output)) return false;
    unsigned count = frames(input), outCount = frames(output);
    if (!count || count > outCount) return false;
    target = clampGain(target);
    step = fmaxf(step, 0.000001f);
    for (unsigned f = 0; f < count; f++) {
        float delta = target - *current;
        *current += fmaxf(-step, fminf(step, delta));
        unsigned ib = 0, ic = 0;
        for (unsigned ob = 0; ob < output->mNumberBuffers; ob++) {
            AudioBuffer *out = &output->mBuffers[ob];
            for (unsigned oc = 0; oc < out->mNumberChannels; oc++) {
                const AudioBuffer *in = &input->mBuffers[ib];
                ((float *)out->mData)[f * out->mNumberChannels + oc] =
                    ((const float *)in->mData)[f * in->mNumberChannels + ic] * *current;
                if (++ic == in->mNumberChannels) { ic = 0; ib++; }
            }
        }
    }
    return true;
}
static OSStatus render(AudioObjectID device, const AudioTimeStamp *now, const AudioBufferList *input,
                       const AudioTimeStamp *inTime, AudioBufferList *output,
                       const AudioTimeStamp *outTime, void *context) {
    HMRoute *r = context;
    if (!HMRender(input, output, atomic_load_explicit(&r->target, memory_order_relaxed), &r->current, r->step))
        atomic_fetch_add_explicit(&r->failures, 1, memory_order_relaxed);
    atomic_fetch_add_explicit(&r->callbacks, 1, memory_order_relaxed);
    return noErr;
}
static OSStatus get(AudioObjectID object, AudioObjectPropertySelector selector,
                    AudioObjectPropertyScope scope, void *data, UInt32 *size) {
    AudioObjectPropertyAddress a = {selector, scope, kAudioObjectPropertyElementMain};
    return AudioObjectGetPropertyData(object, &a, 0, NULL, size, data);
}
// Discard all buffers; this probe never records, plays or saves audio.
static OSStatus permissionProbeCallback(AudioObjectID device, const AudioTimeStamp *now,
    const AudioBufferList *input, const AudioTimeStamp *inTime, AudioBufferList *output,
    const AudioTimeStamp *outTime, void *context) {
    return noErr;
}

int32_t HMRequestSystemAudioPermission(void) {
    @autoreleasepool {
        AudioObjectID tap = kAudioObjectUnknown, aggregate = kAudioObjectUnknown;
        AudioDeviceIOProcID proc = NULL;
        BOOL started = NO;
        // Scope the probe to this process, never other applications or the microphone.
        pid_t pid = getpid();
        AudioObjectID selfProcess = kAudioObjectUnknown;
        UInt32 size = sizeof(selfProcess);
        AudioObjectPropertyAddress addr = {kAudioHardwarePropertyTranslatePIDToProcessObject,
            kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain};
        OSStatus status = AudioObjectGetPropertyData(kAudioObjectSystemObject, &addr,
            sizeof(pid), &pid, &size, &selfProcess);
        NSArray<NSNumber *> *ids = status == noErr && selfProcess != kAudioObjectUnknown
            ? @[@(selfProcess)] : @[];
        CATapDescription *desc = [[CATapDescription alloc] initStereoMixdownOfProcesses:ids];
        desc.exclusive = NO;
        desc.privateTap = YES;
        desc.muteBehavior = CATapUnmuted;
        desc.name = @"Volume Mixer - audio permission";
        if (@available(macOS 26.0, *)) {
            if (ids.count == 0) desc.bundleIDs = @[@"io.github.d47607451-svg.hlasitost"];
        }
        NSDictionary *description = @{
            @kAudioAggregateDeviceNameKey: @"Volume Mixer - permission check",
            @kAudioAggregateDeviceUIDKey: [[NSUUID UUID] UUIDString],
            @kAudioAggregateDeviceIsPrivateKey: @YES,
            @kAudioAggregateDeviceTapListKey: @[@{@kAudioSubTapUIDKey: desc.UUID.UUIDString,
                                                @kAudioSubTapDriftCompensationKey: @YES}],
            @kAudioAggregateDeviceTapAutoStartKey: @YES,
            @kAudioAggregateDeviceIsStackedKey: @NO
        };
        status = AudioHardwareCreateProcessTap(desc, &tap);
        if (status) goto done;
        status = AudioHardwareCreateAggregateDevice((__bridge CFDictionaryRef)description, &aggregate);
        if (status) goto done;
        status = AudioDeviceCreateIOProcID(aggregate, permissionProbeCallback, NULL, &proc);
        if (status) goto done;
        status = AudioDeviceStart(aggregate, proc);
        if (!status) {
            started = YES;
            // Keep the tap started briefly so the OS can dispatch its consent UI.
            [NSThread sleepForTimeInterval:1.0];
        }
    done:
        if (started) AudioDeviceStop(aggregate, proc);
        if (proc) AudioDeviceDestroyIOProcID(aggregate, proc);
        if (aggregate != kAudioObjectUnknown) AudioHardwareDestroyAggregateDevice(aggregate);
        if (tap != kAudioObjectUnknown) AudioHardwareDestroyProcessTap(tap);
        return status;
    }
}

static bool supportedStreams(AudioObjectID device, AudioObjectPropertyScope scope, unsigned expected) {
    AudioObjectPropertyAddress a = {kAudioDevicePropertyStreams, scope, 0};
    UInt32 size = 0;
    if (AudioObjectGetPropertyDataSize(device, &a, 0, NULL, &size)) return false;
    AudioObjectID *streams = calloc(1, size ?: 1);
    bool ok = AudioObjectGetPropertyData(device, &a, 0, NULL, &size, streams) == noErr;
    unsigned total = 0;
    for (unsigned i = 0; ok && i < size / sizeof(AudioObjectID); i++) {
        AudioStreamBasicDescription fmt = {0}; UInt32 fs = sizeof(fmt);
        ok = get(streams[i], kAudioStreamPropertyVirtualFormat, kAudioObjectPropertyScopeGlobal, &fmt, &fs) == noErr;
        ok = ok && fmt.mFormatID == kAudioFormatLinearPCM && (fmt.mFormatFlags & kAudioFormatFlagIsFloat)
             && !(fmt.mFormatFlags & kAudioFormatFlagIsBigEndian) && fmt.mBitsPerChannel == 32;
        total += fmt.mChannelsPerFrame;
    }
    free(streams);
    return ok && total == expected;
}
HMRoute *HMRouteCreate(const AudioObjectID *processes, unsigned count, AudioObjectID output, float gain, int32_t *error) {
    HMRoute *r = calloc(1, sizeof(HMRoute));
    atomic_init(&r->target, clampGain(gain)); atomic_init(&r->callbacks, 0); atomic_init(&r->failures, 0);
    r->current = clampGain(gain);
    OSStatus status = noErr;
    @autoreleasepool {
        // Never open a physical input: this version supports output-only devices (built-in speakers).
        AudioObjectPropertyAddress ia = {kAudioDevicePropertyStreams, kAudioDevicePropertyScopeInput, 0};
        UInt32 inputSize = 0;
        status = AudioObjectGetPropertyDataSize(output, &ia, 0, NULL, &inputSize);
        if (status || inputSize != 0) { status = -70001; goto fail; }
        CFStringRef uid = NULL; UInt32 size = sizeof(uid);
        status = get(output, kAudioDevicePropertyDeviceUID, kAudioObjectPropertyScopeGlobal, &uid, &size);
        if (status) goto fail;
        NSString *deviceUID = CFBridgingRelease(uid);
        NSMutableArray *ids = [NSMutableArray array];
        for (unsigned i = 0; i < count; i++) [ids addObject:@(processes[i])];
        CATapDescription *desc = [[CATapDescription alloc] initWithProcesses:ids andDeviceUID:deviceUID withStream:0];
        desc.name = @"Volume Mixer - playback";
        desc.privateTap = YES;
        desc.muteBehavior = CATapMutedWhenTapped;
        status = AudioHardwareCreateProcessTap(desc, &r->tap);
        if (status) goto fail;
        AudioStreamBasicDescription format = {0}; size = sizeof(format);
        status = get(r->tap, kAudioTapPropertyFormat, kAudioObjectPropertyScopeGlobal, &format, &size);
        if (status) goto fail;
        if (!format.mChannelsPerFrame || format.mSampleRate <= 0) { status = -70002; goto fail; }
        r->step = 1.0f / (format.mSampleRate * 0.005f);
        NSDictionary *description = @{
            @kAudioAggregateDeviceNameKey: @"Volume Mixer (private output)",
            @kAudioAggregateDeviceUIDKey: [[NSUUID UUID] UUIDString],
            @kAudioAggregateDeviceIsPrivateKey: @YES,
            @kAudioAggregateDeviceMainSubDeviceKey: deviceUID,
            @kAudioAggregateDeviceSubDeviceListKey: @[@{@kAudioSubDeviceUIDKey: deviceUID}],
            @kAudioAggregateDeviceTapListKey: @[@{@kAudioSubTapUIDKey: desc.UUID.UUIDString,
                                                @kAudioSubTapDriftCompensationKey: @YES}],
            @kAudioAggregateDeviceTapAutoStartKey: @YES
        };
        status = AudioHardwareCreateAggregateDevice((__bridge CFDictionaryRef)description, &r->aggregate);
        if (status) goto fail;
        if (!supportedStreams(r->aggregate, kAudioDevicePropertyScopeInput, format.mChannelsPerFrame) ||
            !supportedStreams(r->aggregate, kAudioDevicePropertyScopeOutput, format.mChannelsPerFrame)) {
            status = -70002; goto fail;
        }
        status = AudioDeviceCreateIOProcID(r->aggregate, render, r, &r->proc);
        if (status) goto fail;
        status = AudioDeviceStart(r->aggregate, r->proc);
        if (status) goto fail;
        *error = 0;
        return r;
    }
fail:
    *error = status; HMRouteDestroy(r); return NULL;
}
void HMRouteSetGain(HMRoute *r, float gain) { atomic_store_explicit(&r->target, clampGain(gain), memory_order_relaxed); }
uint64_t HMRouteCallbacks(HMRoute *r) { return atomic_load_explicit(&r->callbacks, memory_order_relaxed); }
uint64_t HMRouteFailures(HMRoute *r) { return atomic_load_explicit(&r->failures, memory_order_relaxed); }
void HMRouteDestroy(HMRoute *r) {
    if (!r) return;
    if (r->proc) { AudioDeviceStop(r->aggregate, r->proc); AudioDeviceDestroyIOProcID(r->aggregate, r->proc); }
    if (r->aggregate) AudioHardwareDestroyAggregateDevice(r->aggregate);
    if (r->tap) AudioHardwareDestroyProcessTap(r->tap);
    free(r);
}
