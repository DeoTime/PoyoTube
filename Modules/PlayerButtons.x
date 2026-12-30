// PoyoTube's own buttons in the overlay row, and the other-app link behind YouTube's Download button.
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <YouTubeHeader/GPBMessage.h>
#import "POYOPlayer.h"
#import "POYOSettings.h"

extern id POYOPlayerPart(id owner, NSString *name);
extern void POYOPlayerPresentPopover(UIViewController *content, UIView *source);
extern void POYOPlayerShowSpeedMenu(UIView *source);
extern void POYOPlayerShowQualityMenu(UIView *source);
extern void POYOPlayerResetSpeed(void);
extern void POYOPlayerResetQuality(void);
extern void POYOPlayerStartPiP(void);

static NSURL *videoLink(BOOL withTime) {
    POYOPlayer *p = POYOPlayer.shared;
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
    POYOToast(withTime ? @"Link copied with the current time" : @"Link copied");
}
static void shareLink(UIView *source) {
    NSURL *link = videoLink(NO);
    if (link) POYOPlayerPresentPopover([[UIActivityViewController alloc] initWithActivityItems:@[link] applicationActivities:nil], source);
}
// Fills {url} and {id} in the user's URL scheme. An empty scheme means the share sheet.
static void openElsewhere(UIView *source) {
    NSString *address = [POYOString(@"button_open_scheme") stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSURL *link = videoLink(NO);
    if (!link) return;
    if (!address.length) { shareLink(source); return; }
    NSString *safe = [link.absoluteString stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.alphanumericCharacterSet];
    address = [address stringByReplacingOccurrencesOfString:@"{url}" withString:safe ?: @""];
    address = [address stringByReplacingOccurrencesOfString:@"{id}" withString:POYOPlayer.shared.videoID];
    NSURL *target = [NSURL URLWithString:address];
    if (!target.scheme.length) { POYOToast(@"The app link in settings is not a valid address"); return; }
    [UIApplication.sharedApplication openURL:target options:@{} completionHandler:^(BOOL opened) {
        if (!opened) POYOToast(@"No installed app opens this link");
    }];
}

#pragma mark - YouTube's Download button

@interface GPBFieldDescriptor (POYOPlayer)
- (id)enumDescriptor;
@end
@interface NSObject (POYOPlayer)
- (NSString *)enumNameForValue:(int32_t)value; // the type's own name, then the value's
@end

// The same command also pauses, resumes and deletes downloads. Only adding one is taken over. [21.51.1]
static BOOL addsDownload(GPBMessage *command) {
    if (![command respondsToSelector:@selector(extensionsCurrentlySet)]) return NO;
    for (GPBExtensionDescriptor *kind in [command extensionsCurrentlySet]) {
        id endpoint = [command getExtension:kind];
        if (![endpoint isKindOfClass:%c(YTIOfflineVideoEndpoint)] || ![endpoint respondsToSelector:@selector(action)]) continue;
        int32_t action = ((int32_t (*)(id, SEL))objc_msgSend)(endpoint, @selector(action));
        NSString *name = nil;
        for (GPBFieldDescriptor *field in [(GPBMessage *)endpoint descriptor].fields) {
            if (![field.name isEqualToString:@"action"] || ![field respondsToSelector:@selector(enumDescriptor)]) continue;
            id values = [field enumDescriptor];
            if (![values respondsToSelector:@selector(enumNameForValue:)]) continue;
            name = [values enumNameForValue:action];
            NSString *type = POYOPlayerPart(values, @"name");
            if (type.length && [name hasPrefix:type]) name = [name substringFromIndex:type.length];
        }
        name = name.lowercaseString;
        return name.length ? [name containsString:@"add"] : action == 1; // the number is [unverified], used only if the app has no names
    }
    return NO;
}
static BOOL isAboutCurrentVideo(GPBMessage *command) {
    NSString *videoID = POYOPlayer.shared.videoID;
    if (!videoID.length || POYOPlayer.shared.isShort || ![command respondsToSelector:@selector(data)]) return NO;
    NSData *data = [command data];
    return data.length && [data rangeOfData:[videoID dataUsingEncoding:NSUTF8StringEncoding] options:0 range:NSMakeRange(0, data.length)].location != NSNotFound;
}
static BOOL takesOver(id command, id view, BOOL adds) {
    if (!POYOBool(@"button_open_replaces_download") || !isAboutCurrentVideo(command) || !(adds || addsDownload(command))) return NO;
    UIView *source = [view isKindOfClass:UIView.class] ? view : nil;
    dispatch_async(dispatch_get_main_queue(), ^{ openElsewhere(source); });
    return YES;
}
// [21.51.1]
%hook YTOfflineVideoEndpointCommandHandlerImpl
- (void)executeWithCommand:(id)command entry:(id)entry fromView:(id)view sender:(id)sender { if (!takesOver(command, view, NO)) %orig; }
- (void)executeWithCommand:(id)command entry:(id)entry fromView:(id)view sender:(id)sender completionBlock:(id)block {
    if (!takesOver(command, view, NO)) { %orig; return; }
    // Its parameters are unknown. Zero is a valid value for each of the usual ones.
    if (block) ((void (^)(uintptr_t, uintptr_t, uintptr_t))block)(0, 0, 0);
}
%end
// Asks the server what the button may do, for instance to offer Premium. [21.51.1]
%hook YTGetDownloadActionCommandHandlerImpl
- (void)executeWithCommand:(id)command entry:(id)entry fromView:(id)view sender:(id)sender { if (!takesOver(command, view, YES)) %orig; }
%end

#pragma mark - Buttons in the overlay

static POYOOverlayButton *addButton(NSString *setting, NSString *symbol, NSString *label, void (^tap)(UIView *), void (^hold)(UIView *)) {
    POYOOverlayButton *b = [POYOOverlayButton new];
    b.identifier = [@"poyotube." stringByAppendingString:setting];
    b.symbol = symbol; b.label = label; b.tap = tap; b.longPress = hold;
    b.visible = ^BOOL { return POYOPlayer.shared.videoID.length > 0 && POYOBool(setting); };
    POYOAddOverlayButton(b);
    return b;
}

%ctor {
    @autoreleasepool {
        NSString *s = @"Extra buttons";
        POYOAddBool(@"button_copy", NO, POYOPagePlayer, s, @"Copy link", @"Hold to include the current time.");
        POYOAddBool(@"button_copy_time", YES, POYOPagePlayer, s, @"Copy link at this time", @"Hold to leave the time out.");
        POYOAddBool(@"button_speed", NO, POYOPagePlayer, s, @"Playback speed", @"Hold to switch between normal and your default speed.");
        POYOAddBool(@"button_quality", NO, POYOPagePlayer, s, @"Video quality", @"Hold for automatic.");
        POYOAddBool(@"button_loop", NO, POYOPagePlayer, s, @"Repeat", nil);
        POYOAddBool(@"button_pip", NO, POYOPagePlayer, s, @"Picture in Picture", nil);
        POYOAddBool(@"button_open", NO, POYOPagePlayer, s, @"Open in another app", @"Hold for the share sheet.");
        POYOAddString(@"button_open_scheme", POYOKindString, @"", POYOPagePlayer, s, @"App link", @"For example someapp://open?link={url}. {id} is the video ID. Leave empty for the share sheet.");
        POYOAddBool(@"button_open_replaces_download", NO, POYOPagePlayer, s, @"Use it for YouTube's Download button", @"The Download button under the video opens this link instead.");

        addButton(@"button_copy", @"link", @"Copy link", ^(UIView *v) { copyLink(NO); }, ^(UIView *v) { copyLink(YES); });
        addButton(@"button_copy_time", @"clock.arrow.circlepath", @"Copy link at this time", ^(UIView *v) { copyLink(YES); }, ^(UIView *v) { copyLink(NO); });
        addButton(@"button_speed", @"speedometer", @"Playback speed", ^(UIView *v) { POYOPlayerShowSpeedMenu(v); }, ^(UIView *v) { POYOPlayerResetSpeed(); });
        addButton(@"button_quality", @"slider.horizontal.3", @"Video quality", ^(UIView *v) { POYOPlayerShowQualityMenu(v); }, ^(UIView *v) { POYOPlayerResetQuality(); });
        addButton(@"button_pip", @"pip.enter", @"Picture in Picture", ^(UIView *v) { POYOPlayerStartPiP(); }, nil);
        addButton(@"button_open", @"square.and.arrow.up", @"Open in another app", ^(UIView *v) { openElsewhere(v); }, ^(UIView *v) { shareLink(v); });

        %init;

        POYOOverlayButton *loop = addButton(@"button_loop", @"repeat", @"Repeat, off", ^(UIView *v) {
            BOOL on = !POYOBool(@"player_loop");
            POYOSet(@"player_loop", @(on));
            POYOToast(on ? @"Repeat is on" : @"Repeat is off");
        }, nil);
        // The row asks visible() on every layout, which is also the moment to reflect the current state.
        __weak POYOOverlayButton *weak = loop;
        BOOL (^shown)(void) = loop.visible;
        loop.visible = ^BOOL {
            BOOL on = POYOBool(@"player_loop");
            weak.symbol = on ? @"repeat.circle.fill" : @"repeat";
            weak.label = on ? @"Repeat, on" : @"Repeat, off";
            return shown();
        };
    }
}
