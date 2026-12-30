// Feeds POYOPlayer from the app's player, hosts the overlay button row, and holds helpers shared by the Player*.x files.
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <YouTubeHeader/YTMainAppControlsOverlayView.h>
#import <YouTubeHeader/YTMainAppVideoPlayerOverlayViewController.h>
#import <YouTubeHeader/YTPlayerViewController.h>
#import "POYOPlayer.h"
#import "POYOSettings.h"

NSString *const POYOPlayerEnded = @"POYOPlayerEnded"; // posted once when content (not an ad or a live stream) is about to finish
BOOL POYOPlayerApplyingRate = NO;                    // set while PoyoTube, not the user, changes the speed

extern BOOL POYOPlayerInPiP(void); // PlayerPlayback.x

@interface YTSingleVideo (POYOPlayer)
- (BOOL)isLivePlayback;
@end

static __weak YTPlayerViewController *gPlayer;
static NSHashTable<YTPlayerViewController *> *gPlayers;
static CFTimeInterval gLastTick;
static BOOL gEnded, gLive;
static int gDurationGrowth;

#pragma mark - Shared helpers

// Reads an object from a no-argument getter or, failing that, the matching ivar. Returns nil when neither exists.
id POYOPlayerPart(id owner, NSString *name) {
    if (!owner) return nil;
    SEL sel = NSSelectorFromString(name);
    Method m = class_getInstanceMethod(object_getClass(owner), sel);
    if (m && method_getNumberOfArguments(m) == 2) {
        char type[2] = {0};
        method_getReturnType(m, type, sizeof(type));
        if (type[0] == '@') return ((id (*)(id, SEL))objc_msgSend)(owner, sel);
    }
    Ivar v = class_getInstanceVariable(object_getClass(owner), [@"_" stringByAppendingString:name].UTF8String);
    const char *encoding = v ? ivar_getTypeEncoding(v) : NULL;
    return encoding && encoding[0] == '@' ? object_getIvar(owner, v) : nil;
}

// Reads a float getter; -1 when the object has none of that type.
float POYOPlayerFloat(id owner, NSString *name) {
    SEL sel = NSSelectorFromString(name);
    Method m = owner ? class_getInstanceMethod(object_getClass(owner), sel) : NULL;
    char type[2] = {0};
    if (m && method_getNumberOfArguments(m) == 2) method_getReturnType(m, type, sizeof(type));
    return type[0] == 'f' ? ((float (*)(id, SEL))objc_msgSend)(owner, sel) : -1;
}

// Some configurations put all overlays into one wrapper controller, which does not answer for them. This looks inside it. [21.51.1]
static id overlayThat(id overlay, BOOL (^fits)(id candidate)) {
    if (!overlay || fits(overlay)) return overlay;
    NSArray *inside = POYOPlayerPart(overlay, @"overlayViewControllers");
    if ([inside isKindOfClass:NSArray.class]) for (id o in [inside copy]) if (fits(o)) return o;
    return nil;
}
YTMainAppVideoPlayerOverlayViewController *POYOPlayerOverlayController(void) {
    for (NSString *role in @[@"activeVideoPlayerOverlay", @"contentVideoPlayerOverlay"]) {
        id found = overlayThat(POYOPlayerPart(POYOPlayer.shared.controller, role), ^BOOL(id o) { return [o isKindOfClass:%c(YTMainAppVideoPlayerOverlayViewController)]; });
        if (found) return found;
    }
    return nil;
}
YTSingleVideoController *POYOPlayerActiveVideo(void) {
    // Newer versions may wrap the video in another class with the same getters, so callers check for each setter. [21.51.1]
    id video = POYOPlayerPart(POYOPlayer.shared.controller, @"activeVideo");
    return [video respondsToSelector:@selector(selectableVideoFormats)] ? video : nil;
}
BOOL POYOPlayerIsLive(void) { return gLive; }

// The Shorts page (or nil), whether it contains the player, shows the player's view, or only owns it. Nearest first.
// [21.51.1] has two kinds of page, YTReelPlayerViewController and YTReelContainerViewController, inside one root controller.
UIViewController *POYOPlayerShortsController(UIViewController *player) {
    NSMutableArray *owners = [NSMutableArray new];
    for (UIViewController *c = player.parentViewController; c; c = c.parentViewController) [owners addObject:c];
    for (UIResponder *r = player.viewIfLoaded.superview; r && ![r isKindOfClass:%c(YTWatchViewController)]; r = r.nextResponder)
        if ([r isKindOfClass:UIViewController.class]) [owners addObject:r];
    for (NSString *role in @[@"parentResponder", @"UIDelegate", @"eventsDelegate"]) {
        id owner = POYOPlayerPart(player, role);
        if (owner) [owners addObject:owner];
    }
    for (id c in owners) // the Sub class is from older versions
        if ([c isKindOfClass:%c(YTReelPlayerViewController)] || [c isKindOfClass:%c(YTReelPlayerViewControllerSub)] ||
            [c isKindOfClass:%c(YTReelContainerViewController)] || [c isKindOfClass:%c(YTReelWatchRootViewController)]) return c;
    return nil;
}

float POYOPlayerRate(void) {
    // Works for Shorts too, which have no main overlay. [21.51.1]
    float active = POYOPlayerFloat(POYOPlayerPart(POYOPlayer.shared.controller, @"activePlaybackRateModel"), @"activeRate");
    if (active > 0) return active;
    YTMainAppVideoPlayerOverlayViewController *overlay = POYOPlayerOverlayController();
    float rate = [overlay respondsToSelector:@selector(currentPlaybackRate)] ? (float)[overlay currentPlaybackRate] : 1;
    return rate > 0 ? rate : 1;
}
void POYOPlayerSetRate(float rate) {
    YTPlayerViewController *player = (YTPlayerViewController *)POYOPlayer.shared.controller;
    if (!player || rate <= 0) return;
    id speed = POYOPlayerPart(player, @"varispeedController");
    SEL select = @selector(varispeedSwitchController:didSelectRate:);
    POYOPlayerApplyingRate = YES;
    // The app has moved this delegate role between classes, so ask each holder in turn. [21.51.1] The overlay manager has it.
    id target = nil;
    for (id candidate in @[POYOPlayerPart(speed, @"delegate") ?: NSNull.null, player, POYOPlayerPart(player, @"overlayManager") ?: NSNull.null])
        if ([candidate respondsToSelector:select]) { target = candidate; break; }
    if (target) [(id<YTVarispeedSwitchControllerDelegate>)target varispeedSwitchController:speed didSelectRate:rate];
    else {
        SEL direct = @selector(setPlaybackRate:);
        Method m = class_getInstanceMethod(object_getClass(player), direct);
        char type[2] = {0};
        if (m && method_getNumberOfArguments(m) == 3) method_getArgumentType(m, 2, type, sizeof(type));
        YTMainAppVideoPlayerOverlayViewController *overlay = POYOPlayerOverlayController();
        if (type[0] == 'f') ((void (*)(id, SEL, float))objc_msgSend)(player, direct, rate); // [21.51.1]
        else if ([overlay respondsToSelector:direct]) [overlay setPlaybackRate:rate];
    }
    POYOPlayerApplyingRate = NO;
}
NSString *POYOPlayerSpeedText(float rate) {
    static NSNumberFormatter *f; static dispatch_once_t once;
    dispatch_once(&once, ^{ f = [NSNumberFormatter new]; f.numberStyle = NSNumberFormatterDecimalStyle; f.maximumFractionDigits = 2; });
    return [[f stringFromNumber:@(rate)] stringByAppendingString:@"\u00D7"];
}

@interface POYOPopoverStyle : NSObject <UIPopoverPresentationControllerDelegate>
@end
@implementation POYOPopoverStyle
// Stay a popover in narrow Split View instead of turning into a full-screen sheet over the video.
- (UIModalPresentationStyle)adaptivePresentationStyleForPresentationController:(UIPresentationController *)c traitCollection:(UITraitCollection *)t {
    return UIModalPresentationNone;
}
@end
void POYOPlayerPresentPopover(UIViewController *content, UIView *source) {
    static POYOPopoverStyle *style; static dispatch_once_t once;
    dispatch_once(&once, ^{ style = [POYOPopoverStyle new]; });
    UIViewController *top = POYOTopController();
    if (!top) return;
    content.modalPresentationStyle = UIModalPresentationPopover;
    UIPopoverPresentationController *pop = content.popoverPresentationController;
    BOOL anchored = source.window && source.window == top.view.window;
    UIView *anchor = anchored ? source : top.view;
    pop.delegate = style;
    pop.sourceView = anchor;
    pop.sourceRect = anchored ? anchor.bounds : CGRectMake(CGRectGetMidX(anchor.bounds), CGRectGetMidY(anchor.bounds), 1, 1);
    if (!anchored) pop.permittedArrowDirections = 0;
    [top presentViewController:content animated:YES completion:nil];
}

#pragma mark - State feed

static BOOL isInline(YTPlayerViewController *p) {
    return [p respondsToSelector:@selector(isInlinePlaybackActive)] && [p isInlinePlaybackActive];
}
static NSString *videoIDOf(YTPlayerViewController *p) {
    NSString *content = POYOPlayerPart(p, @"contentVideoID"); // stays on the real video while an ad plays
    return content.length ? content : POYOPlayerPart(p, @"currentVideoID");
}
static BOOL showsLive(void) {
    id video = POYOPlayerPart(POYOPlayer.shared.controller, @"activeVideo");
    for (id data in @[POYOPlayerPart(video, @"videoData") ?: NSNull.null, POYOPlayerPart(video, @"singleVideo") ?: NSNull.null])
        if ([data isKindOfClass:%c(YTSingleVideo)] && [data respondsToSelector:@selector(isLivePlayback)] && [(YTSingleVideo *)data isLivePlayback]) return YES; // [21.51.1]
    // Older versions have the answer only in the bar; the first path is the one in [21.51.1].
    id bar = POYOPlayerPart(POYOPlayerPart(POYOPlayerOverlayController(), @"playerBarController"), @"playerBar");
    for (id view in @[POYOPlayerPart(POYOPlayerPart(bar, @"modularPlayerBar"), @"view") ?: NSNull.null,
                      POYOPlayerPart(bar, @"segmentablePlayerBar") ?: NSNull.null, POYOPlayerPart(bar, @"playerBar") ?: NSNull.null])
        if ([view respondsToSelector:@selector(isVideoModeLive)]) return [(YTModularPlayerBarView *)view isVideoModeLive];
    return NO;
}
static void syncFullscreen(void) {
    // Ads bring an overlay of their own, which answers the same question. [21.51.1]
    id overlay = overlayThat(POYOPlayerPart(POYOPlayer.shared.controller, @"activeVideoPlayerOverlay"),
                             ^BOOL(id o) { return [o respondsToSelector:@selector(isFullscreen)]; });
    if (overlay)
        [POYOPlayer.shared noteFullscreen:[(YTMainAppVideoPlayerOverlayViewController *)overlay isFullscreen]];
    else if (!POYOPlayer.shared.isAd) [POYOPlayer.shared noteFullscreen:NO];
}
static void closePlayer(void) {
    gPlayer = nil; gLive = gEnded = NO;
    [POYOPlayer.shared noteFullscreen:NO];
    if (POYOPlayer.shared.videoID) [POYOPlayer.shared noteVideo:nil isShort:NO];
}

static void feed(YTPlayerViewController *p) {
    if (!NSThread.isMainThread) {
        __weak YTPlayerViewController *weak = p;
        dispatch_async(dispatch_get_main_queue(), ^{ YTPlayerViewController *strong = weak; if (strong) feed(strong); });
        return;
    }
    if (isInline(p)) return;
    POYOPlayer *state = POYOPlayer.shared;
    NSString *videoID = videoIDOf(p);
    if (!videoID.length) { if (gPlayer == p) closePlayer(); return; }
    BOOL isShort = POYOPlayerShortsController(p) != nil;
    // Picture in Picture can take the view off its page. The Short must not turn into a "new" regular video then.
    if (!isShort && state.isShort && gPlayer == p && !p.viewIfLoaded.window) isShort = YES;
    gPlayer = p; state.controller = p;
    [gPlayers addObject:p];
    if (![videoID isEqualToString:state.videoID]) { gEnded = gLive = NO; gDurationGrowth = 0; }
    [state noteVideo:videoID isShort:isShort];
    syncFullscreen(); // before the tick, whose observers decide by it
    if (![p respondsToSelector:@selector(currentVideoMediaTime)] || ![p respondsToSelector:@selector(currentVideoTotalMediaTime)]) return;

    double time = [p currentVideoMediaTime], duration = [p currentVideoTotalMediaTime];
    BOOL ad = [p respondsToSelector:@selector(isPlayingAd)] && p.isPlayingAd;
    if (!isfinite(time) || !isfinite(duration) || (time == state.time && duration == state.duration && ad == state.isAd)) return;
    // A live stream has no end: its length keeps growing. Without this check it would look permanently "about to finish".
    if (!ad && !state.isAd && state.duration > 0 && duration > state.duration + 0.2) gDurationGrowth++;
    gLive = !ad && (gDurationGrowth >= 3 || showsLive());
    double step = time - state.time;
    [state noteTime:time duration:duration isAd:ad];

    double margin = step > 0 && step < 3 ? MIN(MAX(step * 1.2, 0.25), 1.5) : 0.5; // about one tick ahead at any speed
    double left = duration - time;
    if (ad || gLive || duration <= 1) return;
    if (left > MIN(2, duration / 2)) gEnded = NO;
    else if (left <= margin && !gEnded) {
        gEnded = YES;
        [NSNotificationCenter.defaultCenter postNotificationName:POYOPlayerEnded object:state];
    }
}

// Backstop for app versions without the time callbacks below; also notices a closed player and fullscreen changes.
static void poll(void) {
    BOOL ticking = CACurrentMediaTime() - gLastTick < 1.5;
    YTPlayerViewController *p = gPlayer;
    if (!ticking && !p.viewIfLoaded.window) {
        YTPlayerViewController *other = nil;
        for (YTPlayerViewController *c in gPlayers.allObjects)
            if (c.viewIfLoaded.window && !isInline(c) && videoIDOf(c).length) { other = c; break; }
        if (other) p = other;
        else if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) {
            // A full-screen page over the player and Picture in Picture also take its view out of the window. Treating that as
            // closed would start the same video "anew" afterwards and apply all the per-video defaults again.
            BOOL away = p && videoIDOf(p).length && (POYOPlayerInPiP() || POYOTopController().presentingViewController);
            if (!away) { if (POYOPlayer.shared.videoID) closePlayer(); return; }
        }
    }
    if (!p) return;
    if (!ticking) feed(p);
    syncFullscreen();
}

%hook YTPlayerViewController
// UIKit method, inherited. [21.51.1]
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    [gPlayers addObject:self];
}
// [21.51.1]
- (void)setPlayerViewLayout:(int)layout {
    %orig;
    dispatch_async(dispatch_get_main_queue(), ^{ syncFullscreen(); });
}
// Playback time callback of older versions. Should a version call both, the second finds nothing new and stops in feed().
- (void)singleVideo:(id)video currentVideoTimeDidChange:(id)time {
    %orig;
    if (!isInline(self)) gLastTick = CACurrentMediaTime();
    feed(self);
}
// The same for videos and Shorts, which share this player class. [21.51.1]
- (void)potentiallyMutatedSingleVideo:(id)video currentVideoTimeDidChange:(id)time {
    %orig;
    if (!isInline(self)) gLastTick = CACurrentMediaTime();
    feed(self);
}
%end

#pragma mark - Overlay buttons

static const CGFloat kButtonSide = 44;

// Covers the whole controls overlay but only its buttons take touches.
@interface POYOPlayerButtonRow : UIView
- (void)placeButtons;
@end

@implementation POYOPlayerButtonRow {
    NSArray<POYOOverlayButton *> *_models;
    NSMutableArray<UIButton *> *_buttons;
    NSMutableDictionary<NSNumber *, NSString *> *_shownSymbols;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    _models = POYOOverlayButtons();
    _buttons = [NSMutableArray new];
    _shownSymbols = [NSMutableDictionary new];
    [_models enumerateObjectsUsingBlock:^(POYOOverlayButton *model, NSUInteger i, BOOL *stop) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.tag = (NSInteger)i;
        b.tintColor = UIColor.whiteColor; // always over video, in light and dark
        b.accessibilityIdentifier = model.identifier;
        b.pointerInteractionEnabled = YES;
        b.layer.shadowOpacity = 0.6; b.layer.shadowRadius = 2; b.layer.shadowOffset = CGSizeZero;
        [b addTarget:self action:@selector(tapped:) forControlEvents:UIControlEventTouchUpInside];
        if (model.longPress) {
            [b addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(held:)]];
            UITapGestureRecognizer *secondary = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(held:)];
            secondary.buttonMaskRequired = UIEventButtonMaskSecondary; // right click on a trackpad or mouse
            [b addGestureRecognizer:secondary];
            __weak UIButton *weakButton = b;
            b.accessibilityCustomActions = @[[[UIAccessibilityCustomAction alloc] initWithName:@"Alternate action" actionHandler:^BOOL(UIAccessibilityCustomAction *a) {
                UIButton *source = weakButton;
                if (source) model.longPress(source);
                return source != nil;
            }]];
        }
        [self->_buttons addObject:b];
        [self addSubview:b];
    }];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:POYOSettingChanged object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:POYOVideoChanged object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(ticked) name:POYOTimeChanged object:nil];
    return self;
}
- (void)refresh { // settings may change on any thread
    __weak typeof(self) weak = self;
    dispatch_async(dispatch_get_main_queue(), ^{ [weak.superview setNeedsLayout]; });
}
- (void)ticked { if (self.hidden != POYOPlayer.shared.isAd) [self refresh]; } // an ad started or ended while the controls were showing
- (void)tapped:(UIButton *)b { if ((NSUInteger)b.tag < _models.count && _models[b.tag].tap) _models[b.tag].tap(b); }
- (void)held:(UIGestureRecognizer *)g {
    BOOL fire = [g isKindOfClass:UITapGestureRecognizer.class] ? g.state == UIGestureRecognizerStateEnded : g.state == UIGestureRecognizerStateBegan;
    NSUInteger i = (NSUInteger)g.view.tag;
    if (fire && i < _models.count && _models[i].longPress) _models[i].longPress(g.view);
}
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    for (UIButton *b in _buttons) if (!b.hidden && CGRectContainsPoint(b.frame, point)) return YES;
    return NO;
}

// Finds what the app itself shows along the top edge, in host coordinates.
- (void)collectFrom:(UIView *)view host:(UIView *)host depth:(int)depth controls:(NSMutableArray<NSValue *> *)controls labels:(NSMutableArray<NSValue *> *)labels {
    CGFloat band = host.safeAreaInsets.top + 64;
    for (UIView *s in view.subviews) {
        if (s == self || s.hidden) continue;
        BOOL isLabel = [s isKindOfClass:UILabel.class], isControl = [s isKindOfClass:UIControl.class];
        if (!isLabel && !isControl) { if (depth > 0) [self collectFrom:s host:host depth:depth - 1 controls:controls labels:labels]; continue; }
        CGRect r = [s convertRect:s.bounds toView:host];
        if (r.size.width <= 0 || r.size.height <= 0 || r.size.height > 80 || CGRectGetMidY(r) > band) continue;
        if (isLabel) {
            if (!((UILabel *)s).text.length) continue;
            r.size.width = MIN(r.size.width, s.intrinsicContentSize.width);
            [labels addObject:[NSValue valueWithCGRect:r]];
        } else [controls addObject:[NSValue valueWithCGRect:r]];
    }
}
- (void)placeButtons {
    UIView *host = self.superview;
    if (!host) return;
    self.frame = host.bounds;
    self.hidden = POYOPlayer.shared.isAd;
    NSMutableArray<NSValue *> *controls = [NSMutableArray new], *obstacles = [NSMutableArray new];
    [self collectFrom:host host:host depth:3 controls:controls labels:obstacles];

    UIEdgeInsets safe = host.safeAreaInsets;
    CGFloat width = host.bounds.size.width, right = width - safe.right - 8, left = safe.left + 8;
    CGFloat x = right, centerY = safe.top + 30;
    BOOL foundCluster = NO;
    for (NSValue *v in controls) {
        CGRect r = v.CGRectValue;
        if (CGRectGetMidX(r) <= width / 2) { [obstacles addObject:v]; continue; }
        x = MIN(x, CGRectGetMinX(r) - 4);
        centerY = foundCluster ? MIN(centerY, CGRectGetMidY(r)) : CGRectGetMidY(r);
        foundCluster = YES;
    }
    for (UIButton *b in _buttons) {
        POYOOverlayButton *model = _models[b.tag];
        b.hidden = model.visible && !model.visible();
        if (b.hidden) continue;
        if (![_shownSymbols[@(b.tag)] isEqualToString:model.symbol]) { // a model may change its symbol to show state
            UIImageSymbolConfiguration *c = [UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightMedium];
            [b setImage:[UIImage systemImageNamed:model.symbol withConfiguration:c] forState:UIControlStateNormal];
            _shownSymbols[@(b.tag)] = model.symbol;
        }
        b.accessibilityLabel = model.label;
        CGRect frame = CGRectMake(x - kButtonSide, centerY - kButtonSide / 2, kButtonSide, kButtonSide);
        BOOL blocked = CGRectGetMinX(frame) < left;
        for (NSValue *v in obstacles) blocked = blocked || CGRectIntersectsRect(CGRectInset(v.CGRectValue, -4, 0), frame);
        if (blocked) { // wrap below when the window is narrow or the title is long
            [obstacles removeAllObjects];
            centerY += kButtonSide + 4;
            frame = CGRectMake(right - kButtonSide, centerY - kButtonSide / 2, kButtonSide, kButtonSide);
        }
        b.frame = frame;
        x = CGRectGetMinX(frame);
    }
}
@end

static const void *kRowKey = &kRowKey;
static POYOPlayerButtonRow *rowFor(UIView *overlay, BOOL create) {
    POYOPlayerButtonRow *row = objc_getAssociatedObject(overlay, kRowKey);
    if (!row && create && POYOOverlayButtons().count) {
        row = [[POYOPlayerButtonRow alloc] initWithFrame:overlay.bounds];
        objc_setAssociatedObject(overlay, kRowKey, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        row.alpha = [overlay respondsToSelector:@selector(isOverlayVisible)] && ((YTMainAppControlsOverlayView *)overlay).isOverlayVisible;
        [overlay addSubview:row];
    }
    return row;
}

%hook YTMainAppControlsOverlayView
// [21.51.1]
- (void)layoutSubviews {
    %orig;
    [rowFor(self, YES) placeButtons];
}
// [21.51.1]
- (void)setOverlayVisible:(BOOL)visible {
    %orig;
    POYOPlayerButtonRow *row = rowFor(self, NO);
    if (visible && row) { [self bringSubviewToFront:row]; [row placeButtons]; }
    [UIView animateWithDuration:0.2 delay:0 options:UIViewAnimationOptionBeginFromCurrentState animations:^{ row.alpha = visible ? 1 : 0; } completion:nil];
    [NSNotificationCenter.defaultCenter postNotificationName:POYOOverlayShown object:POYOPlayer.shared userInfo:@{@"visible": @(visible)}];
}
%end

%ctor {
    @autoreleasepool {
        gPlayers = [NSHashTable weakObjectsHashTable];
        %init;
        dispatch_async(dispatch_get_main_queue(), ^{
            NSTimer *timer = [NSTimer timerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) { poll(); }];
            timer.tolerance = 0.1;
            [NSRunLoop.mainRunLoop addTimer:timer forMode:NSRunLoopCommonModes];
        });
    }
}
