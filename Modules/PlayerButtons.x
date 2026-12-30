// Overlook's own buttons in the overlay row.
#import <UIKit/UIKit.h>
#import "OVLPlayer.h"
#import "OVLSettings.h"

extern void OVLPlayerPresentPopover(UIViewController *content, UIView *source);
extern void OVLPlayerShowSpeedMenu(UIView *source);
extern void OVLPlayerShowQualityMenu(UIView *source);
extern void OVLPlayerResetSpeed(void);
extern void OVLPlayerResetQuality(void);
extern void OVLPlayerStartPiP(void);

static NSURL *videoLink(BOOL withTime) {
    OVLPlayer *p = OVLPlayer.shared;
    if (!p.videoID.length) return nil;
    NSURLComponents *link = [NSURLComponents componentsWithString:@"https://youtu.be"];
    link.path = [@"/" stringByAppendingString:p.videoID];
    NSInteger seconds = (NSInteger)p.time;
    if (withTime && seconds > 0) link.queryItems = @[[NSURLQueryItem queryItemWithName:@"t" value:@(seconds).stringValue]];
    return link.URL;
}
static void copyLink(BOOL withTime) {
    NSURL *link = videoLink(withTime);
    if (!link) return;
    // Both forms, since some apps only accept pasted text.
    UIPasteboard.generalPasteboard.items = @[@{@"public.url": link, @"public.utf8-plain-text": link.absoluteString}];
    OVLToast(withTime ? @"Link copied with the current time" : @"Link copied");
}
static void shareLink(UIView *source) {
    NSURL *link = videoLink(NO);
    if (link) OVLPlayerPresentPopover([[UIActivityViewController alloc] initWithActivityItems:@[link] applicationActivities:nil], source);
}
// Fills {url} and {id} in the user's URL scheme. An empty scheme means the share sheet.
static void openElsewhere(UIView *source) {
    NSString *address = [OVLString(@"button_open_scheme") stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSURL *link = videoLink(NO);
    if (!link) return;
    if (!address.length) { shareLink(source); return; }
    NSString *safe = [link.absoluteString stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.alphanumericCharacterSet];
    address = [address stringByReplacingOccurrencesOfString:@"{url}" withString:safe ?: @""];
    address = [address stringByReplacingOccurrencesOfString:@"{id}" withString:OVLPlayer.shared.videoID];
    NSURL *target = [NSURL URLWithString:address];
    if (!target.scheme.length) { OVLToast(@"The app link in settings is not a valid address"); return; }
    [UIApplication.sharedApplication openURL:target options:@{} completionHandler:^(BOOL opened) {
        if (!opened) OVLToast(@"No installed app opens this link");
    }];
}

static OVLOverlayButton *addButton(NSString *setting, NSString *symbol, NSString *label, void (^tap)(UIView *), void (^hold)(UIView *)) {
    OVLOverlayButton *b = [OVLOverlayButton new];
    b.identifier = [@"overlook." stringByAppendingString:setting];
    b.symbol = symbol; b.label = label; b.tap = tap; b.longPress = hold;
    b.visible = ^BOOL { return OVLPlayer.shared.videoID.length > 0 && OVLBool(setting); };
    OVLAddOverlayButton(b);
    return b;
}

%ctor {
    @autoreleasepool {
        NSString *s = @"Extra buttons";
        OVLAddBool(@"button_copy", NO, OVLPagePlayer, s, @"Copy link", @"Hold to include the current time.");
        OVLAddBool(@"button_copy_time", YES, OVLPagePlayer, s, @"Copy link at this time", @"Hold to leave the time out.");
        OVLAddBool(@"button_speed", NO, OVLPagePlayer, s, @"Playback speed", @"Hold to switch between normal and your default speed.");
        OVLAddBool(@"button_quality", NO, OVLPagePlayer, s, @"Video quality", @"Hold for automatic.");
        OVLAddBool(@"button_loop", NO, OVLPagePlayer, s, @"Repeat", nil);
        OVLAddBool(@"button_pip", NO, OVLPagePlayer, s, @"Picture in Picture", nil);
        OVLAddBool(@"button_open", NO, OVLPagePlayer, s, @"Open in another app", @"Hold for the share sheet.");
        OVLAddString(@"button_open_scheme", OVLKindString, @"", OVLPagePlayer, s, @"App link", @"For example someapp://open?link={url}. {id} is the video ID. Leave empty for the share sheet.").dependsOn = @"button_open";

        addButton(@"button_copy", @"link", @"Copy link", ^(UIView *v) { copyLink(NO); }, ^(UIView *v) { copyLink(YES); });
        addButton(@"button_copy_time", @"clock.arrow.circlepath", @"Copy link at this time", ^(UIView *v) { copyLink(YES); }, ^(UIView *v) { copyLink(NO); });
        addButton(@"button_speed", @"speedometer", @"Playback speed", ^(UIView *v) { OVLPlayerShowSpeedMenu(v); }, ^(UIView *v) { OVLPlayerResetSpeed(); });
        addButton(@"button_quality", @"slider.horizontal.3", @"Video quality", ^(UIView *v) { OVLPlayerShowQualityMenu(v); }, ^(UIView *v) { OVLPlayerResetQuality(); });
        addButton(@"button_pip", @"pip.enter", @"Picture in Picture", ^(UIView *v) { OVLPlayerStartPiP(); }, nil);
        addButton(@"button_open", @"square.and.arrow.up", @"Open in another app", ^(UIView *v) { openElsewhere(v); }, ^(UIView *v) { shareLink(v); });

        OVLOverlayButton *loop = addButton(@"button_loop", @"repeat", @"Repeat, off", ^(UIView *v) {
            BOOL on = !OVLBool(@"player_loop");
            OVLSet(@"player_loop", @(on));
            OVLToast(on ? @"Repeat is on" : @"Repeat is off");
        }, nil);
        // The row asks visible() on every layout, which is also the moment to reflect the current state.
        __weak OVLOverlayButton *weak = loop;
        BOOL (^shown)(void) = loop.visible;
        loop.visible = ^BOOL {
            BOOL on = OVLBool(@"player_loop");
            weak.symbol = on ? @"repeat.circle.fill" : @"repeat";
            weak.label = on ? @"Repeat, on" : @"Repeat, off";
            return shown();
        };
    }
}
