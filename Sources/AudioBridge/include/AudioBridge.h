#pragma once
#include <CoreAudio/CoreAudio.h>
#include <stdbool.h>

typedef struct HMRoute HMRoute;
// Ask macOS for system-audio permission by briefly starting an input-only,
// private, non-muting tap scoped to this application's own process.
// The result describes device start, NOT the user's authorization decision.
int32_t HMRequestSystemAudioPermission(void);
// On failure all resources are released and the original audio stays audible.
HMRoute *HMRouteCreate(const AudioObjectID *processes, unsigned count,
                       AudioObjectID output, float gain, int32_t *error);
void HMRouteSetGain(HMRoute *route, float gain);
void HMRouteDestroy(HMRoute *route);
uint64_t HMRouteCallbacks(HMRoute *route);
uint64_t HMRouteFailures(HMRoute *route);
// Allocation-free PCM routine shared by the device callback and tests.
bool HMRender(const AudioBufferList *input, AudioBufferList *output,
              float target, float *current, float step);
