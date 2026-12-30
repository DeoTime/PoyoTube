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
#import "OVLSettings.h"

extern UIColor *OVLShellColor(NSString *hex); // ShellSettings.m

// Written once in the constructor, then only read, so background threads may use them freely.
static UIColor *gDark, *gDarkRaised, *gLight, *gBar, *gBarEnd;
static NSString *gVersion;
static NSInteger gSizeClass;

UIColor *OVLShellBackground(BOOL dark) { return dark ? gDark : gLight; }

// The app has its own light/dark switch, which the trait collection may not follow. pageStyle on the root controller is
// [header] YTAppViewController(Impl), 1 is dark; that this controller is the window's root is [unverified].
UIUserInterfaceStyle OVLShellStyle(UIView *view) {
    UIViewController *root = view.window.rootViewController;
    SEL style = NSSelectorFromString(@"pageStyle");
    if (![root respondsToSelector:style]) return UIUserInterfaceStyleUnspecified; // follow the system
    return ((NSInteger (*)(id, SEL))objc_msgSend)(root, style) == 1 ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight;
}

#pragma mark - Colour matching

typedef struct { int r, g, b; CGFloat alpha; BOOL known; } OVLRGB;

static OVLRGB rgbOf(UIColor *color) {
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![color getRed:&r green:&g blue:&b alpha:&a]) return (OVLRGB){0};
    return (OVLRGB){(int)lround(r * 255), (int)lround(g * 255), (int)lround(b * 255), a, YES};
}
static BOOL sameRGB(OVLRGB c, UIColor *other) {
    OVLRGB o = rgbOf(other);
    return o.known && c.r == o.r && c.g == o.g && c.b == o.b;
}
// The app's progress red, or the pink its gradient ends in, becomes the chosen colour. Anything else is returned as it was.
static UIColor *barColor(UIColor *color) {
    OVLRGB c = rgbOf(color);
    if (!gBar || !c.known || c.r < 180 || c.g > 70 || c.b > 170 || sameRGB(c, gBar) || sameRGB(c, gBarEnd)) return color;
    return [(c.b > 110 ? gBarEnd : gBar) colorWithAlphaComponent:c.alpha];
}
// Server-driven layouts carry literal colours instead of asking the palette.
static UIColor *elementColor(UIColor *color) {
    OVLRGB c = color ? rgbOf(color) : (OVLRGB){0};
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

%group Palette
// [header]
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

// [header] The same palette in older versions.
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
// [header] property
%hook ASDisplayNode
- (void)setBackgroundColor:(UIColor *)color { %orig(elementColor(color)); }
%end
// [header] class; the setter is UIKit's.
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

%group SeekBar
// [header] classes; both methods are UIKit's.
%hook YTPlayerBarSegmentView
- (void)setBackgroundColor:(UIColor *)color { %orig(barColor(color)); }
- (void)layoutSubviews { %orig; tintBar(self); }
%end
%hook YTPlayerBarProgressDecorationView
- (void)setBackgroundColor:(UIColor *)color { %orig(barColor(color)); }
- (void)layoutSubviews { %orig; tintBar(self); }
%end
%hook YTPlayerBarRectangleDecorationView
- (void)setBackgroundColor:(UIColor *)color { %orig(barColor(color)); }
- (void)layoutSubviews { %orig; tintBar(self); }
%end
// [header]
%hook YTPlayerBarScrubberDotDecorationView
- (void)setScrubberDotColor:(UIColor *)color { %orig(barColor(color)); }
%end
// [header] class (UISlider); used by previews that play in the feed.
%hook YTInlineMutedPlaybackScrubbingSlider
- (void)setMinimumTrackTintColor:(UIColor *)color { %orig(barColor(color)); }
%end
// [header] Older versions ask for the brand red by name.
%hook YTColor
+ (UIColor *)youTubeRed { return gBar ?: %orig; }
%end
%hook YTCommonColorPalette
- (UIColor *)staticBrandRed { return gBar ?: %orig; }
%end
%hook YTColorPalette
- (UIColor *)staticBrandRed { return gBar ?: %orig; }
%end
%end

#pragma mark - Logo

static UIView *findLogo(UIView *root, int depth) {
    for (UIView *v in root.subviews) {
        // [unverified] The headers do not name the logo view, so it is recognised by identifier or class name.
        if ([v.accessibilityIdentifier localizedCaseInsensitiveContainsString:@"logo"] || [NSStringFromClass(v.class) containsString:@"Logo"]) return v;
        UIView *inner = depth > 0 ? findLogo(v, depth - 1) : nil;
        if (inner) return inner;
    }
    return nil;
}

static const void *kWordmark = &kWordmark;
%group Logo
// [header] class; viewDidLayoutSubviews is UIKit's.
%hook YTHeaderViewController
- (void)viewDidLayoutSubviews {
    %orig;
    UIView *logo = findLogo(self.view, 6);
    UILabel *label = objc_getAssociatedObject(self, kWordmark);
    logo.alpha = 0; // not hidden: the app uses that to show whether this page has a logo
    if (!logo || logo.hidden || [OVLString(@"header_logo") isEqualToString:@"hide"]) { label.hidden = YES; return; }
    if (!label) {
        label = [UILabel new];
        label.font = [UIFont systemFontOfSize:20 weight:UIFontWeightSemibold];
        label.textColor = UIColor.labelColor;
        label.accessibilityTraits = UIAccessibilityTraitHeader;
        objc_setAssociatedObject(self, kWordmark, label, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (label.superview != logo.superview) [logo.superview addSubview:label];
    label.overrideUserInterfaceStyle = OVLShellStyle(self.view);
    label.text = OVLString(@"header_text");
    label.hidden = NO;
    [label sizeToFit];
    CGRect at = logo.frame;
    BOOL rtl = self.view.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat width = MIN(CGRectGetWidth(label.bounds), CGRectGetWidth(self.view.bounds) * 0.4);
    label.frame = CGRectMake(rtl ? CGRectGetMaxX(at) - width : CGRectGetMinX(at), CGRectGetMidY(at) - CGRectGetHeight(label.bounds) / 2, width, CGRectGetHeight(label.bounds));
}
%end
%end

#pragma mark - Launch animation

@interface YTColdConfig (OverlookShell)
- (BOOL)mainAppCoreClientIosEnableStartupAnimation;
@end
%group NoLaunchAnimation
// [header] class, [unverified] flag.
%hook YTColdConfig
- (BOOL)mainAppCoreClientIosEnableStartupAnimation { return NO; }
%end
%end

#pragma mark - Layout and version

%group Layout
// [header]
%hook YTCommonUtils
+ (BOOL)isIPad { return gSizeClass == UIUserInterfaceSizeClassRegular; }
%end
%hook YTUIUtils
+ (NSInteger)horizontalSizeClass { return gSizeClass; }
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
// [header]
%hook YTVersionUtils
+ (NSString *)appVersion { return gVersion ?: %orig; }
%end
%end

#pragma mark - Settings

static UIColor *chosenBackground(NSString *mode, NSString *colorKey) {
    if ([mode isEqualToString:@"black"]) return UIColor.blackColor;
    return [mode isEqualToString:@"custom"] ? OVLShellColor(OVLString(colorKey)) : nil;
}
static UIColor *lifted(UIColor *base) { // keeps menus and cards distinguishable from the page behind them
    CGFloat r = 0, g = 0, b = 0, a = 1;
    if (![base getRed:&r green:&g blue:&b alpha:&a]) return base;
    return [UIColor colorWithRed:MIN(r + 0.06, 1) green:MIN(g + 0.06, 1) blue:MIN(b + 0.06, 1) alpha:a];
}

%ctor {
    @autoreleasepool {
        NSString *page = OVLPageAppearance;
        OVLSetting *s;
        s = OVLAddChoice(@"theme_dark", @"app", @[@"app", @"black", @"custom"], @[@"YouTube's own", @"Black", @"Custom"], page, @"Background", @"Dark mode", @"Black saves power on iPads with an OLED display.");
        s.needsRestart = YES;
        s = OVLAddString(@"theme_dark_color", OVLKindColor, @"#101418", page, @"Background", @"Custom dark colour", @"Used when dark mode is set to Custom.");
        s.needsRestart = YES;
        s = OVLAddChoice(@"theme_light", @"app", @[@"app", @"custom"], @[@"YouTube's own", @"Custom"], page, @"Background", @"Light mode", nil);
        s.needsRestart = YES;
        s = OVLAddString(@"theme_light_color", OVLKindColor, @"#F4F1EA", page, @"Background", @"Custom light colour", @"Used when light mode is set to Custom.");
        s.needsRestart = YES;

        s = OVLAddBool(@"seekbar_color_on", NO, page, @"Seek bar", @"Custom seek bar colour", @"Also changes other things YouTube draws in the same red.");
        s.needsRestart = YES;
        s = OVLAddString(@"seekbar_color", OVLKindColor, @"#FF0033", page, @"Seek bar", @"Colour", nil);
        s.dependsOn = @"seekbar_color_on"; s.needsRestart = YES;
        s = OVLAddString(@"seekbar_color_end", OVLKindColor, @"#FF2791", page, @"Seek bar", @"Gradient end colour", @"Used where YouTube fades the bar from one colour to another.");
        s.dependsOn = @"seekbar_color_on"; s.needsRestart = YES;

        s = OVLAddChoice(@"header_logo", @"app", @[@"app", @"text", @"hide"], @[@"YouTube's own", @"Plain text", @"Hidden"], page, @"Top and launch", @"Logo", nil);
        s.needsRestart = YES;
        OVLAddString(@"header_text", OVLKindString, @"YouTube", page, @"Top and launch", @"Logo text", @"Used when the logo is set to Plain text.");
        s = OVLAddBool(@"launch_animation", YES, page, @"Top and launch", @"Launch animation", nil);
        s.needsRestart = YES;

        s = OVLAddChoice(@"layout_override", @"app", @[@"app", @"phone", @"tablet"], @[@"Automatic", @"Phone", @"Tablet"], page, @"Layout", @"Layout",
            @"Phone uses the iPhone arrangement. Tablet keeps the iPad arrangement in narrow Split View and Stage Manager windows. Parts of the app may look wrong.");
        s.needsRestart = YES;
        s = OVLAddBool(@"version_override_on", NO, page, @"Layout", @"Report an older app version", @"Can bring back an earlier design. If the app misbehaves, turn this off and reinstall YouTube.");
        s.needsRestart = YES;
        s = OVLAddString(@"version_override", OVLKindString, @"20.02.3", page, @"Layout", @"Version to report", @"Three numbers with dots, for example 20.02.3. Anything else is ignored.");
        s.dependsOn = @"version_override_on"; s.needsRestart = YES;

        gDark = chosenBackground(OVLString(@"theme_dark"), @"theme_dark_color");
        gDarkRaised = gDark ? lifted(gDark) : nil;
        gLight = chosenBackground(OVLString(@"theme_light"), @"theme_light_color");
        if (OVLBool(@"seekbar_color_on")) {
            gBar = OVLShellColor(OVLString(@"seekbar_color"));
            gBarEnd = OVLShellColor(OVLString(@"seekbar_color_end")) ?: gBar;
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
        if (![OVLString(@"header_logo") isEqualToString:@"app"]) {
            %init(Logo);
        }
        if (!OVLBool(@"launch_animation")) {
            %init(NoLaunchAnimation);
        }
        NSString *layout = OVLString(@"layout_override");
        if (![layout isEqualToString:@"app"]) {
            BOOL phone = [layout isEqualToString:@"phone"];
            gSizeClass = phone ? UIUserInterfaceSizeClassCompact : UIUserInterfaceSizeClassRegular;
            %init(Layout);
            if (phone) {
                %init(PhoneSheets);
            }
        }
        NSString *version = OVLString(@"version_override");
        if (OVLBool(@"version_override_on") && [version rangeOfString:@"^\\d{2}\\.\\d{2}\\.\\d{1,2}$" options:NSRegularExpressionSearch].location != NSNotFound) {
            gVersion = version;
            %init(Version);
        }
    }
}
