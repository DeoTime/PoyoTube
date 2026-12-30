// Colours, logo, launch animation, layout and version overrides.
// Everything here applies at launch, so hooks are only installed for the options that are on.
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <YouTubeHeader/ASDisplayNode.h>
#import <YouTubeHeader/YTColdConfig.h>
#import <YouTubeHeader/YTColor.h>
#import <YouTubeHeader/YTColorPalette.h>
#import <YouTubeHeader/YTCommonColorPalette.h>
#import <YouTubeHeader/YTCommonUtils.h>
#import <YouTubeHeader/YTHeaderViewController.h>
#import <YouTubeHeader/YTInlineMutedPlaybackScrubbingSlider.h>
#import <YouTubeHeader/YTPlayerBarProgressDecorationView.h>
#import <YouTubeHeader/YTPlayerBarRectangleDecorationView.h>
#import <YouTubeHeader/YTPlayerBarScrubberDotDecorationView.h>
#import <YouTubeHeader/YTPlayerBarSegmentView.h>
#import <YouTubeHeader/YTUIUtils.h>
#import <YouTubeHeader/YTVersionUtils.h>
#import <YouTubeHeader/_ASDisplayView.h>
#import "POYOFilter.h"
#import "POYOSettings.h"
#import "ShellLog.h"

extern UIColor *POYOShellColor(NSString *hex); // ShellSettings.m

// Written once in the constructor, then only read, so background threads may use them freely.
static UIColor *gDark, *gDarkRaised, *gLight, *gBar, *gBarEnd;
static NSString *gVersion;
static NSInteger gSizeClass;
static int gFormFactor; // as in requests to the service: 1 small, 2 large, 3 car
static _Thread_local BOOL gListRequest; // car only: this thread is putting together a request for a list; the one value here that changes
static NSInteger gLaunchHold = -1; // milliseconds
static BOOL gLaunchGrey;

UIColor *POYOShellBackground(BOOL dark) { return dark ? gDark : gLight; }

// The app has its own light/dark switch, which the trait collection may not follow. pageStyle on the root controller is
// [21.51.1] YTAppViewControllerImpl, 1 is dark; that this controller is the window's root is [unverified].
UIUserInterfaceStyle POYOShellStyle(UIView *view) {
    UIViewController *root = view.window.rootViewController;
    SEL style = NSSelectorFromString(@"pageStyle");
    if (![root respondsToSelector:style]) return UIUserInterfaceStyleUnspecified; // follow the system
    return ((NSInteger (*)(id, SEL))objc_msgSend)(root, style) == 1 ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight;
}

#pragma mark - Colour matching

typedef struct { int r, g, b; CGFloat alpha; BOOL known; } POYORGB;

static POYORGB rgbOf(UIColor *color) {
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![color getRed:&r green:&g blue:&b alpha:&a]) return (POYORGB){0};
    return (POYORGB){(int)lround(r * 255), (int)lround(g * 255), (int)lround(b * 255), a, YES};
}
static BOOL sameRGB(POYORGB c, UIColor *other) {
    POYORGB o = rgbOf(other);
    return o.known && c.r == o.r && c.g == o.g && c.b == o.b;
}
// The app's progress red, or the pink its gradient ends in, becomes the chosen colour. Anything else is returned as it was.
static UIColor *barColor(UIColor *color) {
    POYORGB c = rgbOf(color);
    if (!gBar || !c.known || c.r < 180 || c.g > 70 || c.b > 170 || sameRGB(c, gBar) || sameRGB(c, gBarEnd)) return color;
    return [(c.b > 110 ? gBarEnd : gBar) colorWithAlphaComponent:c.alpha];
}
// Server-driven layouts carry literal colours instead of asking the palette.
static UIColor *elementColor(UIColor *color) {
    POYORGB c = color ? rgbOf(color) : (POYORGB){0};
    if (!c.known || c.alpha < 0.9) return color;
    // A node hands its colour on to its view, so our own colours come through here a second time.
    if (sameRGB(c, gDark) || sameRGB(c, gDarkRaised) || sameRGB(c, gLight)) return color;
    int hex = c.r << 16 | c.g << 8 | c.b;
    if (gDark && (hex == 0x0F0F0F || hex == 0x181818 || hex == 0x212121 || hex == 0x282828)) return hex == 0x0F0F0F ? gDark : gDarkRaised;
    if (gLight && (hex == 0xFFFFFF || hex == 0xF9F9F9)) return gLight;
    return gBar && (hex == 0xFF0000 || hex == 0xFF0033) ? gBar : color;
}

#pragma mark - Background

static UIColor *ground(NSInteger style, UIColor *stock) { return (style == 1 ? gDark : gLight) ?: stock; } // page style 1 is dark
static UIColor *raised(NSInteger style, UIColor *stock) { return (style == 1 ? gDarkRaised : gLight) ?: stock; }

// The colours by role. YTCommonColorPalette holds one of these, and newer code can ask it directly.
@interface YTTokensColorPalette : NSObject // [21.51.1]
- (NSInteger)pageStyle;
@end

%group Palette
// [21.51.1]
%hook YTTokensColorPalette
- (UIColor *)baseBackground { return ground(self.pageStyle, %orig); }
- (UIColor *)raisedBackground { return raised(self.pageStyle, %orig); }
- (UIColor *)menuBackground { return raised(self.pageStyle, %orig); }
%end
// [21.51.1] except background3, which is [header] and only in older versions.
%hook YTCommonColorPalette
- (UIColor *)background1 { return ground(self.pageStyle, %orig); }
- (UIColor *)background2 { return ground(self.pageStyle, %orig); }
- (UIColor *)background3 { return raised(self.pageStyle, %orig); }
- (UIColor *)baseBackground { return ground(self.pageStyle, %orig); }
- (UIColor *)raisedBackground { return raised(self.pageStyle, %orig); }
- (UIColor *)menuBackground { return raised(self.pageStyle, %orig); }
- (UIColor *)brandBackgroundSolid { return ground(self.pageStyle, %orig); }
- (UIColor *)brandBackgroundPrimary { return ground(self.pageStyle, %orig); }
- (UIColor *)brandBackgroundSecondary { return raised(self.pageStyle, %orig); }
- (UIColor *)generalBackgroundA { return ground(self.pageStyle, %orig); }
- (UIColor *)generalBackgroundB { return ground(self.pageStyle, %orig); }
- (UIColor *)generalBackgroundC { return raised(self.pageStyle, %orig); }
%end

// [header] The same palette in older versions; there is no such class in 21.51.1.
%hook YTColorPalette
- (UIColor *)background1 { return ground(self.pageStyle, %orig); }
- (UIColor *)background2 { return ground(self.pageStyle, %orig); }
- (UIColor *)background3 { return raised(self.pageStyle, %orig); }
- (UIColor *)brandBackgroundSolid { return ground(self.pageStyle, %orig); }
- (UIColor *)brandBackgroundPrimary { return ground(self.pageStyle, %orig); }
- (UIColor *)brandBackgroundSecondary { return raised(self.pageStyle, %orig); }
- (UIColor *)generalBackgroundA { return ground(self.pageStyle, %orig); }
- (UIColor *)generalBackgroundB { return ground(self.pageStyle, %orig); }
- (UIColor *)generalBackgroundC { return raised(self.pageStyle, %orig); }
%end
%end

%group Elements
// [21.51.1]
%hook ASDisplayNode
- (void)setBackgroundColor:(UIColor *)color { %orig(elementColor(color)); }
%end
// [21.51.1] class; the setter is UIKit's.
%hook _ASDisplayView
- (void)setBackgroundColor:(UIColor *)color { %orig(elementColor(color)); }
%end
%end

#pragma mark - Seek bar

// nil when the colour can stay as it is.
static UIColor *replacement(CGColorRef now) {
    UIColor *old = now ? [UIColor colorWithCGColor:now] : nil, *fresh = barColor(old);
    return fresh == old ? nil : fresh;
}
static void tintLayers(CALayer *layer, int depth) {
    UIColor *fresh = replacement(layer.backgroundColor);
    if (fresh) layer.backgroundColor = fresh.CGColor;
    if ([layer isKindOfClass:CAShapeLayer.class] && (fresh = replacement(((CAShapeLayer *)layer).fillColor))) ((CAShapeLayer *)layer).fillColor = fresh.CGColor;
    if ([layer isKindOfClass:CAGradientLayer.class]) {
        CAGradientLayer *gradient = (CAGradientLayer *)layer;
        NSMutableArray *colors = [NSMutableArray new];
        BOOL changed = NO;
        for (id stop in gradient.colors) {
            fresh = replacement((__bridge CGColorRef)stop);
            changed |= fresh != nil;
            [colors addObject:fresh ? (id)fresh.CGColor : stop];
        }
        if (changed) gradient.colors = colors;
    }
    if (depth > 0) for (CALayer *sub in layer.sublayers) tintLayers(sub, depth - 1);
}
static void tintBar(UIView *view) {
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    tintLayers(view.layer, 3);
    [CATransaction commit];
}

// The bars make a piece of the fade with this and may draw it straight away, without ever showing it as a sublayer.
static id tintedGradient(id made) { // what kind of object it is cannot be told from the metadata
    if ([made isKindOfClass:UIView.class]) tintBar(made);
    else if ([made isKindOfClass:CALayer.class]) tintLayers(made, 1);
    return made;
}

// Lays the chosen gradient over what the view has just drawn, keeping its shape.
static void paintGradient(UIView *view) {
    CGContextRef context = UIGraphicsGetCurrentContext();
    if (!context) return;
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    NSArray *stops = @[(id)gBar.CGColor, (id)gBarEnd.CGColor];
    CGGradientRef gradient = CGGradientCreateWithColors(space, (__bridge CFArrayRef)stops, NULL);
    if (gradient) {
        BOOL rtl = view.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
        CGPoint left = CGPointMake(CGRectGetMinX(view.bounds), 0), right = CGPointMake(CGRectGetMaxX(view.bounds), 0);
        CGContextSaveGState(context);
        CGContextSetBlendMode(context, kCGBlendModeSourceAtop);
        CGContextDrawLinearGradient(context, gradient, rtl ? right : left, rtl ? left : right, 0);
        CGContextRestoreGState(context);
        CGGradientRelease(gradient);
    }
    CGColorSpaceRelease(space);
}

@interface YTPlayerBarSimpleRectangleDecorationView : UIView // [21.51.1]
@end
@interface YTPlayerBarScrubberDotDecorationViewV1 : YTPlayerBarScrubberDotDecorationView // [21.51.1]
@end
@interface YTPlayerBarScrubberDotDecorationViewV2 : YTPlayerBarScrubberDotDecorationView // [21.51.1]
@end
@interface YTProgressView : UIView // [21.51.1]
@end
@interface YTBrandGradientView : UIView // [21.51.1]
@end

%group SeekBar
// The bars draw themselves from the colours they are given, so those are changed on the way in. A colour may pass through
// several of these hooks; barColor() leaves one that is already ours alone.
// [21.51.1] classes and colour methods; setBackgroundColor: and layoutSubviews are UIKit's.
%hook YTPlayerBarSegmentView
- (void)setProgressBarColor:(UIColor *)color { %orig(barColor(color)); }
- (void)setUserIsScrubbingProgressBarColor:(UIColor *)color { %orig(barColor(color)); }
- (void)setHighlightedChapterPlayingProgressColor:(UIColor *)color { %orig(barColor(color)); }
- (void)setBackgroundColor:(UIColor *)color { %orig(barColor(color)); }
- (void)layoutSubviews { %orig; tintBar(self); }
%end
%hook YTPlayerBarProgressDecorationView
- (void)setPlayedProgressBarColor:(UIColor *)color { %orig(barColor(color)); }
- (void)drawProgressRect:(CGRect)rect withColor:(UIColor *)color { %orig(rect, barColor(color)); }
- (void)applyGradientForRect:(CGRect)rect { %orig; tintBar(self); }
- (id)createSubGradientFromOverallBrandGradientFrame:(CGRect)frame withVisibleArea:(CGRect)area { return tintedGradient(%orig); }
- (void)setBackgroundColor:(UIColor *)color { %orig(barColor(color)); }
- (void)layoutSubviews { %orig; tintBar(self); }
%end
%hook YTPlayerBarRectangleDecorationView
- (void)drawProgressRect:(CGRect)rect withColor:(UIColor *)color { %orig(rect, barColor(color)); }
- (void)applyGradientForRect:(CGRect)rect { %orig; tintBar(self); }
- (id)createSubGradientFromOverallBrandGradientFrame:(CGRect)frame withVisibleArea:(CGRect)area { return tintedGradient(%orig); }
- (void)setBackgroundColor:(UIColor *)color { %orig(barColor(color)); }
- (void)layoutSubviews { %orig; tintBar(self); }
%end
%hook YTPlayerBarSimpleRectangleDecorationView
- (void)setColor:(UIColor *)color { %orig(barColor(color)); }
%end
// [21.51.1] The base class, and the two that are really used and replace its setter.
%hook YTPlayerBarScrubberDotDecorationView
- (void)setScrubberDotColor:(UIColor *)color { %orig(barColor(color)); }
%end
%hook YTPlayerBarScrubberDotDecorationViewV1
- (void)setScrubberDotColor:(UIColor *)color { %orig(barColor(color)); }
%end
%hook YTPlayerBarScrubberDotDecorationViewV2
- (void)setScrubberDotColor:(UIColor *)color { %orig(barColor(color)); }
- (void)layoutSubviews { %orig; tintBar(self); }
%end
// [21.51.1] Thin progress lines elsewhere in the app, and the red to pink fade both kinds of bar use.
%hook YTProgressView
- (void)setProgressBarColor:(UIColor *)color { %orig(barColor(color)); }
- (void)layoutSubviews { %orig; tintBar(self); }
%end
%hook YTBrandGradientView
- (void)drawRect:(CGRect)rect { %orig; paintGradient(self); }
%end
// [21.51.1] class (UISlider); used by previews that play in the feed.
%hook YTInlineMutedPlaybackScrubbingSlider
- (void)setMinimumTrackTintColor:(UIColor *)color { %orig(barColor(color)); }
%end
// [21.51.1] The brand red by name.
%hook YTColor
+ (UIColor *)youTubeRed { return gBar ?: %orig; }
+ (UIColor *)youtubeRed { return gBar ?: %orig; }
%end
%hook YTTokenColors
- (UIColor *)youtubeRed { return gBar ?: %orig; }
%end
%hook YTTokensColorPalette
- (UIColor *)staticBrandRed { return gBar ?: %orig; }
%end
%hook YTCommonColorPalette
- (UIColor *)staticBrandRed { return gBar ?: %orig; }
%end
// [header] Older versions.
%hook YTColorPalette
- (UIColor *)staticBrandRed { return gBar ?: %orig; }
%end
%end

#pragma mark - Logo

static const void *kIsLogo = &kIsLogo;
static BOOL gLogoIsMarked; // the app has a class that hands out the logo view, so nothing has to be guessed

static void markLogo(UIView *logo) {
    if (![logo isKindOfClass:UIView.class]) return;
    objc_setAssociatedObject(logo, kIsLogo, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if ([POYOString(@"header_logo") isEqualToString:@"hide"]) logo.alpha = 0; // the text variant waits until its label is placed
}
static BOOL isLogo(UIView *v) {
    if (gLogoIsMarked) return objc_getAssociatedObject(v, kIsLogo) != nil;
    // [unverified] Older versions: recognised by identifier or class name.
    return [v.accessibilityIdentifier localizedCaseInsensitiveContainsString:@"logo"] || [NSStringFromClass(v.class) containsString:@"Logo"];
}
static UIView *findLogo(UIView *root, int depth) {
    for (UIView *v in root.subviews) {
        if (isLogo(v)) return v;
        UIView *inner = depth > 0 ? findLogo(v, depth - 1) : nil;
        if (inner) return inner;
    }
    return nil;
}

static const void *kWordmark = &kWordmark;
static void replaceLogo(UIView *root) {
    UIView *logo = findLogo(root, 8);
    UILabel *label = objc_getAssociatedObject(root, kWordmark);
    logo.alpha = 0; // not hidden: the app uses that to show whether this page has a logo
    if (!logo || logo.hidden || [POYOString(@"header_logo") isEqualToString:@"hide"]) { label.hidden = YES; return; }
    if (!label) {
        label = [UILabel new];
        label.font = [UIFont systemFontOfSize:20 weight:UIFontWeightSemibold];
        label.textColor = UIColor.labelColor;
        label.accessibilityTraits = UIAccessibilityTraitHeader;
        objc_setAssociatedObject(root, kWordmark, label, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (label.superview != logo.superview) [logo.superview addSubview:label];
    label.overrideUserInterfaceStyle = POYOShellStyle(root);
    label.text = POYOString(@"header_text");
    label.hidden = NO;
    [label sizeToFit];
    CGRect at = logo.frame;
    BOOL rtl = root.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat width = MIN(CGRectGetWidth(label.bounds), CGRectGetWidth(root.bounds) * 0.4);
    label.frame = CGRectMake(rtl ? CGRectGetMaxX(at) - width : CGRectGetMinX(at), CGRectGetMidY(at) - CGRectGetHeight(label.bounds) / 2, width, CGRectGetHeight(label.bounds));
}

@interface YTHeaderView : UIView // [21.51.1]
@end
@interface YTHeaderLogoControllerImpl : NSObject // [21.51.1]
- (NSInteger)pageStyle;
- (void)updateToDefaultLogo;
@end

static UIImage *appLogo(NSString *name, NSInteger style) { // [21.51.1] both names used below
    Class images = %c(YTUIResources);
    SEL sel = NSSelectorFromString(name);
    id image = [images respondsToSelector:sel] ? ((id (*)(id, SEL, NSInteger))objc_msgSend)(images, sel, style) : nil;
    return [image isKindOfClass:UIImage.class] ? image : nil;
}
// The user's picture, as high as the app's own logo and never so wide that it reaches the buttons.
static UIImage *ownPicture(NSInteger style) {
    static UIImage *picture;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSData *data = [[NSData alloc] initWithBase64EncodedString:POYOString(@"header_image") options:NSDataBase64DecodingIgnoreUnknownCharacters];
        picture = data.length ? [UIImage imageWithData:data] : nil;
        if (!picture.CGImage) { picture = nil; POYOShellError(@"no usable logo picture has been chosen"); }
    });
    if (!picture) return nil;
    CGFloat high = CGImageGetHeight(picture.CGImage), wide = CGImageGetWidth(picture.CGImage), room = appLogo(@"youtubeLogoWithPageStyle:", style).size.height;
    return [UIImage imageWithCGImage:picture.CGImage scale:MAX(high / (room > 0 ? room : 22), wide / 170) orientation:UIImageOrientationUp];
}
static UIImage *chosenLogo(NSInteger style) {
    NSString *choice = POYOString(@"header_logo");
    if ([choice isEqualToString:@"image"]) return ownPicture(style);
    return appLogo([choice isEqualToString:@"premium"] ? @"youtubePremiumLogoWithPageStyle:" : @"youtubeLogoWithPageStyle:", style);
}

%group LogoImage
// [21.51.1] Every still logo, holiday ones included, is set through the second method. If there is no picture, the app's stays.
%hook YTHeaderLogoControllerImpl
- (UIImage *)defaultLogoImage { return chosenLogo([self pageStyle]) ?: %orig; }
- (void)updateLogoWithImage:(UIImage *)image needsRescaling:(BOOL)rescale withYoodle:(BOOL)yoodle {
    UIImage *own = chosenLogo([self pageStyle]);
    if (own) %orig(own, NO, NO); else %orig;
}
- (void)updateLogoWithLottieAnimation:(id)animation {
    static BOOL busy; // in case the default is ever an animation itself
    if (busy || !chosenLogo([self pageStyle])) { %orig; return; }
    busy = YES;
    [self updateToDefaultLogo];
    busy = NO;
}
%end
%end

%group LogoSource
// [21.51.1] Owns the logo view. Whoever shows it has to ask here.
%hook YTHeaderLogoControllerImpl
- (UIView *)logoView { UIView *logo = %orig; markLogo(logo); return logo; }
- (void)setLogoView:(UIView *)logo { markLogo(logo); %orig; }
%end
%end

// Only one of the next two groups is installed.
%group Logo
// [21.51.1] The visible bar; its controller's own view need not contain it.
%hook YTHeaderView
- (void)layoutSubviews { %orig; replaceLogo(self); }
%end
%end
%group LogoOld
// [header] class; viewDidLayoutSubviews is UIKit's. For versions without YTHeaderView.
%hook YTHeaderViewController
- (void)viewDidLayoutSubviews { %orig; replaceLogo(self.view); }
%end
%end

#pragma mark - Launch animation

@interface YTColdConfig (PoyoTubeShell)
- (BOOL)mainAppCoreClientIosEnableStartupAnimation;
@end
%group NoLaunchAnimation
// [21.51.1] The question whether this launch gets an animation. The two flags below are the same switch, read in two ways.
%hook YTStartupAnimationViewController
+ (BOOL)evaluateStartupAnimationEligibility:(id)launch sceneConnectionOptions:(id)scene didLaunchIntoShorts:(BOOL)shorts { return NO; }
%end
%hook YTColdConfig
- (BOOL)mainAppCoreClientIosEnableStartupAnimation { return NO; }
%end
%hook YTColdConfigMainAppCoreClientImpl
- (BOOL)iosEnableStartupAnimation { return NO; }
%end
%end

// Core Animation's own colour filter, which UIKit uses for its materials. Its name is not public, so this is [unverified] and does
// nothing where it is missing. The still picture before the animation is shown by the system and keeps its colours.
static void drainColour(UIView *view) {
    Class filters = NSClassFromString(@"CAFilter");
    SEL make = NSSelectorFromString(@"filterWithName:");
    if (!gLaunchGrey || ![filters respondsToSelector:make]) return;
    id filter = ((id (*)(id, SEL, NSString *))objc_msgSend)(filters, make, @"colorSaturate");
    if (!filter) return;
    [filter setValue:@0 forKey:@"inputAmount"];
    [view.layer setValue:@[filter] forKey:@"filters"];
}
// [21.51.1] The variable and both methods. Only the older kind of animation has a speed.
static void paceAnimation(id controller) {
    if (gLaunchHold < 0) return;
    Ivar ivar = class_getInstanceVariable(object_getClass(controller), "_lottieAnimationView");
    const char *type = ivar ? ivar_getTypeEncoding(ivar) : NULL;
    id animation = type && type[0] == '@' ? object_getIvar(controller, ivar) : nil;
    SEL length = NSSelectorFromString(@"animationDuration"), speed = NSSelectorFromString(@"setAnimationSpeed:");
    if (![animation respondsToSelector:length] || ![animation respondsToSelector:speed]) return;
    double seconds = ((double (*)(id, SEL))objc_msgSend)(animation, length);
    ((void (*)(id, SEL, double))objc_msgSend)(animation, speed, !gLaunchHold ? 2 : seconds > 0 ? seconds * 1000 / gLaunchHold : 1);
}

%group LaunchStyle
// [21.51.1] Two kinds of animation; the server decides which one is used.
%hook YTStartupAnimationViewController
- (void)viewDidLoad { %orig; drainColour(((UIViewController *)self).view); }
- (void)setUpLottieAnimation { %orig; paceAnimation(self); }
%end
%hook YTRiveStartupAnimationViewControllerV2
- (void)viewDidLoad { %orig; drainColour(((UIViewController *)self).view); }
%end
// [21.51.1] How long the animation stays at least.
%hook YTColdConfig
- (long long)mainAppCoreClientIosStartupAnimationMinDisplayTimeMs { return gLaunchHold < 0 ? %orig : gLaunchHold; }
%end
%hook YTColdConfigMainAppCoreClientImpl
- (long long)iosStartupAnimationMinDisplayTimeMs { return gLaunchHold < 0 ? %orig : gLaunchHold; }
%end
%end

#pragma mark - Layout and version

%group FormFactor
// [21.51.1] The kind of device named in requests. The numbers are the service's own. Whether it treats an iPad app differently because
// of them is [unverified].
%hook YTSettingsImpl
- (int)innerTubeClientFormFactor { return gFormFactor == 3 && !gListRequest ? %orig : gFormFactor; }
%end
%end

// The car layout has no channel pages, history or video details, and asking for those that way fails. Which page is on screen says too
// little, because the request for the next page leaves before that page appears. So the requests themselves are looked at.
static BOOL isListRequest(id request) {
    SEL page = NSSelectorFromString(@"browseId"); // a field, made at run time; that this message has it is [unverified], and without it the open page decides
    id identifier = [request respondsToSelector:page] ? ((id (*)(id, SEL))objc_msgSend)(request, page) : nil;
    if ([identifier isKindOfClass:NSString.class] && [identifier length]) return [@[@"FEwhat_to_watch", @"FEsubscriptions"] containsObject:identifier];
    return (POYOCurrentSurface() & (POYOSurfaceHome | POYOSurfaceSubscriptions)) != 0; // more of the page that is open
}
%group CarLists
// [21.51.1] everything in this group. That the kind of device is read while these run is [unverified]; if not, nothing changes.
%hook YTBrowseServiceImpl
- (id)innerTubeRequestForBrowseRequest:(id)request service:(NSInteger)service refresh:(BOOL)refresh attestationResponseData:(id)data {
    BOOL before = gListRequest;
    gListRequest = isListRequest(request);
    id made = %orig;
    gListRequest = before;
    return made;
}
%end
%hook YTSearchServiceImpl
- (void)makeRequest:(id)request refresh:(BOOL)refresh responseBlock:(id)response errorBlock:(id)error {
    BOOL before = gListRequest;
    gListRequest = YES;
    %orig;
    gListRequest = before;
}
%end
%hook YTStreamingSearchServiceImpl
- (void)makeRequest:(id)request refresh:(BOOL)refresh responseBlock:(id)response errorBlock:(id)error {
    BOOL before = gListRequest;
    gListRequest = YES;
    %orig;
    gListRequest = before;
}
- (id)makeStreamingRequest:(id)request refresh:(BOOL)refresh responseBlock:(id)response errorBlock:(id)error {
    BOOL before = gListRequest;
    gListRequest = YES;
    id made = %orig;
    gListRequest = before;
    return made;
}
%end
%end

%group Layout
// [21.51.1]
%hook YTCommonUtils
+ (BOOL)isIPad { return gSizeClass == UIUserInterfaceSizeClassRegular; }
%end
%hook YTUIUtils
+ (NSInteger)horizontalSizeClass { return gSizeClass; }
// Asked about parts of the window as well. Those never get wider than the app says, or a side panel would be laid out as a page.
+ (NSInteger)horizontalSizeClassForSize:(CGSize)size { return gSizeClass == UIUserInterfaceSizeClassCompact ? gSizeClass : %orig; }
+ (NSInteger)horizontalSizeClassForView:(UIView *)view { return gSizeClass == UIUserInterfaceSizeClassCompact ? gSizeClass : %orig; }
%end
%end

%group PhoneSheets
// Code written for a phone presents sheets without an anchor, which UIKit answers with an exception on an iPad.
%hook UIViewController
- (void)presentViewController:(UIViewController *)shown animated:(BOOL)animated completion:(void (^)(void))completion {
    BOOL sheet = [shown isKindOfClass:UIActivityViewController.class] || shown.modalPresentationStyle == UIModalPresentationPopover
        || ([shown isKindOfClass:UIAlertController.class] && ((UIAlertController *)shown).preferredStyle == UIAlertControllerStyleActionSheet);
    UIPopoverPresentationController *pop = sheet ? shown.popoverPresentationController : nil;
    BOOL anchored = pop.sourceView || pop.barButtonItem;
    if (@available(iOS 16.0, *)) anchored = anchored || pop.sourceItem;
    if (pop && !anchored) {
        pop.sourceView = self.view;
        pop.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
        pop.permittedArrowDirections = 0;
    }
    %orig;
}
%end
%end

%group Version
// [21.51.1]
%hook YTVersionUtils
+ (NSString *)appVersion { return gVersion ?: %orig; }
%end
%end

#pragma mark - Settings

static UIColor *chosenBackground(NSString *mode, NSString *colorKey) {
    if ([mode isEqualToString:@"black"]) return UIColor.blackColor;
    return [mode isEqualToString:@"custom"] ? POYOShellColor(POYOString(colorKey)) : nil;
}
static UIColor *lifted(UIColor *base) { // keeps menus and cards distinguishable from the page behind them
    CGFloat r = 0, g = 0, b = 0, a = 1;
    if (![base getRed:&r green:&g blue:&b alpha:&a]) return base;
    return [UIColor colorWithRed:MIN(r + 0.06, 1) green:MIN(g + 0.06, 1) blue:MIN(b + 0.06, 1) alpha:a];
}

%ctor {
    @autoreleasepool {
        NSString *page = POYOPageAppearance;
        POYOSetting *s;
        s = POYOAddChoice(@"theme_dark", @"app", @[@"app", @"black", @"custom"], @[@"YouTube's own", @"Black", @"Custom"], page, @"Background", @"Dark mode", @"Black saves power on iPads with an OLED display.");
        s.needsRestart = YES;
        s = POYOAddString(@"theme_dark_color", POYOKindColor, @"#101418", page, @"Background", @"Custom dark colour", @"Used when dark mode is set to Custom.");
        s.needsRestart = YES;
        s = POYOAddChoice(@"theme_light", @"app", @[@"app", @"custom"], @[@"YouTube's own", @"Custom"], page, @"Background", @"Light mode", nil);
        s.needsRestart = YES;
        s = POYOAddString(@"theme_light_color", POYOKindColor, @"#F4F1EA", page, @"Background", @"Custom light colour", @"Used when light mode is set to Custom.");
        s.needsRestart = YES;

        s = POYOAddBool(@"seekbar_color_on", NO, page, @"Seek bar", @"Custom seek bar colour", @"Also changes other things YouTube draws in the same red.");
        s.needsRestart = YES;
        s = POYOAddString(@"seekbar_color", POYOKindColor, @"#FF0033", page, @"Seek bar", @"Colour", nil);
        s.dependsOn = @"seekbar_color_on"; s.needsRestart = YES;
        s = POYOAddString(@"seekbar_color_end", POYOKindColor, @"#FF2791", page, @"Seek bar", @"Gradient end colour", @"Used where YouTube fades the bar from one colour to another.");
        s.dependsOn = @"seekbar_color_on"; s.needsRestart = YES;

        s = POYOAddChoice(@"header_logo", @"app", @[@"app", @"youtube", @"premium", @"text", @"image", @"hide"],
            @[@"Automatic", @"YouTube", @"YouTube Premium", @"Plain text", @"Your picture", @"Hidden"], page, @"Top and launch", @"Logo", @"Automatic also shows YouTube's holiday logos. The Premium logo is only a picture; it does not change your account.");
        s.needsRestart = YES;
        POYOAddString(@"header_text", POYOKindString, @"PoyoTube", page, @"Top and launch", @"Logo text", @"Used when the logo is set to Plain text.");
        s = POYOAddString(@"header_image", POYOKindString, @"", page, @"Top and launch", @"Logo picture", @"Used when the logo is set to Your picture.");
        s.needsRestart = YES;
        s = POYOAddChoice(@"launch_animation", @"app", @[@"app", @"short", @"long", @"off"], @[@"Automatic", @"Short", @"Long", @"Off"], page, @"Top and launch", @"Launch animation",
            @"Long holds it for five seconds, if YouTube allows that.");
        s.needsRestart = YES;
        s = POYOAddBool(@"launch_grey", NO, page, @"Top and launch", @"Black and white launch", @"Takes the colour out of the launch animation. The still picture before it stays as it is.");
        s.needsRestart = YES;

        s = POYOAddChoice(@"layout_override", @"app", @[@"app", @"phone", @"tablet", @"car"], @[@"Automatic", @"Phone", @"Tablet", @"Car"], page, @"Layout", @"Layout",
            @"Phone uses the iPhone arrangement. Tablet keeps the iPad arrangement in narrow Split View and Stage Manager windows. Car asks YouTube for the lists it sends to cars; it may answer an iPad as usual. Parts of the app may look wrong.");
        s.needsRestart = YES;
        s = POYOAddBool(@"version_override_on", NO, page, @"Layout", @"Report an older app version", @"Can bring back an earlier design. If the app misbehaves, turn this off and reinstall YouTube.");
        s.needsRestart = YES;
        s = POYOAddString(@"version_override", POYOKindString, @"20.02.3", page, @"Layout", @"Version to report", @"Three numbers with dots, for example 20.02.3. Anything else is ignored.");
        s.dependsOn = @"version_override_on"; s.needsRestart = YES;

        gDark = chosenBackground(POYOString(@"theme_dark"), @"theme_dark_color");
        gDarkRaised = gDark ? lifted(gDark) : nil;
        gLight = chosenBackground(POYOString(@"theme_light"), @"theme_light_color");
        if (POYOBool(@"seekbar_color_on")) {
            gBar = POYOShellColor(POYOString(@"seekbar_color"));
            gBarEnd = POYOShellColor(POYOString(@"seekbar_color_end")) ?: gBar;
        }
        if (gDark || gLight) {
            %init(Palette);
        }
        if (gDark || gLight || gBar) {
            %init(Elements);
        }
        if (gBar) {
            %init(SeekBar);
        }
        NSString *logo = POYOString(@"header_logo");
        if ([@[@"youtube", @"premium", @"image"] containsObject:logo]) {
            if (%c(YTHeaderLogoControllerImpl)) {
                %init(LogoImage);
            } else POYOShellError(@"this version of YouTube has no logo to change");
        } else if (![logo isEqualToString:@"app"]) {
            Class source = %c(YTHeaderLogoControllerImpl);
            gLogoIsMarked = [source instancesRespondToSelector:@selector(logoView)];
            if (gLogoIsMarked) {
                %init(LogoSource);
            }
            if (%c(YTHeaderView)) {
                %init(Logo);
            } else {
                %init(LogoOld);
            }
        }
        NSString *launch = POYOString(@"launch_animation");
        gLaunchGrey = POYOBool(@"launch_grey");
        gLaunchHold = [launch isEqualToString:@"short"] ? 0 : [launch isEqualToString:@"long"] ? 5000 : -1;
        if ([launch isEqualToString:@"off"]) {
            %init(NoLaunchAnimation);
        } else if (gLaunchGrey || gLaunchHold >= 0) {
            %init(LaunchStyle);
        }
        NSString *layout = POYOString(@"layout_override");
        if (![layout isEqualToString:@"app"]) {
            BOOL phone = [layout isEqualToString:@"phone"], car = [layout isEqualToString:@"car"];
            gFormFactor = phone ? 1 : car ? 3 : 2;
            %init(FormFactor);
            if (car) {
                %init(CarLists);
            } else {
                gSizeClass = phone ? UIUserInterfaceSizeClassCompact : UIUserInterfaceSizeClassRegular;
                %init(Layout);
            }
            if (phone) {
                %init(PhoneSheets);
            }
        }
        NSString *version = POYOString(@"version_override");
        if (POYOBool(@"version_override_on") && [version rangeOfString:@"^\\d{2}\\.\\d{2}\\.\\d{1,2}$" options:NSRegularExpressionSearch].location != NSNotFound) {
            gVersion = version;
            %init(Version);
        }
    }
}
