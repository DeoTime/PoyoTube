// Video quality, playback speed, codecs, HDR and audio track.
#import <AVFoundation/AVFoundation.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>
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
#import "POYOPlayer.h"
#import "POYOSettings.h"

@interface HAMViewportSize : NSObject
+ (instancetype)sizeWithWidth:(double)width height:(double)height scale:(double)scale;
- (double)width;
- (double)height;
- (double)scale;
@end

@interface YTVideoQualitySwitchControllerFactoryImpl : NSObject
@end
@interface YTVideoQualitySwitchControllerFactory : NSObject
@end
@interface YTPlaybackSpeedUtils : NSObject
@end

extern BOOL POYOPlayerApplyingRate;
extern id POYOPlayerPart(id owner, NSString *name);
extern float POYOPlayerFloat(id owner, NSString *name);
extern YTSingleVideoController *POYOPlayerActiveVideo(void);
extern float POYOPlayerRate(void);
extern void POYOPlayerSetRate(float rate);
extern NSString *POYOPlayerSpeedText(float rate);
extern void POYOPlayerPresentPopover(UIViewController *content, UIView *source);
void POYOPlayerShowSpeedMenu(UIView *source);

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
    return POYOPlayer.shared.isShort ? (mobile ? @"shorts_quality_cellular" : @"shorts_quality_wifi")
                                    : (mobile ? @"video_quality_cellular" : @"video_quality_wifi");
}
static NSString *labelOf(MLFormat *f) { return POYOPlayerPart(f, @"qualityLabel") ?: @""; }
static BOOL isPremium(MLFormat *f) { return [labelOf(f) rangeOfString:@"Premium" options:NSCaseInsensitiveSearch].location != NSNotFound; }
static NSInteger linesOf(MLFormat *f) { // "1080p60" -> 1080
    NSInteger n = labelOf(f).integerValue;
    return n > 0 ? n : ([f respondsToSelector:@selector(singleDimensionResolution)] ? [f singleDimensionResolution] : 0);
}
static NSArray<MLFormat *> *availableFormats(void) {
    NSArray *all = POYOPlayerPart(POYOPlayerActiveVideo(), @"selectableVideoFormats");
    if (![all isKindOfClass:NSArray.class]) return @[];
    NSMutableArray<MLFormat *> *out = [NSMutableArray new];
    NSMutableSet *seen = [NSMutableSet new];
    for (MLFormat *f in all) {
        NSString *label = labelOf(f);
        if (!label.length || [seen containsObject:label] || (isPremium(f) && POYOBool(@"quality_hide_premium"))) continue;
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
    // The player passes the choice on when the video is wrapped in a class without the setter. [21.51.1]
    id video = POYOPlayerActiveVideo();
    if (![video respondsToSelector:@selector(setVideoFormatConstraint:)]) video = POYOPlayer.shared.controller;
    if (![video respondsToSelector:@selector(setVideoFormatConstraint:)]) return;
    id constraint = nil;
    if (format) {
        // 3 and 2 are the "specific quality" and "picked by the user" values the app's own menu sends; the numbers are [unverified],
        // the initialiser with three arguments is [21.51.1].
        Class c = %c(MLQuickMenuVideoQualitySettingFormatConstraint);
        if ([c instancesRespondToSelector:@selector(initWithVideoQualitySetting:formatSelectionReason:qualityLabel:)])
            constraint = [[c alloc] initWithVideoQualitySetting:3 formatSelectionReason:2 qualityLabel:labelOf(format)];
        else if ([c instancesRespondToSelector:@selector(initWithVideoQualitySetting:formatSelectionReason:qualityLabel:resolutionCap:)])
            constraint = [[c alloc] initWithVideoQualitySetting:3 formatSelectionReason:2 qualityLabel:labelOf(format) resolutionCap:(int)linesOf(format)];
        if (!constraint) return;
    }
    gApplyingQuality = YES;
    [(YTSingleVideoController *)video setVideoFormatConstraint:constraint];
    gApplyingQuality = NO;
}
static void applyDefaultQuality(void) {
    if (!gQualityPending) return;
    CFTimeInterval now = CACurrentMediaTime();
    if (gQualityDeadline <= 0) gQualityDeadline = now + 10;
    NSInteger wanted = POYOString(defaultQualityKey()).integerValue; // "auto" reads as 0
    NSArray<MLFormat *> *formats = wanted > 0 ? availableFormats() : @[];
    if (wanted > 0 && !formats.count && now < gQualityDeadline) return; // not known yet, try again on the next tick
    gQualityPending = NO;
    if (!formats.count) return;
    MLFormat *best = nil;
    for (MLFormat *f in formats) if (linesOf(f) <= wanted && !isPremium(f)) { best = f; break; } // sorted best first
    applyFormat(best ?: formats.lastObject);
}
static void rememberQuality(NSInteger lines) {
    BOOL isShort = POYOPlayer.shared.isShort;
    if (!POYOBool(isShort ? @"shorts_quality_remember" : @"video_quality_remember")) return;
    NSString *key = defaultQualityKey(), *value = lines > 0 ? @(lines).stringValue : @"auto";
    if ([POYOString(key) isEqualToString:value] || ![POYOSettingForKey(key).choices containsObject:value]) return;
    POYOSet(key, value);
    if (POYOBool(@"quality_remember_toast"))
        POYOToast([NSString stringWithFormat:@"Default %@ quality on %@ is now %@", isShort ? @"Shorts" : @"video",
                  onCellular() ? @"mobile data" : @"Wi-Fi", lines > 0 ? [value stringByAppendingString:@"p"] : @"automatic"]);
}
void POYOPlayerShowQualityMenu(UIView *source) {
    NSArray<MLFormat *> *formats = availableFormats();
    if (!formats.count) { POYOToast(@"No quality choices for this video yet"); return; }
    NSString *current = labelOf(POYOPlayerPart(POYOPlayerActiveVideo(), @"selectedVideoFormat"));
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
    POYOPresentSheet(sheet, source);
}
void POYOPlayerResetQuality(void) { applyFormat(nil); POYOToast(@"Quality set to automatic"); }

// When the menu closes itself on selection, wait for that before presenting on top of it.
static void afterMenuCloses(id sender, void (^show)(UIView *source)) {
    UIView *source = [sender isKindOfClass:UIView.class] && ((UIView *)sender).window ? sender : nil;
    BOOL menuOpen = POYOTopController().presentingViewController != nil;
    if (!menuOpen) { show(source); return; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ show(nil); });
}

%hook YTMainAppVideoPlayerOverlayViewController
// [21.51.1]
- (void)didPressVideoQuality:(id)sender {
    gPickerOpened = CACurrentMediaTime();
    if (!POYOBool(@"quality_full_menu") || !availableFormats().count) { %orig; return; }
    afterMenuCloses(sender, ^(UIView *source) { POYOPlayerShowQualityMenu(source); });
}
// [21.51.1]
- (void)didPressVarispeed:(id)sender {
    if ([POYOString(@"speed_menu") isEqualToString:@"app"]) { %orig; return; }
    afterMenuCloses(sender, ^(UIView *source) { POYOPlayerShowSpeedMenu(source); });
}
%end

// The Shorts menu does not go through the overlay controller; hand it the older picker that lists every resolution.
// Both controllers take the same messages; they are made long before a menu opens, so that is noted separately below.
static id fullPicker(id responder) {
    Class full = %c(YTVideoQualitySwitchOriginalController);
    if (!POYOBool(@"quality_full_menu") || ![full instancesRespondToSelector:@selector(initWithParentResponder:)]) return nil;
    return [[full alloc] initWithParentResponder:responder];
}
%hook YTVideoQualitySwitchControllerFactoryImpl
// [21.51.1]
- (id)videoQualitySwitchControllerWithParentResponder:(id)responder { return fullPicker(responder) ?: %orig; }
%end
%hook YTVideoQualitySwitchControllerFactory
// The same class in older versions. [unverified]
- (id)videoQualitySwitchControllerWithParentResponder:(id)responder { return fullPicker(responder) ?: %orig; }
%end

%hook YTVideoQualitySwitchOriginalController
// [21.51.1]
- (void)showMenuFromView:(id)view { gPickerOpened = CACurrentMediaTime(); %orig; }
- (void)showAdvancedMenuFromView:(id)view { gPickerOpened = CACurrentMediaTime(); %orig; }
%end
%hook YTVideoQualitySwitchRedesignedController
// All [21.51.1]
- (void)showMenuFromView:(id)view { gPickerOpened = CACurrentMediaTime(); %orig; }
- (void)showAdvancedMenuFromView:(id)view { gPickerOpened = CACurrentMediaTime(); %orig; }
// Appends the locked rows; returning the input leaves them out.
- (NSArray *)addRestrictedFormats:(NSArray *)formats { return POYOBool(@"quality_hide_premium") ? formats : %orig; }
%end

%hook YTSingleVideoController
// [21.51.1]
- (void)setVideoFormatConstraint:(id)constraint {
    %orig;
    // Only count a change as the user's when a quality menu was opened just before it.
    if (gApplyingQuality || !constraint || CACurrentMediaTime() - gPickerOpened > 60) return;
    id label = POYOPlayerPart(constraint, @"qualityLabel"); // an ivar in [21.51.1]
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
    // The format's own answer is one byte. [21.51.1]
    SEL own = @selector(transferCharacteristics);
    Method m = class_getInstanceMethod(object_getClass(f), own);
    char type[2] = {0};
    if (m) method_getReturnType(m, type, sizeof(type));
    if (type[0] == 'C') {
        unsigned char transfer = ((unsigned char (*)(id, SEL))objc_msgSend)(f, own);
        if (transfer == 16 || transfer == 18) return YES;
    }
    YTIFormatStream *stream = POYOPlayerPart(f, @"formatStream");
    YTIColorInfo *color = POYOPlayerPart(stream, @"colorInfo");
    int transfer = [color respondsToSelector:@selector(transferCharacteristics)] ? color.transferCharacteristics : 0;
    return transfer == 16 || transfer == 18 || [labelOf(f) containsString:@"HDR"]; // ITU-T H.273: PQ and HLG
}
static BOOL isOriginalTrack(MLFormat *f) {
    NSString *track = POYOPlayerPart(f, @"audioTrackID"); // [21.51.1]
    if (![track isKindOfClass:NSString.class] || !track.length) track = POYOPlayerPart(POYOPlayerPart(f, @"audioTrack"), @"id_p");
    return [track isKindOfClass:NSString.class] && [track hasSuffix:@".4"];
}

// Drops unwanted streams, but never the last usable one of a kind.
static NSArray *filterStreams(NSArray *streams) {
    BOOL h264 = POYOBool(@"codec_force_h264"), sdr = POYOBool(@"codec_disable_hdr"), original = POYOBool(@"audio_original");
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
// [21.51.1]
- (NSArray *)adaptiveStreams { return filterStreams(%orig); }
%end
%hook HAMDefaultABRPolicy
// [21.51.1]
- (void)setFormats:(NSArray *)formats { %orig(filterStreams(formats)); }
%end
// Public AVFoundation API: makes the app report an SDR display, so the server does not offer HDR to begin with.
%hook AVPlayer
+ (BOOL)eligibleForHDRPlayback { return POYOBool(@"codec_disable_hdr") ? NO : %orig; }
+ (AVPlayerHDRMode)availableHDRModes { return POYOBool(@"codec_disable_hdr") ? (AVPlayerHDRMode)0 : %orig; }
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
    NSArray *custom = speedList(POYOString(@"speed_list"));
    return custom.count ? custom : speedList(kDefaultSpeeds);
}
static void rememberSpeed(float rate) {
    static NSUInteger latest;
    if (!POYOBool(@"speed_remember")) return;
    NSUInteger mine = ++latest;
    // Wait for the user to settle, so stepping through speeds gives one message.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (mine != latest || fabs(POYOFloat(@"speed_default") - rate) < 0.01) return;
        POYOSet(@"speed_default", @(rate));
        if (POYOBool(@"speed_remember_toast")) POYOToast([@"Default speed is now " stringByAppendingString:POYOPlayerSpeedText(rate)]);
    });
}
static void chooseSpeed(float rate) { POYOPlayerSetRate(rate); rememberSpeed(rate); }
void POYOPlayerResetSpeed(void) {
    float usual = (float)POYOFloat(@"speed_default");
    if (usual <= 0 || fabsf(POYOPlayerRate() - usual) < 0.01f) usual = 1;
    POYOPlayerSetRate(usual);
    POYOToast([@"Speed " stringByAppendingString:POYOPlayerSpeedText(usual)]);
}

@interface POYOSpeedPanel : UIViewController
@end
@implementation POYOSpeedPanel { UILabel *_value; UISlider *_slider; }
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
    _value.text = POYOPlayerSpeedText(rate);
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
        NSString *text = POYOPlayerSpeedText(rate);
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
    [self show:POYOPlayerRate() apply:NO];
}
@end

void POYOPlayerShowSpeedMenu(UIView *source) {
    if (![POYOString(@"speed_menu") isEqualToString:@"list"]) { POYOPlayerPresentPopover([POYOSpeedPanel new], source); return; }
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Playback speed"
        message:[@"Now at " stringByAppendingString:POYOPlayerSpeedText(POYOPlayerRate())] preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSNumber *n in speeds())
        [sheet addAction:[UIAlertAction actionWithTitle:POYOPlayerSpeedText(n.floatValue) style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { chooseSpeed(n.floatValue); }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    POYOPresentSheet(sheet, source);
}

// Gives the app's own list our speeds, for places that open it without going through the overlay controller.
static void installSpeeds(id controller) {
    if (!controller || [POYOString(@"speed_menu") isEqualToString:@"app"]) return;
    Ivar v = class_getInstanceVariable(object_getClass(controller), "_options"); // [21.51.1]
    const char *type = v ? ivar_getTypeEncoding(v) : NULL;
    Class option = %c(YTVarispeedSwitchControllerOption);
    if (!type || strncmp(type, "@\"NSArray\"", 10) || ![option instancesRespondToSelector:@selector(initWithTitle:rate:)]) return;
    NSMutableArray *options = [NSMutableArray new];
    for (NSNumber *n in speeds()) {
        id o = [[option alloc] initWithTitle:POYOPlayerSpeedText(n.floatValue) rate:n.floatValue];
        if (o) [options addObject:o];
    }
    if (options.count) object_setIvarWithStrongDefault(controller, v, [options copy]);
}
%hook YTVarispeedSwitchControllerImpl
- (id)init { id made = %orig; installSpeeds(made); return made; } // [21.51.1]
%end
%hook YTVarispeedSwitchController
- (id)init { id made = %orig; installSpeeds(made); return made; } // the same class in older versions, [header]
%end

// Selections made in the app's own menu. Should two of these report one choice, rememberSpeed() still acts once.
%hook YTPlayerViewController
// Older versions. [header, through YTVarispeedSwitchControllerDelegate]
- (void)varispeedSwitchController:(id)controller didSelectRate:(float)rate {
    %orig;
    if (!POYOPlayerApplyingRate) rememberSpeed(rate);
}
%end
%hook YTPlayerOverlayManager
// Both [21.51.1]
- (void)varispeedSwitchController:(id)controller didSelectRate:(float)rate {
    %orig;
    if (!POYOPlayerApplyingRate) rememberSpeed(rate);
}
- (void)varispeedSwitchController:(id)controller didSelectRateModel:(id)model {
    %orig;
    float rate = POYOPlayerFloat(model, @"rate");
    if (rate <= 0) rate = POYOPlayerFloat(model, @"activeRate");
    if (!POYOPlayerApplyingRate && rate > 0) rememberSpeed(rate);
}
%end

// The app narrows every speed to a range before it reaches the player. Widen the range, except while casting, where the other device decides.
%hook YTPlaybackSpeedUtils
// [21.51.1]
+ (id)clampPlaybackRateModel:(id)model minPlaybackRate:(double)least maxPlaybackRate:(double)most qoePingController:(id)pings shouldLogError:(BOOL)log {
    YTPlayerViewController *player = (YTPlayerViewController *)POYOPlayer.shared.controller;
    if ([player respondsToSelector:@selector(isMDXActive)] && [player isMDXActive]) return %orig;
    // A range that ends at 1 is a real limit, for example at the live edge.
    return %orig(model, least < 1 ? MIN(least, 0.05) : least, most > 1 ? MAX(most, (double)kFastest) : most, pings, log);
}
%end

%hook MLHAMQueuePlayer
// [21.51.1]
- (float)maximumSupportedPlaybackRate { float most = %orig; return most > 1 ? MAX(most, kFastest) : most; }
// The app clamps to 0.25-2. Write the wanted value past the clamp, then let it take effect. [21.51.1]
- (void)setRate:(float)rate {
    %orig;
    if ((rate >= 0.25f && rate <= 2) || rate <= 0 || rate > kFastest) return;
    Ivar v = class_getInstanceVariable(object_getClass(self), "_rate");
    const char *type = v ? ivar_getTypeEncoding(v) : NULL;
    if (!type || strcmp(type, "f") || ![self respondsToSelector:@selector(internalSetRate)]) return;
    float *stored = (float *)((char *)(__bridge void *)self + ivar_getOffset(v));
    if (fabsf(*stored - rate) < 0.001f) return; // not clamped
    *stored = rate;
    [self internalSetRate];
}
%end

#pragma mark - Sharper than the screen

// The player is told how many pixels the picture covers and never picks more by itself. Only the scale is raised, so the size in
// points, which layout may use, stays right. Small pictures such as previews and the miniplayer are left alone.
static HAMViewportSize *sharperSize(HAMViewportSize *size) {
    static const double kLongSide = 3840;
    if (!POYOBool(@"quality_above_screen") || ![size respondsToSelector:@selector(scale)] || ![size respondsToSelector:@selector(width)]
        || ![size respondsToSelector:@selector(height)] || ![[size class] respondsToSelector:@selector(sizeWithWidth:height:scale:)]) return size;
    double longSide = MAX(size.width, size.height);
    if (!isfinite(longSide) || longSide < 600 || !(size.scale > 0) || longSide * size.scale >= kLongSide) return size;
    return [[size class] sizeWithWidth:size.width height:size.height scale:kLongSide / longSide] ?: size;
}

%hook MLDefaultViewportSizeProvider // [21.51.1]
- (void)setViewportSize:(HAMViewportSize *)size { %orig(sharperSize(size)); }
%end

#pragma mark - Setup

static void onTick(void) {
    POYOPlayer *p = POYOPlayer.shared;
    if (p.isAd || !p.videoID) return;
    applyDefaultQuality();
    if (gSpeedPending && p.time > 0) {
        gSpeedPending = NO;
        float usual = (float)POYOFloat(@"speed_default");
        if (usual > 0 && fabsf(POYOPlayerRate() - usual) > 0.01f) POYOPlayerSetRate(usual);
    }
}
static void addQualityChoice(NSString *key, NSString *section, NSString *title) {
    NSArray *values = @[@"auto", @"4320", @"2160", @"1440", @"1080", @"720", @"480", @"360", @"240", @"144"];
    NSMutableArray *titles = [NSMutableArray arrayWithObject:@"Automatic"];
    for (NSUInteger i = 1; i < values.count; i++) [titles addObject:[values[i] stringByAppendingString:@"p"]];
    POYOAddChoice(key, @"auto", values, titles, POYOPageVideo, section, title, nil);
}

%ctor {
    @autoreleasepool {
        NSString *q = @"Quality", *s = @"Speed", *f = @"Formats and audio";
        addQualityChoice(@"video_quality_wifi", q, @"Videos on Wi-Fi");
        addQualityChoice(@"video_quality_cellular", q, @"Videos on mobile data");
        POYOAddBool(@"video_quality_remember", NO, POYOPageVideo, q, @"Keep my last video quality", @"A quality you pick becomes the default for the current connection.");
        addQualityChoice(@"shorts_quality_wifi", q, @"Shorts on Wi-Fi");
        addQualityChoice(@"shorts_quality_cellular", q, @"Shorts on mobile data");
        POYOAddBool(@"shorts_quality_remember", NO, POYOPageVideo, q, @"Keep my last Shorts quality", nil);
        POYOAddBool(@"quality_remember_toast", YES, POYOPageVideo, q, @"Tell me when a default changes", nil);
        POYOAddBool(@"quality_full_menu", YES, POYOPageVideo, q, @"List every resolution", @"Opens the full list instead of the short data-saver menu.");
        POYOAddBool(@"quality_hide_premium", YES, POYOPageVideo, q, @"Hide Premium-only qualities", nil);
        POYOAddBool(@"quality_above_screen", NO, POYOPageVideo, q, @"Go above the screen's resolution", @"Lets Automatic pick up to 4K even where the picture covers fewer pixels. Uses more data and battery, and can stutter on older iPads. Applies from the next video.");

        POYOAddChoice(@"speed_menu", @"panel", @[@"panel", @"list", @"app"], @[@"Slider and presets", @"Plain list", @"YouTube's own"], POYOPageVideo, s, @"Speed menu", nil);
        POYOAddString(@"speed_list", POYOKindString, kDefaultSpeeds, POYOPageVideo, s, @"Preset speeds", @"Separate with commas or spaces. From 0.05 to 8.");
        POYOAddNumber(@"speed_default", POYOKindFloat, 0, 0, kFastest, POYOPageVideo, s, @"Default speed", @"Applied when a video starts. 0 leaves the speed to YouTube.");
        POYOAddBool(@"speed_remember", NO, POYOPageVideo, s, @"Keep my last speed", @"A speed you pick becomes the default.");
        POYOAddBool(@"speed_remember_toast", YES, POYOPageVideo, s, @"Tell me when the default speed changes", nil).dependsOn = @"speed_remember";

        POYOAddBool(@"codec_disable_hdr", NO, POYOPageVideo, f, @"Play in standard dynamic range", @"Skips HDR versions of a video.").needsRestart = YES;
        POYOAddBool(@"codec_force_h264", NO, POYOPageVideo, f, @"Prefer H.264", @"May save battery on older iPads. Limits most videos to 1080p and turns HDR off.").needsRestart = YES;
        POYOAddBool(@"audio_original", YES, POYOPageVideo, f, @"Original audio language", @"Skips automatic dubs when the original track is available.").needsRestart = YES;

        %init;
        [NSNotificationCenter.defaultCenter addObserverForName:POYOVideoChanged object:nil queue:nil usingBlock:^(NSNotification *n) {
            gQualityPending = gSpeedPending = YES; gQualityDeadline = 0; gPickerOpened = -60;
        }];
        [NSNotificationCenter.defaultCenter addObserverForName:POYOTimeChanged object:nil queue:nil usingBlock:^(NSNotification *n) { onTick(); }];
    }
}
