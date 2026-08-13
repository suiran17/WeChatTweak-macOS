#import "WeChatTweakMenu.h"
#import "MultipleInstances.h"
#import "RecallMarker.h"

#import <AppKit/AppKit.h>
#import <dispatch/dispatch.h>

NSString * const WeChatTweakMenuRuntimeVersion = @"2.3.9-mojave-x86-28632+269341";

static NSString * const WCTRootMenuIdentifier = @"com.sunnyyoung.WeChatTweak.menu";

static NSString *WCTCurrentBuild(void) {
    return [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleVersion"]
        ?: @"unknown";
}

static BOOL WCTUsesChinese(void) {
    NSArray<NSString *> *localizations = NSBundle.mainBundle.preferredLocalizations;
    NSString *language = localizations.firstObject ?: NSLocale.preferredLanguages.firstObject;
    return [language.lowercaseString hasPrefix:@"zh"];
}

static NSString *WCTText(NSString *chinese, NSString *english) {
    return WCTUsesChinese() ? chinese : english;
}

static BOOL WCTIsLegacyBuild(void) {
    return [WCTCurrentBuild() isEqualToString:@"28632"];
}

static NSString *WCTAdaptationTitle(void) {
    if (WCTIsLegacyBuild()) {
        return WCTText(@"适配微信 3.8.10.17（构建 28632）",
                       @"Adapted for WeChat 3.8.10.17 (build 28632)");
    }
    return WCTText(@"适配微信 4.1.12（构建 269341）",
                   @"Adapted for WeChat 4.1.12 (build 269341)");
}

static NSString *WCTRecallStatusTitle(void) {
    if (WCTRecallMarkerIsAvailable()) {
        return WCTText(@"拦截撤回并显示「[已撤回]」",
                       @"Keep Recalled Messages and Show [Recalled]");
    }
    return WCTText(@"拦截撤回已启用；头像标记暂不可用",
                   @"Recall Prevention Enabled; Avatar Marker Unavailable");
}

static NSTextField *WCTLabel(NSString *text, NSFont *font, NSColor *color) {
    NSTextField *label = [NSTextField labelWithString:text];
    label.font = font;
    label.textColor = color;
    label.maximumNumberOfLines = 0;
    label.lineBreakMode = NSLineBreakByWordWrapping;
    return label;
}

@interface WCTMenuController : NSObject

@property(nonatomic, strong, nullable) NSWindowController *settingsWindowController;
@property(nonatomic) NSInteger remainingInstallAttempts;

- (void)start;
- (void)installMenuIfPossible;
- (void)showSettings:(nullable id)sender;
- (void)launchAnotherAccount:(nullable id)sender;
- (void)showAbout:(nullable id)sender;

@end

@implementation WCTMenuController

- (void)start {
    self.remainingInstallAttempts = 80;

    NSNotificationCenter *notifications = NSNotificationCenter.defaultCenter;
    [notifications addObserver:self
                      selector:@selector(applicationStateChanged:)
                          name:NSApplicationDidFinishLaunchingNotification
                        object:nil];
    [notifications addObserver:self
                      selector:@selector(applicationStateChanged:)
                          name:NSApplicationDidBecomeActiveNotification
                        object:nil];
    [notifications addObserver:self
                      selector:@selector(applicationStateChanged:)
                          name:NSApplicationDidUpdateNotification
                        object:nil];

    [self installMenuIfPossible];
}

- (void)applicationStateChanged:(NSNotification *)notification {
    (void)notification;
    self.remainingInstallAttempts = 80;
    [self installMenuIfPossible];
}

- (nullable NSMenuItem *)installedRootItemInMenu:(NSMenu *)mainMenu {
    for (NSMenuItem *item in mainMenu.itemArray) {
        if ([item.identifier isEqualToString:WCTRootMenuIdentifier]) {
            return item;
        }
    }
    return nil;
}

- (NSMenuItem *)statusItemWithTitle:(NSString *)title {
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title
                                                  action:@selector(showSettings:)
                                           keyEquivalent:@""];
    item.target = self;
    item.state = NSControlStateValueOn;
    item.toolTip = WCTText(@"此功能已由 WeChatTweak 补丁启用",
                           @"Enabled by the WeChatTweak patch");
    return item;
}

- (NSMenuItem *)actionItemWithTitle:(NSString *)title
                             action:(SEL)action
                      keyEquivalent:(NSString *)keyEquivalent {
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title
                                                  action:action
                                           keyEquivalent:keyEquivalent];
    item.target = self;
    return item;
}

- (void)installMenuIfPossible {
    NSAssert(NSThread.isMainThread, @"WeChatTweak menu installation must run on the main thread");

    NSMenu *mainMenu = NSApp.mainMenu;
    if (mainMenu == nil) {
        if (self.remainingInstallAttempts-- > 0) {
            dispatch_after(
                dispatch_time(DISPATCH_TIME_NOW, (int64_t)(250 * NSEC_PER_MSEC)),
                dispatch_get_main_queue(),
                ^{
                    [self installMenuIfPossible];
                }
            );
        }
        return;
    }

    if ([self installedRootItemInMenu:mainMenu] != nil) {
        return;
    }

    NSMenu *tweakMenu = [[NSMenu alloc] initWithTitle:@"Tweak"];
    [tweakMenu addItem:[self statusItemWithTitle:WCTRecallStatusTitle()]];
    if (!WCTIsLegacyBuild()) {
        [tweakMenu addItem:[self statusItemWithTitle:
            WCTText(@"禁止自动更新", @"Disable Automatic Updates")]];
    }
    [tweakMenu addItem:NSMenuItem.separatorItem];
    [tweakMenu addItem:[self actionItemWithTitle:
        WCTText(@"登录另一个微信账号…", @"Log In to Another Account…")
                                         action:@selector(launchAnotherAccount:)
                                  keyEquivalent:@""]];
    [tweakMenu addItem:NSMenuItem.separatorItem];
    [tweakMenu addItem:[self actionItemWithTitle:
        WCTText(@"Tweak 设置…", @"Tweak Settings…")
                                         action:@selector(showSettings:)
                                  keyEquivalent:@","]];
    [tweakMenu addItem:[self actionItemWithTitle:
        WCTText(@"关于 WeChatTweak…", @"About WeChatTweak…")
                                         action:@selector(showAbout:)
                                  keyEquivalent:@""]];

    NSMenuItem *rootItem = [[NSMenuItem alloc] initWithTitle:@"Tweak"
                                                      action:nil
                                               keyEquivalent:@""];
    rootItem.identifier = WCTRootMenuIdentifier;
    rootItem.submenu = tweakMenu;
    [mainMenu addItem:rootItem];
    NSLog(@"[WeChatTweak] Tweak menu installed");
}

- (NSView *)statusRowWithTitle:(NSString *)title detail:(NSString *)detail {
    NSTextField *icon = WCTLabel(
        @"✓",
        [NSFont boldSystemFontOfSize:20],
        NSColor.systemGreenColor
    );
    icon.alignment = NSTextAlignmentCenter;
    [icon.widthAnchor constraintEqualToConstant:24].active = YES;

    NSTextField *titleLabel = WCTLabel(
        title,
        [NSFont systemFontOfSize:14 weight:NSFontWeightSemibold],
        NSColor.labelColor
    );
    NSTextField *detailLabel = WCTLabel(
        detail,
        [NSFont systemFontOfSize:12],
        NSColor.secondaryLabelColor
    );

    NSStackView *text = [NSStackView stackViewWithViews:@[titleLabel, detailLabel]];
    text.orientation = NSUserInterfaceLayoutOrientationVertical;
    text.alignment = NSLayoutAttributeLeading;
    text.spacing = 4;

    NSStackView *row = [NSStackView stackViewWithViews:@[icon, text]];
    row.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    row.alignment = NSLayoutAttributeCenterY;
    row.spacing = 12;
    [row.heightAnchor constraintGreaterThanOrEqualToConstant:58].active = YES;
    return row;
}

- (NSWindowController *)makeSettingsWindowController {
    NSRect frame = NSMakeRect(0, 0, 580, 430);
    NSWindow *window = [[NSWindow alloc]
        initWithContentRect:frame
                  styleMask:(NSWindowStyleMaskTitled |
                             NSWindowStyleMaskClosable |
                             NSWindowStyleMaskMiniaturizable)
                    backing:NSBackingStoreBuffered
                      defer:NO];
    window.title = WCTText(@"WeChatTweak 设置", @"WeChatTweak Settings");
    window.releasedWhenClosed = NO;
    window.collectionBehavior = NSWindowCollectionBehaviorFullScreenAuxiliary;

    NSView *content = [[NSView alloc] initWithFrame:frame];
    window.contentView = content;

    NSString *build = WCTCurrentBuild();
    NSString *version =
        [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"unknown";

    NSTextField *title = WCTLabel(
        @"WeChatTweak",
        [NSFont systemFontOfSize:24 weight:NSFontWeightSemibold],
        NSColor.labelColor
    );
    NSTextField *subtitle = WCTLabel(
        [NSString stringWithFormat:
            WCTText(@"微信 %@（构建 %@）", @"WeChat %@ (build %@)"),
            version,
            build],
        [NSFont systemFontOfSize:12],
        NSColor.secondaryLabelColor
    );

    NSString *recallTitle;
    NSString *recallDetail;
    if (WCTRecallMarkerIsAvailable()) {
        recallTitle =
            WCTText(@"拦截撤回与撤回标记 · 已启用",
                    @"Recall Prevention and Recall Marker · Enabled");
        recallDetail =
            WCTText(@"原消息会保留，并在发送者头像下方显示「[已撤回]」标识。",
                    @"The original remains with a [Recalled] marker below the sender's avatar.");
    } else {
        recallTitle =
            WCTText(@"拦截撤回 Hook 未安装",
                    @"Recall Hooks Not Installed");
        recallDetail =
            WCTText(@"当前微信构建或运行架构与撤回 Hook 不匹配。",
                    @"The current WeChat build or architecture does not match the recall hooks.");
    }
    NSView *revoke = [self statusRowWithTitle:recallTitle
                                       detail:recallDetail];
    NSView *updates = nil;
    if (!WCTIsLegacyBuild()) {
        updates = [self
            statusRowWithTitle:
                WCTText(@"禁止自动更新 · 已启用", @"Automatic Updates · Disabled")
                        detail:
                WCTText(@"微信的后台更新检查与自动下载已被禁用。",
                        @"Background update checks and automatic downloads are disabled.")];
    }
    BOOL multipleInstancesAvailable =
        !WCTIsLegacyBuild() || WCTMultipleInstancesIsAvailable();
    NSString *instancesTitle = multipleInstancesAvailable
        ? WCTText(@"微信多开入口 · 已启用", @"Multiple-Account Launcher · Enabled")
        : WCTText(@"微信多开 Hook 未安装", @"Multiple-Instance Hook Not Installed");
    NSString *instancesDetail = multipleInstancesAvailable
        ? WCTText(@"可从 Tweak 菜单启动另一个独立微信实例。",
                  @"Use the Tweak menu to start another WeChat instance.")
        : WCTText(@"当前微信构建与多开 Hook 不匹配。",
                  @"The current WeChat build does not match the multiple-instance hook.");
    NSView *instances = [self statusRowWithTitle:instancesTitle
                                          detail:instancesDetail];

    NSButton *launchButton =
        [NSButton buttonWithTitle:
            WCTText(@"登录另一个账号…", @"Log In to Another Account…")
                          target:self
                          action:@selector(launchAnotherAccount:)];
    launchButton.bezelStyle = NSBezelStyleRounded;
    launchButton.enabled = multipleInstancesAvailable;

    NSTextField *note = WCTLabel(
        [WCTAdaptationTitle() stringByAppendingString:
            WCTText(@"。运行时更新后需要重新启动微信。",
                    @". Restart WeChat after updating the runtime.")],
        [NSFont systemFontOfSize:11],
        NSColor.tertiaryLabelColor
    );

    NSMutableArray<NSView *> *rows = [NSMutableArray arrayWithObjects:
        title, subtitle, revoke, nil];
    if (updates != nil) {
        [rows addObject:updates];
    }
    [rows addObjectsFromArray:@[instances, launchButton, note]];
    NSStackView *stack = [NSStackView stackViewWithViews:rows];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeLeading;
    stack.spacing = 12;
    stack.distribution = NSStackViewDistributionGravityAreas;

    [content addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:28],
        [stack.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-28],
        [stack.topAnchor constraintEqualToAnchor:content.topAnchor constant:24],
        [stack.bottomAnchor constraintLessThanOrEqualToAnchor:content.bottomAnchor constant:-24],
        [revoke.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [instances.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [note.widthAnchor constraintEqualToAnchor:stack.widthAnchor]
    ]];
    if (updates != nil) {
        [updates.widthAnchor constraintEqualToAnchor:stack.widthAnchor].active = YES;
    }

    [window center];
    return [[NSWindowController alloc] initWithWindow:window];
}

- (void)showSettings:(nullable id)sender {
    (void)sender;
    if (self.settingsWindowController == nil) {
        self.settingsWindowController = [self makeSettingsWindowController];
    }

    [self.settingsWindowController showWindow:nil];
    [self.settingsWindowController.window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
}

- (void)showError:(NSError *)error {
    NSAlert *alert = [[NSAlert alloc] init];
    alert.alertStyle = NSAlertStyleWarning;
    alert.messageText =
        WCTText(@"无法启动另一个微信", @"Unable to Start Another WeChat");
    alert.informativeText =
        error.localizedDescription ?: WCTText(@"发生未知错误。", @"An unknown error occurred.");
    [alert addButtonWithTitle:WCTText(@"好", @"OK")];

    NSWindow *window = self.settingsWindowController.window ?: NSApp.keyWindow;
    if (window != nil) {
        [alert beginSheetModalForWindow:window completionHandler:nil];
    } else {
        [alert runModal];
    }
}

- (void)launchAnotherAccount:(nullable id)sender {
    (void)sender;
    NSURL *applicationURL = NSBundle.mainBundle.bundleURL;
    NSError *error = nil;

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    NSRunningApplication *application = [NSWorkspace.sharedWorkspace
        launchApplicationAtURL:applicationURL
                        options:NSWorkspaceLaunchNewInstance
                  configuration:@{}
                          error:&error];
#pragma clang diagnostic pop

    if (application == nil) {
        [self showError:error];
    }
}

- (void)showAbout:(nullable id)sender {
    (void)sender;
    NSAlert *alert = [[NSAlert alloc] init];
    alert.messageText = @"WeChatTweak";
    NSString *capabilities = WCTRecallMarkerIsAvailable()
        ? WCTText(@"拦截撤回与头像撤回标识已启用。",
                  @"Recall prevention and avatar recall markers are enabled.")
        : WCTText(@"当前版本的撤回 Hook 未能安装。",
                  @"The recall hooks could not be installed for this build.");
    alert.informativeText = [NSString stringWithFormat:
        WCTText(@"菜单运行时 %@\n%@\n\n%@",
                @"Menu runtime %@\n%@\n\n%@"),
        WeChatTweakMenuRuntimeVersion,
        WCTAdaptationTitle(),
        capabilities];
    [alert addButtonWithTitle:WCTText(@"好", @"OK")];
    [alert runModal];
}

@end

void WeChatTweakMenuInstall(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        static WCTMenuController *controller;
        static dispatch_once_t onceToken;
        dispatch_once(&onceToken, ^{
            controller = [[WCTMenuController alloc] init];
            [controller start];
        });
        [controller installMenuIfPossible];
    });
}

__attribute__((constructor))
static void WCTBootstrapMenu(void) {
    WCTMultipleInstancesInstall();
    WCTRecallMarkerInstall();
    WeChatTweakMenuInstall();
}
