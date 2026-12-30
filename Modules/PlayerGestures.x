// Touch controls on the video: brightness and volume swipes, press and hold, double tap, and taps on the progress bar.
// Everything uses public UIKit recognisers attached to the app's player views.
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <YouTubeHeader/YTInlinePlayerBarContainerView.h>
#import <YouTubeHeader/YTMainAppVideoPlayerOverlayView.h>
#import <YouTubeHeader/YTMainAppVideoPlayerOverlayViewController.h>
#import "POYOPlayer.h"
#import "POYOSettings.h"

extern id POYOPlayerPart(id owner, NSString *name);
extern YTMainAppVideoPlayerOverlayViewController *POYOPlayerOverlayController(void);
extern BOOL POYOPlayerIsLive(void);
extern float POYOPlayerRate(void);
extern void POYOPlayerSetRate(float rate);
extern NSString *POYOPlayerSpeedText(float rate);

@interface YTMainAppVideoPlayerOverlayViewController (POYOGestures)
- (BOOL)hasNextVideo;
- (BOOL)hasPreviousVideo;
- (void)didPressNext:(id)sender;
- (void)didPressPrevious:(id)sender;
@end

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
@interface POYOLevelView : UIView
- (void)showLevel:(CGFloat)level symbol:(NSString *)symbol color:(UIColor *)color onRight:(BOOL)right;
- (void)showText:(NSString *)text;
- (void)hideSoon;
@end
@implementation POYOLevelView {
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
    self.backgroundColor = [UIColor colorWithWhite:0 alpha:POYOInt(@"swipe_hud_opacity") / 100.0];
    _label.font = [UIFont monospacedDigitSystemFontOfSize:POYOInt(@"swipe_hud_text_size") weight:UIFontWeightMedium];
    [_timer invalidate]; _timer = nil;
    [self setNeedsLayout]; [self layoutIfNeeded];
    [self.superview bringSubviewToFront:self];
    [self.layer removeAllAnimations];
    self.alpha = 1;
}
- (void)showLevel:(CGFloat)level symbol:(NSString *)symbol color:(UIColor *)color onRight:(BOOL)right {
    _style = POYOString(@"swipe_hud_style"); _onRight = right;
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
    _timer = [NSTimer scheduledTimerWithTimeInterval:POYOInt(@"swipe_hud_timeout") / 1000.0 repeats:NO block:^(NSTimer *t) {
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

// The iPad's own level is noted just before the first change made here. It is put back when fullscreen ends or the app steps aside, if
// the user wants that. As long as nothing was changed, nothing is put back, so that Auto-Brightness is left in peace.
static NSString *const kSavedBrightness = @"poyotube.state.fullscreenBrightness";
static __weak UIScreen *gScreen;
static CGFloat gSystemBrightness;
static BOOL gBrightnessHeld;

static void noteSystemBrightness(UIScreen *screen) {
    if (gBrightnessHeld || !screen) return;
    gScreen = screen; gSystemBrightness = screen.brightness; gBrightnessHeld = YES;
}
static void holdBrightness(void) {
    UIScreen *screen = POYOPlayer.shared.controller.viewIfLoaded.window.windowScene.screen;
    if (gBrightnessHeld || !screen || !POYOPlayer.shared.isFullscreen || !POYOBool(@"swipe_brightness") || !POYOBool(@"swipe_brightness_restore")) return;
    NSNumber *saved = [NSUserDefaults.standardUserDefaults objectForKey:kSavedBrightness];
    if (![saved isKindOfClass:NSNumber.class]) return;
    noteSystemBrightness(screen);
    screen.brightness = MIN(MAX(saved.doubleValue, 0), 1);
}
static void releaseBrightness(void) {
    if (!gBrightnessHeld) return;
    gBrightnessHeld = NO;
    if (POYOBool(@"swipe_brightness_restore")) gScreen.brightness = gSystemBrightness;
}

// Apps may only set the volume through the slider inside MPVolumeView. While in the window it also keeps the system display away.
@interface POYOVolume : NSObject
@end
@implementation POYOVolume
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

typedef NS_ENUM(NSInteger, POYOZone) { POYOZoneNone, POYOZoneBrightness, POYOZoneVolume, POYOZoneVideo };
typedef NS_ENUM(NSInteger, POYOHold) { POYOHoldNone, POYOHoldLevel, POYOHoldSeek, POYOHoldSpeed };

@interface POYOPlayerGestures : NSObject <UIGestureRecognizerDelegate>
- (instancetype)initWithView:(UIView *)view;
@end

@implementation POYOPlayerGestures {
    __weak UIView *_view;
    POYOLevelView *_display;
    UIPanGestureRecognizer *_swipe;
    UILongPressGestureRecognizer *_press;
    UITapGestureRecognizer *_double, *_pairDouble;
    POYOZone _zone; POYOHold _hold;
    CGPoint _origin; CGFloat _startLevel, _anchor; BOOL _engaged;
    double _seekFrom, _seekTo; float _rateBefore;
    BOOL _automatic;
}
- (instancetype)initWithView:(UIView *)view {
    if (!(self = [super init])) return nil;
    _view = view;
    _display = [[POYOLevelView alloc] initWithFrame:CGRectZero];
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

- (POYOZone)zoneAt:(CGPoint)p {
    if (!POYOPlayer.shared.isFullscreen || POYOPlayer.shared.isAd) return POYOZoneNone;
    // Keep clear of the edges that iPadOS uses for Control Centre, the Dock and Slide Over.
    UIEdgeInsets safe = _view.safeAreaInsets;
    CGRect area = UIEdgeInsetsInsetRect(_view.bounds, UIEdgeInsetsMake(safe.top + 40, safe.left + 24, safe.bottom + 80, safe.right + 24));
    if (!CGRectContainsPoint(area, p)) return POYOZoneNone;
    CGFloat side = area.size.width * 3 / 8;
    if (p.x < CGRectGetMinX(area) + side) return POYOBool(@"swipe_brightness") ? POYOZoneBrightness : POYOZoneNone;
    if (p.x > CGRectGetMaxX(area) - side) return POYOBool(@"swipe_volume") ? POYOZoneVolume : POYOZoneNone;
    return POYOBool(@"swipe_change_video") ? POYOZoneVideo : POYOZoneNone;
}
- (BOOL)isLevelAt:(CGPoint)p { POYOZone zone = [self zoneAt:p]; return zone == POYOZoneBrightness || zone == POYOZoneVolume; }
- (POYOHold)holdAt:(CGPoint)p {
    if (POYOPlayer.shared.isAd) return POYOHoldNone;
    if (POYOBool(@"swipe_press_first") && [self isLevelAt:p]) return POYOHoldLevel;
    if (POYOPlayerIsLive() || POYOPlayer.shared.duration <= 0) return POYOHoldNone;
    if (POYOBool(@"hold_slide_seek")) return POYOHoldSeek;
    return fabs(POYOFloat(@"hold_speed") - 2) > 0.01 ? POYOHoldSpeed : POYOHoldNone; // the app already does 2x
}
- (NSInteger)doubleTapSecondsAt:(CGPoint)p {
    NSInteger seconds = POYOString(@"double_tap_seconds").integerValue;
    if (seconds <= 0 || POYOPlayer.shared.isAd || POYOPlayer.shared.duration <= 0) return 0;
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
        if (gControlsVisible || fabs(moved.y) <= fabs(moved.x) * 1.2) return NO;
        // Without a video to go to, the swipe keeps its usual meaning as well.
        if ([self zoneAt:start] == POYOZoneVideo) return [self canChangeVideo:moved.y < 0];
        return !POYOBool(@"swipe_press_first") && [self isLevelAt:start];
    }
    if (g == _press) return [self holdAt:p] != POYOHoldNone;
    if (g == _double) return [self doubleTapSecondsAt:p] != 0;
    if (g == _pairDouble) return POYOBool(@"double_tap_no_chapters");
    return YES;
}
// The app's matching recogniser waits for ours. When ours declines in shouldBegin, the app's proceeds as usual.
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)other {
    if (other == _swipe || other == _press || other == _double || other == _pairDouble) return NO;
    if (g == _swipe) return [other isKindOfClass:UIPanGestureRecognizer.class] && [self zoneAt:[g locationInView:_view]] != POYOZoneNone;
    if (g == _press) return [other isKindOfClass:UILongPressGestureRecognizer.class];
    if (g == _double && POYOString(@"double_tap_seconds").integerValue <= 0) return NO;
    if (g == _pairDouble && !POYOBool(@"double_tap_no_chapters")) return NO;
    // The app also has double tap recognisers of its own, some of which count the taps themselves. [21.51.1]
    BOOL named = [NSStringFromClass(other.class) containsString:@"DoubleTap"];
    if ([other isKindOfClass:UITapGestureRecognizer.class]) {
        UITapGestureRecognizer *mine = (UITapGestureRecognizer *)g, *theirs = (UITapGestureRecognizer *)other;
        return (named || theirs.numberOfTapsRequired >= 2) && theirs.numberOfTouchesRequired == mine.numberOfTouchesRequired;
    }
    return named;
}

#pragma mark Next and previous video

// Uses what the app's own buttons do. [21.51.1]
- (BOOL)canChangeVideo:(BOOL)forward {
    YTMainAppVideoPlayerOverlayViewController *c = POYOPlayerOverlayController();
    if (forward) return [c respondsToSelector:@selector(didPressNext:)] && [c respondsToSelector:@selector(hasNextVideo)] && [c hasNextVideo];
    return [c respondsToSelector:@selector(didPressPrevious:)] && [c respondsToSelector:@selector(hasPreviousVideo)] && [c hasPreviousVideo];
}
- (void)videoSwiped:(UIPanGestureRecognizer *)g {
    CGFloat up = -[g translationInView:_view].y;
    BOOL forward = up > 0, far = fabs(up) >= MAX(80, POYOInt(@"swipe_threshold")) && [self canChangeVideo:forward];
    if (g.state == UIGestureRecognizerStateBegan || g.state == UIGestureRecognizerStateChanged) {
        if (far) [_display showText:forward ? @"Next video" : @"Previous video"];
        else [_display hideSoon];
        return;
    }
    _zone = POYOZoneNone;
    [_display hideSoon];
    if (g.state != UIGestureRecognizerStateEnded || !far) return;
    YTMainAppVideoPlayerOverlayViewController *c = POYOPlayerOverlayController();
    if (forward) [c didPressNext:nil]; else [c didPressPrevious:nil];
}

#pragma mark Levels

- (void)beginLevelAt:(CGPoint)p {
    _zone = [self zoneAt:p]; _origin = p; _engaged = _automatic = NO;
    if (_zone == POYOZoneVolume) { [POYOVolume prepareIn:_view]; _startLevel = AVAudioSession.sharedInstance.outputVolume; }
    else _startLevel = _view.window.windowScene.screen.brightness;
}
- (void)moveLevelTo:(CGPoint)p {
    CGFloat up = _origin.y - p.y, height = _view.bounds.size.height;
    if (_zone == POYOZoneNone || height <= 0) return;
    if (!_engaged) {
        if (fabs(up) < POYOInt(@"swipe_threshold")) return;
        _engaged = YES; _anchor = up; // start from here so the level does not jump by the threshold
    }
    BOOL volume = _zone == POYOZoneVolume;
    CGFloat gain = volume ? MAX(1, POYOInt(@"swipe_volume_sensitivity")) : 1;
    CGFloat level = MIN(MAX(_startLevel + (up - _anchor) / (height * 0.5) * gain, 0), 1);
    NSString *symbol;
    _automatic = !volume && level <= 0 && POYOBool(@"swipe_brightness_auto");
    if (_automatic) {
        if (gBrightnessHeld) gScreen.brightness = gSystemBrightness; // otherwise it was never changed
        [_display showText:@"Automatic brightness"];
        return;
    }
    if (volume) {
        [POYOVolume set:(float)level];
        symbol = level <= 0 ? @"speaker.slash.fill" : level < 0.5 ? @"speaker.wave.1.fill" : @"speaker.wave.3.fill";
    } else {
        UIScreen *screen = _view.window.windowScene.screen;
        noteSystemBrightness(screen);
        screen.brightness = level;
        symbol = level < 0.5 ? @"sun.min.fill" : @"sun.max.fill";
    }
    [_display showLevel:level symbol:symbol color:colorFrom(POYOString(volume ? @"swipe_volume_color" : @"swipe_brightness_color")) onRight:volume];
}
- (void)endLevel {
    if (_zone == POYOZoneVolume) [POYOVolume finish];
    else if (_zone == POYOZoneBrightness && _engaged && _automatic) {
        // Nothing is remembered or put back from here on, so that the iPad's own adjustment is not disturbed.
        [NSUserDefaults.standardUserDefaults removeObjectForKey:kSavedBrightness];
        gBrightnessHeld = NO;
    } else if (_zone == POYOZoneBrightness && _engaged && gBrightnessHeld && POYOBool(@"swipe_brightness_restore"))
        [NSUserDefaults.standardUserDefaults setDouble:_view.window.windowScene.screen.brightness forKey:kSavedBrightness];
    _zone = POYOZoneNone; _engaged = _automatic = NO;
    [_display hideSoon];
}
- (void)swiped:(UIPanGestureRecognizer *)g {
    CGPoint p = [g locationInView:_view], moved = [g translationInView:_view];
    if (g.state == UIGestureRecognizerStateBegan) {
        CGPoint start = CGPointMake(p.x - moved.x, p.y - moved.y);
        if ([self zoneAt:start] != POYOZoneVideo) [self beginLevelAt:start];
        else { _zone = POYOZoneVideo; [self videoSwiped:g]; }
    } else if (_zone == POYOZoneVideo) [self videoSwiped:g];
    else if (g.state == UIGestureRecognizerStateChanged) [self moveLevelTo:p];
    else [self endLevel];
}

#pragma mark Hold and double tap

- (void)pressed:(UILongPressGestureRecognizer *)g {
    CGPoint p = [g locationInView:_view];
    BOOL began = g.state == UIGestureRecognizerStateBegan, moved = g.state == UIGestureRecognizerStateChanged;
    BOOL finished = g.state == UIGestureRecognizerStateEnded;
    if (began) _hold = [self holdAt:p];
    POYOPlayer *player = POYOPlayer.shared;
    switch (_hold) {
        case POYOHoldNone: break;
        case POYOHoldLevel:
            if (began) {
                [self beginLevelAt:p];
                [_display showText:_zone == POYOZoneVolume ? @"Volume" : @"Brightness"];
            } else if (moved) [self moveLevelTo:p];
            else [self endLevel];
            break;
        case POYOHoldSeek:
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
        case POYOHoldSpeed: {
            float speed = (float)POYOFloat(@"hold_speed");
            if (began && speed > 0) {
                _rateBefore = POYOPlayerRate();
                POYOPlayerSetRate(speed);
                [_display showText:POYOPlayerSpeedText(speed)];
            } else if (!began && !moved && _rateBefore > 0) {
                POYOPlayerSetRate(_rateBefore);
                _rateBefore = 0;
                [_display hideSoon];
            }
            break;
        }
    }
    if (!began && !moved) _hold = POYOHoldNone;
}
- (void)doubleTapped:(UITapGestureRecognizer *)g {
    NSInteger seconds = [self doubleTapSecondsAt:[g locationInView:_view]];
    if (!seconds) return;
    [POYOPlayer.shared seekTo:POYOPlayer.shared.time + seconds];
    [_display showText:[NSString stringWithFormat:@"%@%ld s", seconds > 0 ? @"+" : @"\u2212", labs((long)seconds)]];
    [_display hideSoon];
}
@end

static const void *kGesturesKey = &kGesturesKey;
%hook YTMainAppVideoPlayerOverlayView
// UIKit method, inherited. [21.51.1]
- (void)didMoveToWindow {
    %orig;
    if (!self.window || objc_getAssociatedObject(self, kGesturesKey)) return;
    objc_setAssociatedObject(self, kGesturesKey, [[POYOPlayerGestures alloc] initWithView:self], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
%end

#pragma mark - Tap on the progress bar

@interface POYOBarTap : NSObject <UIGestureRecognizerDelegate>
@end
@implementation POYOBarTap
static UIView *barIn(UIView *container) {
    for (id v in @[POYOPlayerPart(POYOPlayerPart(container, @"modularPlayerBar"), @"view") ?: NSNull.null,
                   POYOPlayerPart(container, @"segmentablePlayerBar") ?: NSNull.null, POYOPlayerPart(container, @"playerBar") ?: NSNull.null])
        if ([v isKindOfClass:UIView.class] && ((UIView *)v).window && !((UIView *)v).hidden && ((UIView *)v).bounds.size.width > 0) return v;
    return nil;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch {
    UIView *container = g.view, *bar = barIn(container);
    if (!POYOBool(@"tap_to_seek") || !bar || [touch.view isKindOfClass:UIButton.class]) return NO;
    if (POYOPlayer.shared.isAd || POYOPlayerIsLive() || POYOPlayer.shared.duration <= 0) return NO;
    CGRect frame = [bar convertRect:bar.bounds toView:container];
    CGFloat grow = MAX(0, (32 - frame.size.height) / 2);
    return CGRectContainsPoint(CGRectInset(frame, 0, -grow), [touch locationInView:container]);
}
- (void)tapped:(UITapGestureRecognizer *)g {
    YTInlinePlayerBarContainerView *container = (YTInlinePlayerBarContainerView *)g.view;
    UIView *bar = barIn(container);
    if (!bar) return;
    CGFloat fraction = [g locationInView:bar].x / bar.bounds.size.width, x = [g locationInView:container].x;
    // The app knows the exact inset of the track. Use its answer if it is a plausible 0-1 fraction. [21.51.1]
    if ([container respondsToSelector:@selector(scrubRangeForScrubX:)]) {
        CGFloat exact = [container scrubRangeForScrubX:x];
        if (fabs(exact - fraction) < 0.1) fraction = exact;
    }
    [POYOPlayer.shared seekTo:MIN(MAX(fraction, 0), 1) * POYOPlayer.shared.duration];
}
@end

static const void *kBarTapKey = &kBarTapKey;
%hook YTInlinePlayerBarContainerView
// UIKit method, inherited. [21.51.1]
- (void)didMoveToWindow {
    %orig;
    if (!self.window || objc_getAssociatedObject(self, kBarTapKey)) return;
    POYOBarTap *handler = [POYOBarTap new];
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
        POYOAddBool(@"tap_to_seek", NO, POYOPageGestures, seek, @"Tap the progress bar to jump", nil);
        POYOAddChoice(@"double_tap_seconds", @"0", @[@"0", @"3", @"5", @"10", @"15", @"20", @"30", @"60", @"120", @"180", @"240"],
                     @[@"YouTube's setting", @"3 seconds", @"5 seconds", @"10 seconds", @"15 seconds", @"20 seconds", @"30 seconds", @"1 minute", @"2 minutes", @"3 minutes", @"4 minutes"],
                     POYOPageGestures, seek, @"Double tap skips", nil);
        POYOAddBool(@"double_tap_no_chapters", NO, POYOPageGestures, seek, @"No chapter skipping", @"Ignores a double tap with two fingers.");

        POYOAddNumber(@"hold_speed", POYOKindFloat, 2, 0, 8, POYOPageGestures, hold, @"Speed while holding", @"0 turns it off.");
        POYOAddBool(@"hold_slide_seek", NO, POYOPageGestures, hold, @"Slide to seek", @"Hold, then slide left or right. Replaces the speed change.");

        POYOAddBool(@"swipe_brightness", NO, POYOPageGestures, swipe, @"Brightness on the left side", nil);
        POYOAddBool(@"swipe_volume", NO, POYOPageGestures, swipe, @"Volume on the right side", nil);
        POYOAddBool(@"swipe_press_first", NO, POYOPageGestures, swipe, @"Hold before swiping", @"Prevents accidental changes. Holding on the sides then no longer changes the speed.");
        POYOAddNumber(@"swipe_threshold", POYOKindInt, 30, 0, 200, POYOPageGestures, swipe, @"Distance before it reacts", @"In points.");
        POYOAddNumber(@"swipe_volume_sensitivity", POYOKindInt, 1, 1, 10, POYOPageGestures, swipe, @"Volume sensitivity", nil).dependsOn = @"swipe_volume";
        POYOAddBool(@"swipe_brightness_restore", YES, POYOPageGestures, swipe, @"Separate fullscreen brightness", @"Remembers your fullscreen level and puts the iPad's own back afterwards.").dependsOn = @"swipe_brightness";
        POYOAddBool(@"swipe_brightness_auto", NO, POYOPageGestures, swipe, @"Automatic at the bottom", @"Swiping all the way down puts the iPad's own brightness back instead of the darkest level. Auto-Brightness has to be on in iPadOS Settings for it to adjust by itself.").dependsOn = @"swipe_brightness";
        POYOAddBool(@"swipe_change_video", NO, POYOPageGestures, swipe, @"Change video in the middle", @"Up for the next video, down for the previous one. Swiping down there then only leaves fullscreen when there is no previous video.");

        POYOAddChoice(@"swipe_hud_style", @"bar", @[@"bar", @"bar-top-plain", @"bar-center-plain", @"ring", @"ring-plain", @"column", @"column-plain"],
                     @[@"Bar", @"Small bar, top", @"Small bar, middle", @"Ring", @"Small ring", @"Column", @"Small column"], POYOPageGestures, look, @"Style", nil);
        POYOAddNumber(@"swipe_hud_text_size", POYOKindInt, 14, 1, 30, POYOPageGestures, look, @"Text size", nil);
        POYOAddNumber(@"swipe_hud_opacity", POYOKindInt, 60, 0, 100, POYOPageGestures, look, @"Background opacity", @"Percent.");
        POYOAddNumber(@"swipe_hud_timeout", POYOKindInt, 500, 0, 5000, POYOPageGestures, look, @"Stays visible for", @"In milliseconds.");
        POYOAddString(@"swipe_brightness_color", POYOKindColor, @"#FFFFFF", POYOPageGestures, look, @"Brightness colour", nil);
        POYOAddString(@"swipe_volume_color", POYOKindColor, @"#FFFFFF", POYOPageGestures, look, @"Volume colour", nil);

        %init;
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserverForName:POYOOverlayShown object:nil queue:nil usingBlock:^(NSNotification *n) { gControlsVisible = [n.userInfo[@"visible"] boolValue]; }];
        [center addObserverForName:POYOFullscreenChanged object:nil queue:nil usingBlock:^(NSNotification *n) {
            if (POYOPlayer.shared.isFullscreen) holdBrightness(); else releaseBrightness();
        }];
        [center addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:nil usingBlock:^(NSNotification *n) { releaseBrightness(); }];
        [center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:nil usingBlock:^(NSNotification *n) { holdBrightness(); }];
    }
}
