// Video quality, playback speed, codecs, HDR and audio track.
#import <AVFoundation/AVFoundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <ifaddrs.h>
#import <net/if.h>
#import <netinet/in.h>
#import <YouTubeHeader/HAMDefaultABRPolicy.h>
#import <YouTubeHeader/MLFormat.h>
#import <YouTubeHeader/MLHAMQueuePlayer.h>
#import <YouTubeHeader/MLQuickMenuVideoQualitySettingFormatConstraint.h>
#import <YouTubeHeader/MLStreamingData.h>
#import <YouTubeHeader/YTIColorInfo.h>
#import <YouTubeHeader/YTMainAppVideoPlayerOverlayViewController.h>
#import <YouTubeHeader/YTPlayerViewController.h>
#import <YouTubeHeader/YTSingleVideoController.h>
#import <YouTubeHeader/YTVarispeedSwitchControllerImpl.h>
#import <YouTubeHeader/YTVarispeedSwitchControllerOption.h>
#import <YouTubeHeader/YTVideoQualitySwitchOriginalController.h>
#import <YouTubeHeader/YTVideoQualitySwitchRedesignedController.h>
#import "OVLPlayer.h"
#import "OVLSettings.h"

@interface YTVideoQualitySwitchControllerFactory : NSObject
@end

extern BOOL OVLPlayerApplyingRate;
extern id OVLPlayerPart(id owner, NSString *name);
extern YTSingleVideoController *OVLPlayerActiveVideo(void);
extern float OVLPlayerRate(void);
extern void OVLPlayerSetRate(float rate);
extern NSString *OVLPlayerSpeedText(float rate);
extern void OVLPlayerPresentPopover(UIViewController *content, UIView *source);
void OVLPlayerShowSpeedMenu(UIView *source);

static const float kFastest = 8;
static NSString *const kDefaultSpeeds = @"0.25, 0.5, 0.75, 1, 1.25, 1.5, 1.75, 2, 2.5, 3, 4, 5, 6, 7, 8";

#pragma mark - Quality

static BOOL gApplyingQuality;
static CFTimeInterval gPickerOpened;
static BOOL gQualityPending; // the default has not been applied to the current video yet
static CFTimeInterval gQualityDeadline;

// Self-assigned addresses do not lead to the internet: an iPad on a Mac's USB cable has one on an en* interface.
static BOOL isRoutable(const struct sockaddr *a) {
    if (a->sa_family == AF_INET) return (ntohl(((const struct sockaddr_in *)a)->sin_addr.s_addr) >> 16) != 0xA9FE; // 169.254/16
    if (a->sa_family != AF_INET6) return NO;
    const uint8_t *b = ((const struct sockaddr_in6 *)a)->sin6_addr.s6_addr;
    return !(b[0] == 0xFE && (b[1] & 0xC0) == 0x80); // fe80::/10
}
// Wi-Fi and wired adapters are en*; mobile data is pdp_ip*, on some carriers with IPv6 only. The system prefers Wi-Fi when both are up.
static BOOL onCellular(void) {
    struct ifaddrs *list = NULL;
    BOOL wifi = NO, mobile = NO;
    if (getifaddrs(&list) != 0) return NO;
    for (struct ifaddrs *i = list; i; i = i->ifa_next) {
        if (!i->ifa_addr || !i->ifa_name || !(i->ifa_flags & IFF_UP) || !isRoutable(i->ifa_addr)) continue;
        if (!strncmp(i->ifa_name, "en", 2)) wifi = YES;
        else if (!strncmp(i->ifa_name, "pdp_ip", 6)) mobile = YES;
    }
    freeifaddrs(list);
    return mobile && !wifi;
}
static NSString *defaultQualityKey(void) {
    BOOL mobile = onCellular();
    return OVLPlayer.shared.isShort ? (mobile ? @"shorts_quality_cellular" : @"shorts_quality_wifi")
                                    : (mobile ? @"video_quality_cellular" : @"video_quality_wifi");
}
static NSString *labelOf(MLFormat *f) { return OVLPlayerPart(f, @"qualityLabel") ?: @""; }
static BOOL isPremium(MLFormat *f) { return [labelOf(f) rangeOfString:@"Premium" options:NSCaseInsensitiveSearch].location != NSNotFound; }
static NSInteger linesOf(MLFormat *f) { // "1080p60" -> 1080
    NSInteger n = labelOf(f).integerValue;
    return n > 0 ? n : ([f respondsToSelector:@selector(singleDimensionResolution)] ? [f singleDimensionResolution] : 0);
}
static NSArray<MLFormat *> *availableFormats(void) {
    NSArray *all = OVLPlayerPart(OVLPlayerActiveVideo(), @"selectableVideoFormats");
    if (![all isKindOfClass:NSArray.class]) return @[];
    NSMutableArray<MLFormat *> *out = [NSMutableArray new];
    NSMutableSet *seen = [NSMutableSet new];
    for (MLFormat *f in all) {
        NSString *label = labelOf(f);
        if (!label.length || [seen containsObject:label] || (isPremium(f) && OVLBool(@"quality_hide_premium"))) continue;
        [seen addObject:label];
        [out addObject:f];
    }
    [out sortUsingComparator:^NSComparisonResult(MLFormat *a, MLFormat *b) {
        NSComparisonResult r = [@(linesOf(b)) compare:@(linesOf(a))];
        return r != NSOrderedSame ? r : [labelOf(b) compare:labelOf(a) options:NSNumericSearch];
    }];
    return out;
}
// A nil format returns the choice to YouTube's automatic mode.
static void applyFormat(MLFormat *format) {
    YTSingleVideoController *video = OVLPlayerActiveVideo();
    if (![video respondsToSelector:@selector(setVideoFormatConstraint:)]) return;
    id constraint = nil;
    if (format) {
        // 3 and 2 are the "specific quality" and "picked by the user" values the app's own menu sends; the numbers are [unverified].
        Class c = %c(MLQuickMenuVideoQualitySettingFormatConstraint);
        if ([c instancesRespondToSelector:@selector(initWithVideoQualitySetting:formatSelectionReason:qualityLabel:)])
            constraint = [[c alloc] initWithVideoQualitySetting:3 formatSelectionReason:2 qualityLabel:labelOf(format)];
        else if ([c instancesRespondToSelector:@selector(initWithVideoQualitySetting:formatSelectionReason:qualityLabel:resolutionCap:)])
            constraint = [[c alloc] initWithVideoQualitySetting:3 formatSelectionReason:2 qualityLabel:labelOf(format) resolutionCap:(int)linesOf(format)];
        if (!constraint) return;
    }
    gApplyingQuality = YES;
    [video setVideoFormatConstraint:constraint];
    gApplyingQuality = NO;
}
static void applyDefaultQuality(void) {
    if (!gQualityPending) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (gQualityDeadline <= 0) gQualityDeadline = now + 10;
    NSInteger wanted = OVLString(defaultQualityKey()).integerValue; // "auto" reads as 0
    NSArray<MLFormat *> *formats = wanted > 0 ? availableFormats() : @[];
    if (wanted > 0 && !formats.count && now < gQualityDeadline) return; // not known yet, try again on the next tick
    gQualityPending = NO;
    if (!formats.count) return;
    MLFormat *best = nil;
    for (MLFormat *f in formats) if (linesOf(f) <= wanted && !isPremium(f)) { best = f; break; } // sorted best first
    applyFormat(best ?: formats.lastObject);
}
static void rememberQuality(NSInteger lines) {
    BOOL isShort = OVLPlayer.shared.isShort;
    if (!OVLBool(isShort ? @"shorts_quality_remember" : @"video_quality_remember")) return;
    NSString *key = defaultQualityKey(), *value = lines > 0 ? @(lines).stringValue : @"auto";
    if ([OVLString(key) isEqualToString:value] || ![OVLSettingForKey(key).choices containsObject:value]) return;
    OVLSet(key, value);
    if (OVLBool(@"quality_remember_toast"))
        OVLToast([NSString stringWithFormat:@"Default %@ quality on %@ is now %@", isShort ? @"Shorts" : @"video",
                  onCellular() ? @"mobile data" : @"Wi-Fi", lines > 0 ? [value stringByAppendingString:@"p"] : @"automatic"]);
}
void OVLPlayerShowQualityMenu(UIView *source) {
    NSArray<MLFormat *> *formats = availableFormats();
    if (!formats.count) { OVLToast(@"No quality choices for this video yet"); return; }
    NSString *current = labelOf(OVLPlayerPart(OVLPlayerActiveVideo(), @"selectedVideoFormat"));
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Video quality"
        message:current.length ? [@"Now playing in " stringByAppendingString:current] : nil preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Automatic" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        applyFormat(nil); rememberQuality(0);
    }]];
    for (MLFormat *f in formats)
        [sheet addAction:[UIAlertAction actionWithTitle:labelOf(f) style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            applyFormat(f); rememberQuality(linesOf(f));
        }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    OVLPresentSheet(sheet, source);
}
void OVLPlayerResetQuality(void) { applyFormat(nil); OVLToast(@"Quality set to automatic"); }

// When the menu closes itself on selection, wait for that before presenting on top of it.
static void afterMenuCloses(id sender, void (^show)(UIView *source)) {
    UIView *source = [sender isKindOfClass:UIView.class] && ((UIView *)sender).window ? sender : nil;
    BOOL menuOpen = OVLTopController().presentingViewController != nil;
    if (!menuOpen) { show(source); return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ show(nil); });
}

%hook YTMainAppVideoPlayerOverlayViewController
// [header]
- (void)didPressVideoQuality:(id)sender {
    gPickerOpened = CACurrentMediaTime();
    if (!OVLBool(@"quality_full_menu") || !availableFormats().count) { %orig; return; }
    afterMenuCloses(sender, ^(UIView *source) { OVLPlayerShowQualityMenu(source); });
}
// [header]
- (void)didPressVarispeed:(id)sender {
    if ([OVLString(@"speed_menu") isEqualToString:@"app"]) { %orig; return; }
    afterMenuCloses(sender, ^(UIView *source) { OVLPlayerShowSpeedMenu(source); });
}
%end

// The Shorts menu does not go through the overlay controller; hand it the older picker that lists every resolution.
%hook YTVideoQualitySwitchControllerFactory
// [unverified] (the initialiser it calls is [header])
- (id)videoQualitySwitchControllerWithParentResponder:(id)responder {
    gPickerOpened = CACurrentMediaTime();
    Class full = %c(YTVideoQualitySwitchOriginalController);
    if (!OVLBool(@"quality_full_menu") || ![full instancesRespondToSelector:@selector(initWithParentResponder:)]) return %orig;
    return [[full alloc] initWithParentResponder:responder];
}
%end

%hook YTVideoQualitySwitchRedesignedController
// Appends the locked rows; returning the input leaves them out. [header]
- (NSArray *)addRestrictedFormats:(NSArray *)formats { return OVLBool(@"quality_hide_premium") ? formats : %orig; }
%end

%hook YTSingleVideoController
// [header]
- (void)setVideoFormatConstraint:(id)constraint {
    %orig;
    // Only count a change as the user's when a quality menu was opened just before it.
    if (gApplyingQuality || !constraint || CACurrentMediaTime() - gPickerOpened > 60) return;
    id label = OVLPlayerPart(constraint, @"qualityLabel"); // [unverified]
    NSInteger lines = [label isKindOfClass:NSString.class] ? [label integerValue] : 0;
    if (lines <= 0 && [constraint respondsToSelector:@selector(stickyResolutionCap)]) lines = [(id<MLVideoFormatConstraint>)constraint stickyResolutionCap];
    if (lines > 0) dispatch_async(dispatch_get_main_queue(), ^{ rememberQuality(lines); });
}
%end

#pragma mark - Codec, HDR and audio language

// Published format numbers of the H.264 adaptive streams.
static BOOL isH264(int itag) {
    return (itag >= 133 && itag <= 138) || itag == 160 || itag == 212 || itag == 264 || itag == 266 || itag == 298 || itag == 299;
}
static BOOL isHDR(MLFormat *f) {
    YTIFormatStream *stream = OVLPlayerPart(f, @"formatStream");
    YTIColorInfo *color = OVLPlayerPart(stream, @"colorInfo");
    int transfer = [color respondsToSelector:@selector(transferCharacteristics)] ? color.transferCharacteristics : 0;
    return transfer == 16 || transfer == 18 || [labelOf(f) containsString:@"HDR"]; // ITU-T H.273: PQ and HLG
}
static BOOL isOriginalTrack(MLFormat *f) { return [OVLPlayerPart(OVLPlayerPart(f, @"audioTrack"), @"id_p") hasSuffix:@".4"]; }

// Drops unwanted streams, but never the last usable one of a kind.
static NSArray *filterStreams(NSArray *streams) {
    BOOL h264 = OVLBool(@"codec_force_h264"), sdr = OVLBool(@"codec_disable_hdr"), original = OVLBool(@"audio_original");
    if (![streams isKindOfClass:NSArray.class] || !streams.count || !(h264 || sdr || original)) return streams;
    BOOL hasH264 = NO, hasSDR = NO, hasOriginal = NO;
    for (MLFormat *f in streams) {
        if (![f isKindOfClass:%c(MLFormat)]) return streams;
        if ([f isVideo]) { hasH264 = hasH264 || isH264([f itag]); hasSDR = hasSDR || !isHDR(f); }
        else if ([f isAudio]) hasOriginal = hasOriginal || isOriginalTrack(f);
    }
    h264 = h264 && hasH264; sdr = sdr && hasSDR; original = original && hasOriginal;
    if (!(h264 || sdr || original)) return streams;
    NSMutableArray *kept = [NSMutableArray arrayWithCapacity:streams.count];
    for (MLFormat *f in streams) {
        if ([f isVideo] && ((h264 && !isH264([f itag])) || (sdr && isHDR(f)))) continue;
        if ([f isAudio] && original && !isOriginalTrack(f)) continue;
        [kept addObject:f];
    }
    return kept;
}
%hook MLStreamingData
// [header]
- (NSArray *)adaptiveStreams { return filterStreams(%orig); }
%end
%hook HAMDefaultABRPolicy
// [header]
- (void)setFormats:(NSArray *)formats { %orig(filterStreams(formats)); }
%end
// Public AVFoundation API: makes the app report an SDR display, so the server does not offer HDR to begin with.
%hook AVPlayer
+ (BOOL)eligibleForHDRPlayback { return OVLBool(@"codec_disable_hdr") ? NO : %orig; }
+ (AVPlayerHDRMode)availableHDRModes { return OVLBool(@"codec_disable_hdr") ? (AVPlayerHDRMode)0 : %orig; }
%end

#pragma mark - Speed

static BOOL gSpeedPending;

static NSArray<NSNumber *> *speedList(NSString *text) {
    NSMutableCharacterSet *breaks = [NSMutableCharacterSet whitespaceAndNewlineCharacterSet];
    [breaks addCharactersInString:@",;"];
    NSMutableSet<NSNumber *> *found = [NSMutableSet new];
    for (NSString *part in [text componentsSeparatedByCharactersInSet:breaks]) {
        float v = part.floatValue;
        if (v >= 0.05f && v <= kFastest) [found addObject:@(v)];
    }
    return [found.allObjects sortedArrayUsingSelector:@selector(compare:)];
}
static NSArray<NSNumber *> *speeds(void) {
    NSArray *custom = speedList(OVLString(@"speed_list"));
    return custom.count ? custom : speedList(kDefaultSpeeds);
}
static void rememberSpeed(float rate) {
    static NSUInteger latest;
    if (!OVLBool(@"speed_remember")) return;
    NSUInteger mine = ++latest;
    // Wait for the user to settle, so stepping through speeds gives one message.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (mine != latest || fabs(OVLFloat(@"speed_default") - rate) < 0.01) return;
        OVLSet(@"speed_default", @(rate));
        if (OVLBool(@"speed_remember_toast")) OVLToast([@"Default speed is now " stringByAppendingString:OVLPlayerSpeedText(rate)]);
    });
}
static void chooseSpeed(float rate) { OVLPlayerSetRate(rate); rememberSpeed(rate); }
void OVLPlayerResetSpeed(void) {
    float usual = (float)OVLFloat(@"speed_default");
    if (usual <= 0 || fabsf(OVLPlayerRate() - usual) < 0.01f) usual = 1;
    OVLPlayerSetRate(usual);
    OVLToast([@"Speed " stringByAppendingString:OVLPlayerSpeedText(usual)]);
}

@interface OVLSpeedPanel : UIViewController
@end
@implementation OVLSpeedPanel { UILabel *_value; UISlider *_slider; }
- (UIButton *)buttonTitled:(NSString *)title symbol:(NSString *)symbol label:(NSString *)label action:(void (^)(void))action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    if (symbol) [b setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
    else [b setTitle:title forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleCallout];
    b.backgroundColor = UIColor.tertiarySystemFillColor;
    b.layer.cornerRadius = 8;
    b.pointerInteractionEnabled = YES;
    b.accessibilityLabel = label;
    [b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    [b addAction:[UIAction actionWithHandler:^(UIAction *a) { action(); }] forControlEvents:UIControlEventTouchUpInside];
    return b;
}
- (void)slideTo:(float)rate apply:(BOOL)apply { [self show:MAX(roundf(rate * 20) / 20, 0.05f) apply:apply]; } // steps of 0.05
- (void)show:(float)rate apply:(BOOL)apply { // exact, since a preset may be 1.33
    rate = MIN(rate, kFastest);
    _value.text = OVLPlayerSpeedText(rate);
    _slider.value = rate;
    _slider.accessibilityValue = _value.text;
    if (apply) chooseSpeed(rate);
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.secondarySystemBackgroundColor;
    _value = [UILabel new];
    _value.font = [UIFont preferredFontForTextStyle:UIFontTextStyleTitle1];
    _value.textAlignment = NSTextAlignmentCenter;
    _slider = [UISlider new];
    _slider.minimumValue = 0.05f; _slider.maximumValue = kFastest;
    _slider.accessibilityLabel = @"Playback speed";
    __weak typeof(self) weak = self;
    [_slider addAction:[UIAction actionWithHandler:^(UIAction *a) {
        UISlider *s = a.sender;
        [weak slideTo:s.value apply:!s.tracking]; // VoiceOver and keyboard changes arrive without tracking
    }] forControlEvents:UIControlEventValueChanged];
    [_slider addAction:[UIAction actionWithHandler:^(UIAction *a) { [weak slideTo:((UISlider *)a.sender).value apply:YES]; }]
      forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside];
    UIButton *slower = [self buttonTitled:nil symbol:@"minus" label:@"Slower" action:^{ typeof(self) s = weak; if (s) [s slideTo:s->_slider.value - 0.05f apply:YES]; }];
    UIButton *faster = [self buttonTitled:nil symbol:@"plus" label:@"Faster" action:^{ typeof(self) s = weak; if (s) [s slideTo:s->_slider.value + 0.05f apply:YES]; }];
    [slower.widthAnchor constraintEqualToConstant:44].active = [faster.widthAnchor constraintEqualToConstant:44].active = YES;
    UIStackView *fine = [[UIStackView alloc] initWithArrangedSubviews:@[slower, _slider, faster]];
    fine.spacing = 12; fine.alignment = UIStackViewAlignmentCenter;

    UIStackView *all = [[UIStackView alloc] initWithArrangedSubviews:@[_value, fine]];
    all.axis = UILayoutConstraintAxisVertical; all.spacing = 12;
    UIStackView *line = nil;
    for (NSNumber *n in speeds()) {
        if (!line || line.arrangedSubviews.count == 5) {
            line = [UIStackView new];
            line.distribution = UIStackViewDistributionFillEqually; line.spacing = 8;
            [all addArrangedSubview:line];
        }
        float rate = n.floatValue;
        NSString *text = OVLPlayerSpeedText(rate);
        [line addArrangedSubview:[self buttonTitled:text symbol:nil label:text action:^{ [weak show:rate apply:YES]; }]];
    }
    while (line && line.arrangedSubviews.count < 5) [line addArrangedSubview:[UIView new]]; // keep the grid aligned

    UIScrollView *scroll = [UIScrollView new]; // short Stage Manager windows
    scroll.translatesAutoresizingMaskIntoConstraints = all.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll]; [scroll addSubview:all];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide, *content = scroll.contentLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor], [scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor], [scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [all.topAnchor constraintEqualToAnchor:content.topAnchor constant:16], [all.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-16],
        [all.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16], [all.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16],
        [all.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-32]]];
    CGSize fit = [all systemLayoutSizeFittingSize:CGSizeMake(328, 0) withHorizontalFittingPriority:UILayoutPriorityRequired verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    self.preferredContentSize = CGSizeMake(360, fit.height + 32);
    [self show:OVLPlayerRate() apply:NO];
}
@end

void OVLPlayerShowSpeedMenu(UIView *source) {
    if (![OVLString(@"speed_menu") isEqualToString:@"list"]) { OVLPlayerPresentPopover([OVLSpeedPanel new], source); return; }
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Playback speed"
        message:[@"Now at " stringByAppendingString:OVLPlayerSpeedText(OVLPlayerRate())] preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSNumber *n in speeds())
        [sheet addAction:[UIAlertAction actionWithTitle:OVLPlayerSpeedText(n.floatValue) style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { chooseSpeed(n.floatValue); }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    OVLPresentSheet(sheet, source);
}

// Gives the app's own list our speeds, for places that open it without going through the overlay controller.
static void installSpeeds(id controller) {
    if (!controller || [OVLString(@"speed_menu") isEqualToString:@"app"]) return;
    Ivar v = class_getInstanceVariable(object_getClass(controller), "_options"); // [unverified]
    const char *type = v ? ivar_getTypeEncoding(v) : NULL;
    Class option = %c(YTVarispeedSwitchControllerOption);
    if (!type || strncmp(type, "@\"NSArray\"", 10) || ![option instancesRespondToSelector:@selector(initWithTitle:rate:)]) return;
    NSMutableArray *options = [NSMutableArray new];
    for (NSNumber *n in speeds()) {
        id o = [[option alloc] initWithTitle:OVLPlayerSpeedText(n.floatValue) rate:n.floatValue];
        if (o) [options addObject:o];
    }
    if (options.count) object_setIvarWithStrongDefault(controller, v, [options copy]);
}
%hook YTVarispeedSwitchController
- (id)init { id made = %orig; installSpeeds(made); return made; } // NSObject method on a [header] class
%end
%hook YTVarispeedSwitchControllerImpl
- (id)init { id made = %orig; installSpeeds(made); return made; } // NSObject method on a [header] class
%end

%hook YTPlayerViewController
// Selections made in the app's own menu. [header, through YTVarispeedSwitchControllerDelegate]
- (void)varispeedSwitchController:(id)controller didSelectRate:(float)rate {
    %orig;
    if (!OVLPlayerApplyingRate) rememberSpeed(rate);
}
%end
%hook YTPlayerOverlayManager
// Same role in other app versions. [unverified]
- (void)varispeedSwitchController:(id)controller didSelectRate:(float)rate {
    %orig;
    if (!OVLPlayerApplyingRate) rememberSpeed(rate);
}
%end

%hook MLHAMQueuePlayer
// The app clamps to 0.25-2. Write the wanted value past the clamp, then let it take effect. setRate: is [unverified], internalSetRate is [header].
- (void)setRate:(float)rate {
    %orig;
    if ((rate >= 0.25f && rate <= 2) || rate <= 0 || rate > kFastest) return;
    Ivar v = class_getInstanceVariable(object_getClass(self), "_rate");
    const char *type = v ? ivar_getTypeEncoding(v) : NULL;
    if (!type || strcmp(type, "f") || ![self respondsToSelector:@selector(internalSetRate)]) return;
    *(float *)((char *)(__bridge void *)self + ivar_getOffset(v)) = rate;
    [self internalSetRate];
}
%end

#pragma mark - Setup

static void onTick(void) {
    OVLPlayer *p = OVLPlayer.shared;
    if (p.isAd || !p.videoID) return;
    applyDefaultQuality();
    if (gSpeedPending && p.time > 0) {
        gSpeedPending = NO;
        float usual = (float)OVLFloat(@"speed_default");
        if (usual > 0 && fabsf(OVLPlayerRate() - usual) > 0.01f) OVLPlayerSetRate(usual);
    }
}
static void addQualityChoice(NSString *key, NSString *section, NSString *title) {
    NSArray *values = @[@"auto", @"4320", @"2160", @"1440", @"1080", @"720", @"480", @"360", @"240", @"144"];
    NSMutableArray *titles = [NSMutableArray arrayWithObject:@"Automatic"];
    for (NSUInteger i = 1; i < values.count; i++) [titles addObject:[values[i] stringByAppendingString:@"p"]];
    OVLAddChoice(key, @"auto", values, titles, OVLPageVideo, section, title, nil);
}

%ctor {
    @autoreleasepool {
        NSString *q = @"Quality", *s = @"Speed", *f = @"Formats and audio";
        addQualityChoice(@"video_quality_wifi", q, @"Videos on Wi-Fi");
        addQualityChoice(@"video_quality_cellular", q, @"Videos on mobile data");
        OVLAddBool(@"video_quality_remember", NO, OVLPageVideo, q, @"Keep my last video quality", @"A quality you pick becomes the default for the current connection.");
        addQualityChoice(@"shorts_quality_wifi", q, @"Shorts on Wi-Fi");
        addQualityChoice(@"shorts_quality_cellular", q, @"Shorts on mobile data");
        OVLAddBool(@"shorts_quality_remember", NO, OVLPageVideo, q, @"Keep my last Shorts quality", nil);
        OVLAddBool(@"quality_remember_toast", YES, OVLPageVideo, q, @"Tell me when a default changes", nil);
        OVLAddBool(@"quality_full_menu", YES, OVLPageVideo, q, @"List every resolution", @"Opens the full list instead of the short data-saver menu.");
        OVLAddBool(@"quality_hide_premium", YES, OVLPageVideo, q, @"Hide Premium-only qualities", nil);

        OVLAddChoice(@"speed_menu", @"panel", @[@"panel", @"list", @"app"], @[@"Slider and presets", @"Plain list", @"YouTube's own"], OVLPageVideo, s, @"Speed menu", nil);
        OVLAddString(@"speed_list", OVLKindString, kDefaultSpeeds, OVLPageVideo, s, @"Preset speeds", @"Separate with commas or spaces. From 0.05 to 8.");
        OVLAddNumber(@"speed_default", OVLKindFloat, 0, 0, kFastest, OVLPageVideo, s, @"Default speed", @"Applied when a video starts. 0 leaves the speed to YouTube.");
        OVLAddBool(@"speed_remember", NO, OVLPageVideo, s, @"Keep my last speed", @"A speed you pick becomes the default.");
        OVLAddBool(@"speed_remember_toast", YES, OVLPageVideo, s, @"Tell me when the default speed changes", nil).dependsOn = @"speed_remember";

        OVLAddBool(@"codec_disable_hdr", NO, OVLPageVideo, f, @"Play in standard dynamic range", @"Skips HDR versions of a video.").needsRestart = YES;
        OVLAddBool(@"codec_force_h264", NO, OVLPageVideo, f, @"Prefer H.264", @"May save battery on older iPads. Limits most videos to 1080p and turns HDR off.").needsRestart = YES;
        OVLAddBool(@"audio_original", YES, OVLPageVideo, f, @"Original audio language", @"Skips automatic dubs when the original track is available.").needsRestart = YES;

        %init;
        [NSNotificationCenter.defaultCenter addObserverForName:OVLVideoChanged object:nil queue:nil usingBlock:^(NSNotification *n) {
            gQualityPending = gSpeedPending = YES; gQualityDeadline = 0; gPickerOpened = -60;
        }];
        [NSNotificationCenter.defaultCenter addObserverForName:OVLTimeChanged object:nil queue:nil usingBlock:^(NSNotification *n) { onTick(); }];
    }
}
