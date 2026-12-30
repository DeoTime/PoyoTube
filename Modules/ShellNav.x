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
#import "POYOSettings.h"
#import "POYOPlayer.h"
#import "ShellLog.h"

extern UIColor *POYOShellBackground(BOOL dark);           // ShellTheme.x; nil when the app's own background is kept
extern UIUserInterfaceStyle POYOShellStyle(UIView *view); // ShellTheme.x

// [21.51.1] everything declared here, with these types.
@interface YTPivotBarView : UIView
- (BOOL)isVertical;
- (NSInteger)pageStyle;
@end
@interface YTFloatingPivotBarView : UIView
@end
@interface YTPivotBarViewController : UIViewController
- (void)selectItemWithPivotIdentifier:(NSString *)identifier;
- (UIView *)pivotBarView;
@end
@interface YTPivotBarItemView (PoyoTubeShell)
- (BOOL)hideLabel;
- (void)setHideLabel:(BOOL)hide;
- (BOOL)selected;
- (UIView *)navigationButtonImageView;
@end
@interface YTHeaderView : UIView
@end
@interface YTHeaderViewController (PoyoTubeShell)
- (UIView *)headerView;
- (UIView *)rightNavigationButtons;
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
NSString *POYOShellTabTitle(NSString *token) {
    return @{@"home": @"Home", @"shorts": @"Shorts", @"create": @"Create", @"notifications": @"Notifications",
             @"subscriptions": @"Subscriptions", @"you": @"You"}[token] ?: token;
}
// The saved order, with unknown entries dropped and missing ones added at the end.
NSArray<NSString *> *POYOShellTabOrder(void) {
    NSArray *all = @[@"home", @"shorts", @"create", @"notifications", @"subscriptions", @"you"];
    NSMutableOrderedSet *order = [NSMutableOrderedSet orderedSetWithArray:[POYOString(@"nav_tab_order") componentsSeparatedByString:@","]];
    [order intersectSet:[NSSet setWithArray:all]];
    [order addObjectsFromArray:all];
    return order.array;
}
static BOOL tabHidden(NSString *token) { return token && ![token isEqualToString:@"you"] && POYOBool([@"nav_hide_" stringByAppendingString:token]); }

static NSString *itemIdentifier(YTIPivotBarSupportedRenderers *item) {
    NSString *identifier = [item respondsToSelector:@selector(pivotBarItemRenderer)] ? [item pivotBarItemRenderer].pivotIdentifier : nil;
    if (!identifier.length && [item respondsToSelector:@selector(pivotBarIconOnlyItemRenderer)]) identifier = [item pivotBarIconOnlyItemRenderer].pivotIdentifier;
    return identifier;
}
static YTIPivotBarSupportedRenderers *notificationsItem(void) {
    Class bar = %c(YTIPivotBarRenderer); // [21.51.1] the method below; the icon number is a 32-bit int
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
        if ([token isEqualToString:@"create"] && !hasNotifications && POYOBool(@"nav_create_to_notifications")) {
            YTIPivotBarSupportedRenderers *swap = notificationsItem();
            if (swap) { use = swap; token = @"notifications"; hasNotifications = YES; }
        }
        if (!tabHidden(token)) [kept addObject:use];
    }
    if (!kept.count) return; // an empty bar would leave no way to navigate
    if (POYOString(@"nav_tab_order").length) {
        NSArray *order = POYOShellTabOrder();
        [kept sortWithOptions:NSSortStable usingComparator:^NSComparisonResult(id a, id b) {
            NSUInteger x = [order indexOfObject:tokenForIdentifier(itemIdentifier(a)) ?: @""], y = [order indexOfObject:tokenForIdentifier(itemIdentifier(b)) ?: @""];
            return x < y ? NSOrderedAscending : x > y ? NSOrderedDescending : NSOrderedSame;
        }];
    }
    if (![kept isEqualToArray:items]) [items setArray:kept]; // a list already in use elsewhere is only touched when it has to be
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

// The same bar class doubles as the iPad's side rail, where the tabs are stacked. [21.51.1]
static BOOL isRail(UIView *bar) { return [bar respondsToSelector:@selector(isVertical)] && [(YTPivotBarView *)bar isVertical]; }

// On an iPad the tabs are spread over the full width; this groups them in the middle.
static void gatherTabs(UIView *bar) {
    if (isRail(bar)) return;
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

static BOOL barIsDark(UIView *bar) {
    // [21.51.1] The bar knows its own style, which differs from the app's while Shorts is open.
    if ([bar respondsToSelector:@selector(pageStyle)]) return [(YTPivotBarView *)bar pageStyle] == 1;
    return (POYOShellStyle(bar) ?: bar.traitCollection.userInterfaceStyle) == UIUserInterfaceStyleDark;
}

static const void *kStockColor = &kStockColor;
static void restoreColor(UIView *view) {
    id stock = objc_getAssociatedObject(view, kStockColor);
    if (!stock) return;
    view.backgroundColor = [stock isKindOfClass:UIColor.class] ? stock : nil;
    objc_setAssociatedObject(view, kStockColor, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void fillColor(UIView *view, BOOL dark) {
    if (!objc_getAssociatedObject(view, kStockColor))
        objc_setAssociatedObject(view, kStockColor, view.backgroundColor ?: NSNull.null, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    view.backgroundColor = POYOShellBackground(dark) ?: (dark ? [UIColor colorWithWhite:0.06 alpha:1] : UIColor.whiteColor);
}
static BOOL wantsSolid(BOOL dark) { return POYOBool(dark ? @"nav_opaque_dark" : @"nav_opaque_light"); }

static void hideGlass(UIView *bar, BOOL hide) {
    NSMutableArray<UIView *> *glass = [NSMutableArray new];
    collect(bar, %c(YTFrostedGlassView), 3, glass); // [21.51.1] class
    collect(bar, UIVisualEffectView.class, 3, glass);
    for (UIView *v in glass) {
        NSMutableArray *tabs = [NSMutableArray new];
        collect(v, %c(YTPivotBarItemView), 4, tabs);
        v.hidden = hide && !tabs.count; // never the tabs themselves, should a version place them on the glass
    }
}
static void undoBarOpacity(UIView *bar) {
    if (!objc_getAssociatedObject(bar, kStockColor)) return;
    hideGlass(bar, NO);
    restoreColor(bar);
}
static void applyBarOpacity(UIView *bar) {
    BOOL dark = barIsDark(bar);
    if (!wantsSolid(dark)) { undoBarOpacity(bar); return; }
    hideGlass(bar, YES);
    fillColor(bar, dark);
}
// The floating bar is a rounded pane inside a larger clear view, so the pane is filled rather than the view.
static void applyPaneOpacity(UIView *bar) {
    NSMutableArray<UIVisualEffectView *> *glass = [NSMutableArray new];
    collect(bar, UIVisualEffectView.class, 4, glass);
    UIVisualEffectView *pane = nil;
    CGFloat most = 0;
    for (UIVisualEffectView *v in glass) { // the marker behind the selected tab is a smaller one
        CGFloat area = CGRectGetWidth(v.bounds) * CGRectGetHeight(v.bounds);
        if (area > most) { most = area; pane = v; }
    }
    if (!pane) return;
    BOOL dark = barIsDark(bar);
    if (wantsSolid(dark)) fillColor(pane.contentView, dark); else restoreColor(pane.contentView);
}

// VoiceOver and the large content viewer still need the name that disappears.
static void stripLabel(YTPivotBarItemView *item) {
    if (![item respondsToSelector:@selector(navigationButton)]) return;
    YTQTMButton *button = item.navigationButton;
    NSString *title = [button titleForState:UIControlStateNormal];
    if (!title.length) return;
    NSString *spoken = button.accessibilityLabel; // may be worked out from the title, so it is stored even when there is one
    button.accessibilityLabel = spoken.length ? spoken : title;
    button.showsLargeContentViewer = YES;
    button.largeContentTitle = title;
    [button setTitle:@"" forState:UIControlStateNormal];
    if ([button respondsToSelector:@selector(setSizeWithPaddingAndInsets:)]) button.sizeWithPaddingAndInsets = NO; // [21.51.1]
}

// A short bounce of the icon. Only the layer that is on screen moves, so nothing has to be undone when the view is reused.
static void bounceIcon(YTPivotBarItemView *item) {
    if (!item.window || UIAccessibilityIsReduceMotionEnabled() || ![item respondsToSelector:@selector(navigationButtonImageView)]) return;
    UIView *icon = [item navigationButtonImageView];
    if (![icon isKindOfClass:UIView.class]) return;
    CAKeyframeAnimation *bounce = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];
    bounce.values = @[@1, @0.82, @1.12, @0.97, @1];
    bounce.keyTimes = @[@0, @0.25, @0.55, @0.8, @1];
    bounce.duration = 0.38;
    [icon.layer addAnimation:bounce forKey:@"poyotube.bounce"];
}

static BOOL gGather;
static const void *kHiddenByUs = &kHiddenByUs;

%group Tabs
// [21.51.1] Where the tab list arrives from the server, before any bar or side rail built from it exists.
// arrangeTabs() may see one list several times on its way to the screen; only the first time changes anything.
%hook YTGuideServiceCoordinatorImpl
- (void)handleResponse:(YTIGuideResponse *)response error:(id)error completion:(id)completion { arrangeGuide(response); %orig; }
- (void)setPivotBarRenderer:(YTIPivotBarRenderer *)renderer { arrangeTabs(renderer); %orig; }
%end
// [unverified] The same class in older versions.
%hook YTGuideServiceCoordinator
- (void)handleResponse:(YTIGuideResponse *)response withCompletion:(id)completion { arrangeGuide(response); %orig; }
- (void)handleResponse:(YTIGuideResponse *)response error:(id)error completion:(id)completion { arrangeGuide(response); %orig; }
%end

// [21.51.1] Also gets cached, offline and signed-out lists, whichever bar shows them.
%hook YTPivotBarViewController
- (void)setRenderer:(YTIPivotBarRenderer *)renderer { arrangeTabs(renderer); %orig; }
// [21.51.1] The floating bar has no method of its own for a change between light and dark, so it is laid out again.
- (void)setPageStyle:(NSInteger)style {
    %orig;
    UIView *bar = self.isViewLoaded && [self respondsToSelector:@selector(pivotBarView)] ? [self pivotBarView] : nil;
    if ([bar isKindOfClass:UIView.class]) [bar setNeedsLayout];
}
%end

// [21.51.1] The bar at the bottom, or the side rail when isVertical.
%hook YTPivotBarView
- (void)setRenderer:(YTIPivotBarRenderer *)renderer { arrangeTabs(renderer); %orig; }
- (void)layoutSubviews {
    %orig;
    if (gGather) gatherTabs(self);
    applyBarOpacity(self);
}
// [21.51.1] Runs on every change between light and dark. The app's colour goes back first, so that it is not mistaken later.
- (void)styleBackgroundColors { undoBarOpacity(self); %orig; applyBarOpacity(self); }
// [unverified] Older versions.
- (void)pageStyleDidChange:(NSInteger)style { %orig; [self setNeedsLayout]; }
%end

// [21.51.1] The floating bar. It centres its own tabs, so there is nothing to gather.
%hook YTFloatingPivotBarView
- (void)setRenderer:(YTIPivotBarRenderer *)renderer { arrangeTabs(renderer); %orig; }
- (void)layoutSubviews { %orig; applyPaneOpacity(self); }
%end

// [21.51.1]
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
    if (!POYOBool(@"nav_hide_labels")) return;
    stripLabel(self); // before the switch below, while the name is still there to be read
    if ([self respondsToSelector:@selector(setHideLabel:)] && [self respondsToSelector:@selector(hideLabel)] && !self.hideLabel) self.hideLabel = YES;
}
// [21.51.1] Also called when nothing changes, so the old state is asked first.
- (void)setSelected:(BOOL)selected {
    BOOL chosen = selected && POYOBool(@"nav_animate") && [self respondsToSelector:@selector(selected)] && ![self selected];
    %orig;
    if (chosen) bounceIcon(self);
}
// [21.51.1] Puts the name back, for example after the tab was selected.
- (void)updateTitleAndLayoutForRenderer { %orig; if (POYOBool(@"nav_hide_labels")) stripLabel(self); }
%end
%end

#pragma mark - Top bar

// The getters are [21.51.1]; the identifier search is the backup. The class also has a plusButton, which belongs to whatever page
// is open (a new playlist, for example) and is not the Create button.
static UIView *topButton(UIView *bar, NSString *getter, NSString *fragment) {
    SEL sel = NSSelectorFromString(getter);
    id found = [bar respondsToSelector:sel] ? ((id (*)(id, SEL))objc_msgSend)(bar, sel) : nil;
    if ([found isKindOfClass:UIView.class]) return found;
    for (UIView *v in bar.subviews) if ([v.accessibilityIdentifier localizedCaseInsensitiveContainsString:fragment]) return v;
    return nil;
}
static UIView *searchButton(UIView *bar) { return topButton(bar, @"searchButton", @"search"); }
static void hideTopButtons(UIView *bar) {
    if (POYOBool(@"topbar_hide_search")) searchButton(bar).hidden = YES;
    if (POYOBool(@"topbar_hide_notifications")) topButton(bar, @"notificationButton", @"notification").hidden = YES;
    if (POYOBool(@"topbar_hide_create")) topButton(bar, @"creationButton", @"creat").hidden = YES;
}
static UIView *rightButtons(UIView *root) {
    NSMutableArray *found = [NSMutableArray new];
    collect(root, %c(YTRightNavigationButtons), 24, found); // [21.51.1]
    for (UIView *bar in found) if (bar.window && !bar.hidden && searchButton(bar)) return bar;
    return found.firstObject;
}
static BOOL pressSearch(UIView *root) {
    UIView *bar = rightButtons(root), *button = bar ? searchButton(bar) : nil;
    if (![button isKindOfClass:UIControl.class]) return NO;
    [(UIControl *)button sendActionsForControlEvents:UIControlEventTouchUpInside];
    return YES;
}

// [21.51.1] The visible bar is a YTHeaderView that its controller is given from outside, so it need not be inside header.view.
static UIView *headerBar(YTHeaderViewController *header) {
    UIView *bar = [header respondsToSelector:@selector(headerView)] ? [header headerView] : nil;
    return [bar isKindOfClass:UIView.class] ? bar : nil;
}
static NSMapTable<UIView *, YTHeaderViewController *> *headers(void) { // main thread only
    static NSMapTable *all;
    if (!all) all = [NSMapTable weakToWeakObjectsMapTable];
    return all;
}
static void noteHeader(YTHeaderViewController *header) {
    UIView *bar = headerBar(header);
    if (!bar || [headers() objectForKey:bar] == header) return;
    [headers() setObject:header forKey:bar];
    [bar setNeedsLayout];
}

static const void *kSearchField = &kSearchField;
static void layoutWideSearch(YTHeaderViewController *header) {
    UIView *root = headerBar(header) ?: header.view, *bar = nil;
    if ([header respondsToSelector:@selector(rightNavigationButtons)]) bar = [header rightNavigationButtons]; // [21.51.1]
    if (![bar isKindOfClass:UIView.class] || ![bar isDescendantOfView:root]) bar = rightButtons(root);
    UIButton *field = objc_getAssociatedObject(header, kSearchField);
    BOOL top = ![header respondsToSelector:@selector(isTopLevelPage)] || [header isTopLevelPage];
    CGFloat width = CGRectGetWidth(root.bounds);
    // Only where there is room beside the logo: a narrow Split View or Stage Manager window keeps the plain button.
    if (!POYOBool(@"topbar_wide_search") || !top || width < 600 || !bar.window || bar.hidden || !searchButton(bar)) { field.hidden = YES; return; }
    if (!field) {
        UIButtonConfiguration *look = UIButtonConfiguration.grayButtonConfiguration;
        look.title = @"Search";
        look.image = [UIImage systemImageNamed:@"magnifyingglass"];
        look.imagePadding = 8;
        look.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
        look.baseForegroundColor = UIColor.secondaryLabelColor;
        __weak YTHeaderViewController *weakHeader = header;
        field = [UIButton buttonWithConfiguration:look primaryAction:[UIAction actionWithHandler:^(UIAction *a) { YTHeaderViewController *h = weakHeader; if (h) pressSearch(headerBar(h) ?: h.view); }]];
        field.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
        field.pointerInteractionEnabled = YES;
        field.accessibilityLabel = @"Search YouTube";
        field.accessibilityTraits = UIAccessibilityTraitSearchField;
        objc_setAssociatedObject(header, kSearchField, field, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    // Only when it appears: moving it on every layout would ask for the next one.
    if (field.superview != root) [root addSubview:field]; else if (field.hidden) [root bringSubviewToFront:field];
    CGRect buttons = [bar convertRect:bar.bounds toView:root];
    CGFloat size = MIN(460, width * 0.45), height = 36;
    BOOL rtl = root.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat x = rtl ? CGRectGetMaxX(buttons) + 12 : CGRectGetMinX(buttons) - 12 - size;
    field.frame = CGRectMake(x, CGRectGetMidY(buttons) - height / 2, size, height);
    field.hidden = NO;
    field.overrideUserInterfaceStyle = POYOShellStyle(root);
}

%group TopBar
// [21.51.1] Hidden before layout as well, so the bar can close the gap.
%hook YTRightNavigationButtons
- (void)layoutSubviews { hideTopButtons(self); %orig; hideTopButtons(self); }
%end

// [21.51.1] class and the first two methods; viewDidLayoutSubviews is UIKit's.
%hook YTHeaderViewController
- (void)setHeaderView:(UIView *)view { %orig; noteHeader(self); }
- (void)viewDidAppear:(BOOL)animated { %orig; noteHeader(self); }
- (void)viewDidLayoutSubviews {
    %orig;
    if (headerBar(self)) noteHeader(self); else layoutWideSearch(self); // the second case is for older versions
}
%end
// [21.51.1]
%hook YTHeaderView
- (void)layoutSubviews {
    %orig;
    YTHeaderViewController *header = [headers() objectForKey:self];
    if (header) layoutWideSearch(header);
}
%end
%end

// iPadOS draws no background behind the clock and battery. What shows there is the app's own bar, which can be frosted glass. With
// these answers it is drawn in a plain colour up to the edge. What the app then does with its older bar is [unverified].
static void turnOffFrostedFlags(void) {
    // [21.51.1] Each exists as mainAppCoreClient<Name> on the main object, and with a small first letter on its helper.
    for (NSString *name in @[@"EnableModernIaFrostedTopBar", @"EnableGlobalFrostedTopBar", @"EnableHomeFrostedTopBar", @"EnableSearchFrostedTopBar",
                             @"EnableHistoryFrostedTopBar", @"EnableSelectiveFrostedTopBar", @"EnableAdaptiveFrostedTopBar",
                             @"EnableFrostedTopBarTransparentFallback", @"IosEnableE2eFrostedTopBarYoutab"]) {
        NSString *small = [[name substringToIndex:1].lowercaseString stringByAppendingString:[name substringFromIndex:1]];
        BOOL found = POYOShellForceFlag(@"YTColdConfig", [@"mainAppCoreClient" stringByAppendingString:name], NO);
        found |= POYOShellForceFlag(@"YTColdConfigMainAppCoreClientImpl", small, NO);
        if (!found) POYOShellLog(@"Flag not in this version: %@", name);
    }
}
%group SolidTop
// [21.51.1] everything in this group
%hook YTHeaderView
- (BOOL)frostedTopBarEnabled { return NO; }
- (BOOL)optInToFrostedTopBar { return NO; }
- (void)setOptInToFrostedTopBar:(BOOL)on { %orig(NO); }
%end
%hook YTHeaderContentComboView
- (BOOL)frostedTopBarEnabled { return NO; }
- (BOOL)optInToFrostedTopBar { return NO; }
- (void)setOptInToFrostedTopBar:(BOOL)on { %orig(NO); }
%end
%hook YTSubheaderContainerView
- (BOOL)frostedTopBarEnabled { return NO; }
- (BOOL)frostedSubheaderEnabled { return NO; }
- (BOOL)optInToFrostedTopBar { return NO; }
- (void)setOptInToFrostedTopBar:(BOOL)on { %orig(NO); }
%end
%hook YTHeaderContentComboViewController
- (BOOL)modernIaFrostedTopBarEnabled { return NO; }
- (BOOL)optInToFrostedTopBar { return NO; }
%end
// Rows right below the bar. One that still expected glass behind it would stay clear and let the page show through.
%hook YTVariableHeightHeaderView
- (BOOL)optInToFrostedTopBar { return NO; }
- (void)setOptInToFrostedTopBar:(BOOL)on { %orig(NO); }
%end
%hook YTTabTitlesView
- (BOOL)optInToFrostedTopBar { return NO; }
- (void)setOptInToFrostedTopBar:(BOOL)on { %orig(NO); }
%end
%hook YTHomeTabTitlesView
- (BOOL)optInToFrostedTopBar { return NO; }
- (void)setOptInToFrostedTopBar:(BOOL)on { %orig(NO); }
%end
%end

#pragma mark - Start page

static BOOL gLaunchedByLink; // or came back to the front because of one

static BOOL openPage(NSString *browseID, YTPivotBarViewController *from) {
    Class command = %c(YTICommand), event = %c(YTCommandResponderEvent); // [21.51.1] both methods below
    if (![command respondsToSelector:@selector(browseNavigationEndpointWithBrowseID:)]
        || ![event respondsToSelector:@selector(eventWithCommand:fromView:entry:sendClick:firstResponder:)]) return NO;
    YTICommand *go = [command browseNavigationEndpointWithBrowseID:browseID];
    if (!go) return NO;
    [[event eventWithCommand:go fromView:from.view entry:nil sendClick:NO firstResponder:from] send];
    return YES;
}
static void openStartPage(YTPivotBarViewController *bar) {
    NSString *page = POYOString(@"start_page");
    if (!page.length || !bar.viewIfLoaded.window || gLaunchedByLink || POYOPlayer.shared.videoID) return;
    BOOL opened;
    if ([page isEqualToString:@"search"]) opened = pressSearch(bar.view.window);
    else {
        if ([page isEqualToString:@"notifications"]) page = activityID();
        // Selecting a tab that was removed from the bar has no defined result, so those open as ordinary pages.
        BOOL isTab = [@[@"FEshorts", @"FEsubscriptions", @"FElibrary"] containsObject:page] && !tabHidden(tokenForIdentifier(page));
        opened = isTab && [bar respondsToSelector:@selector(selectItemWithPivotIdentifier:)];
        if (opened) [bar selectItemWithPivotIdentifier:page]; else opened = openPage(page, bar);
    }
    if (opened) POYOShellLog(@"Start page opened: %@", page); else POYOShellError(@"the start page %@ could not be opened", page);
}

// The app uses scenes, so what opened it is told to the scene; the launch options of the app itself stay empty.
static void noteSceneLaunch(UISceneConnectionOptions *options) {
    SEL tapped = NSSelectorFromString(@"notificationResponse"); // UIKit
    if (options.URLContexts.count || options.userActivities.count || options.shortcutItem
        || ([options respondsToSelector:tapped] && ((id (*)(id, SEL))objc_msgSend)(options, tapped))) gLaunchedByLink = YES;
}

// Opening a page that is already there would add a second copy to the back history, or throw away how far down the user was.
static BOOL showsPage(UIViewController *controller, NSString *page, int depth) {
    if (depth < 0 || !controller.viewIfLoaded.window || controller.view.hidden) return NO;
    SEL name = NSSelectorFromString(@"browseIdentifier"); // [21.51.1] on YTBrowseViewController; that it is the page's own ID is [unverified]
    id now = [controller respondsToSelector:name] ? ((id (*)(id, SEL))objc_msgSend)(controller, name) : nil;
    if ([now isKindOfClass:NSString.class] && [now isEqualToString:page]) return YES;
    for (UIViewController *child in controller.childViewControllers) if (showsPage(child, page, depth - 1)) return YES;
    return NO;
}
// Back from the background, not just from Control Centre or the app switcher.
static void openStartPageAgain(YTPivotBarViewController *bar) {
    UIWindow *window = bar.viewIfLoaded.window;
    NSString *page = POYOString(@"start_page");
    if (!window || window.windowScene.activationState != UISceneActivationStateForegroundActive || window.rootViewController.presentedViewController) return;
    if (showsPage(window.rootViewController, [page isEqualToString:@"notifications"] ? activityID() : page, 12)) return;
    openStartPage(bar);
}
static const void *kWasAway = &kWasAway;

%group StartPage
// [21.51.1] Both classes have it, and one may pass the call on to the other. Noting the same launch twice is harmless.
%hook YTSceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options { noteSceneLaunch(options); %orig; }
// [21.51.1] The same for an app that was already running. The mark is taken away when it goes to the background again.
- (void)scene:(UIScene *)scene openURLContexts:(NSSet *)contexts { gLaunchedByLink = YES; %orig; }
- (void)scene:(UIScene *)scene continueUserActivity:(NSUserActivity *)activity { gLaunchedByLink = YES; %orig; }
- (void)windowScene:(UIWindowScene *)scene performActionForShortcutItem:(id)item completionHandler:(void (^)(BOOL))completion { gLaunchedByLink = YES; %orig; }
%end
%hook YTAppDelegate
- (void)userNotificationCenter:(id)center didReceiveNotificationResponse:(id)response withCompletionHandler:(void (^)(void))completion { gLaunchedByLink = YES; %orig; } // [21.51.1]
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options { noteSceneLaunch(options); %orig; }
%end
// [21.51.1]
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
// [21.51.1] Both are told to every window's bar.
- (void)appDidEnterBackground {
    %orig;
    gLaunchedByLink = NO;
    objc_setAssociatedObject(self, kWasAway, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
- (void)appDidBecomeActive {
    %orig;
    if (!objc_getAssociatedObject(self, kWasAway)) return;
    objc_setAssociatedObject(self, kWasAway, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!POYOBool(@"start_page_always")) return;
    __weak YTPivotBarViewController *weakSelf = self;
    // A link that woke the app may be delivered a moment after this.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 7 * NSEC_PER_SEC / 10), dispatch_get_main_queue(), ^{ openStartPageAgain(weakSelf); });
}
%end
%end

// Decides at launch whether to go back into the Shorts player and returns how; that nil means no is [unverified].
%group ShortsResume
// [21.51.1]
%hook YTShortsStartupCoordinatorImpl
- (id)evaluateResumeToShorts { return POYOBool(@"shorts_no_resume") ? nil : %orig; }
%end
// [unverified] The same class in older versions.
%hook YTShortsStartupCoordinator
- (id)evaluateResumeToShorts { return POYOBool(@"shorts_no_resume") ? nil : %orig; }
%end
%end

#pragma mark - Settings

%ctor {
    @autoreleasepool {
        NSString *page = POYOPageNavigation, *tabs = @"Tabs", *top = @"Top bar", *launch = @"When YouTube opens";
        POYOSetting *s;
#define RESTART(...) s = __VA_ARGS__; s.needsRestart = YES
        RESTART(POYOAddBool(@"nav_hide_home", NO, page, tabs, @"Remove Home", nil));
        RESTART(POYOAddBool(@"nav_hide_shorts", YES, page, tabs, @"Remove Shorts", nil));
        RESTART(POYOAddBool(@"nav_hide_create", YES, page, tabs, @"Remove Create", nil));
        RESTART(POYOAddBool(@"nav_hide_subscriptions", NO, page, tabs, @"Remove Subscriptions", nil));
        RESTART(POYOAddBool(@"nav_hide_notifications", NO, page, tabs, @"Remove Notifications", @"For accounts or settings that show Notifications as a tab."));
        // Off by default, unlike on a phone: the iPad top bar has room for its own notifications button.
        RESTART(POYOAddBool(@"nav_create_to_notifications", NO, page, tabs, @"Notifications instead of Create", @"Puts a Notifications tab where Create was. Create is not moved elsewhere."));
        RESTART(POYOAddString(@"nav_tab_order", POYOKindString, @"", page, tabs, @"Tab order", nil));
        RESTART(POYOAddBool(@"nav_hide_labels", NO, page, tabs, @"Icons only", @"Removes the names under the tabs. VoiceOver still reads them."));
        RESTART(POYOAddBool(@"nav_gather", NO, page, tabs, @"Keep tabs together", @"Groups the tabs in the middle of the bar instead of spreading them across the screen. Changes nothing while YouTube shows them at the side or in a floating bar."));
        POYOAddBool(@"nav_animate", NO, page, tabs, @"Animate tabs", @"The icon bounces when you choose a tab. Follows Reduce Motion.");
        RESTART(POYOAddBool(@"nav_opaque_light", NO, page, tabs, @"Solid bar in light mode", @"No blur behind the tabs."));
        RESTART(POYOAddBool(@"nav_opaque_dark", NO, page, tabs, @"Solid bar in dark mode", @"No blur behind the tabs."));
        RESTART(POYOAddBool(@"topbar_hide_create", YES, page, top, @"No Create at the top", nil));
        RESTART(POYOAddBool(@"topbar_hide_notifications", NO, page, top, @"No Notifications at the top", nil));
        RESTART(POYOAddBool(@"topbar_hide_search", NO, page, top, @"No Search at the top", nil));
        RESTART(POYOAddBool(@"topbar_wide_search", NO, page, top, @"Wide search bar", @"Shows a full search field at the top when the window is wide enough."));
        RESTART(POYOAddBool(@"topbar_solid", NO, page, top, @"Solid top bar", @"A plain colour behind the clock and battery and the buttons below them, instead of blurred content."));
        // Page identifiers are the service's own. Tabs first, then feeds and lists, then topic channels.
        RESTART(POYOAddChoice(@"start_page", @"",
            @[@"", @"FEsubscriptions", @"FEshorts", @"FElibrary", @"search", @"notifications", @"FEhistory", @"VLWL", @"VLLL", @"FEplaylist_aggregation", @"FEclips",
              @"FEchannels", @"FEguide_builder", @"FEexplore", @"FEtrending", @"FEstorefront", @"UCtFRv9O2AHqOZjjynzrv-xg", @"UCrpQ4p1Ql_hG8rKXIKM1MOQ",
              @"UCOpNcN46UbXVtpKMrmU4Abg", @"UC4R8DWoMoI7CAwX8_LjQHig", @"UC-9-kyTW8ZkZNDHQJ6FgpwQ", @"UCYfdidRxbB8Qhf0Nx7ioOYw", @"UCkYQyvc_i9hXEo4xic9Hh2g",
              @"UCEgdi0XIXXZ-qJOFPf4JSKw", @"UCzuqhhs6NWbgTzMuM09WKDQ"],
            @[@"Home", @"Subscriptions", @"Shorts", @"You", @"Search", @"Notifications", @"History", @"Watch later", @"Liked videos", @"Playlists", @"Your clips",
              @"Subscribed channels", @"Find channels", @"Explore", @"Trending", @"Films", @"Learning", @"Fashion", @"Gaming", @"Live", @"Music", @"News", @"Shopping",
              @"Sport", @"Virtual reality"],
            page, launch, @"Start on", @"Skipped when a link or shortcut opened the app. Some pages are not offered in every country."));
        POYOAddBool(@"start_page_always", NO, page, launch, @"Also when you come back", @"Opens the page above every time YouTube returns from the background, unless a video is open. Needs a page other than Home.");
        POYOAddBool(@"shorts_no_resume", NO, page, launch, @"Do not go back to Shorts", @"Opens the normal start page even if you left the app while watching Shorts.");
#undef RESTART
        gGather = POYOBool(@"nav_gather");
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidFinishLaunchingNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
            NSDictionary *why = note.userInfo;
            if (why[UIApplicationLaunchOptionsURLKey] || why[UIApplicationLaunchOptionsUserActivityDictionaryKey]
                || why[UIApplicationLaunchOptionsShortcutItemKey] || why[UIApplicationLaunchOptionsRemoteNotificationKey]) gLaunchedByLink = YES;
        }];
        %init(Tabs);
        %init(ShortsResume);
        if (POYOBool(@"topbar_hide_create") || POYOBool(@"topbar_hide_notifications") || POYOBool(@"topbar_hide_search") || POYOBool(@"topbar_wide_search")) {
            %init(TopBar);
        }
        if (POYOBool(@"topbar_solid")) {
            turnOffFrostedFlags();
            %init(SolidTop);
        }
        if (POYOString(@"start_page").length) {
            %init(StartPage);
        }
    }
}
