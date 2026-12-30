// Keeps track of which part of the app is in front.
// List contents are judged by the controller that owns them, which stays right with several windows open. The
// shared value set here is for pieces that cannot be traced to a controller, and follows the most recent window.
#import "LayoutItem.h"
#import "POYOPlayer.h"
#import <objc/message.h>
#import <objc/runtime.h>
#import <YouTubeHeader/YTICommand.h>
#import <YouTubeHeader/YTIBrowseEndpoint.h>
#import <YouTubeHeader/YTInnerTubeCollectionViewController.h>
#import <YouTubeHeader/YTReelPlayerViewController.h>
#import <YouTubeHeader/YTReelPlayerViewControllerSub.h>
#import <YouTubeHeader/YTWatchMiniBarViewController.h>

static POYOSurface gBrowse = POYOSurfaceOther; // page behind the player
static POYOSurface gCover = 0;                // player in front of it, or 0
static BOOL gMini;                           // the player is reduced to the mini player

static void publish(void) { POYOSetCurrentSurface(gCover ?: gBrowse); }
static void setCover(POYOSurface s) { gCover = s; publish(); }
static void setBrowse(POYOSurface s) { if (s) { gBrowse = s; publish(); } }

static POYOSurface surfaceOfPage(NSString *page) {
    if (!page.length) return 0;
    if ([page isEqualToString:@"FEwhat_to_watch"]) return POYOSurfaceHome;
    if ([page hasPrefix:@"FEsubscriptions"]) return POYOSurfaceSubscriptions;
    if ([page hasPrefix:@"FElibrary"] || [page hasPrefix:@"FEhistory"] || [page hasPrefix:@"FEmy_"]) return POYOSurfaceLibrary;
    if ([page hasPrefix:@"FEshorts"]) return POYOSurfaceShorts;
    if ([page hasPrefix:@"UC"]) return POYOSurfaceChannel;
    return POYOSurfaceOther;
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

// [21.51.1] navigationEndpoint, its variable, and browseEndpoint. The other name is a fallback, and browseId is [header].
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

POYOSurface POYOSurfaceOfController(UIViewController *controller, BOOL *inPanel) {
    if (inPanel) *inPanel = NO;
    for (UIViewController *c = controller; c; c = c.parentViewController) {
        // [21.51.1] The container holds panels only and is a child of the page. Names that version lacks are for older ones.
        if (inPanel && isAny(c, @[@"YTEngagementPanelContainerViewController", @"YTEngagementPanelViewControllerImpl", @"YTMainAppEngagementPanelViewController", @"YTModuleEngagementPanelViewController"])) *inPanel = YES;
        // [21.51.1] The queue of a playlist or mix. The user chose it, so what is said about suggestions does not apply to it.
        if (inPanel && isAny(c, @[@"YTPlaylistPanelCollectionViewController"])) *inPanel = YES;
        if (isAny(c, @[@"YTReelPlayerViewController", @"YTReelPlayerViewControllerSub"])) return POYOSurfaceShorts;
        if (isAny(c, @[@"YTWatchNextResultsViewController", @"YTWatchViewController", @"YTWatchLayerViewController", @"YTNGWatchLayerViewController"])) return POYOSurfaceWatch;
        if ([NSStringFromClass(c.class) containsString:@"Search"]) return POYOSurfaceSearch; // YTSearchResultsViewController is [21.51.1]
        POYOSurface s = surfaceOfPage(pageOf(c));
        if (s) return s;
    }
    return 0;
}

// [21.51.1]
%hook YTInnerTubeCollectionViewController
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    BOOL panel = NO;
    POYOSurface s = POYOSurfaceOfController((UIViewController *)self, &panel);
    if (panel) return;
    if (s == POYOSurfaceWatch) { if (!gMini) setCover(s); }
    else if (s != POYOSurfaceShorts) setBrowse(s);
}
%end

// One Shorts player can open over another, and the lower one then disappears after the upper one has appeared.
static __weak id gShorts;
static void enterShorts(id player) { gShorts = player; setCover(POYOSurfaceShorts); }
static void leaveShorts(id player) {
    id front = gShorts;
    if (gCover == POYOSurfaceShorts && (!front || front == player)) setCover(0);
}

// [21.51.1] class; the methods are UIViewController's. The second class was used by older versions.
%hook YTReelPlayerViewController
- (void)viewWillAppear:(BOOL)animated { %orig; enterShorts(self); }
- (void)viewDidDisappear:(BOOL)animated { %orig; leaveShorts(self); }
%end
%hook YTReelPlayerViewControllerSub
- (void)viewWillAppear:(BOOL)animated { %orig; enterShorts(self); }
- (void)viewDidDisappear:(BOOL)animated { %orig; leaveShorts(self); }
%end

// The mini player leaves the page behind it in front.
static void miniPlayerChanged(BOOL visible) {
    gMini = visible;
    if (visible) { if (gCover == POYOSurfaceWatch) setCover(0); }
    else if (!gCover && POYOPlayer.shared.videoID && !POYOPlayer.shared.isShort) setCover(POYOSurfaceWatch);
}
// [21.51.1]
%hook YTWatchFloatingMiniplayerViewController
- (void)setVisible:(BOOL)visible { %orig; miniPlayerChanged(visible); }
%end
// Older versions.
%hook YTWatchMiniBarViewController
- (void)setVisible:(BOOL)visible { %orig; miniPlayerChanged(visible); }
%end

// [21.51.1] Tab switches, for tabs whose page controller is kept alive and does not reappear.
%hook YTPivotBarViewController
- (void)selectItemWithPivotIdentifier:(id)pivot {
    %orig;
    if ([pivot isKindOfClass:NSString.class]) setBrowse(surfaceOfPage(pivot));
}
%end

%ctor {
    [NSNotificationCenter.defaultCenter addObserverForName:POYOVideoChanged object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) {
        POYOPlayer *p = POYOPlayer.shared;
        if (!p.videoID) { gMini = NO; if (gCover == POYOSurfaceWatch) setCover(0); }
        else if (!p.isShort && !gMini) setCover(POYOSurfaceWatch); // the next video can start in the mini player
    }];
    %init;
}
