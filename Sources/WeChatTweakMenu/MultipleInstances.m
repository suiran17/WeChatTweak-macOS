#import "MultipleInstances.h"

#import <AppKit/AppKit.h>
#import <objc/runtime.h>

static NSString * const WCTMultipleInstancesSupportedBuild = @"28632";

typedef NSArray * _Nonnull (*WCTRunningApplicationsFunction)(
    id,
    SEL,
    NSString *
);

static WCTRunningApplicationsFunction WCTOriginalRunningApplications;
static BOOL WCTMultipleInstancesHookInstalled;

static NSArray *WCTRunningApplications(
    id self,
    SEL selector,
    NSString *bundleIdentifier
) {
    NSString *currentBundleIdentifier = NSBundle.mainBundle.bundleIdentifier ?: @"";
    if ([bundleIdentifier isEqualToString:currentBundleIdentifier]) {
        NSRunningApplication *currentApplication =
            NSRunningApplication.currentApplication;
        return currentApplication != nil ? @[currentApplication] : @[];
    }
    return WCTOriginalRunningApplications(self, selector, bundleIdentifier);
}

BOOL WCTInstallMultipleInstancesHookForClass(Class cls) {
    if (cls == Nil || WCTMultipleInstancesHookInstalled) {
        return WCTMultipleInstancesHookInstalled;
    }

    SEL selector = @selector(runningApplicationsWithBundleIdentifier:);
    Method method = class_getClassMethod(cls, selector);
    if (method == NULL) {
        return NO;
    }

    IMP previous = method_getImplementation(method);
    const char *types = method_getTypeEncoding(method);
    Class metaclass = object_getClass(cls);
    if (!class_addMethod(
            metaclass,
            selector,
            (IMP)WCTRunningApplications,
            types
        )) {
        previous = method_setImplementation(method, (IMP)WCTRunningApplications);
    }

    WCTOriginalRunningApplications =
        (WCTRunningApplicationsFunction)previous;
    WCTMultipleInstancesHookInstalled = YES;
    return YES;
}

BOOL WCTMultipleInstancesSupportsCurrentBuild(void) {
    NSString *build =
        [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleVersion"];
    return [build isEqualToString:WCTMultipleInstancesSupportedBuild];
}

void WCTMultipleInstancesInstall(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        if (!WCTMultipleInstancesSupportsCurrentBuild()) {
            return;
        }

        BOOL installed = WCTInstallMultipleInstancesHookForClass(
            NSRunningApplication.class
        );
        NSLog(
            installed
                ? @"[WeChatTweak] WeChat 28632 multiple-instance hook installed"
                : @"[WeChatTweak] WeChat 28632 multiple-instance hook unavailable"
        );
    });
}

BOOL WCTMultipleInstancesIsAvailable(void) {
    return WCTMultipleInstancesHookInstalled;
}
