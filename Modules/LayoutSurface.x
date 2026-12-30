// Keeps track of which part of the app is in front.
// List contents are judged by the controller that owns them, which stays right with several windows open. The
// shared value set here is for pieces that cannot be traced to a controller, and follows the most recent window.
#import "LayoutItem.h"
#import "OVLPlayer.h"
#import <objc/message.h>
#import <objc/runtime.h>
#import <YouTubeHeader/YTICommand.h>
#import <YouTubeHeader/YTIBrowseEndpoint.h>
#import <YouTubeHeader/YTInnerTubeCollectionViewController.h>
#import <YouTubeHeader/YTReelPlayerViewController.h>
#import <YouTubeHeader/YTReelPlayerViewControllerSub.h>
#import <YouTubeHeader/YTWatchMiniBarViewController.h>

static OVLSurface gBrowse = OVLSurfaceOther; // page behind the player
static OVLSurface gCover = 0;                // player in front of it, or 0

static void publish(void) { OVLSetCurrentSurface(gCover ?: gBrowse); }
static void setCover(OVLSurface s) { gCover = s; publish(); }
static void setBrowse(OVLSurface s) { if (s) { gBrowse = s; publish(); } }

static OVLSurface surfaceOfPage(NSString *page) {
    if (!page.length) return 0;
    if ([page isEqualToString:@"FEwhat_to_watch"]) return OVLSurfaceHome;
    if ([page hasPrefix:@"FEsubscriptions"]) return OVLSurfaceSubscriptions;
    if ([page hasPrefix:@"FElibrary"] || [page hasPrefix:@"FEhistory"] || [page hasPrefix:@"FEmy_"]) return OVLSurfaceLibrary;
    if ([page hasPrefix:@"FEshorts"]) return OVLSurfaceShorts;
    if ([page hasPrefix:@"UC"]) return OVLSurfaceChannel;
    return OVLSurfaceOther;
}

static id objectFrom(id target, NSString *name) {
    SEL sel = NSSelectorFromString(name);
    if (![target respondsToSelector:sel]) return nil;
    const char *type = [target methodSignatureForSelector:sel].methodReturnType;
    return type && type[0] == '@' ? ((id (*)(id, SEL))objc_msgSend)(target, sel) : nil;
}

static id storedObject(id target, const char *name) {
    Ivar ivar = class_getInstanceVariable(object_getClass(target), name);
    const char *type = ivar ? ivar_getTypeEncoding(ivar) : NULL;
    return type && type[0] == '@' ? object_getIvar(target, ivar) : nil;
}

// [unverified] property and variable names; the browse endpoint itself is [header].
static NSString *pageOf(UIViewController *c) {
    for (NSString *name in @[@"navEndpoint", @"navigationEndpoint"]) {
        id command = objectFrom(c, name) ?: storedObject(c, [@"_" stringByAppendingString:name].UTF8String);
        NSString *page = objectFrom(objectFrom(command, @"browseEndpoint"), @"browseId");
        if ([page isKindOfClass:NSString.class] && page.length) return page;
    }
    return nil;
}

static BOOL isAny(id object, NSArray<NSString *> *classes) {
    for (NSString *name in classes) {
        Class c = NSClassFromString(name);
        if (c && [object isKindOfClass:c]) return YES;
    }
    return NO;
}

OVLSurface OVLSurfaceOfController(UIViewController *controller, BOOL *inPanel) {
    if (inPanel) *inPanel = NO;
    for (UIViewController *c = controller; c; c = c.parentViewController) {
        // Class names in these two lists are [header].
        if (inPanel && isAny(c, @[@"YTEngagementPanelContainerViewController", @"YTMainAppEngagementPanelViewController", @"YTModuleEngagementPanelViewController"])) *inPanel = YES;
        if (isAny(c, @[@"YTReelPlayerViewController", @"YTReelPlayerViewControllerSub"])) return OVLSurfaceShorts;
        if (isAny(c, @[@"YTWatchNextResultsViewController", @"YTWatchViewController", @"YTWatchLayerViewController", @"YTNGWatchLayerViewController"])) return OVLSurfaceWatch;
        if ([NSStringFromClass(c.class) containsString:@"Search"]) return OVLSurfaceSearch; // [unverified]
        OVLSurface s = surfaceOfPage(pageOf(c));
        if (s) return s;
    }
    return 0;
}

// [header] class; the method is UIViewController's.
%hook YTInnerTubeCollectionViewController
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    BOOL panel = NO;
    OVLSurface s = OVLSurfaceOfController((UIViewController *)self, &panel);
    if (panel) return;
    if (s == OVLSurfaceWatch) setCover(s);
    else if (s != OVLSurfaceShorts) setBrowse(s);
}
%end

static void leaveShorts(void) { if (gCover == OVLSurfaceShorts) setCover(0); }

// [header] classes; the methods are UIViewController's. Which of the two is used depends on the app version.
%hook YTReelPlayerViewController
- (void)viewWillAppear:(BOOL)animated { %orig; setCover(OVLSurfaceShorts); }
- (void)viewDidDisappear:(BOOL)animated { %orig; leaveShorts(); }
%end
%hook YTReelPlayerViewControllerSub
- (void)viewWillAppear:(BOOL)animated { %orig; setCover(OVLSurfaceShorts); }
- (void)viewDidDisappear:(BOOL)animated { %orig; leaveShorts(); }
%end

// [header] The mini player leaves the page behind it in front.
%hook YTWatchMiniBarViewController
- (void)setVisible:(BOOL)visible {
    %orig;
    if (visible) { if (gCover == OVLSurfaceWatch) setCover(0); }
    else if (!gCover && OVLPlayer.shared.videoID && !OVLPlayer.shared.isShort) setCover(OVLSurfaceWatch);
}
%end

// [unverified] Tab switches, for tabs whose page controller is kept alive and does not reappear.
%hook YTPivotBarViewController
- (void)selectItemWithPivotIdentifier:(id)pivot {
    %orig;
    if ([pivot isKindOfClass:NSString.class]) setBrowse(surfaceOfPage(pivot));
}
%end

%ctor {
    [NSNotificationCenter.defaultCenter addObserverForName:OVLVideoChanged object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) {
        OVLPlayer *p = OVLPlayer.shared;
        if (p.videoID && !p.isShort) setCover(OVLSurfaceWatch);
        else if (!p.videoID && gCover == OVLSurfaceWatch) setCover(0);
    }];
    %init;
}
