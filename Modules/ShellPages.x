// Smaller changes to the app's own screens: the TV sign-in prompt, the old settings list and the placeholders of a loading page.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <YouTubeHeader/YTColdConfig.h>
#import "POYOSettings.h"
#import "ShellLog.h"

#pragma mark - Sign in to TV

static BOOL noTVPrompt(void) { return POYOBool(@"tv_no_sign_in_prompt"); }

@interface YTColdConfig (PoyoTubePages) // [21.51.1]
- (BOOL)isPassiveSignInEnabled;
- (BOOL)cxClientEnablePassiveSignIn;
- (BOOL)cxClientEnablePassiveSignInOnNotificationLaunch;
@end

%group TVPrompt
// [21.51.1] The offer to sign a TV in with your account. These decide whether it appears unasked. Signing in from a TV's code or
// from the cast menu takes other methods, which are left alone. That no other path shows the offer is [unverified].
%hook MDXSeamlessSignIn
- (BOOL)presentSeamlessSignInIfNeeded { return noTVPrompt() ? NO : %orig; }
- (BOOL)shouldDisplayAssistedSignInPrompt { return noTVPrompt() ? NO : %orig; }
- (BOOL)shouldDisplaySignInForUninitiatedRequestWithScreen:(id)screen { return noTVPrompt() ? NO : %orig; }
%end
// [21.51.1] The same offer when it is sent by the server.
%hook MDXHandoffActionHandoffPassiveSignInCommandHandlerImpl
- (void)executeWithCommand:(id)command entry:(id)entry fromView:(id)view sender:(id)sender {
    if (noTVPrompt()) POYOShellLog(@"TV sign-in prompt skipped"); else %orig;
}
%end
%hook YTColdConfig
- (BOOL)isPassiveSignInEnabled { return noTVPrompt() ? NO : %orig; }
- (BOOL)cxClientEnablePassiveSignIn { return noTVPrompt() ? NO : %orig; }
- (BOOL)cxClientEnablePassiveSignInOnNotificationLaunch { return noTVPrompt() ? NO : %orig; }
%end
%end

#pragma mark - Settings list

@interface YTSettingsViewController : UIViewController
- (void)organizesectionControllersInLine; // [21.51.1], spelled like this
@end

%group FlatSettings
// [21.51.1] For when the grouped list is asked for although its flag is off. The flat one is the app's own as well.
%hook YTSettingsViewController
- (void)organizeSectionControllersInGroups {
    static BOOL busy;
    if (busy || ![self respondsToSelector:@selector(organizesectionControllersInLine)]) { %orig; return; }
    busy = YES;
    [self organizesectionControllersInLine];
    busy = NO;
}
- (void)updateSelectedItemForGroupedSettings {} // there are no groups to mark a row in
%end
%end

#pragma mark - Loading placeholders

static const void *kShade = &kShade;

static BOOL hasGradient(CALayer *layer) {
    if ([layer isKindOfClass:CAGradientLayer.class]) return YES;
    for (CALayer *sub in layer.sublayers) if ([sub isKindOfClass:CAGradientLayer.class]) return YES;
    return NO;
}
static void shade(UIView *view) {
    if (![view isKindOfClass:UIView.class]) return;
    CAGradientLayer *mine = objc_getAssociatedObject(view, kShade);
    CGFloat r = 0, g = 0, b = 0, a = 0;
    UIColor *base = [view.backgroundColor resolvedColorWithTraitCollection:view.traitCollection];
    if (![base getRed:&r green:&g blue:&b alpha:&a] || a < 0.01) { mine.hidden = YES; return; }
    if (!mine) {
        if (hasGradient(view.layer)) return; // the app drew one because of the flag
        mine = [CAGradientLayer layer];
        mine.startPoint = CGPointMake(0, 0);
        mine.endPoint = CGPointMake(1, 1);
        [view.layer insertSublayer:mine atIndex:0];
        objc_setAssociatedObject(view, kShade, mine, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGFloat step = 0.2126 * r + 0.7152 * g + 0.0722 * b < 0.5 ? 0.12 : -0.1; // lighter in dark mode, darker in light mode
    UIColor *far = [UIColor colorWithRed:MIN(MAX(r + step, 0), 1) green:MIN(MAX(g + step, 0), 1) blue:MIN(MAX(b + step, 0), 1) alpha:a];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    mine.hidden = NO;
    mine.frame = view.layer.bounds;
    mine.cornerRadius = view.layer.cornerRadius;
    mine.colors = @[(id)base.CGColor, (id)far.CGColor];
    [CATransaction commit];
}

@interface YTGhostCardView : UIView // [21.51.1] everything here
@property (nonatomic, strong) UIView *thumbnailView, *channelThumbnailView, *titleLineView, *subtitleLineView, *metadataLineView;
@end

%group Placeholders
%hook YTGhostCardView
- (void)layoutSubviews {
    %orig;
    shade(self.thumbnailView); shade(self.channelThumbnailView); shade(self.titleLineView); shade(self.subtitleLineView); shade(self.metadataLineView);
}
- (void)pageStyleDidChange:(NSInteger)style { %orig; [self setNeedsLayout]; }
%end
%end

#pragma mark - Settings

%ctor {
    @autoreleasepool {
        POYOAddBool(@"tv_no_sign_in_prompt", NO, POYOPageMisc, @"TV", @"No TV sign-in prompt", @"Stops YouTube from offering to sign in a TV it finds nearby. You can still sign a TV in yourself.");
        POYOAddBool(@"settings_flat", NO, POYOPageAppearance, @"Layout", @"Old settings list", @"YouTube's settings as one plain list, without groups. Pages YouTube has removed do not come back.").needsRestart = YES;
        POYOAddBool(@"loading_gradient", NO, POYOPageAppearance, @"Loading", @"Gradient placeholders", @"The empty cards shown while a page loads fade from one shade to another.").needsRestart = YES;
        %init(TVPrompt);
        if (POYOBool(@"settings_flat")) {
            POYOShellForceFlag(@"YTColdConfig", @"mainAppCoreClientEnableCairoSettings", NO); // [21.51.1]
            POYOShellForceFlag(@"YTColdConfigMainAppCoreClientImpl", @"enableCairoSettings", NO); // [21.51.1]
            if (%c(YTSettingsViewController)) {
                %init(FlatSettings);
            }
        }
        if (POYOBool(@"loading_gradient")) {
            POYOShellForceFlag(@"YTColdConfig", @"enableGhostCardGradient", YES); // [21.51.1]
            POYOShellForceFlag(@"YTColdConfig", @"enableGhostCardGradientIos", YES); // [21.51.1]
            POYOShellForceFlag(@"YTColdConfigHomeMiscUiSharedImpl", @"enableGhostCardGradient", YES); // [21.51.1]
            if (%c(YTGhostCardView)) {
                %init(Placeholders);
            }
        }
    }
}
