// MCAEntry.mm - dylib entry point: loads saved settings, wires BurstEngine to the touch bridge and
// a CADisplayLink, then installs the menu rows and the real-tap input hook.
#import <Foundation/Foundation.h>
#import <QuartzCore/QuartzCore.h>
#include "MCACore.h"
#include "MCATouchBridge.h"
#include "MCAUserDefaults.h"

#define MCA_KEY_ENABLED @"mca.multiclick.enabled"
#define MCA_KEY_MULT @"mca.multiclick.multiplier"

namespace mca_defaults {
int GetEnabled(void) { return [[NSUserDefaults standardUserDefaults] boolForKey:MCA_KEY_ENABLED] ? 1 : 0; }
int GetMultiplier(void) {
    NSInteger v = [[NSUserDefaults standardUserDefaults] integerForKey:MCA_KEY_MULT];
    return v != 0 ? mca::ClampMultiplier((int)v) : 3;  // 0 means "never saved yet": a mild default, not clamp-to-1
}
void SetEnabled(int on) { [[NSUserDefaults standardUserDefaults] setBool:(on != 0) forKey:MCA_KEY_ENABLED]; }
void SetMultiplier(int n) { [[NSUserDefaults standardUserDefaults] setInteger:n forKey:MCA_KEY_MULT]; }
}  // namespace mca_defaults

static mca::BurstEngine g_engine;
mca::BurstEngine& MCAEngine(void) { return g_engine; }

@interface MCADriver : NSObject
@end
@implementation MCADriver {
    CADisplayLink *_link;
    void *_handle;
}
- (instancetype)init {
    self = [super init];
    if (self) {
        _link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
        [_link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    }
    return self;
}
- (void)tick:(CADisplayLink *)link {
    double x = 0, y = 0;
    mca::Action a = g_engine.Tick(CACurrentMediaTime(), x, y);
    if (a == mca::Action::Down) {
        if (!_handle) _handle = MCATouchBeginHold();
        MCATouchSendEdgeAt(_handle, 1, (int)x, (int)y);
    } else if (a == mca::Action::Up) {
        MCATouchSendEdgeAt(_handle, 0, (int)x, (int)y);
    }
    if (!g_engine.hasPending() && _handle) {
        MCATouchEndHold(_handle);
        _handle = NULL;
    }
}
@end

static MCADriver *g_driver = nil;

void MCAMenuInstall(void);
void MCAInputHookInstall(void);

__attribute__((constructor)) static void MCAStart(void) {
    @autoreleasepool {
        g_engine.SetEnabled(mca_defaults::GetEnabled() != 0);
        g_engine.SetMultiplier(mca_defaults::GetMultiplier());
        const BOOL ok = MCATouchAvailable();
        NSLog(@"[MCA] install %s (touch dispatch %s)", "ok", ok ? "available" : "UNAVAILABLE - wrong build?");
        g_driver = [[MCADriver alloc] init];
        MCAMenuInstall();
        MCAInputHookInstall();
    }
}
