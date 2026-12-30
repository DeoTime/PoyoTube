// Hides or changes parts of the player's own overlay, and adjusts its bar.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <YouTubeHeader/YTAutonavEndscreenController.h>
#import <YouTubeHeader/YTColdConfig.h>
#import <YouTubeHeader/YTInlinePlayerBarContainerView.h>
#import <YouTubeHeader/YTMainAppControlsOverlayView.h>
#import <YouTubeHeader/YTMainAppVideoPlayerOverlayView.h>
#import <YouTubeHeader/YTMainAppVideoPlayerOverlayViewController.h>
#import <YouTubeHeader/YTRollingNumberView.h>
#import "LayoutItem.h"
#import "POYOPlayer.h"
#import "POYOSettings.h"

extern id POYOPlayerPart(id owner, NSString *name);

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
@interface YTFullscreenEngagementOverlayController : NSObject
@end
@interface YTModularPlayerBarView (POYOPlayer)
- (void)setProgressBarDecorationViewHeight:(double)height;
@end
@interface YTAutonavEndscreenController (POYOPlayer)
- (BOOL)isAutonavEnabled;
@end

static void hidePart(id owner, NSString *name, NSString *setting) {
    if (!POYOBool(setting)) return;
    UIView *v = POYOPlayerPart(owner, name);
    if ([v isKindOfClass:UIView.class] && !v.hidden) v.hidden = YES;
}

#pragma mark - Buttons

static void hideControls(UIView *overlay) {
    hidePart(overlay, @"autonavSwitch", @"overlay_hide_autoplay");
    hidePart(overlay, @"closedCaptionsOrSubtitlesButton", @"overlay_hide_captions");
    hidePart(overlay, @"captionsButtonView", @"overlay_hide_captions"); // its replacement in some configurations
    hidePart(overlay, @"playbackRouteButton", @"overlay_hide_cast");
    hidePart(overlay, @"watchCollapseButton", @"overlay_hide_collapse");
    for (NSString *name in @[@"previousButtonView", @"nextButtonView", @"previousButtonViewFrostedGlassView", @"nextButtonViewFrostedGlassView",
                             @"previousButton", @"nextButton"]) // the last two are from older versions
        hidePart(overlay, name, @"overlay_hide_prev_next");
}

// The round glass behind play, previous and next. Only what it draws is removed: the view may hold the button or its icon. [21.51.1]
static void clearGlass(UIView *overlay) {
    if (!POYOBool(@"overlay_hide_button_glass")) return;
    for (NSString *name in @[@"playPauseButtonFrostedGlassView", @"previousButtonViewFrostedGlassView", @"nextButtonViewFrostedGlassView"]) {
        id glass = POYOPlayerPart(overlay, name);
        UIVisualEffectView *blur = POYOPlayerPart(glass, @"blurEffectView");
        if ([blur isKindOfClass:UIVisualEffectView.class] && blur.effect) blur.effect = nil;
        UIView *tint = POYOPlayerPart(glass, @"overlayView");
        if (![tint isKindOfClass:UIView.class]) continue;
        if (tint.subviews.count) tint.backgroundColor = UIColor.clearColor; else if (!tint.hidden) tint.hidden = YES;
    }
}

// The title over the video. LayoutRules.x owns this setting and removes the title's template; this keeps its place in the overlay empty
// too, so that the setting also works if the title is ever drawn another way. [21.51.1]
static NSString *const kHideTitle = @"layout.player.title";

static void adjustControls(UIView *overlay) {
    hideControls(overlay);
    clearGlass(overlay);
    hidePart(overlay, @"titleView", kHideTitle);
}
%hook YTMainAppControlsOverlayView
// [21.51.1] for the hooks and, unless noted, for the names in hideControls. Names that are absent are skipped.
- (void)layoutSubviews { %orig; adjustControls(self); }
- (void)setOverlayVisible:(BOOL)visible { %orig; adjustControls(self); }
- (BOOL)titleViewHidden { return POYOBool(kHideTitle) ? YES : %orig; }
- (void)updateTitleViewHidden { %orig; hidePart(self, @"titleView", kHideTitle); }
// These stop the app from making room for the button at all. [21.51.1]
- (void)setAutoplaySwitchButtonRenderer:(id)renderer { if (!POYOBool(@"overlay_hide_autoplay")) %orig; }
- (void)setClosedCaptionsOrSubtitlesButtonAvailable:(BOOL)available { %orig(available && !POYOBool(@"overlay_hide_captions")); }
- (void)setWatchCollapseButtonAvailable:(BOOL)available { %orig(available && !POYOBool(@"overlay_hide_collapse")); }
- (void)setPreviousButtonHidden:(BOOL)hidden { %orig(hidden || POYOBool(@"overlay_hide_prev_next")); }
- (void)setNextButtonHidden:(BOOL)hidden { %orig(hidden || POYOBool(@"overlay_hide_prev_next")); }
%end

#pragma mark - Progress bar

static void hideBarParts(YTInlinePlayerBarContainerView *bar) {
    // [21.51.1]
    hidePart(bar, @"enterExitFullscreenButton", @"overlay_hide_fullscreen");
    hidePart(bar, @"timestampGestureView", @"overlay_hide_time");
    hidePart(bar, @"currentTimeLabel", @"overlay_hide_time");
    hidePart(POYOPlayerPart(bar, @"modularPlayerBar"), @"view", @"overlay_hide_seekbar");
    // Older versions. [header]
    hidePart(bar, @"enterFullscreenButton", @"overlay_hide_fullscreen");
    hidePart(bar, @"exitFullscreenButton", @"overlay_hide_fullscreen");
    hidePart(bar, @"durationLabel", @"overlay_hide_time");
    hidePart(bar, @"playerBar", @"overlay_hide_seekbar");
    hidePart(bar, @"segmentablePlayerBar", @"overlay_hide_seekbar");
}
%hook YTInlinePlayerBarContainerView
// [21.51.1]
- (void)layoutSubviews { %orig; hideBarParts(self); }
- (void)updateIconVisibilityAndLayout { %orig; hideBarParts(self); }
// These can show a part again without a new layout.
- (void)updateTimeLabels { %orig; hideBarParts(self); }
- (void)updatePlayerBarVisibility { %orig; hideBarParts(self); }
- (void)updatePlayerBarViewVisibility { %orig; hideBarParts(self); }
- (BOOL)canShowFullscreenButton { return POYOBool(@"overlay_hide_fullscreen") ? NO : %orig; }
%end

// A thicker bar in fullscreen. The app sets the height now and then, so its last request is kept and applied again when fullscreen
// begins or ends. [21.51.1]
static NSHashTable<YTModularPlayerBarView *> *gBars;
static const void *kBarHeightKey = &kBarHeightKey;
static double barHeight(double asked) { return POYOPlayer.shared.isFullscreen && POYOBool(@"player_large_bar") ? asked * 2 : asked; }
static void refreshBars(void) {
    for (YTModularPlayerBarView *bar in gBars.allObjects) {
        NSNumber *asked = objc_getAssociatedObject(bar, kBarHeightKey);
        if (!asked) continue;
        [bar setProgressBarDecorationViewHeight:asked.doubleValue]; // runs through the hook below
        [bar setNeedsLayout];
    }
}
%hook YTModularPlayerBarView
- (void)setProgressBarDecorationViewHeight:(double)height {
    objc_setAssociatedObject(self, kBarHeightKey, @(height), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!gBars) gBars = [NSHashTable weakObjectsHashTable];
    [gBars addObject:self];
    %orig(barHeight(height));
}
%end

// The film strip for exact seeking, opened by dragging up from the bar. Ordinary scrubbing does not pass through here. [21.51.1]
%hook YTColdConfig
- (BOOL)ablateIosFineScrubbing { return POYOBool(@"player_no_fine_scrubber") ? YES : %orig; }
%end
%hook YTFineScrubberController
- (BOOL)isAvailable { return POYOBool(@"player_no_fine_scrubber") ? NO : %orig; }
%end
%hook YTPlayerBarController
- (BOOL)canShowFineScrubber { return POYOBool(@"player_no_fine_scrubber") ? NO : %orig; }
- (void)didPanOnFineScrubberEntryPointWithRecognizer:(id)recognizer { if (!POYOBool(@"player_no_fine_scrubber")) %orig; }
%end

#pragma mark - Cards, suggestions, watermark

// Cards for the creator's shop are told apart by where their picture comes from; a shop card with another picture stays.
static BOOL isShopCard(id element) {
    id renderer = POYOPlayerPart(element, @"endscreenElementRenderer");
    NSData *data = POYOPlayerPart(renderer, @"data");
    if (![data isKindOfClass:NSData.class] || !data.length) return NO;
    NSData *sign = [@"gstatic.com/shopping" dataUsingEncoding:NSUTF8StringEncoding];
    return [data rangeOfData:sign options:0 range:NSMakeRange(0, data.length)].location != NSNotFound;
}

// UIKit methods, inherited; the class is in [21.51.1].
%hook YTCreatorEndscreenView
- (void)setHidden:(BOOL)hidden { %orig(hidden || POYOBool(@"overlay_hide_end_cards")); }
- (void)didMoveToWindow { %orig; if (POYOBool(@"overlay_hide_end_cards")) self.hidden = YES; }
- (void)addEndscreenElementView:(id)element { if (!POYOBool(@"overlay_hide_shop_cards") || !isShopCard(element)) %orig; } // [21.51.1]
%end
// As above. This view also holds the info card button. [21.51.1]
%hook YTInfoCardTeaserContainerView
- (void)setHidden:(BOOL)hidden { %orig(hidden || POYOBool(@"overlay_hide_info_cards")); }
- (void)didMoveToWindow { %orig; if (POYOBool(@"overlay_hide_info_cards")) self.hidden = YES; }
%end
// [21.51.1]
%hook YTInfoCardDarkTeaserContainerView
- (void)setHidden:(BOOL)hidden { %orig(hidden || POYOBool(@"overlay_hide_info_cards")); }
- (void)didMoveToWindow { %orig; if (POYOBool(@"overlay_hide_info_cards")) self.hidden = YES; }
%end
// The strip of suggestions pulled up from the bottom in fullscreen. [21.51.1]
%hook YTRelatedVideosViewController
- (BOOL)isEnabled { return POYOBool(@"overlay_hide_related") ? NO : %orig; }
- (void)setEnabled:(BOOL)enabled { %orig(enabled && !POYOBool(@"overlay_hide_related")); }
- (void)showRelatedVideosIfEnabled { if (!POYOBool(@"overlay_hide_related")) %orig; }
%end
// [21.51.1]
%hook YTFullscreenEngagementOverlayController
- (void)setRelatedVideosVisible:(BOOL)visible { %orig(visible && !POYOBool(@"overlay_hide_related")); }
- (void)setRelatedVideosPeekingEnabled:(BOOL)enabled { %orig(enabled && !POYOBool(@"overlay_hide_related")); }
%end

// With autoplay on, the up-next screen also carries the countdown, so by default it is only removed while autoplay is off.
static BOOL blocksUpNext(id overlayController) {
    if (!POYOBool(@"overlay_hide_next_preview")) return NO;
    if (!POYOBool(@"overlay_next_autoplay_keeps")) return YES;
    YTAutonavEndscreenController *autoplay = POYOPlayerPart(overlayController, @"autonavEndscreenController"); // [21.51.1]
    return ![autoplay respondsToSelector:@selector(isAutonavEnabled)] || ![autoplay isAutonavEnabled];
}
%hook YTMainAppVideoPlayerOverlayViewController
// [21.51.1]
- (BOOL)shouldShowAutonavEndscreen { return blocksUpNext(self) ? NO : %orig; }
- (BOOL)shouldEnableRelatedVideos { return POYOBool(@"overlay_hide_related") ? NO : %orig; }
%end
// [21.51.1]
%hook YTAnnotationsViewController
- (void)loadFeaturedChannelWatermark { if (!POYOBool(@"overlay_hide_watermark")) %orig; }
%end

#pragma mark - Shade behind the controls

static const void *kShadeKey = &kShadeKey;

%hook YTMainAppVideoPlayerOverlayView
// [21.51.1]
- (BOOL)isWatermarkEnabled { return POYOBool(@"overlay_hide_watermark") ? NO : %orig; }
// [21.51.1]
- (void)setAutonavPreviewViewVisible:(BOOL)visible { %orig(visible && !POYOBool(@"overlay_hide_autoplay_preview")); }
- (void)updateAutonavPreviewView { %orig; hidePart(self, @"autonavPreviewView", @"overlay_hide_autoplay_preview"); }
- (BOOL)shouldHideTitleView { return POYOBool(kHideTitle) ? YES : %orig; }
// [21.51.1]
- (void)setInfoCardTeaserVisible:(BOOL)visible { %orig(visible && !POYOBool(@"overlay_hide_info_cards")); }
// Older versions, which had the button in this view. [unverified]
- (void)setInfoCardButtonHidden:(BOOL)hidden { %orig(hidden || POYOBool(@"overlay_hide_info_cards")); }
- (void)setInfoCardButtonVisible:(BOOL)visible { %orig(visible && !POYOBool(@"overlay_hide_info_cards")); }
// Below 100% the app's shade is switched off and replaced by one with the chosen strength. [21.51.1]
- (void)setBackgroundVisible:(BOOL)visible isGradientBackground:(BOOL)gradient {
    NSInteger strength = POYOInt(@"overlay_opacity");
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
static BOOL glowBlocked(void) { return POYOPlayer.shared.isFullscreen && POYOBool(@"player_no_fullscreen_glow"); }

// [21.51.1] setHidden: is inherited from UIKit.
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

#pragma mark - Watched line on thumbnails

// Thumbnails drawn from templates are handled by the rule registered below, the app's own by this. [21.51.1]
%hook YTVideoThumbnailView
- (void)setPercentDurationWatched:(NSInteger)percent { %orig(POYOBool(@"thumbnail_hide_progress") ? 0 : percent); }
%end

#pragma mark - Counters

%hook YTRollingNumberView
// Older versions. [header]
- (void)setUpdatedCount:(id)count updatedCountNumber:(id)number font:(id)font color:(id)color skipAnimation:(BOOL)skip {
    %orig(count, number, font, color, skip || POYOBool(@"player_no_rolling_numbers"));
}
// [21.51.1]
- (void)setUpdatedCount:(id)count updatedCountNumber:(id)number rollFromCount:(id)from rollFromCountNumber:(id)fromNumber font:(id)font fontAttributes:(id)attributes color:(id)color skipAnimation:(BOOL)skip {
    %orig(count, number, from, fromNumber, font, attributes, color, skip || POYOBool(@"player_no_rolling_numbers"));
}
// [21.51.1]
- (void)setUpdatedCount:(id)count updatedCountNumber:(id)number font:(id)font fontAttributes:(id)attributes color:(id)color skipAnimation:(BOOL)skip {
    %orig(count, number, font, attributes, color, skip || POYOBool(@"player_no_rolling_numbers"));
}
%end

%ctor {
    @autoreleasepool {
        NSString *o = @"Overlay controls", *c = @"Overlay content";
        POYOAddBool(@"overlay_hide_autoplay", YES, POYOPagePlayer, o, @"Hide the autoplay switch", nil).needsRestart = YES;
        POYOAddBool(@"overlay_hide_captions", NO, POYOPagePlayer, o, @"Hide the captions button", nil).needsRestart = YES;
        POYOAddBool(@"overlay_hide_cast", YES, POYOPagePlayer, o, @"Hide the Cast button", nil).needsRestart = YES;
        POYOAddBool(@"overlay_hide_collapse", NO, POYOPagePlayer, o, @"Hide the minimise button", @"You can still swipe down.").needsRestart = YES;
        POYOAddBool(@"overlay_hide_fullscreen", NO, POYOPagePlayer, o, @"Hide the fullscreen button", @"You can still swipe up to enter and down to leave.").needsRestart = YES;
        POYOAddBool(@"overlay_hide_prev_next", NO, POYOPagePlayer, o, @"Hide the previous and next buttons", nil).needsRestart = YES;
        POYOAddBool(@"overlay_hide_time", NO, POYOPagePlayer, o, @"Hide the time", nil).needsRestart = YES;
        POYOAddBool(@"overlay_hide_seekbar", NO, POYOPagePlayer, o, @"Hide the progress bar", nil).needsRestart = YES;
        POYOAddBool(@"player_large_bar", NO, POYOPagePlayer, o, @"Thicker progress bar in fullscreen", nil);
        POYOAddBool(@"player_no_fine_scrubber", NO, POYOPagePlayer, o, @"No film strip when seeking", @"Dragging up from the progress bar no longer opens the strip for exact seeking.");
        POYOAddBool(@"overlay_hide_button_glass", NO, POYOPagePlayer, o, @"Hide the circles behind play, previous and next", nil).needsRestart = YES;

        POYOAddNumber(@"overlay_opacity", POYOKindInt, 100, 0, 100, POYOPagePlayer, c, @"Shade behind the controls", @"Percent of the usual darkness. 0 is clear.");
        POYOAddBool(@"overlay_hide_end_cards", NO, POYOPagePlayer, c, @"Hide end cards", @"The creator's links over the last seconds.");
        POYOAddBool(@"overlay_hide_shop_cards", YES, POYOPagePlayer, c, @"Hide shop cards at the end", @"Only the creator's shop; other end cards stay.");
        POYOAddBool(@"overlay_hide_info_cards", NO, POYOPagePlayer, c, @"Hide info cards", nil);
        POYOAddBool(@"overlay_hide_next_preview", NO, POYOPagePlayer, c, @"Hide the up-next screen", @"The suggested video shown when one ends.");
        POYOAddBool(@"overlay_next_autoplay_keeps", YES, POYOPagePlayer, c, @"Keep it while autoplay is on", @"Autoplay counts down on that screen.").dependsOn = @"overlay_hide_next_preview";
        POYOAddBool(@"overlay_hide_autoplay_preview", NO, POYOPagePlayer, c, @"Hide the small autoplay preview", @"The next video's picture and title over the player.").needsRestart = YES;
        POYOAddBool(@"overlay_hide_related", NO, POYOPagePlayer, c, @"Hide suggestions in fullscreen", nil).needsRestart = YES;
        POYOAddBool(@"overlay_hide_watermark", YES, POYOPagePlayer, c, @"Hide the channel watermark", nil);
        POYOAddBool(@"player_no_fullscreen_glow", YES, POYOPagePlayer, c, @"No ambient glow in fullscreen", nil);
        POYOAddBool(@"player_no_rolling_numbers", NO, POYOPagePlayer, c, @"Do not animate counters", nil);

        POYOAddBool(@"thumbnail_hide_progress", NO, POYOPageThumbnails, @"Progress", @"Hide the watched line", @"The line under videos you have started. Applies to lists loaded afterwards.");
        POYOLayoutHideIf(@"thumbnail_hide_progress", POYOSurfaceAny, @[@"thumbnail_overlay_progress_bar"], ^BOOL(POYOLayoutItem *item) { return YES; });

        %init;
        [NSNotificationCenter.defaultCenter addObserverForName:POYOFullscreenChanged object:nil queue:nil usingBlock:^(NSNotification *n) {
            YTCinematicContainerView *glow = gGlow;
            if (glow) glow.hidden = !gGlowWanted; // runs through setHidden: above, which applies the block
            refreshBars();
        }];
        [NSNotificationCenter.defaultCenter addObserverForName:POYOSettingChanged object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) {
            if ([n.userInfo[@"key"] isEqual:@"player_large_bar"]) refreshBars();
        }];
    }
}
