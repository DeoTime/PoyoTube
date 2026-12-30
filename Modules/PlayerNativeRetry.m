// The player API varies across YouTube builds. Resolve the methods on the actual objects.
// This file uses only Foundation so the same code can run against stand-ins in the macOS tests.
#import "PlayerNativeRetry.h"
#import "poyo_recovery.h"
#import <objc/runtime.h>
#import <string.h>

extern void POYORecordPlayback(NSString *message); // PlayerErrors.x

@protocol POYORetryMethods <NSObject>
- (void)reloadPlayerWithContext:(id)context;
- (id)mediaPlayer;
- (void)player:(id)player reloadWithContext:(id)context;
- (instancetype)initWithStartPlayback:(BOOL)start refreshStreamingData:(BOOL)refresh;
- (id)parentResponder;
+ (instancetype)eventWithFirstResponder:(id)responder;
- (void)sendIfEventHandlerAvailable;
- (void)send;
@end

// A name alone is insufficient if an argument changed from an object to a scalar.
static BOOL matches(Class cls, SEL selector, char result, const char *args) {
    Method m = cls ? class_getInstanceMethod(cls, selector) : NULL;
    if (!m || method_getNumberOfArguments(m) != 2 + strlen(args)) return NO;
    char type[2] = {0};
    method_getReturnType(m, type, sizeof(type));
    if (type[0] != result) return NO;
    for (unsigned i = 0; args[i]; ++i) {
        method_getArgumentType(m, i + 2, type, sizeof(type));
        if (type[0] != args[i] && !(args[i] == 'B' && type[0] == 'c')) return NO;
    }
    return YES;
}

static id mediaForReload(id<POYORetryMethods> video) {
    Class cls = object_getClass(video);
    return matches(cls, @selector(player:reloadWithContext:), 'v', "@@") &&
           matches(cls, @selector(mediaPlayer), '@', "") ? [video mediaPlayer] : nil;
}

static id<POYORetryMethods> retryEvent(id<POYORetryMethods> overlay) {
    Class cls = NSClassFromString(@"YTPlayerTapToRetryResponderEvent");
    if (!matches(object_getClass(cls), @selector(eventWithFirstResponder:), '@', "@") ||
        !matches(object_getClass(overlay), @selector(parentResponder), '@', "")) return nil;
    id responder = [overlay parentResponder];
    return responder ? [cls eventWithFirstResponder:responder] : nil;
}

POYONativeRetry POYOPrepareNativeRetry(id controller, id active, id overlay) {
    BOOL item = matches(object_getClass(controller), @selector(reloadPlayerWithContext:), 'v', "@");
    id<POYORetryMethods> target = active;
    id media = item ? nil : mediaForReload(active);
    if (!item && !media && active != controller) {
        target = controller;
        media = mediaForReload(controller);
    }
    Class cls = NSClassFromString(@"MLPlayerReloadContext");
    id context = nil;
    if ((item || media) && matches(cls, @selector(initWithStartPlayback:refreshStreamingData:), '@', "BB"))
        context = [[cls alloc] initWithStartPlayback:YES refreshStreamingData:YES];

    // If the failed item was removed, the retry action can still reach the visible watch page.
    id<POYORetryMethods> event = context ? nil : retryEvent(overlay);
    BOOL optionalSend = matches(object_getClass(event), @selector(sendIfEventHandlerAvailable), 'v', "");
    BOOL tap = optionalSend || matches(object_getClass(event), @selector(send), 'v', "");
    switch (poyo_recovery_route(context != nil, item, media != nil, tap)) {
        case POYO_RETRY_ITEM: return ^{
            POYORecordPlayback(@"Retrying with fresh playback data (video controller)");
            [(id<POYORetryMethods>)controller reloadPlayerWithContext:context];
        };
        case POYO_RETRY_MEDIA: return ^{
            POYORecordPlayback(@"Retrying with fresh playback data (media player)");
            [target player:media reloadWithContext:context];
        };
        case POYO_RETRY_TAP: return ^{
            POYORecordPlayback(@"Retrying with YouTube’s Tap to retry action");
            if (optionalSend) [event sendIfEventHandlerAvailable];
            else [event send];
        };
        case POYO_RETRY_NONE: return nil;
    }
}
