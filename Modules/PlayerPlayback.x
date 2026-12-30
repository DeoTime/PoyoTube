// What happens around playback: background audio, Picture in Picture, audio interruptions, captions, start and end of a video, Shorts.
#import <AVFoundation/AVFoundation.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <YouTubeHeader/MLVideo.h>
#import <YouTubeHeader/YTBackgroundabilityPolicy.h>
#import <YouTubeHeader/YTBackgroundabilityPolicyImpl.h>
#import <YouTubeHeader/YTCoWatchWatchEndpointWrapperCommandHandler.h>
#import <YouTubeHeader/YTCommandResponderEvent.h>
#import <YouTubeHeader/YTAccountScopedCommandResponderEvent.h>
#import <YouTubeHeader/YTHotConfig.h>
#import <YouTubeHeader/YTIIosMediaHotConfig.h>
#import <YouTubeHeader/YTPlayerPIPController.h>
#import <YouTubeHeader/YTPlayerViewController.h>
#import "OVLPlayer.h"
#import "OVLSettings.h"

extern NSString *const OVLPlayerEnded;
extern id OVLPlayerPart(id owner, NSString *name);

@interface YTIPlayabilityStatus : NSObject
@end
@interface YTPlayabilityResolutionUserActionUIController : NSObject
@end
@interface YTPlayabilityResolutionUserActionUIControllerImpl : NSObject
@end

#pragma mark - Background playback and Picture in Picture

static BOOL allowsBackground(void) {
    if (OVLPlayer.shared.isShort && OVLBool(@"shorts_no_background")) return NO;
    return OVLBool(@"playback_background");
}
static BOOL blocksBackground(void) { return OVLPlayer.shared.isShort && OVLBool(@"shorts_no_background"); }
static BOOL allowsPiP(void) { return OVLBool(@"playback_pip") && !blocksBackground(); }

// The policy keeps its answers in ivars that its own code may read directly, so those are kept in step with the getters below.
// The app's own answers are remembered: a Short may block background playback, and the next video has to get them back.
static __weak id gPolicy;
static BOOL gAppBackground, gAppPiP;

static BOOL *policyFlag(id policy, const char *name) { // [unverified] ivar names, derived from the property names in the header
    Ivar v = policy ? class_getInstanceVariable(object_getClass(policy), name) : NULL;
    const char *type = v ? ivar_getTypeEncoding(v) : NULL;
    return type && (*type == 'B' || *type == 'c') ? (BOOL *)((char *)(__bridge void *)policy + ivar_getOffset(v)) : NULL;
}
static void writePolicy(id policy, BOOL background, BOOL pip) {
    BOOL *b = policyFlag(policy, "_backgroundableByUserSettings"), *p = policyFlag(policy, "_playableInPiPByUserSettings");
    if (b) *b = background;
    if (p) *p = pip;
}
static void enforcePolicy(void) {
    id policy = gPolicy;
    if (policy) writePolicy(policy, allowsBackground() || (gAppBackground && !blocksBackground()), allowsPiP() || (gAppPiP && !blocksBackground()));
}
static void policyWillUpdate(id policy) { if (gPolicy == policy) writePolicy(policy, gAppBackground, gAppPiP); }
static void policyDidUpdate(id policy) {
    BOOL *b = policyFlag(policy, "_backgroundableByUserSettings"), *p = policyFlag(policy, "_playableInPiPByUserSettings");
    gPolicy = policy; gAppBackground = b && *b; gAppPiP = p && *p;
    enforcePolicy();
}

%hook YTBackgroundabilityPolicy
// [header]
- (BOOL)isBackgroundableByUserSettings { return blocksBackground() ? NO : allowsBackground() ? YES : %orig; }
// [header]
- (BOOL)isPlayableInPictureInPictureByUserSettings { return blocksBackground() ? NO : allowsPiP() ? YES : %orig; }
// [unverified]
- (void)updateIsBackgroundableByUserSettings { policyWillUpdate(self); %orig; policyDidUpdate(self); }
%end
%hook YTBackgroundabilityPolicyImpl
// [header]
- (BOOL)isBackgroundableByUserSettings { return blocksBackground() ? NO : allowsBackground() ? YES : %orig; }
// [header]
- (BOOL)isPlayableInPictureInPictureByUserSettings { return blocksBackground() ? NO : allowsPiP() ? YES : %orig; }
// [unverified]
- (void)updateIsBackgroundableByUserSettings { policyWillUpdate(self); %orig; policyDidUpdate(self); }
%end
// Per-video answers from the server. [unverified]
%hook YTIPlayabilityStatus
- (BOOL)isPlayableInBackground { return allowsBackground() ? YES : %orig; }
%end
%hook MLVideo
- (BOOL)playableInBackground { return allowsBackground() ? YES : %orig; }
%end

static id openPiPFlags(id config) {
    if (!OVLBool(@"playback_pip") || ![config respondsToSelector:@selector(setEnablePictureInPicture:)]) return config;
    YTIIosMediaHotConfig *c = config;
    if (!c.enablePictureInPicture) c.enablePictureInPicture = YES;
    if ([c respondsToSelector:@selector(setEnablePipForNonBackgroundableContent:)] && !c.enablePipForNonBackgroundableContent) c.enablePipForNonBackgroundableContent = YES;
    if ([c respondsToSelector:@selector(setEnablePipForNonPremiumUsers:)] && !c.enablePipForNonPremiumUsers) c.enablePipForNonPremiumUsers = YES;
    return config;
}
%hook YTHotConfig
// [header]
- (id)mediaHotConfig { return openPiPFlags(%orig); }
%end

static __weak YTPlayerPIPController *gPiP;
%hook YTPlayerPIPController
// [header]
- (id)initWithDelegate:(id)delegate { id made = %orig; gPiP = made; return made; }
// [header]
- (id)initWithPlayerView:(id)view delegate:(id)delegate { id made = %orig; gPiP = made; return made; }
// [header]
- (void)setActiveSingleVideo:(id)video { %orig; gPiP = self; }
%end

BOOL OVLPlayerInPiP(void) {
    YTPlayerPIPController *pip = gPiP;
    return [pip respondsToSelector:@selector(isPictureInPictureActive)] && pip.isPictureInPictureActive;
}
void OVLPlayerStartPiP(void) {
    YTPlayerPIPController *pip = gPiP;
    if ([pip respondsToSelector:@selector(maybeEnablePictureInPicture)]) [pip maybeEnablePictureInPicture];
    else if ([pip respondsToSelector:@selector(maybeInvokePictureInPicture)]) [pip maybeInvokePictureInPicture];
    else OVLToast(@"Picture in Picture is not ready yet");
}

#pragma mark - Pause instead of ducking

// Documented system behaviour: when another app plays a spoken prompt that may interrupt speech, sessions in spokenAudio mode are
// paused, while sessions in other modes only get quieter.
static AVAudioSessionMode pausingMode(AVAudioSession *session, AVAudioSessionCategory category, AVAudioSessionMode mode) {
    if (!OVLBool(@"playback_pause_on_prompt") || ![category isEqualToString:AVAudioSessionCategoryPlayback]) return mode;
    return [mode isEqualToString:AVAudioSessionModeDefault] || [mode isEqualToString:AVAudioSessionModeMoviePlayback] ? AVAudioSessionModeSpokenAudio : mode;
}
// The other setCategory: variants do not pass through the hooks below, so check once more when the session starts.
static void correctMode(AVAudioSession *session) {
    AVAudioSessionMode mode = session.mode, wanted = pausingMode(session, session.category, mode);
    if (![wanted isEqualToString:mode]) [session setMode:wanted error:NULL];
}
// Public AVFoundation API.
%hook AVAudioSession
- (BOOL)setMode:(AVAudioSessionMode)mode error:(NSError **)error { return %orig(pausingMode(self, self.category, mode), error); }
- (BOOL)setCategory:(AVAudioSessionCategory)category mode:(AVAudioSessionMode)mode options:(AVAudioSessionCategoryOptions)options error:(NSError **)error {
    return %orig(category, pausingMode(self, category, mode), options, error);
}
- (BOOL)setActive:(BOOL)active error:(NSError **)error { if (active) correctMode(self); return %orig; }
- (BOOL)setActive:(BOOL)active withOptions:(AVAudioSessionSetActiveOptions)options error:(NSError **)error { if (active) correctMode(self); return %orig; }
%end

#pragma mark - Viewer discretion

// Presses the app's own Continue button. Age and sign-in checks are made by the server and stay in force.
static BOOL confirmForUser(id controller) {
    SEL confirm = NSSelectorFromString(@"confirmAlertDidPressConfirm"); // [unverified]
    if (!OVLBool(@"player_skip_discretion") || ![controller respondsToSelector:confirm]) return NO;
    ((void (*)(id, SEL))objc_msgSend)(controller, confirm);
    return YES;
}
%hook YTPlayabilityResolutionUserActionUIController
- (void)showConfirmAlert { if (!confirmForUser(self)) %orig; } // [unverified]
%end
%hook YTPlayabilityResolutionUserActionUIControllerImpl
- (void)showConfirmAlert { if (!confirmForUser(self)) %orig; } // [unverified]
%end

#pragma mark - Open Shorts in the regular player

static NSString *gOpenFullscreen; // video that must start in fullscreen

static id regularPlayerCommand(id command) {
    NSString *mode = OVLString(@"shorts_player");
    // Moving between Shorts inside the Shorts player is left alone.
    if ([mode isEqualToString:@"shorts"] || !mode.length || OVLPlayer.shared.isShort || ![command isKindOfClass:%c(YTICommand)]) return command;
    NSString *videoID = OVLPlayerPart(OVLPlayerPart(command, @"reelWatchEndpoint"), @"videoId");
    // The Shorts tab asks for the feed without naming a video; keep that in the Shorts player.
    if (![videoID isKindOfClass:NSString.class] || !videoID.length) return command;
    if (![%c(YTICommand) respondsToSelector:@selector(watchNavigationEndpointWithVideoID:)]) return command;
    id watch = [%c(YTICommand) watchNavigationEndpointWithVideoID:videoID];
    if (!watch) return command;
    if ([mode isEqualToString:@"fullscreen"]) dispatch_async(dispatch_get_main_queue(), ^{ gOpenFullscreen = videoID; });
    return watch;
}
%hook YTCommandResponderEvent
// [header]
+ (id)eventWithCommand:(id)command entry:(id)entry sendClick:(BOOL)click firstResponder:(id)responder {
    return %orig(regularPlayerCommand(command), entry, click, responder);
}
// [header]
+ (id)eventWithCommand:(id)command fromView:(id)view displayTitle:(id)title firstResponder:(id)responder {
    return %orig(regularPlayerCommand(command), view, title, responder);
}
// [header]
+ (id)eventWithCommand:(id)command fromView:(id)view entry:(id)entry sendClick:(BOOL)click firstResponder:(id)responder {
    return %orig(regularPlayerCommand(command), view, entry, click, responder);
}
// [header]
+ (id)eventWithCommand:(id)command fromView:(id)view displayTitle:(id)title entry:(id)entry externalClick:(BOOL)external firstResponder:(id)responder {
    return %orig(regularPlayerCommand(command), view, title, entry, external, responder);
}
%end
%hook YTAccountScopedCommandResponderEvent
// [header]
+ (id)eventForActiveIdentityInGlobalScopeWithCommand:(id)command fromView:(id)view displayTitle:(id)title entry:(id)entry externalClick:(BOOL)external externallyInitialized:(BOOL)started firstResponder:(id)responder completionBlock:(id)done {
    return %orig(regularPlayerCommand(command), view, title, entry, external, started, responder, done);
}
%end
%hook YTCoWatchWatchEndpointWrapperCommandHandler
// [header]
- (void)sendOriginalCommandWithNavigationEndpoint:(id)command fromView:(id)view entry:(id)entry sender:(id)sender completionBlock:(id)done {
    %orig(regularPlayerCommand(command), view, entry, sender, done);
}
%end

#pragma mark - Start and end of a video

static BOOL gFresh;               // no content tick seen for the current video yet
static CFTimeInterval gStartedAt;

static void toggleFullscreen(void) {
    YTPlayerViewController *p = (YTPlayerViewController *)OVLPlayer.shared.controller;
    if ([p respondsToSelector:@selector(didPressToggleFullscreen)]) [p didPressToggleFullscreen];
}
static BOOL isLargePlayer(void) { // not the miniplayer or Picture in Picture
    UIView *v = OVLPlayer.shared.controller.viewIfLoaded;
    return v.window && v.bounds.size.width > v.window.bounds.size.width * 0.45;
}
static void captionsOff(void) {
    id p = OVLPlayer.shared.controller;
    SEL plain = NSSelectorFromString(@"setActiveCaptionTrack:"), sourced = NSSelectorFromString(@"setActiveCaptionTrack:source:"); // both [unverified]
    if ([p respondsToSelector:plain]) ((void (*)(id, SEL, id))objc_msgSend)(p, plain, nil);
    else if ([p respondsToSelector:sourced]) ((void (*)(id, SEL, id, NSInteger))objc_msgSend)(p, sourced, nil, 0);
}
static void onTick(void) {
    OVLPlayer *p = OVLPlayer.shared;
    if (p.isAd || !p.videoID || p.isShort) return;
    if (gFresh) {
        gFresh = NO;
        gStartedAt = CACurrentMediaTime();
        BOOL asked = [gOpenFullscreen isEqualToString:p.videoID];
        gOpenFullscreen = nil;
        if ((asked || OVLBool(@"player_open_fullscreen")) && !p.isFullscreen && isLargePlayer() &&
            UIApplication.sharedApplication.applicationState == UIApplicationStateActive) toggleFullscreen();
    }
    // The app may turn captions on shortly after the first frame, so repeat for a moment.
    if (OVLBool(@"player_no_auto_captions") && CACurrentMediaTime() - gStartedAt < 1.5) captionsOff();
}

static BOOL advanceShort(void) {
    SEL next = NSSelectorFromString(@"reelContentViewRequestsAdvanceToNextVideo:"); // [unverified]
    for (UIViewController *c = OVLPlayer.shared.controller.parentViewController; c; c = c.parentViewController) {
        if (![c respondsToSelector:next]) continue;
        ((void (*)(id, SEL, id))objc_msgSend)(c, next, OVLPlayerPart(c, @"contentView"));
        return YES;
    }
    return NO;
}
static void onEnd(void) {
    OVLPlayer *p = OVLPlayer.shared;
    if (p.isShort) {
        BOOL background = UIApplication.sharedApplication.applicationState == UIApplicationStateBackground;
        if (OVLBool(background ? @"shorts_autoplay_background" : @"shorts_autoplay")) advanceShort();
        return;
    }
    if (OVLBool(@"player_loop")) { [p seekTo:0]; return; }
    NSString *mode = OVLString(@"player_exit_fullscreen");
    if (!p.isFullscreen || [mode isEqualToString:@"never"]) return;
    // Judge by the window: under Stage Manager its shape differs from the device orientation.
    CGSize size = p.controller.viewIfLoaded.window.bounds.size;
    BOOL wide = size.width > size.height;
    if ([mode isEqualToString:@"always"] || [mode isEqualToString:wide ? @"landscape" : @"portrait"]) toggleFullscreen();
}

%ctor {
    @autoreleasepool {
        NSString *play = @"Playback", *full = @"Fullscreen";
        OVLAddBool(@"playback_background", YES, OVLPagePlayer, play, @"Keep playing in the background", nil).needsRestart = YES;
        OVLAddBool(@"playback_pip", YES, OVLPagePlayer, play, @"Picture in Picture", @"Allows the floating video for every video.").needsRestart = YES;
        OVLAddBool(@"playback_pause_on_prompt", NO, OVLPagePlayer, play, @"Pause for spoken prompts", @"Pauses instead of lowering the volume when navigation or similar apps speak.").needsRestart = YES;
        OVLAddBool(@"player_loop", NO, OVLPagePlayer, play, @"Repeat videos", @"Does not apply to live streams.");
        OVLAddBool(@"player_no_auto_captions", NO, OVLPagePlayer, play, @"Start with captions off", @"You can still turn them on for each video.");
        OVLAddBool(@"player_skip_discretion", NO, OVLPagePlayer, play, @"Skip the content warning", @"Continues for you when YouTube asks whether to play a video. Does not get around age limits.");
        OVLAddBool(@"player_open_fullscreen", NO, OVLPagePlayer, full, @"Open videos in fullscreen", nil);
        OVLAddChoice(@"player_exit_fullscreen", @"never", @[@"never", @"portrait", @"landscape", @"always"],
                     @[@"Never", @"When the window is tall", @"When the window is wide", @"Always"], OVLPagePlayer, full, @"Leave fullscreen at the end", nil);

        OVLAddChoice(@"shorts_player", @"shorts", @[@"shorts", @"regular", @"fullscreen"], @[@"Shorts view", @"Normal video page", @"Normal video page, fullscreen"],
                     OVLPageShorts, play, @"Open Shorts in", @"The Shorts tab itself does not change.");
        OVLAddBool(@"shorts_autoplay", NO, OVLPageShorts, play, @"Continue to the next Short", @"Moves on instead of repeating.");
        OVLAddBool(@"shorts_autoplay_background", YES, OVLPageShorts, play, @"Continue in the background", @"The same while another app is in front or the iPad is locked.");
        OVLAddBool(@"shorts_no_background", NO, OVLPageShorts, play, @"Stop Shorts in the background", @"Shorts pause when you leave the app, other videos keep playing.");

        %init;
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserverForName:OVLVideoChanged object:nil queue:nil usingBlock:^(NSNotification *n) { gFresh = YES; enforcePolicy(); }];
        [center addObserverForName:OVLTimeChanged object:nil queue:nil usingBlock:^(NSNotification *n) { onTick(); }];
        [center addObserverForName:OVLPlayerEnded object:nil queue:nil usingBlock:^(NSNotification *n) { onEnd(); }];
    }
}
