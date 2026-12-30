// Shows which app hooks exist in the installed YouTube version, followed by Overlook's own log lines.
#import <UIKit/UIKit.h>
#import <OSLog/OSLog.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#import "OVLPlayer.h"

static NSArray<NSArray<NSString *> *> *hookTable(void) { // feature, class, selector ("+" marks a class method)
    return @[@[@"Settings entry", @"YTSettingsSectionItemManager", @"updateSectionForCategory:withEntry:"],
             @[@"Settings entry (grouped list)", @"YTSettingsGroupData", @"orderedCategories"],
             @[@"Settings entry (flat list)", @"YTAppSettingsPresentationData", @"+settingsCategoryOrder"],
             @[@"Tabs", @"YTPivotBarView", @"setRenderer:"],
             @[@"Tabs (server response)", @"YTGuideServiceCoordinator", @"handleResponse:withCompletion:"],
             @[@"Tab labels", @"YTPivotBarItemView", @"setRenderer:"],
             @[@"Notifications tab", @"YTIPivotBarRenderer", @"+pivotSupportedRenderersWithBrowseId:title:iconType:"],
             @[@"Start page (tabs)", @"YTPivotBarViewController", @"selectItemWithPivotIdentifier:"],
             @[@"Start page (other pages)", @"YTCommandResponderEvent", @"+eventWithCommand:fromView:entry:sendClick:firstResponder:"],
             @[@"Shorts on launch", @"YTShortsStartupCoordinator", @"evaluateResumeToShorts"],
             @[@"Top bar: search", @"YTRightNavigationButtons", @"searchButton"],
             @[@"Top bar: notifications", @"YTRightNavigationButtons", @"notificationButton"],
             @[@"Top bar: create", @"YTRightNavigationButtons", @"creationButton"],
             @[@"Wide search, logo", @"YTHeaderViewController", @"viewDidLayoutSubviews"],
             @[@"Background colours", @"YTCommonColorPalette", @"baseBackground"],
             @[@"Seek bar colour", @"YTPlayerBarSegmentView", @"layoutSubviews"],
             @[@"Seek bar handle", @"YTPlayerBarScrubberDotDecorationView", @"setScrubberDotColor:"],
             @[@"Launch animation", @"YTColdConfig", @"mainAppCoreClientIosEnableStartupAnimation"],
             @[@"Layout override", @"YTCommonUtils", @"+isIPad"],
             @[@"Version override", @"YTVersionUtils", @"+appVersion"],
             @[@"Links", @"YTUIUtils", @"+openURL:"],
             @[@"Keyboard: play and pause", @"YTPlayerViewController", @"pause"],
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
            Class cls = objc_getClass(row[1].UTF8String);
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
    // The unified log already keeps NSLog output for this process, so no second buffer is needed.
    dlopen("/System/Library/Frameworks/OSLog.framework/OSLog", RTLD_LAZY);
    OSLogStore *store = [NSClassFromString(@"OSLogStore") storeWithScope:OSLogStoreCurrentProcessIdentifier error:NULL];
    NSPredicate *ours = [NSPredicate predicateWithFormat:@"composedMessage BEGINSWITH %@", @"[Overlook]"];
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

@interface OVLDiagnosticsController : UIViewController
@end
@implementation OVLDiagnosticsController { UITextView *_text; UIBarButtonItem *_share; }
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
- (void)clear { gHiddenBefore = [NSDate date]; [self reload]; }
- (void)reload {
    NSString *head = [NSString stringWithFormat:@"YouTube %@\niPadOS %@\n\nHooks in this version of the app\n%@\n\nLog\n",
        [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"?", UIDevice.currentDevice.systemVersion, [hookLines() componentsJoinedByString:@"\n"]];
    _text.text = [head stringByAppendingString:@"Loading…"];
    __weak typeof(self) weakSelf = self;
    NSDate *after = gHiddenBefore;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *log = ownLogLines(after);
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf show:[head stringByAppendingString:log]]; });
    });
}
- (void)show:(NSString *)text { _text.text = text; }
- (void)share {
    UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:@[_text.text ?: @""] applicationActivities:nil];
    sheet.popoverPresentationController.barButtonItem = _share;
    [self presentViewController:sheet animated:YES completion:nil];
}
@end

UIViewController *OVLShellDiagnosticsController(void) { return [OVLDiagnosticsController new]; }
