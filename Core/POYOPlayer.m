#import "POYOPlayer.h"
#import <objc/message.h>

NSString *const POYOVideoChanged = @"POYOVideoChanged", *const POYOTimeChanged = @"POYOTimeChanged",
    *const POYOFullscreenChanged = @"POYOFullscreenChanged", *const POYOOverlayShown = @"POYOOverlayShown";

@implementation POYOOverlayButton
@end

@interface POYOPlayer ()
@property (nonatomic, readwrite, nullable) NSString *videoID;
@property (nonatomic, readwrite) double time, duration;
@property (nonatomic, readwrite) BOOL isShort, isFullscreen, isAd;
@end
@implementation POYOPlayer
+ (POYOPlayer *)shared { static POYOPlayer *p; static dispatch_once_t once; dispatch_once(&once, ^{ p = [POYOPlayer new]; }); return p; }
- (void)post:(NSString *)name { [NSNotificationCenter.defaultCenter postNotificationName:name object:self]; }
- (void)seekTo:(double)seconds {
    SEL sel = NSSelectorFromString(@"seekToTime:");
    UIViewController *c = self.controller;
    if (![c respondsToSelector:sel]) return;
    double target = MAX(0, self.duration > 0 ? MIN(seconds, self.duration) : seconds);
    ((void (*)(id, SEL, CGFloat))objc_msgSend)(c, sel, target);
}
- (void)noteVideo:(NSString *)videoID isShort:(BOOL)isShort {
    if (self.isShort == isShort && (videoID == self.videoID || [videoID isEqualToString:self.videoID])) return;
    self.videoID = videoID; self.isShort = isShort; self.time = 0; self.duration = 0; self.isAd = NO;
    [self post:POYOVideoChanged];
}
- (void)noteTime:(double)time duration:(double)duration isAd:(BOOL)isAd {
    self.time = time; self.duration = duration; self.isAd = isAd;
    [self post:POYOTimeChanged];
}
- (void)noteFullscreen:(BOOL)fullscreen {
    if (fullscreen == self.isFullscreen) return;
    self.isFullscreen = fullscreen;
    [self post:POYOFullscreenChanged];
}
@end

static NSMutableArray<POYOOverlayButton *> *buttons(void) {
    static NSMutableArray *b; static dispatch_once_t once; dispatch_once(&once, ^{ b = [NSMutableArray new]; }); return b;
}
void POYOAddOverlayButton(POYOOverlayButton *button) { [buttons() addObject:button]; }
NSArray<POYOOverlayButton *> *POYOOverlayButtons(void) { return [buttons() copy]; }

static UIWindow *keyWindow(void) {
    UIWindow *fallback = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)scene).windows) {
            if (w.isKeyWindow && scene.activationState == UISceneActivationStateForegroundActive) return w;
            if (w.isKeyWindow || !fallback) fallback = w;
        }
    }
    return fallback;
}
UIViewController *POYOTopController(void) {
    UIViewController *c = keyWindow().rootViewController;
    while (c.presentedViewController && !c.presentedViewController.isBeingDismissed) c = c.presentedViewController;
    return c;
}
void POYOPresentSheet(UIAlertController *sheet, UIView *source) {
    UIViewController *top = POYOTopController();
    if (!top) return;
    UIPopoverPresentationController *pop = sheet.popoverPresentationController;
    if (pop) {
        UIView *anchor = source.window ? source : top.view;
        pop.sourceView = anchor;
        pop.sourceRect = source.window ? anchor.bounds : CGRectMake(CGRectGetMidX(anchor.bounds), CGRectGetMidY(anchor.bounds), 1, 1);
        if (!source.window) pop.permittedArrowDirections = 0;
    }
    [top presentViewController:sheet animated:YES completion:nil];
}
void POYOToast(NSString *message) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *w = keyWindow();
        if (!w || !message.length) return;
        UILabel *label = [UILabel new];
        label.text = message; label.numberOfLines = 0; label.textAlignment = NSTextAlignmentCenter;
        label.textColor = UIColor.whiteColor; label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
        UIView *box = [UIView new];
        box.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.92]; box.layer.cornerRadius = 12; box.userInteractionEnabled = NO;
        [box addSubview:label]; [w addSubview:box];
        box.translatesAutoresizingMaskIntoConstraints = label.translatesAutoresizingMaskIntoConstraints = NO;
        [NSLayoutConstraint activateConstraints:@[
            [box.centerXAnchor constraintEqualToAnchor:w.centerXAnchor],
            [box.bottomAnchor constraintEqualToAnchor:w.safeAreaLayoutGuide.bottomAnchor constant:-72],
            [box.widthAnchor constraintLessThanOrEqualToConstant:420],
            [box.widthAnchor constraintLessThanOrEqualToAnchor:w.widthAnchor constant:-32],
            [label.topAnchor constraintEqualToAnchor:box.topAnchor constant:10], [label.bottomAnchor constraintEqualToAnchor:box.bottomAnchor constant:-10],
            [label.leadingAnchor constraintEqualToAnchor:box.leadingAnchor constant:16], [label.trailingAnchor constraintEqualToAnchor:box.trailingAnchor constant:-16]]];
        UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, message);
        [UIView animateWithDuration:0.25 delay:2.5 options:0 animations:^{ box.alpha = 0; } completion:^(BOOL done) { [box removeFromSuperview]; }];
    });
}
