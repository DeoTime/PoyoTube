// Shows which app hooks exist in the installed YouTube version, followed by PoyoTube's own log lines.
#import <UIKit/UIKit.h>
#import <OSLog/OSLog.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#import "POYOPlayer.h"

extern NSString *POYOShellVersion(void); // ShellUpdates.m
extern NSString *POYOPlaybackLog(void);  // PlayerErrors.x
extern void POYOClearPlaybackLog(void);

// Feature, class, selector. "+" marks a class method, "|" an alternative class for older versions.
static NSArray<NSArray<NSString *> *> *hookTable(void) {
    return @[@[@"Settings entry", @"YTSettingsSectionItemManager", @"updateSectionForCategory:withEntry:"],
             @[@"Settings entry (grouped list)", @"YTSettingsGroupData", @"orderedCategories"],
             @[@"Settings entry (flat list)", @"YTAppSettingsPresentationData", @"+settingsCategoryOrder"],
             @[@"Tabs", @"YTPivotBarView", @"setRenderer:"],
             @[@"Tabs (floating bar)", @"YTFloatingPivotBarView", @"setRenderer:"],
             @[@"Tabs (cached list)", @"YTPivotBarViewController", @"setRenderer:"],
             @[@"Tabs (server response)", @"YTGuideServiceCoordinatorImpl|YTGuideServiceCoordinator", @"handleResponse:error:completion:"],
             @[@"Solid tab bar", @"YTPivotBarView", @"styleBackgroundColors"],
             @[@"Tab labels", @"YTPivotBarItemView", @"setRenderer:"],
             @[@"Notifications tab", @"YTIPivotBarRenderer", @"+pivotSupportedRenderersWithBrowseId:title:iconType:"],
             @[@"Start page (tabs)", @"YTPivotBarViewController", @"selectItemWithPivotIdentifier:"],
             @[@"Start page (other pages)", @"YTCommandResponderEvent", @"+eventWithCommand:fromView:entry:sendClick:firstResponder:"],
             @[@"Start page (skipped for links)", @"YTSceneDelegate", @"scene:willConnectToSession:options:"],
             @[@"Shorts on launch", @"YTShortsStartupCoordinatorImpl|YTShortsStartupCoordinator", @"evaluateResumeToShorts"],
             @[@"Top bar: search", @"YTRightNavigationButtons", @"searchButton"],
             @[@"Top bar: notifications", @"YTRightNavigationButtons", @"notificationButton"],
             @[@"Top bar: create", @"YTRightNavigationButtons", @"creationButton"],
             @[@"Wide search", @"YTHeaderViewController", @"headerView"],
             @[@"Logo", @"YTHeaderLogoControllerImpl", @"logoView"],
             @[@"Logo picture", @"YTHeaderLogoControllerImpl", @"updateLogoWithImage:needsRescaling:withYoodle:"],
             @[@"YouTube and Premium logos", @"YTUIResources", @"+youtubePremiumLogoWithPageStyle:"],
             @[@"Tab animation", @"YTPivotBarItemView", @"setSelected:"],
             @[@"Solid top bar", @"YTColdConfig", @"mainAppCoreClientEnableModernIaFrostedTopBar"],
             @[@"Start page (coming back)", @"YTPivotBarViewController", @"appDidBecomeActive"],
             @[@"Background colours", @"YTCommonColorPalette|YTColorPalette", @"background1"],
             @[@"Background colours (by role)", @"YTTokensColorPalette", @"baseBackground"],
             @[@"Seek bar colour", @"YTPlayerBarProgressDecorationView", @"drawProgressRect:withColor:"],
             @[@"Seek bar colour (chapters)", @"YTPlayerBarSegmentView", @"setProgressBarColor:"],
             @[@"Seek bar fade", @"YTBrandGradientView", @"drawRect:"],
             @[@"Seek bar handle", @"YTPlayerBarScrubberDotDecorationView", @"setScrubberDotColor:"],
             @[@"Launch animation", @"YTColdConfig", @"mainAppCoreClientIosEnableStartupAnimation"],
             @[@"Launch animation speed", @"YTStartupAnimationViewController", @"setUpLottieAnimation"],
             @[@"Launch animation (newer kind)", @"YTRiveStartupAnimationViewControllerV2", @"viewDidLoad"],
             @[@"Layout override", @"YTCommonUtils", @"+isIPad"],
             @[@"Layout asked for (car)", @"YTSettingsImpl", @"innerTubeClientFormFactor"],
             @[@"Layout asked for (car, lists)", @"YTBrowseServiceImpl", @"innerTubeRequestForBrowseRequest:service:refresh:attestationResponseData:"],
             @[@"Old settings list", @"YTColdConfig", @"mainAppCoreClientEnableCairoSettings"],
             @[@"Gradient placeholders", @"YTGhostCardView", @"thumbnailView"],
             @[@"Sign-in: app ID", @"SSOConfiguration", @"initWithClientID:supportedAccountServices:"],
             @[@"Sign-in: source name", @"SSOClientLogin", @"+defaultSourceString"],
             @[@"Sign-in: device details", @"GPCDeviceInfo", @"+bundleId"],
             @[@"Sign-in: keychain", @"SSOKeychainHelper", @"+accessGroup"],
             @[@"TV sign-in prompt", @"MDXSeamlessSignIn", @"presentSeamlessSignInIfNeeded"],
             @[@"Feature flag values", @"YTColdConfigMainAppCoreClientImpl", @"initWithColdConfig:"],
             @[@"Page contents in the log", @"YTInnerTubeCollectionViewController", @"addSectionsFromArray:"],
             @[@"Version override", @"YTVersionUtils", @"+appVersion"],
             @[@"Links", @"YTUIUtils", @"+openURL:"],
             @[@"Playback errors", @"YTSingleVideoController", @"failWithError:"],
             @[@"Native retry (video controller)", @"YTSingleVideoController", @"reloadPlayerWithContext:"],
             @[@"Native retry (media player)", @"YTSingleVideoController", @"player:reloadWithContext:"],
             @[@"Native retry (media source)", @"YTSingleVideoController", @"mediaPlayer"],
             @[@"Native retry (Tap to retry)", @"YTPlayerTapToRetryResponderEvent", @"+eventWithFirstResponder:"],
             @[@"Fresh playback data", @"MLPlayerReloadContext", @"initWithStartPlayback:refreshStreamingData:"],
             @[@"Keyboard: play and pause", @"YTPlayerViewController", @"pause"],
             @[@"Keyboard: full screen", @"YTMainAppVideoPlayerOverlayViewController", @"didPressToggleFullscreen"],
             @[@"Keyboard: captions", @"YTMainAppControlsOverlayView", @"closedCaptionsOrSubtitlesButton"]];
}

static NSDate *gHiddenBefore; // main thread only

// Installing a hook never creates a method the app lacks, so this stays truthful after the hooks are in place.
static NSArray<NSString *> *hookLines(void) {
    static NSArray *all;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableArray *lines = [NSMutableArray new];
        for (NSArray<NSString *> *row in hookTable()) {
            Class cls = Nil;
            for (NSString *name in [row[1] componentsSeparatedByString:@"|"]) if (!cls) cls = objc_getClass(name.UTF8String);
            BOOL onClass = [row[2] hasPrefix:@"+"];
            SEL sel = NSSelectorFromString(onClass ? [row[2] substringFromIndex:1] : row[2]);
            BOOL found = cls && (onClass ? class_getClassMethod(cls, sel) : class_getInstanceMethod(cls, sel)) != NULL;
            [lines addObject:[NSString stringWithFormat:@"%@  %@", found ? @"found   " : cls ? @"changed " : @"missing ", row[0]]];
        }
        all = lines;
    });
    return all;
}

static NSString *ownLogLines(NSDate *after) {
    // Playback errors are shown separately, even when iPadOS hides strings in the unified log.
    dlopen("/System/Library/Frameworks/OSLog.framework/OSLog", RTLD_LAZY);
    OSLogStore *store = [NSClassFromString(@"OSLogStore") storeWithScope:OSLogStoreCurrentProcessIdentifier error:NULL];
    NSPredicate *ours = [NSPredicate predicateWithFormat:@"composedMessage BEGINSWITH %@", @"[PoyoTube]"];
    OSLogEnumerator *entries = [store entriesEnumeratorWithOptions:0 position:nil predicate:ours error:NULL];
    if (!entries) return @"The system log is not available.";
    NSDateFormatter *clock = [NSDateFormatter new];
    clock.dateFormat = @"HH:mm:ss.SSS";
    NSMutableArray *lines = [NSMutableArray new];
    for (OSLogEntry *e in entries)
        if (!after || [e.date compare:after] == NSOrderedDescending)
            [lines addObject:[NSString stringWithFormat:@"%@ %@", [clock stringFromDate:e.date], e.composedMessage]];
    return lines.count ? [lines componentsJoinedByString:@"\n"] : @"Nothing logged since launch.";
}

@interface POYODiagnosticsController : UIViewController
@end
@implementation POYODiagnosticsController { UITextView *_text; UIBarButtonItem *_share; }
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Diagnostics";
    _text = [[UITextView alloc] initWithFrame:self.view.bounds];
    _text.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _text.editable = NO;
    _text.alwaysBounceVertical = YES;
    _text.textContainerInset = UIEdgeInsetsMake(16, 16, 16, 16);
    _text.font = [UIFontMetrics.defaultMetrics scaledFontForFont:[UIFont monospacedSystemFontOfSize:13 weight:UIFontWeightRegular]];
    _text.adjustsFontForContentSizeCategory = YES;
    [self.view addSubview:_text];
    _share = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(share)];
    UIBarButtonItem *reload = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(reload)];
    UIBarButtonItem *clear = [[UIBarButtonItem alloc] initWithTitle:@"Clear" style:UIBarButtonItemStylePlain target:self action:@selector(clear)];
    clear.accessibilityLabel = @"Clear log";
    self.navigationItem.rightBarButtonItems = @[_share, reload, clear];
    [self reload];
}
- (void)clear { gHiddenBefore = [NSDate date]; POYOClearPlaybackLog(); [self reload]; }
- (void)reload {
    NSString *head = [NSString stringWithFormat:@"PoyoTube %@\nYouTube %@\niPadOS %@\nInstalled as %@\nReported as %@\n\nPlayback errors\n%@\n\nHooks in this version of the app\n%@\n\nLog\n",
        POYOShellVersion(), [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"?",
        UIDevice.currentDevice.systemVersion,
        (__bridge NSString *)CFBundleGetIdentifier(CFBundleGetMainBundle()) ?: @"?", NSBundle.mainBundle.bundleIdentifier ?: @"?", // see Sideload.x
        POYOPlaybackLog(), [hookLines() componentsJoinedByString:@"\n"]];
    _text.text = [head stringByAppendingString:@"Loading…"];
    __weak typeof(self) weakSelf = self;
    NSDate *after = gHiddenBefore;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *log = ownLogLines(after);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (gHiddenBefore == after) [weakSelf show:[head stringByAppendingString:log]];
        });
    });
}
- (void)show:(NSString *)text { _text.text = text; }
- (void)share {
    UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:@[_text.text ?: @""] applicationActivities:nil];
    sheet.popoverPresentationController.barButtonItem = _share;
    [self presentViewController:sheet animated:YES completion:nil];
}
@end

UIViewController *POYOShellDiagnosticsController(void) { return [POYODiagnosticsController new]; }
