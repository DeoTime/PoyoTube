// Tabs, top bar and what the app opens with.
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <YouTubeHeader/YTCommandResponderEvent.h>
#import <YouTubeHeader/YTFrostedGlassView.h>
#import <YouTubeHeader/YTHeaderViewController.h>
#import <YouTubeHeader/YTICommand.h>
#import <YouTubeHeader/YTIBrowseRequest.h>
#import <YouTubeHeader/YTIGuideResponse.h>
#import <YouTubeHeader/YTIPivotBarRenderer.h>
#import <YouTubeHeader/YTPivotBarItemView.h>
#import <YouTubeHeader/YTQTMButton.h>
#import <YouTubeHeader/YTRightNavigationButtons.h>
#import "OVLSettings.h"
#import "OVLPlayer.h"

extern UIColor *OVLShellBackground(BOOL dark);           // ShellTheme.x; nil when the app's own background is kept
extern UIUserInterfaceStyle OVLShellStyle(UIView *view); // ShellTheme.x

@interface YTPivotBarView : UIView
@end
@interface YTPivotBarViewController : UIViewController
- (void)selectItemWithPivotIdentifier:(NSString *)identifier;
@end

#pragma mark - Tab model

static NSString *activityID(void) {
    Class request = %c(YTIBrowseRequest);
    NSString *value = [request respondsToSelector:@selector(browseIDForActivityTab)] ? [request browseIDForActivityTab] : nil;
    return value.length ? value : @"FEactivity";
}
static NSString *tokenForIdentifier(NSString *identifier) {
    if (!identifier.length) return nil;
    NSDictionary *tokens = @{@"FEwhat_to_watch": @"home", @"FEshorts": @"shorts", @"FEuploads": @"create", @"FEsubscriptions": @"subscriptions",
                             @"FElibrary": @"you", @"FEactivity": @"notifications", @"FEnotifications_inbox": @"notifications"};
    return tokens[identifier] ?: [identifier isEqualToString:activityID()] ? @"notifications" : nil;
}
NSString *OVLShellTabTitle(NSString *token) {
    return @{@"home": @"Home", @"shorts": @"Shorts", @"create": @"Create", @"notifications": @"Notifications",
             @"subscriptions": @"Subscriptions", @"you": @"You"}[token] ?: token;
}
// The saved order, with unknown entries dropped and missing ones added at the end.
NSArray<NSString *> *OVLShellTabOrder(void) {
    NSArray *all = @[@"home", @"shorts", @"create", @"notifications", @"subscriptions", @"you"];
    NSMutableOrderedSet *order = [NSMutableOrderedSet orderedSetWithArray:[OVLString(@"nav_tab_order") componentsSeparatedByString:@","]];
    [order intersectSet:[NSSet setWithArray:all]];
    [order addObjectsFromArray:all];
    return order.array;
}
static BOOL tabHidden(NSString *token) { return token && ![token isEqualToString:@"you"] && OVLBool([@"nav_hide_" stringByAppendingString:token]); }

static NSString *itemIdentifier(YTIPivotBarSupportedRenderers *item) {
    NSString *identifier = [item respondsToSelector:@selector(pivotBarItemRenderer)] ? [item pivotBarItemRenderer].pivotIdentifier : nil;
    if (!identifier.length && [item respondsToSelector:@selector(pivotBarIconOnlyItemRenderer)]) identifier = [item pivotBarIconOnlyItemRenderer].pivotIdentifier;
    return identifier;
}
static YTIPivotBarSupportedRenderers *notificationsItem(void) {
    Class bar = %c(YTIPivotBarRenderer); // [header]
    if (![bar respondsToSelector:@selector(pivotSupportedRenderersWithBrowseId:title:iconType:)]) return nil;
    return [bar pivotSupportedRenderersWithBrowseId:activityID() title:@"Notifications" iconType:YT_TAB_ACTIVITY];
}

// Safe to run more than once on the same renderer.
static void arrangeTabs(YTIPivotBarRenderer *bar) {
    if (![bar respondsToSelector:@selector(itemsArray)]) return;
    NSMutableArray<YTIPivotBarSupportedRenderers *> *items = [bar itemsArray];
    if (![items isKindOfClass:NSMutableArray.class] || !items.count) return;
    BOOL hasNotifications = NO;
    for (id item in items) if ([tokenForIdentifier(itemIdentifier(item)) isEqualToString:@"notifications"]) hasNotifications = YES;
    NSMutableArray *kept = [NSMutableArray new];
    for (YTIPivotBarSupportedRenderers *item in items) {
        YTIPivotBarSupportedRenderers *use = item;
        NSString *token = tokenForIdentifier(itemIdentifier(item));
        if ([token isEqualToString:@"create"] && !hasNotifications && OVLBool(@"nav_create_to_notifications")) {
            YTIPivotBarSupportedRenderers *swap = notificationsItem();
            if (swap) { use = swap; token = @"notifications"; hasNotifications = YES; }
        }
        if (!tabHidden(token)) [kept addObject:use];
    }
    if (!kept.count) return; // an empty bar would leave no way to navigate
    if (OVLString(@"nav_tab_order").length) {
        NSArray *order = OVLShellTabOrder();
        [kept sortWithOptions:NSSortStable usingComparator:^NSComparisonResult(id a, id b) {
            NSUInteger x = [order indexOfObject:tokenForIdentifier(itemIdentifier(a)) ?: @""], y = [order indexOfObject:tokenForIdentifier(itemIdentifier(b)) ?: @""];
            return x < y ? NSOrderedAscending : x > y ? NSOrderedDescending : NSOrderedSame;
        }];
    }
    [items setArray:kept];
}

static void arrangeGuide(YTIGuideResponse *response) {
    if (![response respondsToSelector:@selector(itemsArray)]) return;
    for (YTIGuideResponseSupportedRenderers *part in [response itemsArray])
        if ([part respondsToSelector:@selector(pivotBarRenderer)]) arrangeTabs([part pivotBarRenderer]);
}

#pragma mark - Views

static void collect(UIView *root, Class cls, int depth, NSMutableArray *out) {
    if (!cls || depth < 0) return;
    for (UIView *v in root.subviews) {
        if ([v isKindOfClass:cls]) [out addObject:v]; else collect(v, cls, depth - 1, out);
    }
}

// On an iPad the tabs are spread over the full width; this groups them in the middle.
static void gatherTabs(UIView *bar) {
    NSMutableArray<UIView *> *tabs = [NSMutableArray new];
    collect(bar, %c(YTPivotBarItemView), 3, tabs);
    UIView *host = tabs.firstObject.superview;
    [tabs filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(UIView *v, NSDictionary *b) { return !v.hidden && v.superview == host; }]];
    if (tabs.count < 2) return;
    [tabs sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) { return [@(CGRectGetMinX(a.frame)) compare:@(CGRectGetMinX(b.frame))]; }];
    CGFloat width = 0;
    for (UIView *v in tabs) width = MAX(width, CGRectGetWidth(v.frame));
    width = MIN(width, 104);
    CGFloat x = CGRectGetMidX(host.bounds) - width * tabs.count / 2;
    for (UIView *v in tabs) {
        CGRect f = v.frame;
        f.origin.x = x; f.size.width = width; x += width;
        v.frame = f;
    }
}

static const void *kStockColor = &kStockColor;
static void applyBarOpacity(UIView *bar) {
    BOOL dark = (OVLShellStyle(bar) ?: bar.traitCollection.userInterfaceStyle) == UIUserInterfaceStyleDark;
    BOOL opaque = OVLBool(dark ? @"nav_opaque_dark" : @"nav_opaque_light");
    id stock = objc_getAssociatedObject(bar, kStockColor);
    if (!opaque && !stock) return;
    NSMutableArray<UIView *> *glass = [NSMutableArray new];
    collect(bar, %c(YTFrostedGlassView), 3, glass); // [header]
    collect(bar, UIVisualEffectView.class, 3, glass);
    for (UIView *v in glass) v.hidden = opaque;
    if (opaque) {
        if (!stock) objc_setAssociatedObject(bar, kStockColor, bar.backgroundColor ?: NSNull.null, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        bar.backgroundColor = OVLShellBackground(dark) ?: (dark ? [UIColor colorWithWhite:0.06 alpha:1] : UIColor.whiteColor);
    } else {
        bar.backgroundColor = [stock isKindOfClass:UIColor.class] ? stock : nil;
        objc_setAssociatedObject(bar, kStockColor, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

static BOOL gGather;
static const void *kHiddenByUs = &kHiddenByUs;

%group Tabs
// [unverified] Where the tab list arrives from the server, before any bar or side rail built from it exists.
%hook YTGuideServiceCoordinator
- (void)handleResponse:(YTIGuideResponse *)response withCompletion:(id)completion { arrangeGuide(response); %orig; }
- (void)handleResponse:(YTIGuideResponse *)response error:(id)error completion:(id)completion { arrangeGuide(response); %orig; }
%end

// [unverified] class. Also covers a cached list.
%hook YTPivotBarView
- (void)setRenderer:(YTIPivotBarRenderer *)renderer { arrangeTabs(renderer); %orig; }
- (void)layoutSubviews {
    %orig;
    if (gGather) gatherTabs(self);
    applyBarOpacity(self);
}
// The method is [header] YTPageStyling; that the bar adopts it is [unverified].
- (void)pageStyleDidChange:(NSInteger)style { %orig; [self setNeedsLayout]; }
%end

// [header]
%hook YTPivotBarItemView
- (void)setRenderer:(YTIPivotBarItemRenderer *)renderer {
    %orig;
    // Backup for when neither list hook exists any more: the tab goes, though its gap stays.
    NSString *identifier = [renderer respondsToSelector:@selector(pivotIdentifier)] ? renderer.pivotIdentifier : nil;
    BOOL hide = tabHidden(tokenForIdentifier(identifier));
    if (hide || objc_getAssociatedObject(self, kHiddenByUs)) { // views are reused, so undo only what was done here
        self.hidden = hide;
        objc_setAssociatedObject(self, kHiddenByUs, hide ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (!OVLBool(@"nav_hide_labels") || ![self respondsToSelector:@selector(navigationButton)]) return;
    YTQTMButton *button = self.navigationButton;
    NSString *title = [button titleForState:UIControlStateNormal];
    if (!title.length) return;
    if (!button.accessibilityLabel.length) button.accessibilityLabel = title;
    button.showsLargeContentViewer = YES;
    button.largeContentTitle = title;
    [button setTitle:@"" forState:UIControlStateNormal];
    if ([button respondsToSelector:@selector(setSizeWithPaddingAndInsets:)]) button.sizeWithPaddingAndInsets = NO;
}
%end
%end

#pragma mark - Top bar

// The getters are [unverified]; the identifier search is the backup.
static UIView *topButton(UIView *bar, NSString *getter, NSString *fragment) {
    SEL sel = NSSelectorFromString(getter);
    id found = [bar respondsToSelector:sel] ? ((id (*)(id, SEL))objc_msgSend)(bar, sel) : nil;
    if ([found isKindOfClass:UIView.class]) return found;
    for (UIView *v in bar.subviews) if ([v.accessibilityIdentifier localizedCaseInsensitiveContainsString:fragment]) return v;
    return nil;
}
static UIView *searchButton(UIView *bar) { return topButton(bar, @"searchButton", @"search"); }
static void hideTopButtons(UIView *bar) {
    if (OVLBool(@"topbar_hide_search")) searchButton(bar).hidden = YES;
    if (OVLBool(@"topbar_hide_notifications")) topButton(bar, @"notificationButton", @"notification").hidden = YES;
    if (OVLBool(@"topbar_hide_create")) topButton(bar, @"creationButton", @"creat").hidden = YES;
}
static UIView *rightButtons(UIView *root) {
    NSMutableArray *found = [NSMutableArray new];
    collect(root, %c(YTRightNavigationButtons), 14, found); // [header]
    return found.firstObject;
}
static BOOL pressSearch(UIView *root) {
    UIView *bar = rightButtons(root), *button = bar ? searchButton(bar) : nil;
    if (![button isKindOfClass:UIControl.class]) return NO;
    [(UIControl *)button sendActionsForControlEvents:UIControlEventTouchUpInside];
    return YES;
}

static const void *kSearchField = &kSearchField;
static void layoutWideSearch(YTHeaderViewController *header) {
    UIView *root = header.view, *bar = rightButtons(root);
    UIButton *field = objc_getAssociatedObject(header, kSearchField);
    BOOL top = ![header respondsToSelector:@selector(isTopLevelPage)] || [header isTopLevelPage];
    CGFloat width = CGRectGetWidth(root.bounds);
    // Only where there is room beside the logo: a narrow Split View or Stage Manager window keeps the plain button.
    if (!OVLBool(@"topbar_wide_search") || !top || width < 600 || !bar.window || bar.hidden || !searchButton(bar)) { field.hidden = YES; return; }
    if (!field) {
        UIButtonConfiguration *look = UIButtonConfiguration.grayButtonConfiguration;
        look.title = @"Search";
        look.image = [UIImage systemImageNamed:@"magnifyingglass"];
        look.imagePadding = 8;
        look.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
        look.baseForegroundColor = UIColor.secondaryLabelColor;
        __weak YTHeaderViewController *weakHeader = header;
        field = [UIButton buttonWithConfiguration:look primaryAction:[UIAction actionWithHandler:^(UIAction *a) { pressSearch(weakHeader.view); }]];
        field.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
        field.pointerInteractionEnabled = YES;
        field.accessibilityLabel = @"Search YouTube";
        field.accessibilityTraits = UIAccessibilityTraitSearchField;
        [root addSubview:field];
        objc_setAssociatedObject(header, kSearchField, field, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGRect buttons = [bar convertRect:bar.bounds toView:root];
    CGFloat size = MIN(460, width * 0.45), height = 36;
    BOOL rtl = root.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat x = rtl ? CGRectGetMaxX(buttons) + 12 : CGRectGetMinX(buttons) - 12 - size;
    field.frame = CGRectMake(x, CGRectGetMidY(buttons) - height / 2, size, height);
    field.hidden = NO;
    field.overrideUserInterfaceStyle = OVLShellStyle(root);
    if (root.subviews.lastObject != field) [root bringSubviewToFront:field]; // reordering asks for another layout
}

%group TopBar
// [header] class; layoutSubviews is UIKit's. Hidden before layout as well, so the bar can close the gap.
%hook YTRightNavigationButtons
- (void)layoutSubviews { hideTopButtons(self); %orig; hideTopButtons(self); }
%end

// [header] class; viewDidLayoutSubviews is UIKit's.
%hook YTHeaderViewController
- (void)viewDidLayoutSubviews { %orig; layoutWideSearch(self); }
%end
%end

#pragma mark - Start page

static BOOL gLaunchedByLink;

static BOOL openPage(NSString *browseID, YTPivotBarViewController *from) {
    Class command = %c(YTICommand), event = %c(YTCommandResponderEvent); // [header]
    if (![command respondsToSelector:@selector(browseNavigationEndpointWithBrowseID:)]
        || ![event respondsToSelector:@selector(eventWithCommand:fromView:entry:sendClick:firstResponder:)]) return NO;
    YTICommand *go = [command browseNavigationEndpointWithBrowseID:browseID];
    if (!go) return NO;
    [[event eventWithCommand:go fromView:from.view entry:nil sendClick:NO firstResponder:from] send];
    return YES;
}
static void openStartPage(YTPivotBarViewController *bar) {
    NSString *page = OVLString(@"start_page");
    if (!page.length || !bar.viewIfLoaded.window || gLaunchedByLink || OVLPlayer.shared.videoID) return;
    BOOL opened;
    if ([page isEqualToString:@"search"]) opened = pressSearch(bar.view.window);
    else {
        if ([page isEqualToString:@"notifications"]) page = activityID();
        // Selecting a tab that was removed from the bar has no defined result, so those open as ordinary pages.
        BOOL isTab = [@[@"FEshorts", @"FEsubscriptions", @"FElibrary"] containsObject:page] && !tabHidden(tokenForIdentifier(page));
        opened = isTab && [bar respondsToSelector:@selector(selectItemWithPivotIdentifier:)];
        if (opened) [bar selectItemWithPivotIdentifier:page]; else opened = openPage(page, bar);
    }
    if (!opened) NSLog(@"[Overlook] start page %@ could not be opened", page);
}

%group StartPage
// [unverified] class; viewDidAppear: is UIKit's.
%hook YTPivotBarViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    static BOOL done; // once per launch, not per window
    if (done) return;
    done = YES;
    __weak YTPivotBarViewController *weakSelf = self;
    // The first feed and the top bar are still being put together at this point.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 2), dispatch_get_main_queue(), ^{ openStartPage(weakSelf); });
}
%end
%end

// [unverified] Decides at launch whether to go back into the Shorts player; nil means no.
%group ShortsResume
%hook YTShortsStartupCoordinator
- (id)evaluateResumeToShorts { return OVLBool(@"shorts_no_resume") ? nil : %orig; }
%end
%end

#pragma mark - Settings

%ctor {
    @autoreleasepool {
        NSString *page = OVLPageNavigation, *tabs = @"Tabs", *top = @"Top bar", *launch = @"When YouTube opens";
        OVLSetting *s;
#define RESTART(...) s = __VA_ARGS__; s.needsRestart = YES
        RESTART(OVLAddBool(@"nav_hide_home", NO, page, tabs, @"Remove Home", nil));
        RESTART(OVLAddBool(@"nav_hide_shorts", YES, page, tabs, @"Remove Shorts", nil));
        RESTART(OVLAddBool(@"nav_hide_create", YES, page, tabs, @"Remove Create", nil));
        RESTART(OVLAddBool(@"nav_hide_subscriptions", NO, page, tabs, @"Remove Subscriptions", nil));
        RESTART(OVLAddBool(@"nav_hide_notifications", NO, page, tabs, @"Remove Notifications", @"For accounts or settings that show Notifications as a tab."));
        // Off by default, unlike on a phone: the iPad top bar has room for its own notifications button.
        RESTART(OVLAddBool(@"nav_create_to_notifications", NO, page, tabs, @"Notifications instead of Create", @"Puts a Notifications tab where Create was. Create is not moved elsewhere."));
        RESTART(OVLAddString(@"nav_tab_order", OVLKindString, @"", page, tabs, @"Tab order", nil));
        RESTART(OVLAddBool(@"nav_hide_labels", NO, page, tabs, @"Icons only", @"Removes the names under the tabs. VoiceOver still reads them."));
        RESTART(OVLAddBool(@"nav_gather", NO, page, tabs, @"Keep tabs together", @"Groups the tabs in the middle of the bar instead of spreading them across the screen."));
        RESTART(OVLAddBool(@"nav_opaque_light", NO, page, tabs, @"Solid bar in light mode", @"No blur behind the tabs."));
        RESTART(OVLAddBool(@"nav_opaque_dark", NO, page, tabs, @"Solid bar in dark mode", @"No blur behind the tabs."));
        RESTART(OVLAddBool(@"topbar_hide_create", YES, page, top, @"No Create at the top", nil));
        RESTART(OVLAddBool(@"topbar_hide_notifications", NO, page, top, @"No Notifications at the top", nil));
        RESTART(OVLAddBool(@"topbar_hide_search", NO, page, top, @"No Search at the top", nil));
        RESTART(OVLAddBool(@"topbar_wide_search", NO, page, top, @"Wide search bar", @"Shows a full search field at the top when the window is wide enough."));
        // Page identifiers are the service's own. Tabs first, then feeds and lists, then topic channels.
        RESTART(OVLAddChoice(@"start_page", @"",
            @[@"", @"FEsubscriptions", @"FEshorts", @"FElibrary", @"search", @"notifications", @"FEhistory", @"VLWL", @"VLLL", @"FEplaylist_aggregation", @"FEclips",
              @"FEchannels", @"FEguide_builder", @"FEexplore", @"FEtrending", @"FEstorefront", @"UCtFRv9O2AHqOZjjynzrv-xg", @"UCrpQ4p1Ql_hG8rKXIKM1MOQ",
              @"UCOpNcN46UbXVtpKMrmU4Abg", @"UC4R8DWoMoI7CAwX8_LjQHig", @"UC-9-kyTW8ZkZNDHQJ6FgpwQ", @"UCYfdidRxbB8Qhf0Nx7ioOYw", @"UCkYQyvc_i9hXEo4xic9Hh2g",
              @"UCEgdi0XIXXZ-qJOFPf4JSKw", @"UCzuqhhs6NWbgTzMuM09WKDQ"],
            @[@"Home", @"Subscriptions", @"Shorts", @"You", @"Search", @"Notifications", @"History", @"Watch later", @"Liked videos", @"Playlists", @"Your clips",
              @"Subscribed channels", @"Find channels", @"Explore", @"Trending", @"Films", @"Learning", @"Fashion", @"Gaming", @"Live", @"Music", @"News", @"Shopping",
              @"Sport", @"Virtual reality"],
            page, launch, @"Start on", @"Skipped when a link or shortcut opened the app. Some pages are not offered in every country."));
        OVLAddBool(@"shorts_no_resume", NO, page, launch, @"Do not go back to Shorts", @"Opens the normal start page even if you left the app while watching Shorts.");
#undef RESTART
        gGather = OVLBool(@"nav_gather");
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidFinishLaunchingNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
            NSDictionary *why = note.userInfo;
            gLaunchedByLink = why[UIApplicationLaunchOptionsURLKey] || why[UIApplicationLaunchOptionsUserActivityDictionaryKey]
                || why[UIApplicationLaunchOptionsShortcutItemKey] || why[UIApplicationLaunchOptionsRemoteNotificationKey];
        }];
        %init(Tabs);
        %init(ShortsResume);
        if (OVLBool(@"topbar_hide_create") || OVLBool(@"topbar_hide_notifications") || OVLBool(@"topbar_hide_search") || OVLBool(@"topbar_wide_search")) {
            %init(TopBar);
        }
        if (OVLString(@"start_page").length) {
            %init(StartPage);
        }
    }
}
