// Keep playback diagnostics on this device. Only the terminal controller failure starts recovery.
// An error can carry stream addresses, which hold the network address and access tokens, so those are taken out first.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "POYOSettings.h"
#import "POYOPlayer.h"

@class YTSingleVideoController;
extern void POYOPlaybackFailed(YTSingleVideoController *controller); // PlayerRecovery.m, on the main thread

// iPadOS 26 replaces NSLog's string arguments with <private> in OSLogStore.
// Keep only the last few sanitized lines in this process. Never retain the error or a stream URL.
static NSMutableArray<NSString *> *playbackLines(void) {
    static NSMutableArray *lines;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ lines = [NSMutableArray new]; });
    return lines;
}

void POYORecordPlayback(NSString *message) {
    NSMutableArray *lines = playbackLines();
    @synchronized (lines) {
        static NSDateFormatter *clock;
        if (!clock) {
            clock = [NSDateFormatter new];
            clock.dateFormat = @"HH:mm:ss.SSS";
        }
        if (lines.count >= 48) [lines removeObjectAtIndex:0];
        [lines addObject:[NSString stringWithFormat:@"%@ %@", [clock stringFromDate:NSDate.date], message]];
    }
}

NSString *POYOPlaybackLog(void) {
    NSMutableArray *lines = playbackLines();
    @synchronized (lines) {
        return lines.count ? [lines componentsJoinedByString:@"\n"] : @"No playback errors recorded.";
    }
}

void POYOClearPlaybackLog(void) {
    NSMutableArray *lines = playbackLines();
    @synchronized (lines) { [lines removeAllObjects]; }
}

static NSString *withoutPrivateParts(NSString *text) {
    static NSArray<NSArray *> *rules;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableArray *made = [NSMutableArray new];
        for (NSArray<NSString *> *r in @[@[@"[a-z][a-z0-9+.-]*(?:://|%3a%2f%2f)[^\\s\"'<>]+", @"[address]"],
                                         @[@"\\b(?:bearer\\s+|(?:(?:(?:access|refresh|po|id)[_-]?)?token|sig|signature|pot|key|cpn|id|ip|visitorData)[\"']?\\s*(?:=|:|%3d)\\s*[\"']?)[^\\s\"'<>]+", @"[removed]"],
                                         @[@"\\b[\\w.+%-]+@[\\w.-]+\\.\\w+", @"[removed]"],
                                         @[@"\\b\\d{1,3}(\\.\\d{1,3}){3}\\b", @"[network address]"],
                                         @[@"(?<![0-9a-f:])(?=[0-9a-f:]*::|(?:[0-9a-f]{1,4}:){7})(?:[0-9a-f]{0,4}:){2,7}[0-9a-f]{0,4}(?![0-9a-f:])", @"[network address]"],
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
    if (text.length <= 300) return text;
    NSRange whole = [text rangeOfComposedCharacterSequencesForRange:NSMakeRange(0, 300)];
    return [[text substringWithRange:whole] stringByAppendingString:@"…"];
}

// The result of a getter that returns an object, or nil when this version of the app has no such getter.
static id part(id object, const char *getter) {
    SEL sel = sel_registerName(getter);
    Method m = object ? class_getInstanceMethod(object_getClass(object), sel) : NULL;
    char type[2] = {0};
    if (m) method_getReturnType(m, type, sizeof(type));
    return type[0] == '@' ? ((id (*)(id, SEL))objc_msgSend)(object, sel) : nil;
}

// Accept integer codes as well as objects, without guessing the getter's return type.
static id playerCode(id error) {
    SEL sel = sel_registerName("code");
    Method m = class_getInstanceMethod(object_getClass(error), sel);
    if (!m) return nil;
    char type[2] = {0};
    method_getReturnType(m, type, sizeof(type));
    switch (type[0]) {
        case '@': return part(error, "code");
        case 'i': return @(((int (*)(id, SEL))objc_msgSend)(error, sel));
        case 'I': return @(((unsigned int (*)(id, SEL))objc_msgSend)(error, sel));
        case 'q': return @(((long long (*)(id, SEL))objc_msgSend)(error, sel));
        case 'Q': return @(((unsigned long long (*)(id, SEL))objc_msgSend)(error, sel));
        default: return nil;
    }
}

static NSString *describe(id error, int depth) {
    if (!error) return @"no details";
    if ([error isKindOfClass:NSError.class]) {
        NSError *e = error;
        NSString *line = [NSString stringWithFormat:@"%@ %ld", withoutPrivateParts(e.domain), (long)e.code];
        NSURL *failedURL = e.userInfo[NSURLErrorFailingURLErrorKey];
        for (id value in e.userInfo.allValues) {
            if (![value isKindOfClass:NSHTTPURLResponse.class]) continue;
            NSHTTPURLResponse *response = value;
            line = [line stringByAppendingFormat:@" HTTP %ld", (long)response.statusCode];
            if (!failedURL) failedURL = response.URL;
            break;
        }
        // Distinguish a media transfer from a player lookup without logging either address.
        if ([failedURL isKindOfClass:NSURL.class]) {
            if ([failedURL.path isEqualToString:@"/videoplayback"] || [failedURL.host.lowercaseString hasSuffix:@".googlevideo.com"])
                line = [line stringByAppendingString:@" (media request)"];
            else if ([failedURL.path hasSuffix:@"/youtubei/v1/player"])
                line = [line stringByAppendingString:@" (player request)"];
        }
        if (e.localizedDescription.length) line = [line stringByAppendingFormat:@" — %@", withoutPrivateParts(e.localizedDescription)];
        if (e.localizedFailureReason.length && ![e.localizedDescription containsString:e.localizedFailureReason])
            line = [line stringByAppendingFormat:@" (%@)", withoutPrivateParts(e.localizedFailureReason)];
        id cause = e.userInfo[NSUnderlyingErrorKey];
        return cause && depth < 3 ? [line stringByAppendingFormat:@" | because of %@", describe(cause, depth + 1)] : line;
    }
    id code = playerCode(error), details = part(error, "detailsString"); // MLQOEError [21.51.1]
    if (![code isKindOfClass:NSString.class] && ![code isKindOfClass:NSNumber.class]) code = nil;
    if (![details isKindOfClass:NSString.class]) details = nil;
    return withoutPrivateParts([NSString stringWithFormat:@"%@ %@ %@", NSStringFromClass([error class]), code ?: @"", details ?: @""]);
}

// adaptiveStreams goes through PlayerVideo's filter. A missing getter is not an empty list.
static NSString *circumstances(id controller) {
    id video = part(part(part(controller, "singleVideo"), "playbackData"), "video"), data = part(video, "streamingData"); // all [21.51.1]
    NSArray *streams = part(data, "adaptiveStreams");
    return [NSString stringWithFormat:@"streams after filtering %@, server-paced URL %@, HLS URL %@; ad blocking %@, original audio %@, H.264 only %@, SDR only %@",
        [streams isKindOfClass:NSArray.class] ? @(streams.count) : @"unknown", part(data, "serverABRStreamingURL") ? @"present" : @"unseen",
        part(data, "HLSMasterPlaylistURL") ? @"present" : @"unseen", POYOBool(@"layout.ads.video") ? @"on" : @"off",
        POYOBool(@"audio_original") ? @"on" : @"off", POYOBool(@"codec_force_h264") ? @"on" : @"off", POYOBool(@"codec_disable_hdr") ? @"on" : @"off"];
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

static void stopped(YTSingleVideoController *controller, NSString *details, NSString *conditions) {
    POYOPlayer *p = POYOPlayer.shared;
    POYORecordPlayback([NSString stringWithFormat:@"Playback stopped at %.1f of %.0f s%@: %@\nPlayback had: %@",
        p.time, p.duration, p.isAd ? @" (in an ad)" : p.isShort ? @" (Short)" : @"", details, conditions]);
    POYOPlaybackFailed(controller);
}

%hook YTSingleVideoController
// [21.51.1]
- (void)failWithError:(id)error {
    NSString *details = describe(error, 0), *conditions = circumstances(self);
    if (NSThread.isMainThread) stopped(self, details, conditions);
    else dispatch_async(dispatch_get_main_queue(), ^{ stopped(self, details, conditions); });
    %orig;
}
%end

%hook MLHAMPlayerItem
// Both [21.51.1]
- (void)emitQOEError:(id)error fatal:(BOOL)fatal {
    if (fatal || roomForAnother()) POYORecordPlayback([NSString stringWithFormat:@"Player %@ error: %@", fatal ? @"fatal" : @"passing", describe(error, 0)]);
    %orig;
}
- (void)emitQOEErrorWithNSError:(id)error fatal:(BOOL)fatal {
    if (fatal || roomForAnother()) POYORecordPlayback([NSString stringWithFormat:@"Player %@ error: %@", fatal ? @"fatal" : @"passing", describe(error, 0)]);
    %orig;
}
%end

%ctor { @autoreleasepool { %init; } }
