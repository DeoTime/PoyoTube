// Touch controls on the video: brightness and volume swipes, press and hold, double tap, and taps on the progress bar.
// Everything uses public UIKit recognisers attached to views that are in the headers.
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <YouTubeHeader/YTInlinePlayerBarContainerView.h>
#import <YouTubeHeader/YTMainAppVideoPlayerOverlayView.h>
#import "OVLPlayer.h"
#import "OVLSettings.h"

extern id OVLPlayerPart(id owner, NSString *name);
extern BOOL OVLPlayerIsLive(void);
extern float OVLPlayerRate(void);
extern void OVLPlayerSetRate(float rate);
extern NSString *OVLPlayerSpeedText(float rate);

static BOOL gControlsVisible;

// "#RRGGBB" or "#AARRGGBB"
static UIColor *colorFrom(NSString *text) {
    NSString *hex = [text stringByReplacingOccurrencesOfString:@"#" withString:@""];
    unsigned int v = 0;
    if ((hex.length != 6 && hex.length != 8) || ![[NSScanner scannerWithString:hex] scanHexInt:&v]) return UIColor.whiteColor;
    CGFloat alpha = hex.length == 8 ? (v >> 24) / 255.0 : 1;
    return [UIColor colorWithRed:((v >> 16) & 255) / 255.0 green:((v >> 8) & 255) / 255.0 blue:(v & 255) / 255.0 alpha:alpha];
}
static NSString *timeText(double seconds) {
    long s = (long)MAX(0, seconds);
    return s >= 3600 ? [NSString stringWithFormat:@"%ld:%02ld:%02ld", s / 3600, s / 60 % 60, s % 60] : [NSString stringWithFormat:@"%ld:%02ld", s / 60, s % 60];
}

#pragma mark - Level display

// One stroked path serves every style: a line, a column or a ring, filled up to the level.
@interface OVLLevelView : UIView
- (void)showLevel:(CGFloat)level symbol:(NSString *)symbol color:(UIColor *)color onRight:(BOOL)right;
- (void)showText:(NSString *)text;
- (void)hideSoon;
@end
@implementation OVLLevelView {
    UIImageView *_icon; UILabel *_label; CAShapeLayer *_track, *_fill;
    NSString *_style; BOOL _onRight; NSTimer *_timer;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.userInteractionEnabled = NO; self.accessibilityElementsHidden = YES; self.alpha = 0;
    _icon = [UIImageView new]; _icon.tintColor = UIColor.whiteColor; _icon.contentMode = UIViewContentModeScaleAspectFit;
    _label = [UILabel new]; _label.textColor = UIColor.whiteColor; _label.textAlignment = NSTextAlignmentCenter;
    _track = [CAShapeLayer layer]; _fill = [CAShapeLayer layer];
    for (CAShapeLayer *l in @[_track, _fill]) {
        l.fillColor = nil; l.lineWidth = 5; l.lineCap = kCALineCapRound; [self.layer addSublayer:l];
    }
    _track.strokeColor = [UIColor colorWithWhite:0.83 alpha:0.5].CGColor;
    [self addSubview:_icon]; [self addSubview:_label];
    return self;
}
- (void)present {
    self.backgroundColor = [UIColor colorWithWhite:0 alpha:OVLInt(@"swipe_hud_opacity") / 100.0];
    _label.font = [UIFont monospacedDigitSystemFontOfSize:OVLInt(@"swipe_hud_text_size") weight:UIFontWeightMedium];
    [_timer invalidate]; _timer = nil;
    [self setNeedsLayout]; [self layoutIfNeeded];
    [self.superview bringSubviewToFront:self];
    [self.layer removeAllAnimations];
    self.alpha = 1;
}
- (void)showLevel:(CGFloat)level symbol:(NSString *)symbol color:(UIColor *)color onRight:(BOOL)right {
    _style = OVLString(@"swipe_hud_style"); _onRight = right;
    _icon.image = [UIImage systemImageNamed:symbol];
    _label.text = [NSString stringWithFormat:@"%ld%%", lround(level * 100)];
    [CATransaction begin]; [CATransaction setDisableActions:YES];
    _fill.strokeColor = color.CGColor;
    _fill.strokeEnd = level;
    _fill.hidden = level <= 0; // a round cap would still draw a dot
    [CATransaction commit];
    [self present];
}
- (void)showText:(NSString *)text { _style = @"text"; _label.text = text; [self present]; }
- (void)hideSoon {
    __weak typeof(self) weak = self;
    [_timer invalidate];
    _timer = [NSTimer scheduledTimerWithTimeInterval:OVLInt(@"swipe_hud_timeout") / 1000.0 repeats:NO block:^(NSTimer *t) {
        [UIView animateWithDuration:0.2 animations:^{ weak.alpha = 0; }];
    }];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    UIView *host = self.superview;
    if (!host || !_style) return;
    CGSize area = host.bounds.size;
    UIEdgeInsets safe = host.safeAreaInsets;
    BOOL text = [_style isEqualToString:@"text"], plain = [_style hasSuffix:@"-plain"], ring = [_style hasPrefix:@"ring"], column = [_style hasPrefix:@"column"];
    _icon.hidden = _track.hidden = text;
    if (text) _fill.hidden = YES;
    _label.hidden = plain;
    CGFloat textHeight = ceil(_label.font.lineHeight), top = safe.top + 24;
    CGPoint center = CGPointMake(area.width / 2, area.height / 2);
    UIBezierPath *path = [UIBezierPath bezierPath];
    CGSize size;
    if (text) {
        size = CGSizeMake(_label.intrinsicContentSize.width + 32, textHeight + 18);
        center.y = top + size.height / 2;
        _label.frame = CGRectMake(0, 0, size.width, size.height);
    } else if (ring) {
        CGFloat side = plain ? 76 : 96 + textHeight;
        size = CGSizeMake(side, side);
        [path addArcWithCenter:CGPointMake(side / 2, side / 2) radius:side / 2 - 10 startAngle:-M_PI_2 endAngle:1.5 * M_PI clockwise:YES];
        CGFloat stack = plain ? 26 : 30 + textHeight;
        _icon.frame = CGRectMake(side / 2 - 13, (side - stack) / 2, 26, 26);
        _label.frame = CGRectMake(10, CGRectGetMaxY(_icon.frame) + 4, side - 20, textHeight);
    } else if (column) {
        CGFloat labelSpace = plain ? 0 : textHeight + 6;
        size = CGSizeMake(plain ? 40 : 56, MIN(200, area.height - 80));
        [path moveToPoint:CGPointMake(size.width / 2, size.height - 48)];
        [path addLineToPoint:CGPointMake(size.width / 2, 16 + labelSpace)];
        _icon.frame = CGRectMake(size.width / 2 - 11, size.height - 34, 22, 22);
        _label.frame = CGRectMake(0, 10, size.width, textHeight);
        center.x = _onRight ? area.width - safe.right - 24 - size.width / 2 : safe.left + 24 + size.width / 2;
    } else {
        CGFloat labelSpace = plain ? 0 : ceil([@"100%" sizeWithAttributes:@{NSFontAttributeName: _label.font}].width) + 10;
        size = CGSizeMake(plain ? 200 : 220 + labelSpace, MAX(plain ? 32 : 44, textHeight + 12));
        [path moveToPoint:CGPointMake(48, size.height / 2)];
        [path addLineToPoint:CGPointMake(size.width - 18 - labelSpace, size.height / 2)];
        _icon.frame = CGRectMake(14, size.height / 2 - 10, 22, 20);
        _label.frame = CGRectMake(size.width - 10 - labelSpace, 0, labelSpace, size.height);
        if (![_style isEqualToString:@"bar-center-plain"]) center.y = top + size.height / 2;
    }
    self.bounds = (CGRect){CGPointZero, size};
    self.center = center;
    self.layer.cornerRadius = ring ? 20 : MIN(size.width, size.height) / 2;
    _track.path = _fill.path = path.CGPath;
}
@end

#pragma mark - Brightness and volume

// The system brightness is put back whenever fullscreen ends or the app steps aside, and the user's own level returns with it.
static NSString *const kSavedBrightness = @"overlook.state.fullscreenBrightness";
static __weak UIScreen *gScreen;
static CGFloat gSystemBrightness;
static BOOL gBrightnessHeld;

static void holdBrightness(void) {
    UIScreen *screen = OVLPlayer.shared.controller.viewIfLoaded.window.windowScene.screen;
    if (gBrightnessHeld || !screen || !OVLPlayer.shared.isFullscreen || !OVLBool(@"swipe_brightness") || !OVLBool(@"swipe_brightness_restore")) return;
    gScreen = screen; gSystemBrightness = screen.brightness; gBrightnessHeld = YES;
    NSNumber *saved = [NSUserDefaults.standardUserDefaults objectForKey:kSavedBrightness];
    if ([saved isKindOfClass:NSNumber.class]) screen.brightness = MIN(MAX(saved.doubleValue, 0), 1);
}
static void releaseBrightness(void) {
    if (!gBrightnessHeld) return;
    gBrightnessHeld = NO;
    gScreen.brightness = gSystemBrightness;
}

// Apps may only set the volume through the slider inside MPVolumeView. While in the window it also keeps the system display away.
@interface OVLVolume : NSObject
@end
@implementation OVLVolume
static MPVolumeView *gVolumeView;
+ (void)prepareIn:(UIView *)host {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(tearDown) object:nil];
    if (!gVolumeView) {
        gVolumeView = [[MPVolumeView alloc] initWithFrame:CGRectMake(-4000, 0, 120, 40)];
        gVolumeView.userInteractionEnabled = NO; gVolumeView.accessibilityElementsHidden = YES;
    }
    if (gVolumeView.superview != host) [host addSubview:gVolumeView];
}
+ (void)set:(float)level {
    for (UIView *v in gVolumeView.subviews)
        if ([v isKindOfClass:UISlider.class]) {
            [(UISlider *)v setValue:level animated:NO];
            [(UISlider *)v sendActionsForControlEvents:UIControlEventTouchUpInside];
        }
}
+ (void)finish { [self performSelector:@selector(tearDown) withObject:nil afterDelay:1.5]; }
+ (void)tearDown { [gVolumeView removeFromSuperview]; gVolumeView = nil; }
@end

#pragma mark - Gestures on the video

typedef NS_ENUM(NSInteger, OVLZone) { OVLZoneNone, OVLZoneBrightness, OVLZoneVolume };
typedef NS_ENUM(NSInteger, OVLHold) { OVLHoldNone, OVLHoldLevel, OVLHoldSeek, OVLHoldSpeed };

@interface OVLPlayerGestures : NSObject <UIGestureRecognizerDelegate>
- (instancetype)initWithView:(UIView *)view;
@end

@implementation OVLPlayerGestures {
    __weak UIView *_view;
    OVLLevelView *_display;
    UIPanGestureRecognizer *_swipe;
    UILongPressGestureRecognizer *_press;
    UITapGestureRecognizer *_double, *_pairDouble;
    OVLZone _zone; OVLHold _hold;
    CGPoint _origin; CGFloat _startLevel, _anchor; BOOL _engaged;
    double _seekFrom, _seekTo; float _rateBefore;
}
- (instancetype)initWithView:(UIView *)view {
    if (!(self = [super init])) return nil;
    _view = view;
    _display = [[OVLLevelView alloc] initWithFrame:CGRectZero];
    [view addSubview:_display];
    _swipe = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(swiped:)];
    _swipe.maximumNumberOfTouches = 1;
    _press = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(pressed:)];
    _press.minimumPressDuration = 0.35; // a little sooner than the app's own, which then stands down
    _double = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(doubleTapped:)];
    _double.numberOfTapsRequired = 2;
    _pairDouble = [[UITapGestureRecognizer alloc] initWithTarget:nil action:NULL]; // only has to win over the chapter skip
    _pairDouble.numberOfTapsRequired = 2; _pairDouble.numberOfTouchesRequired = 2;
    for (UIGestureRecognizer *g in @[_swipe, _press, _double, _pairDouble]) { g.delegate = self; [view addGestureRecognizer:g]; }
    return self;
}

- (OVLZone)zoneAt:(CGPoint)p {
    if (!OVLPlayer.shared.isFullscreen || OVLPlayer.shared.isAd) return OVLZoneNone;
    // Keep clear of the edges that iPadOS uses for Control Centre, the Dock and Slide Over.
    UIEdgeInsets safe = _view.safeAreaInsets;
    CGRect area = UIEdgeInsetsInsetRect(_view.bounds, UIEdgeInsetsMake(safe.top + 40, safe.left + 24, safe.bottom + 80, safe.right + 24));
    if (!CGRectContainsPoint(area, p)) return OVLZoneNone;
    CGFloat side = area.size.width * 3 / 8;
    if (p.x < CGRectGetMinX(area) + side) return OVLBool(@"swipe_brightness") ? OVLZoneBrightness : OVLZoneNone;
    if (p.x > CGRectGetMaxX(area) - side) return OVLBool(@"swipe_volume") ? OVLZoneVolume : OVLZoneNone;
    return OVLZoneNone;
}
- (OVLHold)holdAt:(CGPoint)p {
    if (OVLPlayer.shared.isAd) return OVLHoldNone;
    if (OVLBool(@"swipe_press_first") && [self zoneAt:p] != OVLZoneNone) return OVLHoldLevel;
    if (OVLPlayerIsLive() || OVLPlayer.shared.duration <= 0) return OVLHoldNone;
    if (OVLBool(@"hold_slide_seek")) return OVLHoldSeek;
    return fabs(OVLFloat(@"hold_speed") - 2) > 0.01 ? OVLHoldSpeed : OVLHoldNone; // the app already does 2x
}
- (NSInteger)doubleTapSecondsAt:(CGPoint)p {
    NSInteger seconds = OVLString(@"double_tap_seconds").integerValue;
    if (seconds <= 0 || OVLPlayer.shared.isAd || OVLPlayer.shared.duration <= 0) return 0;
    CGFloat width = _view.bounds.size.width;
    return p.x < width * 0.35 ? -seconds : p.x > width * 0.65 ? seconds : 0;
}

#pragma mark Delegate

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    for (UIView *v = touch.view; v && v != _view; v = v.superview)
        if ([v isKindOfClass:UIControl.class] || [v isKindOfClass:%c(YTInlinePlayerBarContainerView)]) return NO;
    return YES;
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    CGPoint p = [g locationInView:_view];
    if (g == _swipe) {
        CGPoint moved = [_swipe translationInView:_view], start = CGPointMake(p.x - moved.x, p.y - moved.y);
        // With the controls showing, vertical swipes keep their usual meaning.
        return !gControlsVisible && !OVLBool(@"swipe_press_first") && fabs(moved.y) > fabs(moved.x) * 1.2 && [self zoneAt:start] != OVLZoneNone;
    }
    if (g == _press) return [self holdAt:p] != OVLHoldNone;
    if (g == _double) return [self doubleTapSecondsAt:p] != 0;
    if (g == _pairDouble) return OVLBool(@"double_tap_no_chapters");
    return YES;
}
// The app's matching recogniser waits for ours. When ours declines in shouldBegin, the app's proceeds as usual.
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)other {
    if (other == _swipe || other == _press || other == _double || other == _pairDouble) return NO;
    if (g == _swipe) return [other isKindOfClass:UIPanGestureRecognizer.class] && [self zoneAt:[g locationInView:_view]] != OVLZoneNone;
    if (g == _press) return [other isKindOfClass:UILongPressGestureRecognizer.class];
    if (g == _double && OVLString(@"double_tap_seconds").integerValue <= 0) return NO;
    if (g == _pairDouble && !OVLBool(@"double_tap_no_chapters")) return NO;
    if ([other isKindOfClass:UITapGestureRecognizer.class]) {
        UITapGestureRecognizer *mine = (UITapGestureRecognizer *)g, *theirs = (UITapGestureRecognizer *)other;
        return theirs.numberOfTapsRequired >= 2 && theirs.numberOfTouchesRequired == mine.numberOfTouchesRequired;
    }
    return [NSStringFromClass(other.class) containsString:@"DoubleTap"];
}

#pragma mark Levels

- (void)beginLevelAt:(CGPoint)p {
    _zone = [self zoneAt:p]; _origin = p; _engaged = NO;
    if (_zone == OVLZoneVolume) { [OVLVolume prepareIn:_view]; _startLevel = AVAudioSession.sharedInstance.outputVolume; }
    else _startLevel = _view.window.windowScene.screen.brightness;
}
- (void)moveLevelTo:(CGPoint)p {
    CGFloat up = _origin.y - p.y, height = _view.bounds.size.height;
    if (_zone == OVLZoneNone || height <= 0) return;
    if (!_engaged) {
        if (fabs(up) < OVLInt(@"swipe_threshold")) return;
        _engaged = YES; _anchor = up; // start from here so the level does not jump by the threshold
    }
    BOOL volume = _zone == OVLZoneVolume;
    CGFloat gain = volume ? MAX(1, OVLInt(@"swipe_volume_sensitivity")) : 1;
    CGFloat level = MIN(MAX(_startLevel + (up - _anchor) / (height * 0.5) * gain, 0), 1);
    NSString *symbol;
    if (volume) {
        [OVLVolume set:(float)level];
        symbol = level <= 0 ? @"speaker.slash.fill" : level < 0.5 ? @"speaker.wave.1.fill" : @"speaker.wave.3.fill";
    } else {
        _view.window.windowScene.screen.brightness = level;
        symbol = level < 0.5 ? @"sun.min.fill" : @"sun.max.fill";
    }
    [_display showLevel:level symbol:symbol color:colorFrom(OVLString(volume ? @"swipe_volume_color" : @"swipe_brightness_color")) onRight:volume];
}
- (void)endLevel {
    if (_zone == OVLZoneVolume) [OVLVolume finish];
    else if (_zone == OVLZoneBrightness && _engaged && gBrightnessHeld)
        [NSUserDefaults.standardUserDefaults setDouble:_view.window.windowScene.screen.brightness forKey:kSavedBrightness];
    _zone = OVLZoneNone; _engaged = NO;
    [_display hideSoon];
}
- (void)swiped:(UIPanGestureRecognizer *)g {
    CGPoint p = [g locationInView:_view], moved = [g translationInView:_view];
    if (g.state == UIGestureRecognizerStateBegan) [self beginLevelAt:CGPointMake(p.x - moved.x, p.y - moved.y)];
    else if (g.state == UIGestureRecognizerStateChanged) [self moveLevelTo:p];
    else [self endLevel];
}

#pragma mark Hold and double tap

- (void)pressed:(UILongPressGestureRecognizer *)g {
    CGPoint p = [g locationInView:_view];
    BOOL began = g.state == UIGestureRecognizerStateBegan, moved = g.state == UIGestureRecognizerStateChanged;
    BOOL finished = g.state == UIGestureRecognizerStateEnded;
    if (began) _hold = [self holdAt:p];
    OVLPlayer *player = OVLPlayer.shared;
    switch (_hold) {
        case OVLHoldNone: break;
        case OVLHoldLevel:
            if (began) {
                [self beginLevelAt:p];
                [_display showText:_zone == OVLZoneVolume ? @"Volume" : @"Brightness"];
            } else if (moved) [self moveLevelTo:p];
            else [self endLevel];
            break;
        case OVLHoldSeek:
            if (began) { _origin = p; _seekFrom = _seekTo = player.time; }
            if (moved) {
                // The full width covers the video, or ten minutes of a long one, so that long videos stay controllable.
                double span = MIN(player.duration, 600);
                _seekTo = MIN(MAX(_seekFrom + (p.x - _origin.x) / MAX(_view.bounds.size.width, 1) * span, 0), player.duration);
            }
            if (began || moved) [_display showText:[NSString stringWithFormat:@"%@ / %@", timeText(_seekTo), timeText(player.duration)]];
            else {
                if (finished && fabs(_seekTo - _seekFrom) > 0.5) [player seekTo:_seekTo];
                [_display hideSoon];
            }
            break;
        case OVLHoldSpeed: {
            float speed = (float)OVLFloat(@"hold_speed");
            if (began && speed > 0) {
                _rateBefore = OVLPlayerRate();
                OVLPlayerSetRate(speed);
                [_display showText:OVLPlayerSpeedText(speed)];
            } else if (!began && !moved && _rateBefore > 0) {
                OVLPlayerSetRate(_rateBefore);
                _rateBefore = 0;
                [_display hideSoon];
            }
            break;
        }
    }
    if (!began && !moved) _hold = OVLHoldNone;
}
- (void)doubleTapped:(UITapGestureRecognizer *)g {
    NSInteger seconds = [self doubleTapSecondsAt:[g locationInView:_view]];
    if (!seconds) return;
    [OVLPlayer.shared seekTo:OVLPlayer.shared.time + seconds];
    [_display showText:[NSString stringWithFormat:@"%@%ld s", seconds > 0 ? @"+" : @"\u2212", labs((long)seconds)]];
    [_display hideSoon];
}
@end

static const void *kGesturesKey = &kGesturesKey;
%hook YTMainAppVideoPlayerOverlayView
// UIKit method on a class in the headers. [header]
- (void)didMoveToWindow {
    %orig;
    if (!self.window || objc_getAssociatedObject(self, kGesturesKey)) return;
    objc_setAssociatedObject(self, kGesturesKey, [[OVLPlayerGestures alloc] initWithView:self], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
%end

#pragma mark - Tap on the progress bar

@interface OVLBarTap : NSObject <UIGestureRecognizerDelegate>
@end
@implementation OVLBarTap
static UIView *barIn(UIView *container) {
    for (id v in @[OVLPlayerPart(OVLPlayerPart(container, @"modularPlayerBar"), @"view") ?: NSNull.null,
                   OVLPlayerPart(container, @"segmentablePlayerBar") ?: NSNull.null, OVLPlayerPart(container, @"playerBar") ?: NSNull.null])
        if ([v isKindOfClass:UIView.class] && ((UIView *)v).window && !((UIView *)v).hidden && ((UIView *)v).bounds.size.width > 0) return v;
    return nil;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    UIView *container = g.view, *bar = barIn(container);
    if (!OVLBool(@"tap_to_seek") || !bar || [touch.view isKindOfClass:UIButton.class]) return NO;
    if (OVLPlayer.shared.isAd || OVLPlayerIsLive() || OVLPlayer.shared.duration <= 0) return NO;
    CGRect frame = [bar convertRect:bar.bounds toView:container];
    CGFloat grow = MAX(0, (32 - frame.size.height) / 2);
    return CGRectContainsPoint(CGRectInset(frame, 0, -grow), [touch locationInView:container]);
}
- (void)tapped:(UITapGestureRecognizer *)g {
    YTInlinePlayerBarContainerView *container = (YTInlinePlayerBarContainerView *)g.view;
    UIView *bar = barIn(container);
    if (!bar) return;
    CGFloat fraction = [g locationInView:bar].x / bar.bounds.size.width, x = [g locationInView:container].x;
    // The app knows the exact inset of the track. Use its answer if it is a plausible 0-1 fraction. [header]
    if ([container respondsToSelector:@selector(scrubRangeForScrubX:)]) {
        CGFloat exact = [container scrubRangeForScrubX:x];
        if (fabs(exact - fraction) < 0.1) fraction = exact;
    }
    [OVLPlayer.shared seekTo:MIN(MAX(fraction, 0), 1) * OVLPlayer.shared.duration];
}
@end

static const void *kBarTapKey = &kBarTapKey;
%hook YTInlinePlayerBarContainerView
// UIKit method on a class in the headers. [header]
- (void)didMoveToWindow {
    %orig;
    if (!self.window || objc_getAssociatedObject(self, kBarTapKey)) return;
    OVLBarTap *handler = [OVLBarTap new];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:handler action:@selector(tapped:)];
    tap.delegate = handler;
    tap.cancelsTouchesInView = NO;
    [self addGestureRecognizer:tap];
    objc_setAssociatedObject(self, kBarTapKey, handler, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
%end

%ctor {
    @autoreleasepool {
        NSString *seek = @"Seeking", *hold = @"Press and hold", *swipe = @"Swipes in fullscreen", *look = @"Level display";
        OVLAddBool(@"tap_to_seek", NO, OVLPageGestures, seek, @"Tap the progress bar to jump", nil);
        OVLAddChoice(@"double_tap_seconds", @"0", @[@"0", @"3", @"5", @"10", @"15", @"20", @"30", @"60", @"120", @"180", @"240"],
                     @[@"YouTube's setting", @"3 seconds", @"5 seconds", @"10 seconds", @"15 seconds", @"20 seconds", @"30 seconds", @"1 minute", @"2 minutes", @"3 minutes", @"4 minutes"],
                     OVLPageGestures, seek, @"Double tap skips", nil);
        OVLAddBool(@"double_tap_no_chapters", NO, OVLPageGestures, seek, @"No chapter skipping", @"Ignores a double tap with two fingers.");

        OVLAddNumber(@"hold_speed", OVLKindFloat, 2, 0, 8, OVLPageGestures, hold, @"Speed while holding", @"0 turns it off.");
        OVLAddBool(@"hold_slide_seek", NO, OVLPageGestures, hold, @"Slide to seek", @"Hold, then slide left or right. Replaces the speed change.");

        OVLAddBool(@"swipe_brightness", NO, OVLPageGestures, swipe, @"Brightness on the left side", nil);
        OVLAddBool(@"swipe_volume", NO, OVLPageGestures, swipe, @"Volume on the right side", nil);
        OVLAddBool(@"swipe_press_first", NO, OVLPageGestures, swipe, @"Hold before swiping", @"Prevents accidental changes. Holding on the sides then no longer changes the speed.");
        OVLAddNumber(@"swipe_threshold", OVLKindInt, 30, 0, 200, OVLPageGestures, swipe, @"Distance before it reacts", @"In points.");
        OVLAddNumber(@"swipe_volume_sensitivity", OVLKindInt, 1, 1, 10, OVLPageGestures, swipe, @"Volume sensitivity", nil).dependsOn = @"swipe_volume";
        OVLAddBool(@"swipe_brightness_restore", YES, OVLPageGestures, swipe, @"Separate fullscreen brightness", @"Remembers your fullscreen level and puts the iPad's own back afterwards.").dependsOn = @"swipe_brightness";

        OVLAddChoice(@"swipe_hud_style", @"bar", @[@"bar", @"bar-top-plain", @"bar-center-plain", @"ring", @"ring-plain", @"column", @"column-plain"],
                     @[@"Bar", @"Small bar, top", @"Small bar, middle", @"Ring", @"Small ring", @"Column", @"Small column"], OVLPageGestures, look, @"Style", nil);
        OVLAddNumber(@"swipe_hud_text_size", OVLKindInt, 14, 1, 30, OVLPageGestures, look, @"Text size", nil);
        OVLAddNumber(@"swipe_hud_opacity", OVLKindInt, 60, 0, 100, OVLPageGestures, look, @"Background opacity", @"Percent.");
        OVLAddNumber(@"swipe_hud_timeout", OVLKindInt, 500, 0, 5000, OVLPageGestures, look, @"Stays visible for", @"In milliseconds.");
        OVLAddString(@"swipe_brightness_color", OVLKindColor, @"#FFFFFF", OVLPageGestures, look, @"Brightness colour", nil);
        OVLAddString(@"swipe_volume_color", OVLKindColor, @"#FFFFFF", OVLPageGestures, look, @"Volume colour", nil);

        %init;
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserverForName:OVLOverlayShown object:nil queue:nil usingBlock:^(NSNotification *n) { gControlsVisible = [n.userInfo[@"visible"] boolValue]; }];
        [center addObserverForName:OVLFullscreenChanged object:nil queue:nil usingBlock:^(NSNotification *n) {
            if (OVLPlayer.shared.isFullscreen) holdBrightness(); else releaseBrightness();
        }];
        [center addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:nil usingBlock:^(NSNotification *n) { releaseBrightness(); }];
        [center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:nil usingBlock:^(NSNotification *n) { holdBrightness(); }];
    }
}
