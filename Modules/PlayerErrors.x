// Notes why a video stopped, for the Diagnostics page. Nothing is changed and nothing is sent anywhere.
// An error can carry stream addresses, which hold the network address and access tokens, so those are taken out first.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "POYOSettings.h"
#import "POYOPlayer.h"

static NSString *withoutPrivateParts(NSString *text) {
    static NSArray<NSArray *> *rules;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableArray *made = [NSMutableArray new];
        for (NSArray<NSString *> *r in @[@[@"[a-z][a-z0-9+.-]*://[^\\s\"'<>)}]+", @"[address]"],
                                         @[@"\\b\\d{1,3}(\\.\\d{1,3}){3}\\b", @"[network address]"],
                                         @[@"\\b[0-9a-f]{0,4}(:[0-9a-f]{0,4}){4,7}\\b", @"[network address]"],
                                         @[@"[A-Za-z0-9_%+/=-]{32,}", @"[removed]"]]) {
            NSRegularExpression *e = [NSRegularExpression regularExpressionWithPattern:r[0] options:NSRegularExpressionCaseInsensitive error:NULL];
            if (e) [made addObject:@[e, r[1]]];
        }
        rules = made;
    });
    for (NSArray *r in rules) {
        NSRegularExpression *e = r[0];
        text = [e stringByReplacingMatchesInString:text options:0 range:NSMakeRange(0, text.length) withTemplate:r[1]];
    }
    text = [[text componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet] componentsJoinedByString:@" "];
    return text.length > 300 ? [[text substringToIndex:300] stringByAppendingString:@"…"] : text;
}

// The result of a getter that returns an object, or nil when this version of the app has no such getter.
static id part(id object, const char *getter) {
    SEL sel = sel_registerName(getter);
    Method m = object ? class_getInstanceMethod(object_getClass(object), sel) : NULL;
    char type[2] = {0};
    if (m) method_getReturnType(m, type, sizeof(type));
    return type[0] == '@' ? ((id (*)(id, SEL))objc_msgSend)(object, sel) : nil;
}

static NSString *describe(id error, int depth) {
    if (!error) return @"no details";
    if ([error isKindOfClass:NSError.class]) {
        NSError *e = error;
        NSString *line = [NSString stringWithFormat:@"%@ %ld: %@", e.domain, (long)e.code, withoutPrivateParts(e.localizedDescription ?: @"")];
        id cause = e.userInfo[NSUnderlyingErrorKey];
        return cause && depth < 3 ? [line stringByAppendingFormat:@" | because of %@", describe(cause, depth + 1)] : line;
    }
    id code = part(error, "code"), details = part(error, "detailsString"); // MLQOEError [21.51.1]
    return withoutPrivateParts(code ? [NSString stringWithFormat:@"%@ %@", code, details ?: @""] : [error description] ?: @"");
}

// What the server offered for this video, and the PoyoTube settings that touch playback.
static NSString *circumstances(id controller) {
    id video = part(part(part(controller, "singleVideo"), "playbackData"), "video"), data = part(video, "streamingData"); // all [21.51.1]
    NSArray *streams = part(data, "adaptiveStreams");
    return [NSString stringWithFormat:@"streams %lu, server-paced %@, HLS %@; ad blocking %@, original audio %@",
        [streams isKindOfClass:NSArray.class] ? (unsigned long)streams.count : 0UL, part(data, "serverABRStreamingURL") ? @"yes" : @"no",
        part(data, "HLSMasterPlaylistURL") ? @"yes" : @"no", POYOBool(@"layout.ads.video") ? @"on" : @"off", POYOBool(@"audio_original") ? @"on" : @"off"];
}

// Errors the player got over are common on a poor connection; a few per video are enough. Arrives on several threads.
static BOOL roomForAnother(void) {
    static NSObject *lock; static dispatch_once_t once;
    dispatch_once(&once, ^{ lock = [NSObject new]; });
    static NSTimeInterval since; static int count;
    @synchronized (lock) {
        NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
        if (now - since > 60) { since = now; count = 0; }
        return ++count <= 12;
    }
}

%hook YTSingleVideoController
// [21.51.1]
- (void)failWithError:(id)error {
    POYOPlayer *p = POYOPlayer.shared;
    NSLog(@"[PoyoTube] Playback stopped at %.1f of %.0f s%@: %@", p.time, p.duration, p.isAd ? @" (in an ad)" : p.isShort ? @" (Short)" : @"", describe(error, 0));
    NSLog(@"[PoyoTube] Playback had: %@", circumstances(self));
    %orig;
}
%end

%hook MLHAMPlayerItem
// Both [21.51.1]
- (void)emitQOEError:(id)error fatal:(BOOL)fatal {
    if (fatal || roomForAnother()) NSLog(@"[PoyoTube] Player %@ error: %@", fatal ? @"fatal" : @"passing", describe(error, 0));
    %orig;
}
- (void)emitQOEErrorWithNSError:(id)error fatal:(BOOL)fatal {
    if (fatal || roomForAnother()) NSLog(@"[PoyoTube] Player %@ error: %@", fatal ? @"fatal" : @"passing", describe(error, 0));
    %orig;
}
%end

%ctor { @autoreleasepool { %init; } }
