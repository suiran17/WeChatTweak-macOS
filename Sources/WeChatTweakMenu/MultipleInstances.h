#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Returns YES only for the legacy WeChat build verified by this runtime.
FOUNDATION_EXPORT BOOL WCTMultipleInstancesSupportsCurrentBuild(void);

/// Installs the single-instance query bypass for WeChat 3.8.10.17 (28632).
FOUNDATION_EXPORT void WCTMultipleInstancesInstall(void);

/// Returns whether the bypass is active in the current process.
FOUNDATION_EXPORT BOOL WCTMultipleInstancesIsAvailable(void);

/// Installs the hook on a supplied class. Exposed for the isolated harness.
FOUNDATION_EXPORT BOOL WCTInstallMultipleInstancesHookForClass(Class cls);

NS_ASSUME_NONNULL_END
