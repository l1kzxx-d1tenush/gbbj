// MCAConfig.h - every game-build-dependent value used by MultiClick, with provenance.
//
// Target build : Minecraft PE 1.1.5, same minecraftpe binary used throughout this project
//                (Mach-O arm64, UUID below). Both the Zhenya-client IPA and the plain 1.1.5 IPA
//                you sent carry this exact binary.
// Address kind : *RVA = link-time VA minus 0x100000000 (same convention as MMXConfig.h).
// Status tags  : VERIFIED = read from disassembly of this exact binary. ASSUMED = a default the
//                runtime lets you correct; never silently treated as VERIFIED.
#pragma once
#include <cstdint>

namespace mca::cfg {

// VERIFIED: LC_UUID of the supplied binary. MultiClick refuses to install on any other build.
inline constexpr uint8_t kMainUUID[16] = {0xd0, 0x63, 0xa5, 0x3e, 0x8f, 0xf8, 0x36, 0x97,
                                          0x8b, 0xfa, 0xf4, 0x7f, 0xa8, 0xcc, 0x13, 0x95};
inline constexpr uint64_t kMainTextVmSize = 0x150c000;

// VERIFIED. This is the plain C function -[minecraftpeViewController touchesBegan:withEvent:] /
// touchesMoved: / touchesEnded: all call for every real touch, right after converting the touch's
// UIKit point to pixels: void touchDispatch(int action, int isBegin, int pixelX, int pixelY, long
// touchIndex). Observed call sites and their exact (action, isBegin) pairs:
//   touchesBegan:  (1, 1)   touchesMoved:  (0, 0)   touchesEnded:  (1, 0)
// Internally it clamps touchIndex to [0, 11] and writes into the engine's own 12-slot touch-state
// tables, so a bad index is harmless rather than corrupting memory. No "self" argument: it is a
// free function, not a method, so it works from any thread/context once the game has started.
inline constexpr uint64_t kTouchDispatchRVA = 0x6aeb58;
inline constexpr int kActionEdge = 1;   // "action" for a down or an up (an edge)
inline constexpr int kIsDown = 1;       // "isBegin" for touchesBegan (press)
inline constexpr int kIsUp = 0;         // "isBegin" for touchesEnded (release)

// VERIFIED. -[minecraftpeViewController _startTrackingTouch:] / _stopTrackingTouch: manage a
// 12-slot table keyed by the raw pointer identity of whatever is passed in; neither call sends any
// message to that pointer; it is only ever compared and stored, so a small heap-allocated "key"
// object of our own works exactly like a real UITouch would for this purpose. Resolved by selector
// name through the normal Objective-C runtime, so no address or ASLR slide is needed for these two.
// touchesBegan:/touchesMoved:/touchesEnded:/touchesCancelled: are also real selectors on the same
// class, resolved the same way, used here to detect your real taps rather than to send fake ones.
inline constexpr const char* kClassName = "minecraftpeViewController";
inline constexpr const char* kStartTrackingSel = "_startTrackingTouch:";
inline constexpr const char* kStopTrackingSel = "_stopTrackingTouch:";

// ASSUMED. What counts as "a quick tap, not a drag" for the purpose of adding extra clicks: the
// real touch must end within kTapMaxDurationSec of starting, and must not have moved more than
// kTapMaxMoveDpt (view points, not pixels) from where it began. Classic MCPE's look/attack touch on
// the right side of the screen both drags (to look) and taps (to attack) with the same finger, so
// this is how the two are told apart; neither constant came from the game's code. If real attacks
// stop registering an extra click, raise kTapMaxDurationSec or kTapMaxMoveDpt a little and rebuild.
inline constexpr double kTapMaxDurationSec = 0.35;
inline constexpr double kTapMaxMoveDpt = 18.0;

// ASSUMED. A quick tap only counts if it lands in this region of the EAGLView's own bounds
// (fractions of width/height, 0,0 = top-left). The left-hand strip and the bottom strip are left
// out to avoid multiplying taps on the movement joystick or the hotbar; everything else counts as
// "attack/look". Not read from the game's UI layout code, so treat it as a first guess: narrow it
// if hotbar taps get multiplied, widen it if real attacks get missed.
inline constexpr double kZoneMinFracX = 0.35;
inline constexpr double kZoneMaxFracY = 0.82;

inline constexpr int kMinMultiplier = 1;    // 1 = off: your tap goes through once, nothing extra
inline constexpr int kMaxMultiplier = 30;   // total clicks per real tap at the top of the slider
inline constexpr double kBurstClickIntervalSec = 1.0 / 30.0;  // pace of the extra clicks (> 1 frame at 60 Hz)
inline constexpr double kDownUpGapSec = 1.0 / 60.0;           // within one click: down, one frame, up

}  // namespace mca::cfg
