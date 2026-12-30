// Things the app draws or schedules itself, outside the server-driven lists.
// Each hook is skipped by the runtime if its class or method is missing.
#import "LayoutItem.h"
#import <YouTubeHeader/ELMTextNode.h>
#import <YouTubeHeader/YTICommand.h>
#import <YouTubeHeader/YTIShowEngagementPanelEndpoint.h>
#import <YouTubeHeader/YTReelModel.h>

static NSString *const kVideoAds = @"layout.ads.video", *const kFullscreenAds = @"layout.ads.fullscreen", *const kPanelAds = @"layout.ads.panels",
    *const kLivePreviews = @"layout.shorts.live", *const kViews = @"layout.feed.viewCount", *const kAge = @"layout.feed.uploadTime";

#pragma mark Ads around playback

// [21.51.1] The player asks for ads only when the video is monetized.
%hook YTIPlayerResponse
- (BOOL)isMonetized { return POYOBool(kVideoAds) ? NO : %orig; }
%end

// [21.51.1] These add the advertising profile to requests. The two classes after them are their older names.
%hook YTAdsInnerTubeContextDecoratorImpl
- (void)decorateContext:(id)context serviceType:(NSInteger)type { if (!POYOBool(kVideoAds)) %orig; }
%end
%hook YTAccountScopedAdsInnerTubeContextDecoratorImpl
- (void)decorateContext:(id)context serviceType:(NSInteger)type { if (!POYOBool(kVideoAds)) %orig; }
%end
%hook YTAdsInnerTubeContextDecorator
- (void)decorateContext:(id)context { if (!POYOBool(kVideoAds)) %orig; }
%end
%hook YTAccountScopedAdsInnerTubeContextDecorator
- (void)decorateContext:(id)context { if (!POYOBool(kVideoAds)) %orig; }
%end

// [21.51.1]
%hook YTLocalPlaybackController
- (id)createAdsPlaybackCoordinator { return POYOBool(kVideoAds) ? nil : %orig; }
%end

@interface YTReelModel (POYOLayout) // [21.51.1]
- (BOOL)isAdVideo;
- (BOOL)isLivePreviewVideo;
- (id)reelModel;
- (id)nonVideoContentModel;
- (id)elementRenderer; // of a YTReelNonVideoContentModel
@end

static BOOL isShortsAd(id model) {
    enum { kAdVideo = 3 };
    // An entry can be a page without a video, or a wrapper around one.
    id page = [model respondsToSelector:@selector(nonVideoContentModel)] ? [model nonVideoContentModel] : nil;
    if (!page) page = model;
    if ([page respondsToSelector:@selector(elementRenderer)] && POYOElementIsAd([page elementRenderer])) return YES;
    if (![model respondsToSelector:@selector(videoType)] && [model respondsToSelector:@selector(reelModel)]) model = [model reelModel];
    if ([model respondsToSelector:@selector(isAdVideo)]) return [model isAdVideo];
    return [model respondsToSelector:@selector(videoType)] && [(YTReelModel *)model videoType] == kAdVideo;
}
static BOOL isLivePreview(id model) {
    if (![model respondsToSelector:@selector(isLivePreviewVideo)] && [model respondsToSelector:@selector(reelModel)]) model = [model reelModel];
    return [model respondsToSelector:@selector(isLivePreviewVideo)] && [model isLivePreviewVideo];
}
static id withoutAd(id model) { return POYOBool(kVideoAds) && isShortsAd(model) ? nil : model; }

// [21.51.1] contentModelsForEntries: turns a delivered batch into models. The methods for a single entry are from
// older versions; where both exist, the batch has no ads left by the time it is looked at.
%hook YTReelDataSource
- (id)contentModelsForEntries:(id)entries {
    NSArray *models = %orig;
    BOOL noAds = POYOBool(kVideoAds), noPreviews = POYOBool(kLivePreviews);
    if (!(noAds || noPreviews) || ![models isKindOfClass:NSArray.class]) return models;
    NSMutableArray *kept = [models mutableCopy];
    if (noAds) [kept removeObjectsAtIndexes:[kept indexesOfObjectsPassingTest:^BOOL(id model, NSUInteger i, BOOL *stop) { return isShortsAd(model); }]];
    // A batch of nothing but previews is one that the user opened.
    NSIndexSet *previews = noPreviews ? [kept indexesOfObjectsPassingTest:^BOOL(id model, NSUInteger i, BOOL *stop) { return isLivePreview(model); }] : nil;
    if (previews.count && previews.count < kept.count) [kept removeObjectsAtIndexes:previews];
    return kept.count < models.count ? kept : models;
}
- (id)makeContentModelForEntry:(id)entry { return withoutAd(%orig); }
%end
%hook YTReelInfinitePlaybackDataSource
- (id)makeContentModelForEntry:(id)entry { return withoutAd(%orig); }
%end

// [21.51.1]
%hook YTIShowFullscreenInterstitialCommand
- (BOOL)shouldThrottleInterstitial { return POYOBool(kFullscreenAds) ? YES : %orig; }
%end

// [21.51.1] Panels that open by themselves during playback are requested through this accessor.
%hook YTICommand
- (id)yt_showEngagementPanelEndpoint {
    YTIShowEngagementPanelEndpoint *panel = %orig;
    if (!panel || !POYOBool(kPanelAds)) return panel;
    NSString *name = [panel respondsToSelector:@selector(panelIdentifier)] ? panel.panelIdentifier : nil;
    YTIEngagementPanelIdentifier *identifier = [panel respondsToSelector:@selector(identifier)] ? panel.identifier : nil;
    NSString *tag = [identifier respondsToSelector:@selector(tag)] ? identifier.tag : nil;
    for (NSString *ad in @[@"PAproduct", @"jumpahead"]) if ([name containsString:ad] || [tag containsString:ad]) return nil;
    return panel;
}
%end

#pragma mark Premium offers and surveys

// [21.51.1] for the second class; the first is its older name. Decides whether an offer may be shown now.
%hook YTPromoThrottleController
- (BOOL)canShowThrottledPromo { return POYOBool(@"layout.ads.premium") ? NO : %orig; }
- (BOOL)canShowThrottledPromoWithFrequencyCap:(id)cap { return POYOBool(@"layout.ads.premium") ? NO : %orig; }
- (BOOL)canShowThrottledPromoWithFrequencyCaps:(id)caps { return POYOBool(@"layout.ads.premium") ? NO : %orig; }
%end
%hook YTPromoThrottleControllerImpl
- (BOOL)canShowThrottledPromo { return POYOBool(@"layout.ads.premium") ? NO : %orig; }
- (BOOL)canShowThrottledPromoWithFrequencyCap:(id)cap { return POYOBool(@"layout.ads.premium") ? NO : %orig; }
- (BOOL)canShowThrottledPromoWithFrequencyCaps:(id)caps { return POYOBool(@"layout.ads.premium") ? NO : %orig; }
%end

// [21.51.1]
%hook YTSurveyController
- (void)showSurveyWithRenderer:(id)renderer surveyParentResponder:(id)responder { if (!POYOBool(@"layout.feed.surveys")) %orig; }
%end

#pragma mark Over the video

// [21.51.1] The notice as the app draws it itself, over previews in lists and over the mini player. The main player
// receives it as a template, which LayoutRules.x removes. The method on the main player is from older versions.
%hook YTPaidContentViewController
- (void)showPaidContentRenderer:(id)renderer { if (!POYOBool(@"layout.ads.paidLabel")) %orig; }
%end
%hook YTWatchFloatingMiniplayerViewController
- (void)showPaidContentRenderer:(id)renderer { if (!POYOBool(@"layout.ads.paidLabel")) %orig; }
%end
%hook YTMainAppVideoPlayerOverlayViewController
- (void)setPaidContentWithPlayerData:(id)data { if (!POYOBool(@"layout.ads.paidLabel")) %orig; }
%end
%hook YTInlineMutedPlaybackPlayerOverlayViewController
- (void)setPaidContentWithPlayerData:(id)data { if (!POYOBool(@"layout.ads.paidLabel")) %orig; }
%end

// [21.51.1] class; the method is UIView's.
%hook YTFullscreenEngagementActionBarButtonView
- (void)didMoveToWindow {
    %orig;
    if (((UIView *)self).window && POYOBool(@"layout.player.quickActions")) ((UIView *)self).hidden = YES;
}
%end

#pragma mark Lists

// The channels in Subscriptions can be put in the same place as the chips, and have a switch of their own.
static BOOL isChannelStrip(UIView *view) {
    Class strip = NSClassFromString(@"YTChannelListSubMenuView"); // [21.51.1]
    if (!strip || ![view isKindOfClass:UIView.class]) return NO;
    if ([view isKindOfClass:strip]) return YES;
    for (UIView *inner in view.subviews) if ([inner isKindOfClass:strip]) return YES;
    return NO;
}

// [21.51.1] Installs the row of filter chips under the navigation bar.
%hook YTHeaderContentComboView
- (void)enableSubheaderBarWithView:(id)view {
    UIResponder *r = (UIResponder *)self;
    while (r && ![r isKindOfClass:UIViewController.class]) r = r.nextResponder;
    POYOSurface s = POYOSurfaceOfController((UIViewController *)r, NULL) ?: POYOCurrentSurface();
    BOOL hide = isChannelStrip(view) ? POYOBool(@"layout.feed.subscribedChannels") : (s & (POYOSurfaceHome | POYOSurfaceSubscriptions)) ? POYOBool(@"layout.chips.feed") : s == POYOSurfaceSearch && POYOBool(@"layout.chips.search");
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
    if (POYOBool(kAge)) [out deleteCharactersInRange:NSMakeRange(second.location, s.length - second.location)];
    if (POYOBool(kViews)) [out deleteCharactersInRange:NSMakeRange(first.location, second.location - first.location)];
    return out;
}

static BOOL isInVideoRow(ELMTextNode *node) {
    NSString *path = POYOTemplatePath([node respondsToSelector:@selector(controller)] ? [node controller] : nil);
    for (NSString *name in POYOVideoRowNames()) if ([path containsString:name]) return YES;
    return NO;
}

// A text can be stored without the setter, or before the node has a controller that tells where it is. Handing it to
// the setter again shortens it there; a line that is short already does not change any more.
static void recheckByline(ELMTextNode *node) {
    if (!POYOBool(kViews) && !POYOBool(kAge)) return;
    NSAttributedString *text = node.attributedText;
    if (text.length && shortenedByline(text) != text && isInVideoRow(node)) node.attributedText = text;
}

// [21.51.1] The setter is inherited from ASTextNode.
%hook ELMTextNode
- (void)updateAttributedText { %orig; recheckByline((ELMTextNode *)self); }
- (void)controllerDidApplyProperties { %orig; recheckByline((ELMTextNode *)self); }
- (void)setAttributedText:(NSAttributedString *)text {
    if (text.length && (POYOBool(kViews) || POYOBool(kAge)) && [text.string containsString:@" \u00B7 "] && isInVideoRow((ELMTextNode *)self)) {
        NSAttributedString *shorter = shortenedByline(text);
        %orig(shorter);
        return;
    }
    %orig;
}
%end

%ctor {
    POYOAddBool(kVideoAds, YES, POYOPageAds, @"Ads", @"No ads in videos", @"Ads before and during videos, and ads between Shorts. Takes effect with the next video.");
    POYOAddBool(kFullscreenAds, YES, POYOPageAds, @"Ads", @"No full-screen offers", @"Offers that cover the whole app, usually at launch.");
    POYOAddBool(kPanelAds, YES, POYOPageAds, @"Ads", @"No shopping or Premium pop-ups", @"Shopping and Premium panels that open during playback.");
    NSString *note = @"The line under video titles in lists. Lines with an unusual layout are left as they are.";
    POYOAddBool(kViews, NO, POYOPageFeed, @"Entries", @"Remove number of views", note);
    POYOAddBool(kAge, NO, POYOPageFeed, @"Entries", @"Remove upload date", note);
    %init;
}
