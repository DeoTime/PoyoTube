// Hardware keyboard shortcuts. Holding Command lists them; they use the same letters as YouTube on the web.
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <YouTubeHeader/YTMainAppVideoPlayerOverlayView.h>
#import <YouTubeHeader/YTMainAppVideoPlayerOverlayViewController.h>
#import <YouTubeHeader/YTMainWindow.h>
#import <YouTubeHeader/YTPlayerViewController.h>
#import "POYOSettings.h"
#import "POYOPlayer.h"

extern void POYOShellOpenSettings(void); // ShellSettings.m

@interface YTPlayerViewController (PoyoTubeKeys) // [21.51.1]
- (void)play;
- (void)pause;
@end
@interface YTMainAppVideoPlayerOverlayViewController (PoyoTubeKeys) // [21.51.1]
- (void)didPressToggleFullscreen;
@end

#pragma mark - Finding the first responder

static __weak UIResponder *gFirst;
@interface UIResponder (PoyoTubeKeys)
- (void)poyo_keysReport:(id)sender;
@end
@implementation UIResponder (PoyoTubeKeys)
- (void)poyo_keysReport:(id)sender { gFirst = self; }
@end
static UIResponder *firstResponder(void) {
    gFirst = nil;
    [UIApplication.sharedApplication sendAction:@selector(poyo_keysReport:) to:nil from:nil forEvent:nil];
    return gFirst;
}

#pragma mark - Player access

static double gLastTime;
static CFTimeInterval gLastAdvance;
static YTPlayerViewController *player(void) { return (YTPlayerViewController *)POYOPlayer.shared.controller; }

// The headers have no "is playing" call. The clock moving within the last moment says the same thing.
static BOOL isPlaying(void) { return CACurrentMediaTime() - gLastAdvance < 0.8; }

static YTMainAppVideoPlayerOverlayViewController *overlay(void) {
    id o = [player() respondsToSelector:@selector(activeVideoPlayerOverlay)] ? [player() activeVideoPlayerOverlay] : nil; // [21.51.1]
    return [o isKindOfClass:%c(YTMainAppVideoPlayerOverlayViewController)] ? o : nil;
}
static UIControl *captionsButton(void) {
    YTMainAppVideoPlayerOverlayViewController *o = overlay();
    UIView *view = [o respondsToSelector:@selector(videoPlayerOverlayView)] ? (UIView *)[o videoPlayerOverlayView] : nil;                                  // [21.51.1]
    UIView *controls = [view respondsToSelector:@selector(controlsOverlayView)] ? (UIView *)[(YTMainAppVideoPlayerOverlayView *)view controlsOverlayView] : nil; // [21.51.1]
    SEL sel = NSSelectorFromString(@"closedCaptionsOrSubtitlesButton"); // [21.51.1]
    id button = [controls respondsToSelector:sel] ? ((id (*)(id, SEL))objc_msgSend)(controls, sel) : nil;
    return [button isKindOfClass:UIControl.class] && ((UIControl *)button).enabled ? button : nil;
}

// [21.51.1] has this on the overlay. In [header], and older versions, it is on the player.
static id fullscreenTarget(void) {
    if ([player() respondsToSelector:@selector(didPressToggleFullscreen)]) return player();
    return [overlay() respondsToSelector:@selector(didPressToggleFullscreen)] ? overlay() : nil;
}

static void changeSpeed(double by) {
    YTMainAppVideoPlayerOverlayViewController *o = overlay();
    double speed = MIN(MAX(round(([o currentPlaybackRate] + by) * 20) / 20, 0.25), 8); // [21.51.1]
    [o setPlaybackRate:speed];                                                        // [21.51.1]
    POYOToast([NSString stringWithFormat:@"Speed %g×", speed]);
}

static void run(NSString *what) {
    POYOPlayer *p = POYOPlayer.shared;
    double step = POYOInt(@"keys_seek_seconds");
    if ([what isEqualToString:@"settings"]) POYOShellOpenSettings();
    else if ([what isEqualToString:@"toggle"]) { if (isPlaying()) [player() pause]; else [player() play]; }
    else if ([what isEqualToString:@"back"]) [p seekTo:p.time - step];
    else if ([what isEqualToString:@"forward"]) [p seekTo:p.time + step];
    else if ([what isEqualToString:@"slower"]) changeSpeed(-0.25);
    else if ([what isEqualToString:@"faster"]) changeSpeed(0.25);
    else if ([what isEqualToString:@"fullscreen"]) [fullscreenTarget() didPressToggleFullscreen];
    else if ([what isEqualToString:@"captions"]) [captionsButton() sendActionsForControlEvents:UIControlEventTouchUpInside];
}

#pragma mark - Commands

static NSString *signature(UIKeyCommand *c) { return [NSString stringWithFormat:@"%ld %@", (long)c.modifierFlags, c.input.lowercaseString]; }

static NSArray<UIKeyCommand *> *shortcuts(UIWindow *window, NSArray<UIKeyCommand *> *existing) {
    if (!POYOBool(@"keys_on") || window.windowLevel != UIWindowLevelNormal) return @[];
    UIResponder *first = firstResponder();
    NSMutableSet *taken = [NSMutableSet new];
    for (UIKeyCommand *c in existing) [taken addObject:signature(c)];
    // Anything the app handles, below or above the window, keeps working as it does now.
    for (UIResponder *r = first ?: window.nextResponder; r; r = r.nextResponder)
        if (r != window) for (UIKeyCommand *c in r.keyCommands) [taken addObject:signature(c)];

    NSMutableArray<UIKeyCommand *> *out = [NSMutableArray new];
    void (^add)(NSString *, NSString *, UIKeyModifierFlags, NSString *) = ^(NSString *title, NSString *input, UIKeyModifierFlags flags, NSString *what) {
        UIKeyCommand *c = [UIKeyCommand commandWithTitle:title image:nil action:@selector(poyo_keyCommand:) input:input modifierFlags:flags propertyList:what];
        c.discoverabilityTitle = title;
        if (![taken containsObject:signature(c)]) [out addObject:c];
    };
    add(@"PoyoTube settings", @"o", UIKeyModifierCommand | UIKeyModifierShift, @"settings");
    BOOL typing = [first conformsToProtocol:@protocol(UITextInput)];
    YTPlayerViewController *p = player();
    // Plain letters only while the player's own window is in front and nothing is being typed.
    UIViewController *front = window.rootViewController;
    while (front.presentedViewController) front = front.presentedViewController; // the full-screen player may itself be presented
    if (typing || !p || !POYOPlayer.shared.videoID || p.viewIfLoaded.window != window || !front.viewIfLoaded || ![p.view isDescendantOfView:front.view]) return out;
    if ([p respondsToSelector:@selector(play)] && [p respondsToSelector:@selector(pause)]) add(@"Play or pause", @"k", 0, @"toggle");
    if (!POYOPlayer.shared.isAd) {
        NSInteger step = POYOInt(@"keys_seek_seconds");
        add([NSString stringWithFormat:@"Back %ld seconds", (long)step], @"j", 0, @"back");
        add([NSString stringWithFormat:@"Forward %ld seconds", (long)step], @"l", 0, @"forward");
        if ([overlay() respondsToSelector:@selector(setPlaybackRate:)] && [overlay() respondsToSelector:@selector(currentPlaybackRate)]) {
            add(@"Slower", @",", UIKeyModifierShift, @"slower");
            add(@"Faster", @".", UIKeyModifierShift, @"faster");
        }
    }
    if (!POYOPlayer.shared.isShort && fullscreenTarget()) add(@"Full screen", @"f", 0, @"fullscreen");
    if (captionsButton()) add(@"Captions", @"c", 0, @"captions");
    return out;
}

%group Keys
// [21.51.1] class; keyCommands is UIKit's. The window is the end of the responder chain, so every view gets the key first.
%hook YTMainWindow
- (NSArray<UIKeyCommand *> *)keyCommands {
    NSArray *existing = %orig;
    NSArray *extra = shortcuts(self, existing);
    return extra.count ? [existing ?: @[] arrayByAddingObjectsFromArray:extra] : existing;
}
%new
- (void)poyo_keyCommand:(UIKeyCommand *)command {
    if ([command.propertyList isKindOfClass:NSString.class]) run(command.propertyList);
}
%end
%end

%ctor {
    @autoreleasepool {
        POYOAddBool(@"keys_on", YES, POYOPageGestures, @"Hardware keyboard", @"Player shortcuts",
            @"K plays or pauses, J and L skip, F is full screen, C is captions, Shift with comma or full stop changes speed. Hold Command to see the list.");
        POYOSetting *step = POYOAddNumber(@"keys_seek_seconds", POYOKindInt, 10, 1, 60, POYOPageGestures, @"Hardware keyboard", @"Skip length", @"Seconds skipped by J and L.");
        step.dependsOn = @"keys_on";
        [NSNotificationCenter.defaultCenter addObserverForName:POYOTimeChanged object:nil queue:nil usingBlock:^(NSNotification *note) {
            double now = POYOPlayer.shared.time;
            if (now != gLastTime) { gLastTime = now; gLastAdvance = CACurrentMediaTime(); }
        }];
        Class window = %c(YTMainWindow) ?: UIWindow.class;
        %init(Keys, YTMainWindow = window);
    }
}
