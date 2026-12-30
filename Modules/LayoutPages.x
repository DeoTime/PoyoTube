// Switches for whole pages and for things the app draws itself: search, channel tabs, the header logo, the comment
// box, the bar under Shorts. Each hook is skipped by the runtime if its class or method is missing.
#import "LayoutItem.h"
#import <objc/message.h>
#import <objc/runtime.h>

static NSString *const kMicrophone = @"layout.search.microphone", *const kShowMore = @"layout.search.showMore", *const kIdeas = @"layout.search.ideas",
    *const kNewVideos = @"layout.feed.newVideosPill", *const kDoodles = @"layout.feed.doodles",
    *const kTabs = @"layout.channel.tabs.on", *const kTabNames = @"layout.channel.tabs.names", *const kComposer = @"layout.comments.composerButtons",
    *const kShortsBar = @"layout.shorts.tabBar", *const kRelated = @"layout.player.related";

static id askFor(id target, SEL sel) { return [target respondsToSelector:sel] ? ((id (*)(id, SEL))objc_msgSend)(target, sel) : nil; }
static BOOL askWhether(id target, SEL sel) { return [target respondsToSelector:sel] && ((BOOL (*)(id, SEL))objc_msgSend)(target, sel); }

#pragma mark Search

// [21.51.1] The round button over the results. The one inside the search field has its own code.
%hook YTSearchResultsViewController
- (BOOL)shouldShowVoiceSearchButton { return POYOBool(kMicrophone) ? NO : %orig; }
%end

// Sections do not know their page, but the chain of responders above them leads to its controller.
static BOOL isInSearchResults(id section) {
    id at = section;
    for (int step = 0; at && step < 12; step++) {
        if ([at isKindOfClass:UIViewController.class]) return POYOSurfaceOfController(at, NULL) == POYOSurfaceSearch;
        at = askFor(at, @selector(parentResponder));
    }
    return NO;
}

// [21.51.1] A shelf that starts out folded.
%hook YTShelfExpandingBehavior
- (BOOL)shouldDisplayMoreButton {
    if (!POYOBool(kShowMore)) return %orig;
    static Ivar owner; static dispatch_once_t once;
    dispatch_once(&once, ^{
        Ivar found = class_getInstanceVariable(object_getClass(self), "_sectionController");
        const char *type = found ? ivar_getTypeEncoding(found) : NULL;
        if (type && type[0] == '@') owner = found;
    });
    return owner && isInSearchResults(object_getIvar(self, owner)) ? NO : %orig;
}
%end

@interface YTSearchViewControllerImpl : UIViewController // [21.51.1]
- (NSString *)query;
@end

// Before anything is typed, the list mixes earlier searches with ideas. Only what the user can delete, or what the
// app itself calls history, is an earlier search. A search for a person or a place can carry both kinds of mark, so the
// wider question is asked too.
static NSArray *withoutIdeas(NSArray *suggestions, YTSearchViewControllerImpl *page) {
    if (![suggestions isKindOfClass:NSArray.class] || !suggestions.count || !POYOBool(kIdeas)) return suggestions;
    if (![page respondsToSelector:@selector(query)] || page.query.length) return suggestions;
    return [suggestions filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(id suggestion, NSDictionary *unused) {
        if (![suggestion respondsToSelector:@selector(isFromSearchHistory)]) return YES;
        return askWhether(suggestion, @selector(isFromSearchHistory)) || askWhether(suggestion, @selector(isDeletable))
            || askWhether(suggestion, @selector(isFromSearchHistoryIncludingEntityMidTemporaryHack)) || askWhether(suggestion, @selector(isAiModeHistory));
    }]];
}

// [21.51.1] Either of these can be the one that fills the list. Filtering twice changes nothing.
%hook YTSearchViewControllerImpl
- (void)updateWithSuggestions:(id)suggestions shouldFillRefinements:(BOOL)refine { %orig(withoutIdeas(suggestions, self), refine); }
- (void)setSuggestions:(id)suggestions { %orig(withoutIdeas(suggestions, self)); }
%end

#pragma mark Feeds

// [21.51.1] The pill that floats over a feed when something newer is available. Taking one away is always let through.
%hook YTInnerTubeCollectionViewController
- (void)didReceiveShowContentPillAction:(id)action { if (!POYOBool(kNewVideos)) %orig; }
- (void)setContentPillRenderer:(id)renderer { if (!renderer || !POYOBool(kNewVideos)) %orig; }
%end

@interface YTHeaderLogoControllerImpl : NSObject // [21.51.1]
- (void)updateToDefaultLogo;
@end

// Main thread. busy: should the default logo ever be a doodle itself, it is let through instead of being refused forever.
static BOOL refuseDoodle(YTHeaderLogoControllerImpl *header) {
    static BOOL busy;
    if (busy || !POYOBool(kDoodles) || ![header respondsToSelector:@selector(updateToDefaultLogo)]) return NO;
    busy = YES;
    [header updateToDefaultLogo];
    busy = NO;
    return YES;
}

// [21.51.1] The app's name for a doodle is "yoodle". Only doodles are animated this way. ShellTheme.x, which replaces the
// logo altogether, hooks other methods of this class.
%hook YTHeaderLogoControllerImpl
- (void)updateLogoWithImage:(id)image needsRescaling:(BOOL)rescale withYoodle:(BOOL)doodle { if (!doodle || !refuseDoodle(self)) %orig; }
- (void)updateLogoWithLottieAnimation:(id)animation { if (!animation || !refuseDoodle(self)) %orig; }
%end

#pragma mark Channel tabs

// Fields of the tab messages; they are created at run time, so each one is asked for first.
@protocol POYOTabFields <NSObject>
- (NSMutableArray *)tabsArray;
- (id)tabRenderer;
- (NSString *)title;
- (BOOL)selected;
@end

static BOOL isOnChannelPage(UIViewController *tabs) {
    // During the first load the controller may not have a parent yet, but it knows who asked for it.
    for (UIViewController *c = tabs.parentViewController; c; c = c.parentViewController)
        if ([c respondsToSelector:@selector(isChannelPage)]) return askWhether(c, @selector(isChannelPage));
    id at = askFor(tabs, @selector(parentResponder));
    for (int step = 0; at && step < 4; step++, at = askFor(at, @selector(parentResponder)))
        if ([at respondsToSelector:@selector(isChannelPage)]) return askWhether(at, @selector(isChannelPage));
    return NO;
}

static BOOL isUnwantedTab(id wrapper, NSArray<NSString *> *names) {
    id<POYOTabFields> part = wrapper;
    id<POYOTabFields> tab = [part respondsToSelector:@selector(tabRenderer)] ? [part tabRenderer] : nil;
    if (![tab respondsToSelector:@selector(title)]) return NO;
    if ([tab respondsToSelector:@selector(selected)] && [tab selected]) return NO; // the page is about to open on it
    NSString *title = [tab title];
    if (![title isKindOfClass:NSString.class] || !title.length) return NO;
    title = [title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    for (NSString *name in names) if ([title localizedCaseInsensitiveCompare:name] == NSOrderedSame) return YES;
    return NO;
}

// The tab leaves the page's own list, so swiping cannot reach it either.
static void removeTabs(UIViewController *controller, id model) {
    if (!POYOBool(kTabs) || ![model respondsToSelector:@selector(tabsArray)]) return;
    NSArray *names = POYOLines(kTabNames);
    if (!names.count || !isOnChannelPage(controller)) return;
    NSMutableArray *tabs = [(id<POYOTabFields>)model tabsArray];
    if (![tabs isKindOfClass:NSMutableArray.class]) return;
    NSMutableIndexSet *drop = [[tabs indexesOfObjectsPassingTest:^BOOL(id tab, NSUInteger i, BOOL *stop) { return isUnwantedTab(tab, names); }] mutableCopy];
    if (drop.count && drop.count == tabs.count) [drop removeIndex:drop.firstIndex];
    if (drop.count) [tabs removeObjectsAtIndexes:drop];
}

// [21.51.1] These may call each other. A list that was shortened already stays as it is.
%hook YTTabsViewController
- (void)loadWithModel:(id)model { removeTabs((UIViewController *)self, model); %orig; }
- (void)loadWithDefaultModel:(id)model { removeTabs((UIViewController *)self, model); %orig; }
- (void)loadWithModel:(id)model reloadContentViewControllers:(BOOL)reload { removeTabs((UIViewController *)self, model); %orig; }
%end

#pragma mark Comment box

// [21.51.1] What the box is told about its buttons when it is built from templates.
%hook YTCommentComposerButtonStateEntityModel
- (BOOL)isTimestampButtonSupported { return POYOBool(kComposer) ? NO : %orig; }
- (BOOL)isEmojiPickerEnabled { return POYOBool(kComposer) ? NO : %orig; }
%end

// [21.51.1] The box the app draws itself. It has no timestamp button.
static void hideEmojiButton(id box) {
    if (!POYOBool(kComposer)) return;
    UIView *button = askFor(box, @selector(customEmojiButton));
    if ([button isKindOfClass:UIView.class]) button.hidden = YES;
}
%hook YTCreateCommentAccessoryView
- (void)updateCustomEmojiButton { %orig; hideEmojiButton(self); }
- (void)updateEmojiButton { %orig; hideEmojiButton(self); }
%end

#pragma mark Around the video

// [21.51.1] With the suggestions gone the end of the list is always in view, and the app would keep asking for more.
%hook YTWatchNextResultsViewController
- (BOOL)shouldAutoFillNextPageForScrollOffset:(double)offset inSectionIndex:(NSUInteger)section {
    BOOL panel = NO;
    // In a panel the suggestions stay, and so does the rest of the list.
    return POYOBool(kRelated) && POYOSurfaceOfController((UIViewController *)self, &panel) == POYOSurfaceWatch && !panel ? NO : %orig;
}
- (BOOL)showDonationCompanionShelf { return POYOBool(@"layout.player.fundraiser") ? NO : %orig; }
%end

// [21.51.1]
%hook YTMainAppVideoPlayerOverlayView
- (void)setTimedReactionAnimationOverlayVisible:(BOOL)visible { %orig(visible && !POYOBool(@"layout.player.reactions")); }
%end

#pragma mark Bar under Shorts

@interface YTReelWatchRootViewController : UIViewController // [21.51.1]
- (void)updatePivotBarVisibility;
@end

// On the Shorts tab itself nothing lies underneath, and without the bar there would be no way out of it.
static BOOL hidesTabBar(UIViewController *shorts) {
    if (!POYOBool(kShortsBar)) return NO;
    UIViewController *c = shorts;
    while (c.parentViewController && ![c.parentViewController isKindOfClass:UINavigationController.class]) c = c.parentViewController;
    NSArray *stack = ((UINavigationController *)c.parentViewController).viewControllers;
    return stack.count > 1 && stack.firstObject != c;
}

// Marks a Shorts page only while it is in front, so that the page under it gets its bar back when the user leaves. Each
// window can have one.
static char kInFront;
static void markFront(UIViewController *shorts, BOOL front) { objc_setAssociatedObject(shorts, &kInFront, front ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }

// [21.51.1]
%hook YTReelWatchRootViewController
- (BOOL)shouldHidePivotBar { return hidesTabBar(self) ? YES : %orig; }
- (BOOL)shouldShowPivotBar { return hidesTabBar(self) ? NO : %orig; }
- (void)setPivotBarVisible:(BOOL)visible { %orig(visible && !(objc_getAssociatedObject(self, &kInFront) && hidesTabBar(self))); }
- (void)viewWillAppear:(BOOL)animated { markFront(self, YES); %orig; }
- (void)viewWillDisappear:(BOOL)animated { markFront(self, NO); %orig; }
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    // The first question can come before this page is on the stack.
    if (hidesTabBar(self) && [self respondsToSelector:@selector(updatePivotBarVisibility)]) [self updatePivotBarVisibility];
}
%end

// [21.51.1] The app's own switch for asking the Shorts page about the bar.
%hook YTColdConfig
- (BOOL)immersiveWatchClientGlobalConfigIosEnableReelShouldHidePivotBar { return POYOBool(kShortsBar) ? YES : %orig; }
%end
// [21.51.1] The Shorts pages keep a copy of it from the first time it was asked for, which can be before the setting was changed.
%hook YTReelExperimentConfig
- (BOOL)reelShouldHidePivotBarEnabled { return POYOBool(kShortsBar) ? YES : %orig; }
%end

%ctor {
    NSString *entries = @"Entries", *search = @"Search page";
    POYOAddBool(kMicrophone, YES, POYOPageFeed, search, @"Remove floating microphone", @"The round button over search results. The microphone in the search field stays.");
    POYOAddBool(kShowMore, YES, POYOPageFeed, search, @"Remove \u201CShow more\u201D in results", @"Folded groups of results then stay folded.");
    POYOAddBool(kIdeas, YES, POYOPageFeed, search, @"Only earlier searches before typing", @"Removes YouTube\u2019s own ideas from the empty search page. Suggestions while typing stay.");
    POYOAddBool(kNewVideos, NO, POYOPageFeed, entries, @"Remove \u201CLatest videos\u201D pill", @"The button that floats over a feed. Pull down to refresh instead.");
    POYOAddBool(kDoodles, NO, POYOPageFeed, entries, @"Remove holiday logos", @"Keeps the ordinary YouTube logo on special days.");

    NSString *channel = @"Channel pages";
    POYOAddBool(kTabs, NO, POYOPageFeed, channel, @"Remove tabs by name", @"The tab a channel opens on always stays.");
    POYOAddString(kTabNames, POYOKindString, @"", POYOPageFeed, channel, @"Tabs to remove", @"One per line, written as the channel page shows them, for example Shorts or Posts.").dependsOn = kTabs;

    POYOAddBool(kShortsBar, NO, POYOPageShorts, @"While watching a Short", @"Remove the tab bar",
        @"For Shorts opened from another page. The Shorts tab keeps the bar, because there would be no other way to leave it.");
    %init;
}
