// Things the app draws or schedules itself, outside the server-driven lists.
// Each hook is skipped by the runtime if its class or method is missing.
#import "LayoutItem.h"
#import <YouTubeHeader/ELMNodeController.h>
#import <YouTubeHeader/ELMTextNode.h>
#import <YouTubeHeader/YTICommand.h>
#import <YouTubeHeader/YTIShowEngagementPanelEndpoint.h>
#import <YouTubeHeader/YTReelModel.h>

static NSString *const kVideoAds = @"layout.ads.video", *const kFullscreenAds = @"layout.ads.fullscreen", *const kPanelAds = @"layout.ads.panels",
    *const kViews = @"layout.feed.viewCount", *const kAge = @"layout.feed.uploadTime";

#pragma mark Ads around playback

// [unverified] method; the class is [header]. The player asks for ads only when the video is monetized.
%hook YTIPlayerResponse
- (BOOL)isMonetized { return OVLBool(kVideoAds) ? NO : %orig; }
%end

// [unverified] These add the advertising profile to player requests.
%hook YTAdsInnerTubeContextDecorator
- (void)decorateContext:(id)context { if (!OVLBool(kVideoAds)) %orig; }
%end
%hook YTAccountScopedAdsInnerTubeContextDecorator
- (void)decorateContext:(id)context { if (!OVLBool(kVideoAds)) %orig; }
%end

// [unverified] method; the class is [header].
%hook YTLocalPlaybackController
- (id)createAdsPlaybackCoordinator { return OVLBool(kVideoAds) ? nil : %orig; }
%end

static id withoutAd(id model) {
    enum { kAdVideo = 3 };
    if (!OVLBool(kVideoAds) || ![model respondsToSelector:@selector(videoType)]) return model; // videoType is [header]
    return [(YTReelModel *)model videoType] == kAdVideo ? nil : model;
}
// [unverified] method; YTReelDataSource is [header], the older class is not.
%hook YTReelDataSource
- (id)makeContentModelForEntry:(id)entry { return withoutAd(%orig); }
%end
%hook YTReelInfinitePlaybackDataSource
- (id)makeContentModelForEntry:(id)entry { return withoutAd(%orig); }
%end

// [unverified] method; the class is [header].
%hook YTIShowFullscreenInterstitialCommand
- (BOOL)shouldThrottleInterstitial { return OVLBool(kFullscreenAds) ? YES : %orig; }
%end

// [header] Panels that open by themselves during playback are requested through this accessor.
%hook YTICommand
- (id)yt_showEngagementPanelEndpoint {
    YTIShowEngagementPanelEndpoint *panel = %orig;
    if (!panel || !OVLBool(kPanelAds)) return panel;
    NSString *name = [panel respondsToSelector:@selector(panelIdentifier)] ? panel.panelIdentifier : nil;
    NSString *tag = [panel respondsToSelector:@selector(identifier)] ? panel.identifier.tag : nil;
    for (NSString *ad in @[@"PAproduct", @"jumpahead"]) if ([name containsString:ad] || [tag containsString:ad]) return nil;
    return panel;
}
%end

#pragma mark Premium offers and surveys

// [unverified] Decides whether an offer may be shown now.
%hook YTPromoThrottleController
- (BOOL)canShowThrottledPromo { return OVLBool(@"layout.ads.premium") ? NO : %orig; }
- (BOOL)canShowThrottledPromoWithFrequencyCap:(id)cap { return OVLBool(@"layout.ads.premium") ? NO : %orig; }
- (BOOL)canShowThrottledPromoWithFrequencyCaps:(id)caps { return OVLBool(@"layout.ads.premium") ? NO : %orig; }
%end
%hook YTPromoThrottleControllerImpl
- (BOOL)canShowThrottledPromo { return OVLBool(@"layout.ads.premium") ? NO : %orig; }
- (BOOL)canShowThrottledPromoWithFrequencyCap:(id)cap { return OVLBool(@"layout.ads.premium") ? NO : %orig; }
- (BOOL)canShowThrottledPromoWithFrequencyCaps:(id)caps { return OVLBool(@"layout.ads.premium") ? NO : %orig; }
%end

// [unverified]
%hook YTSurveyController
- (void)showSurveyWithRenderer:(id)renderer surveyParentResponder:(id)responder { if (!OVLBool(@"layout.feed.surveys")) %orig; }
%end

#pragma mark Over the video

// [unverified] method; the first class is [header].
%hook YTMainAppVideoPlayerOverlayViewController
- (void)setPaidContentWithPlayerData:(id)data { if (!OVLBool(@"layout.ads.paidLabel")) %orig; }
%end
%hook YTInlineMutedPlaybackPlayerOverlayViewController
- (void)setPaidContentWithPlayerData:(id)data { if (!OVLBool(@"layout.ads.paidLabel")) %orig; }
%end

// [header] class; the method is UIView's.
%hook YTFullscreenEngagementActionBarButtonView
- (void)didMoveToWindow {
    %orig;
    if (((UIView *)self).window && OVLBool(@"layout.player.quickActions")) ((UIView *)self).hidden = YES;
}
%end

#pragma mark Lists

// [unverified] Installs the row of filter chips under the navigation bar.
%hook YTHeaderContentComboView
- (void)enableSubheaderBarWithView:(id)view {
    UIResponder *r = (UIResponder *)self;
    while (r && ![r isKindOfClass:UIViewController.class]) r = r.nextResponder;
    OVLSurface s = OVLSurfaceOfController((UIViewController *)r, NULL) ?: OVLCurrentSurface();
    BOOL hide = (s & (OVLSurfaceHome | OVLSurfaceSubscriptions)) ? OVLBool(@"layout.chips.feed") : s == OVLSurfaceSearch && OVLBool(@"layout.chips.search");
    if (!hide) %orig;
}
%end

// The line under a video title reads "channel · views · age". Anything with a different number of parts is left alone.
static NSAttributedString *shortenedByline(NSAttributedString *line) {
    NSString *s = line.string, *dot = @" \u00B7 ";
    NSRange first = [s rangeOfString:dot];
    if (first.location == NSNotFound) return line;
    NSUInteger from = NSMaxRange(first);
    NSRange second = [s rangeOfString:dot options:0 range:NSMakeRange(from, s.length - from)];
    if (second.location == NSNotFound || [s rangeOfString:dot options:NSBackwardsSearch].location != second.location) return line;
    NSMutableAttributedString *out = [line mutableCopy];
    if (OVLBool(kAge)) [out deleteCharactersInRange:NSMakeRange(second.location, s.length - second.location)];
    if (OVLBool(kViews)) [out deleteCharactersInRange:NSMakeRange(first.location, second.location - first.location)];
    return out;
}

static BOOL isInVideoRow(ELMTextNode *node) {
    id controller = [node respondsToSelector:@selector(controller)] ? [node controller] : nil;
    ELMComponent *c = [controller respondsToSelector:@selector(owningComponent)] ? [controller owningComponent] : nil;
    for (int depth = 0; c && depth < 24; depth++) {
        NSString *uri = [c respondsToSelector:@selector(templateURI)] ? c.templateURI : nil;
        for (NSString *name in OVLVideoRowNames()) if ([uri containsString:name]) return YES;
        c = [c respondsToSelector:@selector(owningComponent)] ? c.owningComponent : nil;
    }
    return NO;
}

// [header]
%hook ELMTextNode
- (void)setAttributedText:(NSAttributedString *)text {
    if (text.length && (OVLBool(kViews) || OVLBool(kAge)) && [text.string containsString:@" \u00B7 "] && isInVideoRow((ELMTextNode *)self)) {
        NSAttributedString *shorter = shortenedByline(text);
        %orig(shorter);
        return;
    }
    %orig;
}
%end

%ctor {
    OVLAddBool(kVideoAds, YES, OVLPageAds, @"Ads", @"No ads in videos", @"Ads before and during videos, and ads between Shorts. Takes effect with the next video.");
    OVLAddBool(kFullscreenAds, YES, OVLPageAds, @"Ads", @"No full-screen offers", @"Offers that cover the whole app, usually at launch.");
    OVLAddBool(kPanelAds, YES, OVLPageAds, @"Ads", @"No shopping or Premium pop-ups", @"Shopping and Premium panels that open during playback.");
    NSString *note = @"The line under video titles in lists. Lines with an unusual layout are left as they are.";
    OVLAddBool(kViews, NO, OVLPageFeed, @"Entries", @"Remove number of views", note);
    OVLAddBool(kAge, NO, OVLPageFeed, @"Entries", @"Remove upload date", note);
    %init;
}
