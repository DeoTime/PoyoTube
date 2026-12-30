// The small player: its style, size, shape, buttons and gestures. Class names and methods are [21.51.1] unless noted.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <YouTubeHeader/YTColdConfig.h>
#import <YouTubeHeader/YTWatchMiniBarViewController.h>
#import "POYOPlayer.h"
#import "POYOSettings.h"

extern id POYOPlayerPart(id owner, NSString *name);
extern BOOL POYOPlayerInPiP(void);

@interface YTAppWatchControllerImpl : NSObject
- (BOOL)isWatchCollapsed;
- (BOOL)hasActiveMDXSession;
@end
@interface YTWatchFloatingMiniplayerViewController : UIViewController
- (void)didTapClose;
@end
@interface YTWatchFloatingMiniplayerWithPersistentControlsView : UIView
@end
@interface YTWatchFloatingMiniplayerVideoView : UIView
@end
@interface YTWatchFloatingMiniplayerActionButtonView : UIView
@end
@interface YTMiniplayerLayerView : UIView
@end

#pragma mark - Style

// Newer versions have only the floating miniplayer: the class behind the bar is gone, so there the style cannot be chosen.
static BOOL hasMiniBar(void) { return %c(YTWatchMiniBarViewController) != nil; }

static BOOL staysPut(void) { return POYOBool(@"miniplayer_no_drag"); }
static BOOL noSideways(void) { return staysPut() || POYOBool(@"miniplayer_no_horizontal_drag"); }
static BOOL square(void) { return POYOBool(@"miniplayer_square"); }
static NSInteger chosenSize(void) { // 0 leaves it to the app
    NSInteger size = POYOInt(@"miniplayer_size");
    return size > 0 ? MIN(MAX(size, 120), 600) : 0;
}

%hook YTColdConfig
- (BOOL)enableIosFloatingMiniplayer {
    if (!hasMiniBar()) return %orig;
    NSString *style = POYOString(@"miniplayer_style");
    return [style isEqualToString:@"floating"] ? YES : [style isEqualToString:@"bar"] ? NO : %orig;
}
// Dragging sideways far enough parks the window at the edge of the screen.
- (BOOL)allowDockingForMiniplayer { return noSideways() ? NO : %orig; }
- (NSInteger)modernMiniplayerMinDefaultWidth { return chosenSize() ?: %orig; }
- (BOOL)canShowRoundedCornersForModernMiniplayer { return square() ? NO : %orig; }
- (BOOL)amsterdamIosTabletRoundMiniplayer { return square() ? NO : %orig; }
%end

// "None" presses the miniplayer's own close button as soon as the player has been minimised. That the button ends playback here too
// has not been tried on a device.
static BOOL canCloseMiniplayer(void) { // looks the methods up without waking the classes at launch
    Class watch = %c(YTAppWatchControllerImpl);
    return watch && class_getInstanceMethod(watch, @selector(handleWatchViewLayoutChangedFromLayout:toLayout:)) &&
        class_getInstanceMethod(watch, @selector(isWatchCollapsed)) && class_getInstanceMethod(%c(YTWatchFloatingMiniplayerViewController), @selector(didTapClose));
}
static void closeMiniplayer(YTAppWatchControllerImpl *watch) {
    if (![POYOString(@"miniplayer_style") isEqualToString:@"off"]) return;
    __weak YTAppWatchControllerImpl *weak = watch;
    dispatch_async(dispatch_get_main_queue(), ^{ // let the app finish its own transition first
        YTAppWatchControllerImpl *w = weak;
        if (![w respondsToSelector:@selector(isWatchCollapsed)] || ![w isWatchCollapsed] || POYOPlayerInPiP()) return;
        if ([w respondsToSelector:@selector(hasActiveMDXSession)] && [w hasActiveMDXSession]) return; // it is the remote control while casting
        id mini = POYOPlayerPart(POYOPlayerPart(w, @"watchLayerViewController"), @"miniBarViewController");
        if ([mini respondsToSelector:@selector(didTapClose)]) [(YTWatchFloatingMiniplayerViewController *)mini didTapClose];
    });
}
%hook YTAppWatchControllerImpl
- (void)handleWatchViewLayoutChangedFromLayout:(NSInteger)from toLayout:(NSInteger)to { %orig; if (from != to) closeMiniplayer(self); }
%end

#pragma mark - Size

// The app lays the window out from this value, then applies its own upper limit and the size chosen by pinching.
%hook YTWatchMiniplayerConstants
+ (double)minimumDefaultDimension {
    NSInteger size = chosenSize();
    return size ? (double)size : %orig;
}
%end

#pragma mark - Gestures

static BOOL mayBegin(UIGestureRecognizer *g, id pan, id pinch, id doubleTap) {
    if (!g) return YES;
    if (g == pinch || g == doubleTap) return POYOBool(@"miniplayer_resize");
    if (g != pan) return YES;
    if (staysPut()) return NO;
    if (!noSideways() || ![g isKindOfClass:UIPanGestureRecognizer.class]) return YES;
    CGPoint speed = [(UIPanGestureRecognizer *)g velocityInView:g.view];
    return fabs(speed.x) <= fabs(speed.y);
}

// Which of these classes moves the window depends on the configuration, so all of them are covered. Taps and the actions offered by
// VoiceOver are left alone.
%hook YTWatchFloatingMiniplayerViewController
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    return mayBegin(g, POYOPlayerPart(self, @"panGestureRecognizer"), POYOPlayerPart(self, @"pinchGestureRecognizer"),
                    POYOPlayerPart(self, @"doubleTapGestureRecognizer")) ? %orig : NO;
}
- (void)didPan:(id)g { if (!staysPut()) %orig; }
- (void)didPinch:(id)g { if (POYOBool(@"miniplayer_resize")) %orig; }
- (void)didDoubleTap:(id)g { if (POYOBool(@"miniplayer_resize")) %orig; }
%end
%hook YTMiniplayerLayerView
// UIKit method, inherited.
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    return mayBegin(g, POYOPlayerPart(self, @"miniplayerRepositioningPanGestureRecognizer"),
                    POYOPlayerPart(self, @"miniplayerResizePinchGestureRecognizer"), nil) ? %orig : NO;
}
- (void)didPanMiniplayer:(id)g { if (!staysPut()) %orig; }
- (void)didPinchMiniplayer:(id)g { if (POYOBool(@"miniplayer_resize")) %orig; }
%end
%hook YTWatchLayerViewController
- (void)didPanMiniplayer:(id)g { if (!staysPut()) %orig; }
- (void)didPinchMiniplayer:(id)g { if (POYOBool(@"miniplayer_resize")) %orig; }
%end
%hook YTWatchLayerView
- (void)didPanMiniplayer:(id)g { if (!staysPut()) %orig; }
- (void)didPinchMiniplayer:(id)g { if (POYOBool(@"miniplayer_resize")) %orig; }
%end

#pragma mark - Look

static NSHashTable<YTWatchFloatingMiniplayerWithPersistentControlsView *> *gMinis; // one per window of the app
static const void *kConcealedKey = &kConcealedKey;

// Hides a part and, once the setting is off again, brings back only what was hidden here.
static void conceal(UIView *v, BOOL hide) {
    if (![v isKindOfClass:UIView.class]) return;
    BOOL ours = objc_getAssociatedObject(v, kConcealedKey) != nil;
    if (hide && !v.hidden) {
        v.hidden = YES;
        objc_setAssociatedObject(v, kConcealedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    } else if (!hide && ours) {
        v.hidden = NO;
        objc_setAssociatedObject(v, kConcealedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}
static void makeSquare(UIView *v) {
    if (![v isKindOfClass:UIView.class]) return;
    v.layer.cornerRadius = 0;
    v.layer.mask = nil;
}
// The app fades the circle itself, so the strength goes to the drawing inside it.
static void tone(UIView *circle, CGFloat strength) {
    CALayer *shape = POYOPlayerPart(circle, @"circleLayer");
    UIView *glass = POYOPlayerPart(circle, @"frostedGlassView");
    if ([shape isKindOfClass:CALayer.class]) shape.opacity = (float)strength;
    if ([glass isKindOfClass:UIView.class]) glass.alpha = strength;
}
static void toneButton(id button, CGFloat strength) { tone(POYOPlayerPart(button, @"circularBackgroundView"), strength); }

static void style(YTWatchFloatingMiniplayerWithPersistentControlsView *mini) {
    BOOL voice = UIAccessibilityIsVoiceOverRunning(); // swiping the window away is no use there, so the buttons stay
    id close = POYOPlayerPart(mini, @"closeButton"), controls = POYOPlayerPart(mini, @"controlsView");
    // Without dragging, the close button is the only way to get rid of the window.
    BOOL noClose = POYOBool(@"miniplayer_hide_close") && !staysPut() && !voice;
    conceal(close, noClose);
    conceal(POYOPlayerPart(mini, @"closeButtonCircularBackgroundView"), noClose);
    BOOL noPlay = POYOBool(@"miniplayer_hide_play") && !voice;
    conceal(POYOPlayerPart(controls, @"playPauseButton"), noPlay);
    conceal(POYOPlayerPart(mini, @"actionButtonCircularBackgroundView"), noPlay);

    static BOOL toned;
    NSInteger percent = POYOInt(@"miniplayer_opacity");
    if (percent < 100 || toned) {
        toned = YES;
        CGFloat strength = MIN(MAX(percent, 0), 100) / 100.0;
        for (NSString *name in @[@"closeButtonCircularBackgroundView", @"actionButtonCircularBackgroundView"]) tone(POYOPlayerPart(mini, name), strength);
        toneButton(close, strength);
        for (NSString *name in @[@"playPauseButton", @"replayNextButton"]) toneButton(POYOPlayerPart(controls, name), strength);
    }
    if (square()) for (id v in @[mini, POYOPlayerPart(mini, @"contentView") ?: NSNull.null, POYOPlayerPart(mini, @"videoView") ?: NSNull.null]) makeSquare(v);
}

%hook YTWatchFloatingMiniplayerWithPersistentControlsView
// UIKit calls this for every new view, so it is also where the view is remembered.
- (void)didMoveToWindow { %orig; [gMinis addObject:self]; }
- (void)layoutSubviews { %orig; style(self); }
- (void)updateOverlayControlsAlpha { %orig; style(self); }
- (void)setPlayerControlsCircularBackgroundAnimatedHidden:(BOOL)hidden { %orig; style(self); }
- (void)togglePlayerControlsShouldHideCircularBackground:(BOOL)hide { %orig; style(self); }
- (void)maskMiniplayerView { %orig; style(self); }
- (void)setTitle:(id)title messagingText:(id)text showingPremiumBadge:(BOOL)badge { %orig(title, POYOBool(@"miniplayer_hide_subtext") ? nil : text, badge); }
%end
%hook YTWatchFloatingMiniplayerVideoView
- (void)layoutSubviews {
    %orig;
    if (!square()) return;
    makeSquare(self);
    makeSquare(POYOPlayerPart(self, @"playerView"));
    makeSquare(POYOPlayerPart(self, @"thumbnailView"));
}
%end

static void hideNext(UIView *controls) { conceal(POYOPlayerPart(controls, @"replayNextButton"), POYOBool(@"miniplayer_hide_next") && !UIAccessibilityIsVoiceOverRunning()); }
%hook YTWatchFloatingMiniplayerActionButtonView
- (void)layoutSubviews { %orig; hideNext(self); }
- (void)updateReplayNextButtonStyle { %orig; hideNext(self); }
- (void)setReplayNextButtonState:(NSInteger)state { %orig; hideNext(self); }
- (void)setTitle:(id)title byline:(id)byline showingPaidPromotion:(BOOL)promotion showingPremiumBadge:(BOOL)badge {
    %orig(title, POYOBool(@"miniplayer_hide_subtext") ? nil : byline, promotion, badge);
}
- (void)setByline:(id)byline animated:(BOOL)animated showingPremiumBadge:(BOOL)badge {
    %orig(POYOBool(@"miniplayer_hide_subtext") ? nil : byline, animated, badge);
}
%end
// The placeholder drawn while the text row under the picture loads.
%hook YTWatchFloatingMiniplayerControlsBarController
- (void)showMetapanelGhostCardWithTitle:(id)title subtitle:(id)subtitle { %orig(title, POYOBool(@"miniplayer_hide_subtext") ? nil : subtitle); }
%end

%ctor {
    @autoreleasepool {
        NSString *m = @"Miniplayer";
        BOOL styles = hasMiniBar(), closable = canCloseMiniplayer(), floating = %c(YTWatchFloatingMiniplayerWithPersistentControlsView) != nil;
        NSMutableArray *values = [NSMutableArray arrayWithObject:@"default"], *titles = [NSMutableArray arrayWithObject:@"YouTube's choice"];
        if (styles) { [values addObjectsFromArray:@[@"floating", @"bar"]]; [titles addObjectsFromArray:@[@"Floating window", @"Bar at the bottom"]]; }
        if (closable) { [values addObject:@"off"]; [titles addObject:@"None"]; }
        if (values.count > 1)
            POYOAddChoice(@"miniplayer_style", @"default", values, titles, POYOPagePlayer, m, styles ? @"Miniplayer style" : @"Miniplayer",
                         closable ? @"With None, minimising the player closes the video." : nil).needsRestart = styles;
        // Older versions lack this window, and with it everything below.
        if (floating) {
            POYOAddNumber(@"miniplayer_size", POYOKindInt, 0, 0, 600, POYOPagePlayer, m, @"Starting size", @"In points, from 120. 0 is YouTube's choice. Very large sizes are cut off by the app.").needsRestart = YES;
            POYOAddBool(@"miniplayer_resize", YES, POYOPagePlayer, m, @"Change its size with a pinch or double tap", nil);
            POYOAddBool(@"miniplayer_no_drag", NO, POYOPagePlayer, m, @"Do not move when dragged", @"Swiping it away stops working too. The close button remains.");
            POYOAddBool(@"miniplayer_no_horizontal_drag", NO, POYOPagePlayer, m, @"Ignore sideways drags", @"Also stops the window from being parked at the edge.");
            POYOAddBool(@"miniplayer_square", NO, POYOPagePlayer, m, @"Square corners", nil).needsRestart = YES;
            POYOAddNumber(@"miniplayer_opacity", POYOKindInt, 100, 0, 100, POYOPagePlayer, m, @"Circles behind the buttons", @"Percent of their usual strength. 0 is clear.");
            POYOAddBool(@"miniplayer_hide_close", NO, POYOPagePlayer, m, @"Hide the close button", @"Swipe the window away instead. The button stays while dragging is off, and with VoiceOver.");
            POYOAddBool(@"miniplayer_hide_play", NO, POYOPagePlayer, m, @"Hide the play button", @"It stays with VoiceOver.");
            POYOAddBool(@"miniplayer_hide_next", NO, POYOPagePlayer, m, @"Hide the next and replay button", @"It stays with VoiceOver.");
            POYOAddBool(@"miniplayer_hide_subtext", NO, POYOPagePlayer, m, @"Hide the second line of text", @"Applies from the next video. If YouTube sends both lines as one piece, they stay.");
        }

        gMinis = [NSHashTable weakObjectsHashTable];
        %init;
        void (^refresh)(void) = ^{
            for (UIView *mini in gMinis.allObjects) {
                [mini setNeedsLayout];
                [(UIView *)POYOPlayerPart(mini, @"controlsView") setNeedsLayout];
            }
        };
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserverForName:POYOSettingChanged object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) {
            NSString *key = n.userInfo[@"key"];
            if ([key isKindOfClass:NSString.class] && [key hasPrefix:@"miniplayer_"]) refresh();
        }];
        // Hidden buttons come back when VoiceOver starts.
        [center addObserverForName:UIAccessibilityVoiceOverStatusDidChangeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) { refresh(); }];
    }
}
