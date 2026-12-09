// MCATouchBridge.h - the only file that touches game memory/addresses. Everything else in this
// project only calls these few C functions.
#pragma once
#ifdef __cplusplus
extern "C" {
#endif

// Verifies the running main image is the exact build this project was analysed on (UUID + __TEXT
// size from MCAConfig.h) and resolves the native touch-dispatch function through it. Safe to call
// more than once; only the first call does the work. Returns true if the extra clicks can be sent.
int MCATouchAvailable(void);

// Begins a synthetic touch: finds the live minecraftpeViewController and reserves a free slot in
// its 12-slot touch table for a small key object owned by this call. Returns an opaque handle to
// pass to the other two functions, or NULL on failure (wrong build, no view controller found yet,
// or its touch table is full of real touches). Call this once per burst of clicks, not once per
// click, and release it with MCATouchEndHold once the burst is done.
void* MCATouchBeginHold(void);

// Sends one DOWN (press=1) or UP (press=0) edge at the given pixel coordinates (already scaled to
// the device's native pixels, not UIKit points), using the handle's reserved slot. No-op if handle
// is NULL.
void MCATouchSendEdgeAt(void* handle, int press, int pixelX, int pixelY);

// Releases the slot reserved by MCATouchBeginHold and frees the handle. No-op if handle is NULL.
void MCATouchEndHold(void* handle);

#ifdef __cplusplus
}
#endif
