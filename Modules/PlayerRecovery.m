// A terminal failure gets at most one native retry until playback has recovered. All player state lives on the main thread.
#import <YouTubeHeader/YTMainAppVideoPlayerOverlayViewController.h>
#import <YouTubeHeader/YTPlayerViewController.h>
#import "PlayerNativeRetry.h"
#import "POYOPlayer.h"
#import "POYOSettings.h"
#import "poyo_recovery.h"

extern id POYOPlayerPart(id owner, NSString *name); // PlayerCore.x
extern YTMainAppVideoPlayerOverlayViewController *POYOPlayerOverlayController(void);
extern BOOL POYOPlayerIsLive(void);
extern BOOL POYOPlayerInPiP(void); // PlayerPlayback.x
extern void POYORecordPlayback(NSString *message); // PlayerErrors.x
extern BOOL POYOBackupVisible(void); // PlayerBackup.m
extern void POYOPresentBackup(UIViewController *top, NSString *videoID, double position);

@interface YTPlayerViewController (POYORecovery)
- (void)pause;
@end

@interface POYORecoverySession : NSObject {
    @public poyo_recovery plan;
}
@property (nonatomic, weak) YTPlayerViewController *owner;
@property (nonatomic, copy) NSString *videoID;
@end
@implementation POYORecoverySession
@end
static POYORecoverySession *gSession;

static poyo_recovery_mode mode(void) {
    NSString *value = POYOString(@"playback_recovery");
    if ([value isEqualToString:@"auto"]) return POYO_RECOVERY_AUTO;
    if ([value isEqualToString:@"backup"]) return POYO_RECOVERY_BACKUP;
    if ([value isEqualToString:@"native"]) return POYO_RECOVERY_NATIVE;
    return POYO_RECOVERY_OFF;
}

static BOOL regularVideo(void) {
    POYOPlayer *p = POYOPlayer.shared;
    return !p.isShort && !p.isAd && !POYOPlayerIsLive() && p.videoID.length == 11 && poyo_recovery_video_id(p.videoID.UTF8String);
}

static POYORecoverySession *session(void) {
    POYOPlayer *p = POYOPlayer.shared;
    if (!gSession || gSession.owner != p.controller || ![gSession.videoID isEqualToString:p.videoID]) {
        gSession = [POYORecoverySession new];
        gSession.owner = (YTPlayerViewController *)p.controller;
        gSession.videoID = p.videoID;
    }
    return gSession;
}

// Don't cover a different page, resume a cast or bring back a video the user has left.
static UIViewController *watchPage(POYORecoverySession *s) {
    YTPlayerViewController *owner = s.owner;
    if (s != gSession || !owner || owner != POYOPlayer.shared.controller ||
        ![s.videoID isEqualToString:POYOPlayer.shared.videoID] || !regularVideo() || POYOBackupVisible() ||
        UIApplication.sharedApplication.applicationState != UIApplicationStateActive || POYOPlayerInPiP() ||
        ([owner respondsToSelector:@selector(isPlayingAd)] && owner.isPlayingAd) ||
        ([owner respondsToSelector:@selector(isMDXActive)] && [owner isMDXActive]) ||
        ([owner respondsToSelector:@selector(isInlinePlaybackActive)] && [owner isInlinePlaybackActive])) return nil;
    NSString *current = POYOPlayerPart(owner, @"contentVideoID") ?: POYOPlayerPart(owner, @"currentVideoID");
    if (current.length && ![s.videoID isEqualToString:current]) return nil;
    UIViewController *top = POYOTopController();
    UIView *view = owner.viewIfLoaded;
    if (!view.window || view.window != top.viewIfLoaded.window || top.isBeingDismissed || top.isBeingPresented) return nil;
    return [view isDescendantOfView:top.viewIfLoaded] ? top : nil;
}

// Some YouTube builds wrap the active controller. Require the exact controller or its shared video object.
static BOOL isCurrentItem(id controller, YTPlayerViewController *owner) {
    id active = POYOPlayerPart(owner, @"activeVideo");
    if (active == controller) return YES;
    id item = POYOPlayerPart(controller, @"singleVideo") ?: POYOPlayerPart(controller, @"videoData");
    if (item && (item == active || item == POYOPlayerPart(active, @"singleVideo") || item == POYOPlayerPart(active, @"videoData"))) return YES;
    id media = POYOPlayerPart(controller, @"playerItem");
    return media && media == POYOPlayerPart(active, @"playerItem");
}

static void openBackup(POYORecoverySession *s, double position) {
    UIViewController *top = watchPage(s);
    if (!top || ![s.owner respondsToSelector:@selector(pause)]) {
        POYORecordPlayback(@"Backup skipped because the local player is unavailable");
        return;
    }
    [s.owner pause];
    POYOPresentBackup(top, s.videoID, position);
}

static void checkReload(POYORecoverySession *s) {
    if (!s || s != gSession || !s->plan.waiting) return;
    if (!watchPage(s)) {
        s->plan.waiting = false;
        return;
    }
    POYOPlayer *p = POYOPlayer.shared;
    poyo_recovery_action action = poyo_recovery_tick(&s->plan, mode(), p.time, p.duration, NSProcessInfo.processInfo.systemUptime);
    if (action == POYO_RECOVERY_OPEN) {
        POYORecordPlayback(@"Native retry timed out after 12 seconds");
        openBackup(s, s->plan.position);
    } else if (action == POYO_RECOVERY_SEEK) {
        // Avoid seeking recursively from inside YouTube's time callback.
        dispatch_async(dispatch_get_main_queue(), ^{
            if (s->plan.waiting && watchPage(s) && p.time < 3 && p.time < s->plan.position - 1)
                [p seekTo:s->plan.position];
        });
    } else if (!s->plan.waiting) {
        POYORecordPlayback(s->plan.finished ? @"Native retry ended" : @"Native playback resumed");
    }
}

void POYOPlaybackFailed(YTSingleVideoController *controller) {
    if (mode() == POYO_RECOVERY_OFF || !regularVideo() || POYOBackupVisible()) return;
    POYORecoverySession *s = session();
    if (s->plan.finished) return;
    if (!isCurrentItem(controller, s.owner)) {
        POYORecordPlayback(@"Recovery skipped because the failed item could not be matched to the active video");
        return;
    }
    double position = POYOPlayer.shared.time, duration = POYOPlayer.shared.duration;
    // Let failWithError: finish first. It may zero the playhead or remove the failed item.
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!watchPage(s)) {
            POYORecordPlayback(@"Recovery skipped because the watch page is no longer active");
            return;
        }
        // YouTube may already have replaced the failed item while handling the error.
        id active = POYOPlayerPart(s.owner, @"activeVideo");
        if (active && !isCurrentItem(controller, s.owner)) return;
        poyo_recovery_mode choice = mode();
        double now = NSProcessInfo.processInfo.systemUptime;
        BOOL ready = poyo_recovery_can_retry(&s->plan, position, now);
        POYONativeRetry retry = nil;
        if (ready && (choice == POYO_RECOVERY_AUTO || choice == POYO_RECOVERY_NATIVE))
            retry = POYOPrepareNativeRetry(active ? controller : nil, active, POYOPlayerOverlayController());
        poyo_recovery_action action = poyo_recovery_failed(&s->plan, choice, retry != nil, position, duration, now);
        if (action == POYO_RECOVERY_OPEN) {
            if (choice == POYO_RECOVERY_BACKUP) POYORecordPlayback(@"Backup player selected in settings");
            else if (!ready) POYORecordPlayback(@"Playback failed again before the native retry stabilized");
            else POYORecordPlayback(@"No native reload or retry action available for this player");
            openBackup(s, s->plan.position);
        } else if (action == POYO_RECOVERY_RELOAD) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, POYO_RECOVERY_TIMEOUT * NSEC_PER_SEC),
                           dispatch_get_main_queue(), ^{ if (s->plan.started == now) checkReload(s); });
            retry();
        } else if (s->plan.finished) POYORecordPlayback(@"No further native retry available");
    });
}

__attribute__((constructor)) static void setupRecovery(void) {
    @autoreleasepool {
        POYOAddChoice(@"playback_recovery", @"auto", @[@"auto", @"backup", @"native", @"off"],
            @[@"Automatic", @"Backup player on error", @"Retry native player only", @"Off"],
            POYOPagePlayer, @"Playback recovery", @"When playback stops",
            @"Automatic retries in YouTube’s player first. If the retry is unavailable, fails again right away or stalls for 12 seconds, the embedded player opens here near the same time. Some videos don’t allow embedding.");
        POYOAddBool(@"button_backup", YES, POYOPagePlayer, @"Playback recovery", @"Show backup player button",
            @"Open the same video in YouTube’s embedded player without waiting for an error. It has its own controls and sign-in.");
        POYOOverlayButton *button = [POYOOverlayButton new];
        button.identifier = @"poyotube.button_backup";
        button.symbol = @"play.rectangle";
        button.label = @"Open backup player";
        button.visible = ^BOOL { return POYOBool(@"button_backup") && regularVideo(); };
        button.tap = ^(UIView *source) {
            if (!regularVideo()) return;
            POYORecoverySession *s = session();
            if (watchPage(s)) openBackup(s, poyo_recovery_manual(&s->plan, POYOPlayer.shared.time));
        };
        POYOAddOverlayButton(button);

        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserverForName:POYOVideoChanged object:nil queue:nil usingBlock:^(NSNotification *note) {
            gSession = nil;
        }];
        [center addObserverForName:POYOTimeChanged object:nil queue:nil usingBlock:^(NSNotification *note) {
            if (!POYOBackupVisible()) { checkReload(gSession); return; }
            // A delayed native start must not play audio behind the backup player.
            POYORecoverySession *s = gSession;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (s == gSession && s.owner == POYOPlayer.shared.controller && POYOBackupVisible() &&
                    [s.owner respondsToSelector:@selector(pause)]) [s.owner pause];
            });
        }];
        [center addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
            if (gSession) gSession->plan.waiting = false;
        }];
        [center addObserverForName:POYOSettingChanged object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
            if ([note.userInfo[@"key"] isEqualToString:@"playback_recovery"]) gSession = nil;
        }];
    }
}
