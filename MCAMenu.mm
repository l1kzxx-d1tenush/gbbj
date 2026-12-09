// MCAMenu.mm - adds "Multi Click" + "Multiplier" rows to MCModMenu's first page, the same way this
// project did earlier: by swizzling -[MMPanel buildPages] and -[MMPanel toggleChanged:] /
// -[MMPanel sliderChanged:] at runtime, without touching MCModMenu.dylib itself. Tags 7 and 8 are
// used here on the assumption (not verified against MCModMenu's own source) that MCModMenu reserves
// only 1-4 for its own rows; if a clash ever shows up in testing, change kTagClick/kTagMult below.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include "MCACore.h"
#include "MCATouchBridge.h"
#include "MCAUserDefaults.h"

extern mca::BurstEngine& MCAEngine(void);

static const NSInteger kTagClick = 7;
static const NSInteger kTagMult = 8;
static IMP g_origBuild = NULL;
static IMP g_origToggle = NULL;
static IMP g_origSlider = NULL;
static const void *kExtendedKey = &kExtendedKey;

static void MCAExtendPanel(id panel) {
    if (objc_getAssociatedObject(panel, kExtendedKey)) return;
    Ivar iv = class_getInstanceVariable([panel class], "_pages");
    if (!iv) { NSLog(@"[MCA] menu: ivar _pages not found, rows skipped"); return; }
    id pages = object_getIvar(panel, iv);
    if (![pages isKindOfClass:[NSArray class]] || [(NSArray *)pages count] < 1) return;
    UIScrollView *page0 = [(NSArray *)pages objectAtIndex:0];
    SEL rowSel = @selector(toggleRow:sub:tag:on:page:y:);
    SEL sliderSel = @selector(sliderRow:tag:value:min:max:color:page:y:);
    if (![page0 isKindOfClass:[UIScrollView class]] || ![panel respondsToSelector:rowSel] ||
        ![panel respondsToSelector:sliderSel]) {
        NSLog(@"[MCA] menu: page 0 / row selectors missing, rows skipped");
        return;
    }
    typedef CGFloat (*RowFn)(id, SEL, NSString *, NSString *, NSInteger, BOOL, NSInteger, CGFloat);
    typedef CGFloat (*SliderFn)(id, SEL, NSString *, NSInteger, float, float, float, id, NSInteger, CGFloat);
    RowFn row = (RowFn)objc_msgSend;
    SliderFn slider = (SliderFn)objc_msgSend;

    const CGSize cs = page0.contentSize;
    CGFloat y = cs.height - 12.0;
    const BOOL avail = MCATouchAvailable();
    NSString *sub = avail ? @"добивает клики в точку твоего тапа" : @"недоступно: другая сборка игры";
    y = row(panel, rowSel, @"Multi Click", sub, kTagClick, mca_defaults::GetEnabled(), 0, y);
    y = slider(panel, sliderSel, @"Multiplier", kTagMult, (float)mca_defaults::GetMultiplier(), 1.f, 30.f,
               [UIColor systemBlueColor], 0, y);
    page0.contentSize = CGSizeMake(cs.width, y + 12.0);
    objc_setAssociatedObject(panel, kExtendedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSLog(@"[MCA] menu: rows added (available=%d)", avail);
}

static void MCA_buildPages(id self, SEL _cmd) {
    ((void (*)(id, SEL))g_origBuild)(self, _cmd);
    MCAExtendPanel(self);
}

static void MCA_toggleChanged(id self, SEL _cmd, id sender) {
    NSInteger tag = ((NSInteger (*)(id, SEL))objc_msgSend)(sender, @selector(tag));
    if (tag == kTagClick && [sender respondsToSelector:@selector(on)]) {
        BOOL on = ((BOOL (*)(id, SEL))objc_msgSend)(sender, @selector(on));
        MCAEngine().SetEnabled(on);
        mca_defaults::SetEnabled(on);
        return;
    }
    ((void (*)(id, SEL, id))g_origToggle)(self, _cmd, sender);
}

static void MCA_sliderChanged(id self, SEL _cmd, id sender) {
    NSInteger tag = ((NSInteger (*)(id, SEL))objc_msgSend)(sender, @selector(tag));
    if (tag == kTagMult && [sender respondsToSelector:@selector(value)]) {
        float v = ((float (*)(id, SEL))objc_msgSend)(sender, @selector(value));
        int mult = (int)(v + 0.5f);
        MCAEngine().SetMultiplier(mult);
        mca_defaults::SetMultiplier(MCAEngine().multiplier());
        return;
    }
    if (g_origSlider) ((void (*)(id, SEL, id))g_origSlider)(self, _cmd, sender);
}

static void MCAWalk(UIView *v, Class panelClass) {
    if ([v isKindOfClass:panelClass]) MCAExtendPanel(v);
    for (UIView *s in v.subviews) MCAWalk(s, panelClass);
}

static void MCAScanExisting(int attempt, Class panelClass) {
    for (UIWindow *w in UIApplication.sharedApplication.windows) MCAWalk(w, panelClass);
    if (attempt < 10)
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            MCAScanExisting(attempt + 1, panelClass);
        });
}

void MCAMenuInstall(void) {
    Class panel = objc_getClass("MMPanel");
    if (!panel) { NSLog(@"[MCA] menu: class MMPanel not found (MCModMenu.dylib not loaded), rows skipped"); return; }
    Method mb = class_getInstanceMethod(panel, @selector(buildPages));
    Method mt = class_getInstanceMethod(panel, @selector(toggleChanged:));
    Method ms = class_getInstanceMethod(panel, @selector(sliderChanged:));
    if (!mb || !mt) { NSLog(@"[MCA] menu: buildPages/toggleChanged: not found, rows skipped"); return; }
    if (g_origBuild) return;
    g_origBuild = method_setImplementation(mb, (IMP)MCA_buildPages);
    g_origToggle = method_setImplementation(mt, (IMP)MCA_toggleChanged);
    if (ms) g_origSlider = method_setImplementation(ms, (IMP)MCA_sliderChanged);
    else NSLog(@"[MCA] menu: sliderChanged: not found; Multiplier slider will not report drags live");
    dispatch_async(dispatch_get_main_queue(), ^{ MCAScanExisting(0, panel); });
}
