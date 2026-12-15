#import "include/CGSPrivate.h"
#import <Foundation/Foundation.h>

// MonitorPanel is a private framework. Resolve it only on supported systems,
// and keep an API change or an Objective-C exception local to this control.
@protocol HDTPanel <NSObject>
- (instancetype)initWithCGSDisplayID:(int32_t)displayID;
- (int32_t)displayID;
- (BOOL)canChangeOrientation;
- (void)setOrientation:(int32_t)angle;
@end

static Class panelClass(void) {
    static Class cls;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSBundle *bundle = [NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/MonitorPanel.framework"];
        if ([bundle load]) {
            cls = NSClassFromString(@"MPDisplay");
        }
    });
    return cls;
}

static bool accessOrientation(CGDirectDisplayID display, int32_t angle, bool change) {
    if (!CGDisplayIsActive(display) || CGDisplayIsBuiltin(display) || CGDisplayIsInMirrorSet(display)) {
        return false;
    }
    @autoreleasepool {
        id<HDTPanel> panel = nil;
        @try {
            Class cls = panelClass();
            if (![cls instancesRespondToSelector:@selector(initWithCGSDisplayID:)] ||
                ![cls instancesRespondToSelector:@selector(displayID)] ||
                ![cls instancesRespondToSelector:@selector(canChangeOrientation)] ||
                ![cls instancesRespondToSelector:@selector(setOrientation:)]) {
                return false;
            }
            panel = [(id<HDTPanel>)[cls alloc] initWithCGSDisplayID:(int32_t)display];
            if (!panel || (uint32_t)panel.displayID != display || !panel.canChangeOrientation) {
                return false;
            }
            if (change) [panel setOrientation:angle];
            return true;
        } @catch (NSException *exception) {
            return false;
        } @finally {
#if !__has_feature(objc_arc)
            [(id)panel release];
#endif
        }
    }
}

bool HDTCanRotateDisplay(CGDirectDisplayID display) {
    return accessOrientation(display, 0, false);
}

bool HDTRequestRotation(CGDirectDisplayID display, int32_t degrees) {
    if (degrees != 0 && degrees != 90 && degrees != 180 && degrees != 270) return false;
    return accessOrientation(display, degrees, true);
}
