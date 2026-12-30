// Hides or changes parts of the player's own overlay, and picks the miniplayer style.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <YouTubeHeader/YTColdConfig.h>
#import <YouTubeHeader/YTInlinePlayerBarContainerView.h>
#import <YouTubeHeader/YTMainAppControlsOverlayView.h>
#import <YouTubeHeader/YTMainAppVideoPlayerOverlayView.h>
#import <YouTubeHeader/YTMainAppVideoPlayerOverlayViewController.h>
#import <YouTubeHeader/YTRollingNumberView.h>
#import <YouTubeHeader/YTWatchMiniBarViewController.h>
#import "OVLPlayer.h"
#import "OVLSettings.h"

extern id OVLPlayerPart(id owner, NSString *name);

@interface YTAnnotationsViewController : UIViewController
@end
@interface YTRelatedVideosViewController : UIViewController
@end
@interface YTCreatorEndscreenView : UIView
@end
@interface YTInfoCardTeaserContainerView : UIView
@end
@interface YTInfoCardDarkTeaserContainerView : UIView
@end
@interface YTCinematicContainerView : UIView
@end

static void hidePart(id owner, NSString *name, NSString *setting) {
    if (!OVLBool(setting)) return;
    UIView *v = OVLPlayerPart(owner, name);
    if ([v isKindOfClass:UIView.class] && !v.hidden) v.hidden = YES;
}

#pragma mark - Buttons

static void hideControls(UIView *overlay) {
    hidePart(overlay, @"autonavSwitch", @"overlay_hide_autoplay");
    hidePart(overlay, @"closedCaptionsOrSubtitlesButton", @"overlay_hide_captions");
    hidePart(overlay, @"playbackRouteButton", @"overlay_hide_cast");
    hidePart(overlay, @"watchCollapseButton", @"overlay_hide_collapse");
    hidePart(overlay, @"previousButton", @"overlay_hide_prev_next");
    hidePart(overlay, @"nextButton", @"overlay_hide_prev_next");
}
%hook YTMainAppControlsOverlayView
// The hooks are [header]; the button names looked up in hideControls are [unverified] and skipped when absent.
- (void)layoutSubviews { %orig; hideControls(self); }
- (void)setOverlayVisible:(BOOL)visible { %orig; hideControls(self); }
// The two below stop the app from making room for the button at all. [unverified]
- (void)setAutoplaySwitchButtonRenderer:(id)renderer { if (!OVLBool(@"overlay_hide_autoplay")) %orig; }
- (void)setClosedCaptionsOrSubtitlesButtonAvailable:(BOOL)available { %orig(available && !OVLBool(@"overlay_hide_captions")); }
%end

#pragma mark - Progress bar

static void hideBarParts(YTInlinePlayerBarContainerView *bar) {
    // Every property here is [header]; which bar view exists depends on the app version.
    hidePart(bar, @"enterFullscreenButton", @"overlay_hide_fullscreen");
    hidePart(bar, @"exitFullscreenButton", @"overlay_hide_fullscreen");
    hidePart(bar, @"durationLabel", @"overlay_hide_time");
    hidePart(bar, @"timestampGestureView", @"overlay_hide_time");
    hidePart(bar, @"playerBar", @"overlay_hide_seekbar");
    hidePart(bar, @"segmentablePlayerBar", @"overlay_hide_seekbar");
    hidePart(OVLPlayerPart(bar, @"modularPlayerBar"), @"view", @"overlay_hide_seekbar");
}
%hook YTInlinePlayerBarContainerView
// UIKit method on a class in the headers. [header]
- (void)layoutSubviews { %orig; hideBarParts(self); }
// [header]
- (void)updateIconVisibilityAndLayout { %orig; hideBarParts(self); }
%end

#pragma mark - Cards, suggestions, watermark

// [unverified]
%hook YTCreatorEndscreenView
- (void)setHidden:(BOOL)hidden { %orig(hidden || OVLBool(@"overlay_hide_end_cards")); }
- (void)didMoveToWindow { %orig; if (OVLBool(@"overlay_hide_end_cards")) self.hidden = YES; }
%end
// [unverified]
%hook YTInfoCardTeaserContainerView
- (void)setHidden:(BOOL)hidden { %orig(hidden || OVLBool(@"overlay_hide_info_cards")); }
- (void)didMoveToWindow { %orig; if (OVLBool(@"overlay_hide_info_cards")) self.hidden = YES; }
%end
// [unverified]
%hook YTInfoCardDarkTeaserContainerView
- (void)setHidden:(BOOL)hidden { %orig(hidden || OVLBool(@"overlay_hide_info_cards")); }
- (void)didMoveToWindow { %orig; if (OVLBool(@"overlay_hide_info_cards")) self.hidden = YES; }
%end
// The strip of suggestions pulled up from the bottom in fullscreen. [unverified]
%hook YTRelatedVideosViewController
- (BOOL)isEnabled { return OVLBool(@"overlay_hide_related") ? NO : %orig; }
- (void)setEnabled:(BOOL)enabled { %orig(enabled && !OVLBool(@"overlay_hide_related")); }
%end
%hook YTMainAppVideoPlayerOverlayViewController
// [unverified]
- (BOOL)shouldShowAutonavEndscreen { return OVLBool(@"overlay_hide_next_preview") ? NO : %orig; }
%end
// [unverified]
%hook YTAnnotationsViewController
- (void)loadFeaturedChannelWatermark { if (!OVLBool(@"overlay_hide_watermark")) %orig; }
%end

#pragma mark - Shade behind the controls

static const void *kShadeKey = &kShadeKey;

%hook YTMainAppVideoPlayerOverlayView
// [unverified]
- (BOOL)isWatermarkEnabled { return OVLBool(@"overlay_hide_watermark") ? NO : %orig; }
// [unverified]
- (void)setInfoCardButtonHidden:(BOOL)hidden { %orig(hidden || OVLBool(@"overlay_hide_info_cards")); }
// [unverified]
- (void)setInfoCardButtonVisible:(BOOL)visible { %orig(visible && !OVLBool(@"overlay_hide_info_cards")); }
// Below 100% the app's shade is switched off and replaced by one with the chosen strength. [unverified]
- (void)setBackgroundVisible:(BOOL)visible isGradientBackground:(BOOL)gradient {
    NSInteger strength = OVLInt(@"overlay_opacity");
    UIView *shade = objc_getAssociatedObject(self, kShadeKey);
    if (strength >= 100) { [shade removeFromSuperview]; %orig; return; }
    %orig(NO, gradient);
    if (!shade) {
        shade = [UIView new];
        shade.backgroundColor = UIColor.blackColor;
        shade.userInteractionEnabled = NO;
        shade.alpha = 0;
        shade.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        objc_setAssociatedObject(self, kShadeKey, shade, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (shade.superview != self) { shade.frame = self.bounds; [self insertSubview:shade atIndex:0]; }
    [UIView animateWithDuration:0.2 animations:^{ shade.alpha = visible ? 0.6 * strength / 100 : 0; }];
}
%end

#pragma mark - Ambient glow

static __weak YTCinematicContainerView *gGlow;
static BOOL gGlowWanted; // what the app last asked for
static BOOL glowBlocked(void) { return OVLPlayer.shared.isFullscreen && OVLBool(@"player_no_fullscreen_glow"); }

// [unverified]
%hook YTCinematicContainerView
- (void)didMoveToWindow {
    %orig;
    if (gGlow != self) { gGlow = self; gGlowWanted = !self.hidden; }
}
- (void)setHidden:(BOOL)hidden {
    gGlow = self;
    gGlowWanted = !hidden;
    %orig(hidden || glowBlocked());
}
%end

#pragma mark - Counters

%hook YTRollingNumberView
// [header]
- (void)setUpdatedCount:(id)count updatedCountNumber:(id)number font:(id)font color:(id)color skipAnimation:(BOOL)skip {
    %orig(count, number, font, color, skip || OVLBool(@"player_no_rolling_numbers"));
}
// [header]
- (void)setUpdatedCount:(id)count updatedCountNumber:(id)number font:(id)font fontAttributes:(id)attributes color:(id)color skipAnimation:(BOOL)skip {
    %orig(count, number, font, attributes, color, skip || OVLBool(@"player_no_rolling_numbers"));
}
%end

#pragma mark - Miniplayer

%hook YTColdConfig
// [unverified]
- (BOOL)enableIosFloatingMiniplayer {
    NSString *style = OVLString(@"miniplayer_style");
    return [style isEqualToString:@"floating"] ? YES : [style isEqualToString:@"bar"] ? NO : %orig;
}
%end
%hook YTWatchMiniBarViewController
// Without its content the bar never appears, so closing the player ends playback. [unverified]
- (void)updateMiniBarPlayerStateFromRenderer { if (![OVLString(@"miniplayer_style") isEqualToString:@"off"]) %orig; }
%end

%ctor {
    @autoreleasepool {
        NSString *o = @"Overlay controls", *c = @"Overlay content", *m = @"Miniplayer";
        OVLAddBool(@"overlay_hide_autoplay", YES, OVLPagePlayer, o, @"Hide the autoplay switch", nil).needsRestart = YES;
        OVLAddBool(@"overlay_hide_captions", NO, OVLPagePlayer, o, @"Hide the captions button", nil).needsRestart = YES;
        OVLAddBool(@"overlay_hide_cast", YES, OVLPagePlayer, o, @"Hide the Cast button", nil).needsRestart = YES;
        OVLAddBool(@"overlay_hide_collapse", NO, OVLPagePlayer, o, @"Hide the minimise button", @"You can still swipe down.").needsRestart = YES;
        OVLAddBool(@"overlay_hide_fullscreen", NO, OVLPagePlayer, o, @"Hide the fullscreen button", @"You can still swipe up to enter and down to leave.").needsRestart = YES;
        OVLAddBool(@"overlay_hide_prev_next", NO, OVLPagePlayer, o, @"Hide the previous and next buttons", nil).needsRestart = YES;
        OVLAddBool(@"overlay_hide_time", NO, OVLPagePlayer, o, @"Hide the time", nil).needsRestart = YES;
        OVLAddBool(@"overlay_hide_seekbar", NO, OVLPagePlayer, o, @"Hide the progress bar", nil).needsRestart = YES;

        OVLAddNumber(@"overlay_opacity", OVLKindInt, 100, 0, 100, OVLPagePlayer, c, @"Shade behind the controls", @"Percent of the usual darkness. 0 is clear.");
        OVLAddBool(@"overlay_hide_end_cards", NO, OVLPagePlayer, c, @"Hide end cards", @"The creator's links over the last seconds.");
        OVLAddBool(@"overlay_hide_info_cards", NO, OVLPagePlayer, c, @"Hide info cards", nil);
        OVLAddBool(@"overlay_hide_next_preview", NO, OVLPagePlayer, c, @"Hide the up-next screen", @"The suggested video shown when one ends.");
        OVLAddBool(@"overlay_hide_related", NO, OVLPagePlayer, c, @"Hide suggestions in fullscreen", nil).needsRestart = YES;
        OVLAddBool(@"overlay_hide_watermark", YES, OVLPagePlayer, c, @"Hide the channel watermark", nil);
        OVLAddBool(@"player_no_fullscreen_glow", YES, OVLPagePlayer, c, @"No ambient glow in fullscreen", nil);
        OVLAddBool(@"player_no_rolling_numbers", NO, OVLPagePlayer, c, @"Do not animate counters", nil);

        OVLAddChoice(@"miniplayer_style", @"default", @[@"default", @"floating", @"bar", @"off"], @[@"YouTube's choice", @"Floating window", @"Bar at the bottom", @"None"],
                     OVLPagePlayer, m, @"Miniplayer style", nil).needsRestart = YES;

        %init;
        [NSNotificationCenter.defaultCenter addObserverForName:OVLFullscreenChanged object:nil queue:nil usingBlock:^(NSNotification *n) {
            YTCinematicContainerView *glow = gGlow;
            if (glow) glow.hidden = !gGlowWanted; // runs through setHidden: above, which applies the block
        }];
    }
}
