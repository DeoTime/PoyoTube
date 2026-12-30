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
#import "POYOPlayer.h"
#import "POYOSettings.h"

extern NSString *const POYOPlayerEnded;
extern id POYOPlayerPart(id owner, NSString *name);
extern UIViewController *POYOPlayerShortsController(UIViewController *player);

@interface YTIPlayabilityStatus : NSObject
@end
@interface YTPlayabilityResolutionUserActionUIController : NSObject
@end
@interface YTPlayabilityResolutionUserActionUIControllerImpl : NSObject
@end

#pragma mark - Background playback and Picture in Picture

static BOOL allowsBackground(void) {
    if (POYOPlayer.shared.isShort && POYOBool(@"shorts_no_background")) return NO;
    return POYOBool(@"playback_background");
}
static BOOL blocksBackground(void) { return POYOPlayer.shared.isShort && POYOBool(@"shorts_no_background"); }
static BOOL allowsPiP(void) { return POYOBool(@"playback_pip") && !blocksBackground(); }

// The policy keeps its answers in ivars that its own code may read directly, so those are kept in step with the getters below.
// The app's own answers are remembered: a Short may block background playback, and the next video has to get them back.
static __weak id gPolicy;
static BOOL gAppBackground, gAppPiP;

static BOOL *policyFlag(id policy, const char *name) { // ivar names and types: [21.51.1]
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
// One update may run the other, so only the outermost one swaps the values.
static int gPolicyDepth;
static void policyWillUpdate(id policy) { if (gPolicyDepth++ == 0 && gPolicy == policy) writePolicy(policy, gAppBackground, gAppPiP); }
static void policyDidUpdate(id policy) {
    if (--gPolicyDepth > 0) return;
    BOOL *b = policyFlag(policy, "_backgroundableByUserSettings"), *p = policyFlag(policy, "_playableInPiPByUserSettings");
    gPolicy = policy; gAppBackground = b && *b; gAppPiP = p && *p;
    enforcePolicy();
}

// [21.51.1]
%hook YTBackgroundabilityPolicyImpl
- (BOOL)isBackgroundableByUserSettings { return blocksBackground() ? NO : allowsBackground() ? YES : %orig; }
- (BOOL)isPlayableInPictureInPictureByUserSettings { return blocksBackground() ? NO : allowsPiP() ? YES : %orig; }
- (void)updateIsBackgroundableByUserSettings { policyWillUpdate(self); %orig; policyDidUpdate(self); }
- (void)updateIsPictureInPicturePlayableByUserSettings { policyWillUpdate(self); %orig; policyDidUpdate(self); }
%end
// The same class in older versions. [header]
%hook YTBackgroundabilityPolicy
- (BOOL)isBackgroundableByUserSettings { return blocksBackground() ? NO : allowsBackground() ? YES : %orig; }
- (BOOL)isPlayableInPictureInPictureByUserSettings { return blocksBackground() ? NO : allowsPiP() ? YES : %orig; }
- (void)updateIsBackgroundableByUserSettings { policyWillUpdate(self); %orig; policyDidUpdate(self); }
- (void)updateIsPictureInPicturePlayableByUserSettings { policyWillUpdate(self); %orig; policyDidUpdate(self); }
%end
// Per-video answers from the server. These are ordinary methods, not run-time message properties. [21.51.1]
%hook YTIPlayabilityStatus
- (BOOL)isPlayableInBackground { return allowsBackground() ? YES : %orig; }
- (BOOL)isPlayableInPictureInPicture { return allowsPiP() ? YES : %orig; }
%end
%hook MLVideo
- (BOOL)playableInBackground { return allowsBackground() ? YES : %orig; }
%end

static id openPiPFlags(id config) {
    if (!POYOBool(@"playback_pip")) return config;
    // The method has returned the iOS message itself or the general one that contains it; both message classes are in [21.51.1].
    YTIIosMediaHotConfig *c = [config respondsToSelector:@selector(setEnablePictureInPicture:)] ? config : POYOPlayerPart(config, @"iosMediaHotConfig");
    if (![c respondsToSelector:@selector(setEnablePictureInPicture:)]) return config;
    if (!c.enablePictureInPicture) c.enablePictureInPicture = YES;
    if ([c respondsToSelector:@selector(setEnablePipForNonBackgroundableContent:)] && !c.enablePipForNonBackgroundableContent) c.enablePipForNonBackgroundableContent = YES;
    if ([c respondsToSelector:@selector(setEnablePipForNonPremiumUsers:)] && !c.enablePipForNonPremiumUsers) c.enablePipForNonPremiumUsers = YES;
    return config;
}
%hook YTHotConfig
// [21.51.1] for the method; its message's fields are only touched when present.
- (id)mediaHotConfig { return openPiPFlags(%orig); }
%end

static __weak YTPlayerPIPController *gPiP;
%hook YTPlayerPIPController
// [21.51.1]
- (id)initWithDelegate:(id)delegate { id made = %orig; gPiP = made; return made; }
// Older versions. [header]
- (id)initWithPlayerView:(id)view delegate:(id)delegate { id made = %orig; gPiP = made; return made; }
// [21.51.1]
- (void)setActiveSingleVideo:(id)video { %orig; gPiP = self; }
// [21.51.1]
- (BOOL)isPlayableInPictureInPicture:(id)video { return blocksBackground() ? NO : allowsPiP() ? YES : %orig; }
%end

// The one that belongs to the current player; the last one seen may be a preview's in the feed. [21.51.1]
static YTPlayerPIPController *currentPiP(void) {
    id own = POYOPlayerPart(POYOPlayerPart(POYOPlayer.shared.controller, @"playbackController"), @"playerPIPController");
    return [own isKindOfClass:%c(YTPlayerPIPController)] ? own : gPiP;
}

BOOL POYOPlayerInPiP(void) {
    YTPlayerPIPController *pip = currentPiP();
    return [pip respondsToSelector:@selector(isPictureInPictureActive)] && pip.isPictureInPictureActive;
}
void POYOPlayerStartPiP(void) {
    YTPlayerPIPController *pip = currentPiP();
    SEL toggle = NSSelectorFromString(@"maybeTogglePictureInPicture"); // [21.51.1], the two others are from older versions
    if ([pip respondsToSelector:@selector(maybeEnablePictureInPicture)]) [pip maybeEnablePictureInPicture];
    else if ([pip respondsToSelector:@selector(maybeInvokePictureInPicture)]) [pip maybeInvokePictureInPicture];
    else if ([pip respondsToSelector:toggle]) ((void (*)(id, SEL))objc_msgSend)(pip, toggle);
    else POYOToast(@"Picture in Picture is not ready yet");
}

#pragma mark - Pause instead of ducking

// Documented system behaviour: when another app plays a spoken prompt that may interrupt speech, sessions in spokenAudio mode are
// paused, while sessions in other modes only get quieter.
static AVAudioSessionMode pausingMode(AVAudioSession *session, AVAudioSessionCategory category, AVAudioSessionMode mode) {
    if (!POYOBool(@"playback_pause_on_prompt") || ![category isEqualToString:AVAudioSessionCategoryPlayback]) return mode;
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
static BOOL says(id status, NSString *question) {
    SEL sel = NSSelectorFromString(question);
    return [status respondsToSelector:sel] && ((BOOL (*)(id, SEL))objc_msgSend)(status, sel);
}
// The same screens also start rentals, sign-in and proof of age, which must stay the user's decision. The newer screens serve more
// purposes, so they are only confirmed when the video is known to need nothing but consent. Each request is answered once: should the
// app ask again about the same one, the answer did not help and the user gets to see the question. [21.51.1]
static const void *kAnsweredKey = &kAnsweredKey;
static BOOL confirmForUser(id controller, NSString *button, BOOL newer) {
    SEL press = NSSelectorFromString(button);
    if (!POYOBool(@"player_skip_discretion") || ![controller respondsToSelector:press]) return NO;
    id request = POYOPlayerPart(controller, @"userActionRequest"), status = POYOPlayerPart(request, @"playabilityStatus");
    if (request && objc_getAssociatedObject(request, kAnsweredKey)) return NO;
    for (NSString *question in @[@"isRentalActivationVerificationRequired", @"isLoginRequired", @"isAgeVerificationRequired", @"isKoreanAgeVerificationRequired",
                                 @"isMatureContentAgeVerificationRequired", @"isModernDialogAgeVerificationUseCase"])
        if (says(status, question)) return NO;
    if (newer && !says(status, @"isContentCheckRequired")) return NO;
    if (request) objc_setAssociatedObject(request, kAnsweredKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    ((void (*)(id, SEL))objc_msgSend)(controller, press);
    return YES;
}
%hook YTPlayabilityResolutionUserActionUIControllerImpl
// [21.51.1]
- (void)showConfirmAlert { if (!confirmForUser(self, @"confirmAlertDidPressConfirm", NO)) %orig; }
- (void)showModernDialog { if (!confirmForUser(self, @"confirmAlertDidPressConfirm", YES)) %orig; }
- (void)showElementsInterstitialOverlay { if (!confirmForUser(self, @"overlayDidPressConfirm", YES)) %orig; }
%end
%hook YTPlayabilityResolutionUserActionUIController
- (void)showConfirmAlert { if (!confirmForUser(self, @"confirmAlertDidPressConfirm", NO)) %orig; } // the same class in older versions, [unverified]
%end

#pragma mark - Open Shorts in the regular player

static NSString *gOpenFullscreen; // video that must start in fullscreen

static id regularPlayerCommand(id command) {
    NSString *mode = POYOString(@"shorts_player");
    // Moving between Shorts inside the Shorts player is left alone.
    if ([mode isEqualToString:@"shorts"] || !mode.length || POYOPlayer.shared.isShort || ![command isKindOfClass:%c(YTICommand)]) return command;
    NSString *videoID = POYOPlayerPart(POYOPlayerPart(command, @"reelWatchEndpoint"), @"videoId");
    // The Shorts tab asks for the feed without naming a video; keep that in the Shorts player.
    if (![videoID isKindOfClass:NSString.class] || !videoID.length) return command;
    if (![%c(YTICommand) respondsToSelector:@selector(watchNavigationEndpointWithVideoID:)]) return command;
    id watch = [%c(YTICommand) watchNavigationEndpointWithVideoID:videoID];
    if (!watch) return command;
    if ([mode isEqualToString:@"fullscreen"]) dispatch_async(dispatch_get_main_queue(), ^{ gOpenFullscreen = videoID; });
    return watch;
}
// The shorter constructors may call the longer ones. That is harmless: a converted command is no longer a Shorts command.
%hook YTCommandResponderEvent
// All [21.51.1]
+ (id)eventWithCommand:(id)command entry:(id)entry sendClick:(BOOL)click firstResponder:(id)responder {
    return %orig(regularPlayerCommand(command), entry, click, responder);
}
+ (id)eventWithCommand:(id)command fromView:(id)view displayTitle:(id)title firstResponder:(id)responder {
    return %orig(regularPlayerCommand(command), view, title, responder);
}
+ (id)eventWithCommand:(id)command fromView:(id)view entry:(id)entry sendClick:(BOOL)click firstResponder:(id)responder {
    return %orig(regularPlayerCommand(command), view, entry, click, responder);
}
+ (id)eventWithCommand:(id)command fromView:(id)view displayTitle:(id)title entry:(id)entry externalClick:(BOOL)external firstResponder:(id)responder {
    return %orig(regularPlayerCommand(command), view, title, entry, external, responder);
}
+ (id)eventWithCommand:(id)command fromView:(id)view displayTitle:(id)title entry:(id)entry externalClick:(BOOL)external externallyInitialized:(BOOL)started transition:(id)transition sendClick:(BOOL)click firstResponder:(id)responder completionBlock:(id)done {
    return %orig(regularPlayerCommand(command), view, title, entry, external, started, transition, click, responder, done);
}
%end
%hook YTAccountScopedCommandResponderEvent
// All [21.51.1]
+ (id)eventWithAccountID:(id)account command:(id)command fromView:(id)view displayTitle:(id)title entry:(id)entry externalClick:(BOOL)external externallyInitialized:(BOOL)started transition:(id)transition sendClick:(BOOL)click firstResponder:(id)responder completionBlock:(id)done {
    return %orig(account, regularPlayerCommand(command), view, title, entry, external, started, transition, click, responder, done);
}
+ (id)eventForActiveIdentityInGlobalScopeWithCommand:(id)command fromView:(id)view displayTitle:(id)title entry:(id)entry externalClick:(BOOL)external externallyInitialized:(BOOL)started firstResponder:(id)responder completionBlock:(id)done {
    return %orig(regularPlayerCommand(command), view, title, entry, external, started, responder, done);
}
%end
%hook YTCoWatchWatchEndpointWrapperCommandHandlerImpl
// [21.51.1]
- (void)sendOriginalCommandWithNavigationEndpoint:(id)command fromView:(id)view entry:(id)entry sender:(id)sender completionBlock:(id)done {
    %orig(regularPlayerCommand(command), view, entry, sender, done);
}
%end
%hook YTCoWatchWatchEndpointWrapperCommandHandler
// The same class in older versions. [header]
- (void)sendOriginalCommandWithNavigationEndpoint:(id)command fromView:(id)view entry:(id)entry sender:(id)sender completionBlock:(id)done {
    %orig(regularPlayerCommand(command), view, entry, sender, done);
}
%end

#pragma mark - Start and end of a video

static BOOL gFresh;               // no content tick seen for the current video yet
static CFTimeInterval gStartedAt;

static void toggleFullscreen(void) {
    // The player answered this itself in older versions; in [21.51.1] its overlay manager and its overlay do. Exactly one is asked.
    id p = POYOPlayer.shared.controller;
    for (id target in @[p ?: NSNull.null, POYOPlayerPart(p, @"overlayManager") ?: NSNull.null, POYOPlayerPart(p, @"activeVideoPlayerOverlay") ?: NSNull.null])
        if ([target respondsToSelector:@selector(didPressToggleFullscreen)]) { [(YTPlayerViewController *)target didPressToggleFullscreen]; return; }
}
static BOOL isLargePlayer(void) { // not the miniplayer or Picture in Picture
    UIView *v = POYOPlayer.shared.controller.viewIfLoaded;
    return v.window && v.bounds.size.width > v.window.bounds.size.width * 0.45;
}
static void captionsOff(void) {
    id p = POYOPlayer.shared.controller;
    SEL plain = NSSelectorFromString(@"setActiveCaptionTrack:"), sourced = NSSelectorFromString(@"setActiveCaptionTrack:source:"); // the second is [21.51.1]
    if ([p respondsToSelector:plain]) ((void (*)(id, SEL, id))objc_msgSend)(p, plain, nil);
    else if ([p respondsToSelector:sourced]) ((void (*)(id, SEL, id, NSInteger))objc_msgSend)(p, sourced, nil, 0);
}
static void onTick(void) {
    POYOPlayer *p = POYOPlayer.shared;
    if (p.isAd || !p.videoID || p.isShort) return;
    if (gFresh) {
        gFresh = NO;
        gStartedAt = CACurrentMediaTime();
        BOOL asked = [gOpenFullscreen isEqualToString:p.videoID];
        gOpenFullscreen = nil;
        if ((asked || POYOBool(@"player_open_fullscreen")) && !p.isFullscreen && isLargePlayer() &&
            UIApplication.sharedApplication.applicationState == UIApplicationStateActive) toggleFullscreen();
    }
    // The app may turn captions on shortly after the first frame, so repeat for a moment.
    if (POYOBool(@"player_no_auto_captions") && CACurrentMediaTime() - gStartedAt < 1.5) captionsOff();
}

static BOOL advanceShort(void) {
    // The first is the player page's, the second is shared with the newer container page. Exactly one is sent. Both [21.51.1]
    SEL next = NSSelectorFromString(@"reelContentViewRequestsAdvanceToNextVideo:"), automatic = NSSelectorFromString(@"autoAdvanceControllerDidRequestNextReel:");
    UIViewController *c = POYOPlayerShortsController(POYOPlayer.shared.controller);
    if ([c respondsToSelector:next]) ((void (*)(id, SEL, id))objc_msgSend)(c, next, POYOPlayerPart(c, @"contentView"));
    else if ([c respondsToSelector:automatic]) ((void (*)(id, SEL, id))objc_msgSend)(c, automatic, POYOPlayerPart(c, @"autoAdvanceController"));
    else return NO;
    return YES;
}
static void onEnd(void) {
    POYOPlayer *p = POYOPlayer.shared;
    if (p.isShort) {
        BOOL background = UIApplication.sharedApplication.applicationState == UIApplicationStateBackground;
        if (POYOBool(background ? @"shorts_autoplay_background" : @"shorts_autoplay")) advanceShort();
        return;
    }
    if (POYOBool(@"player_loop")) { [p seekTo:0]; return; }
    NSString *mode = POYOString(@"player_exit_fullscreen");
    if (!p.isFullscreen || [mode isEqualToString:@"never"]) return;
    // Judge by the window: under Stage Manager its shape differs from the device orientation.
    CGSize size = p.controller.viewIfLoaded.window.bounds.size;
    BOOL wide = size.width > size.height;
    if ([mode isEqualToString:@"always"] || [mode isEqualToString:wide ? @"landscape" : @"portrait"]) toggleFullscreen();
}

%ctor {
    @autoreleasepool {
        NSString *play = @"Playback", *full = @"Fullscreen";
        POYOAddBool(@"playback_background", YES, POYOPagePlayer, play, @"Keep playing in the background", nil).needsRestart = YES;
        POYOAddBool(@"playback_pip", YES, POYOPagePlayer, play, @"Picture in Picture", @"Allows the floating video for every video.").needsRestart = YES;
        POYOAddBool(@"playback_pause_on_prompt", NO, POYOPagePlayer, play, @"Pause for spoken prompts", @"Pauses instead of lowering the volume when navigation or similar apps speak.").needsRestart = YES;
        POYOAddBool(@"player_loop", NO, POYOPagePlayer, play, @"Repeat videos", @"Does not apply to live streams.");
        POYOAddBool(@"player_no_auto_captions", NO, POYOPagePlayer, play, @"Start with captions off", @"You can still turn them on for each video.");
        POYOAddBool(@"player_skip_discretion", NO, POYOPagePlayer, play, @"Skip the content warning", @"Continues for you when YouTube asks whether to play a video. Does not get around age limits.");
        POYOAddBool(@"player_open_fullscreen", NO, POYOPagePlayer, full, @"Open videos in fullscreen", nil);
        POYOAddChoice(@"player_exit_fullscreen", @"never", @[@"never", @"portrait", @"landscape", @"always"],
                     @[@"Never", @"When the window is tall", @"When the window is wide", @"Always"], POYOPagePlayer, full, @"Leave fullscreen at the end", nil);

        POYOAddChoice(@"shorts_player", @"shorts", @[@"shorts", @"regular", @"fullscreen"], @[@"Shorts view", @"Normal video page", @"Normal video page, fullscreen"],
                     POYOPageShorts, play, @"Open Shorts in", @"The Shorts tab itself does not change.");
        POYOAddBool(@"shorts_autoplay", NO, POYOPageShorts, play, @"Continue to the next Short", @"Moves on instead of repeating.");
        POYOAddBool(@"shorts_autoplay_background", YES, POYOPageShorts, play, @"Continue in the background", @"The same while another app is in front or the iPad is locked.");
        POYOAddBool(@"shorts_no_background", NO, POYOPageShorts, play, @"Stop Shorts in the background", @"Shorts pause when you leave the app, other videos keep playing.");

        %init;
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserverForName:POYOVideoChanged object:nil queue:nil usingBlock:^(NSNotification *n) { gFresh = YES; enforcePolicy(); }];
        [center addObserverForName:POYOTimeChanged object:nil queue:nil usingBlock:^(NSNotification *n) { onTick(); }];
        [center addObserverForName:POYOPlayerEnded object:nil queue:nil usingBlock:^(NSNotification *n) { onEnd(); }];
    }
}
