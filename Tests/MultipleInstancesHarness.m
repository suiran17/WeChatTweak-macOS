#import <AppKit/AppKit.h>

#import "MultipleInstances.h"

@interface WCTRunningApplicationsStub : NSObject
+ (NSArray *)runningApplicationsWithBundleIdentifier:(NSString *)bundleIdentifier;
@end

@implementation WCTRunningApplicationsStub
+ (NSArray *)runningApplicationsWithBundleIdentifier:(NSString *)bundleIdentifier {
    return @[[NSString stringWithFormat:@"original:%@", bundleIdentifier]];
}
@end

static void WCTRequire(BOOL condition, NSString *message) {
    if (!condition) {
        fprintf(stderr, "FAIL: %s\n", message.UTF8String);
        exit(1);
    }
}

int main(void) {
    @autoreleasepool {
        WCTRequire(
            WCTInstallMultipleInstancesHookForClass(WCTRunningApplicationsStub.class),
            @"hook did not install"
        );
        WCTRequire(WCTMultipleInstancesIsAvailable(), @"hook not reported active");

        NSString *currentBundleIdentifier =
            NSBundle.mainBundle.bundleIdentifier ?: @"";
        NSArray *current = [WCTRunningApplicationsStub
            runningApplicationsWithBundleIdentifier:currentBundleIdentifier];
        WCTRequire(current.count <= 1, @"current bundle exposed another process");
        if (NSRunningApplication.currentApplication != nil) {
            NSRunningApplication *reported = current.firstObject;
            WCTRequire(
                reported.processIdentifier ==
                    NSRunningApplication.currentApplication.processIdentifier,
                @"current bundle did not return the current process"
            );
        }

        NSArray *other = [WCTRunningApplicationsStub
            runningApplicationsWithBundleIdentifier:@"com.example.other"];
        WCTRequire(
            [other isEqualToArray:@[@"original:com.example.other"]],
            @"unrelated bundle query did not call the original method"
        );

        puts("MultipleInstancesHarness: current bundle filtering passed");
    }
    return 0;
}
