// Run the real Objective-C dispatch against stand-ins, without YouTube or an iOS simulator.
#import "PlayerNativeRetry.h"
#include <stdio.h>

static int checks, failures, itemCalls, mediaCalls, tapCalls, logCalls;
static BOOL rejectContext;
static id expectedMedia, expectedResponder;
#define CHECK(c) do { checks++; if (!(c)) { failures++; printf("%s:%d: %s\n", __FILE__, __LINE__, #c); } } while (0)

void POYORecordPlayback(NSString *message) {
    CHECK([message hasPrefix:@"Retrying"]);
    logCalls++;
}

@interface MLPlayerReloadContext : NSObject
@end
@implementation MLPlayerReloadContext
- (instancetype)initWithStartPlayback:(BOOL)start refreshStreamingData:(BOOL)refresh {
    CHECK(start && refresh);
    return rejectContext ? nil : [super init];
}
@end

@interface MediaVideo : NSObject
@property (nonatomic, strong) id mediaPlayer;
@end
@implementation MediaVideo
- (void)player:(id)media reloadWithContext:(id)context {
    CHECK(media == expectedMedia && [context isKindOfClass:MLPlayerReloadContext.class]);
    mediaCalls++;
}
@end

@interface LegacyVideo : MediaVideo
@end
@implementation LegacyVideo
- (void)reloadPlayerWithContext:(id)context {
    CHECK([context isKindOfClass:MLPlayerReloadContext.class]);
    itemCalls++;
}
@end

// Method names match, but neither calling convention is safe.
@interface IncompatibleVideo : NSObject
@end
@implementation IncompatibleVideo
- (id)mediaPlayer { return expectedMedia; }
- (void)player:(double)media reloadWithContext:(id)context { CHECK(0); }
- (int)reloadPlayerWithContext:(id)context { CHECK(0); return 0; }
@end

@interface Overlay : NSObject
@property (nonatomic, strong) id parentResponder;
@end
@implementation Overlay
@end

@interface YTPlayerTapToRetryResponderEvent : NSObject
@end
@implementation YTPlayerTapToRetryResponderEvent
+ (instancetype)eventWithFirstResponder:(id)responder {
    CHECK(responder == expectedResponder);
    return [self new];
}
- (void)sendIfEventHandlerAvailable { tapCalls++; }
- (void)send { CHECK(0); }
@end

static void exercise(id controller, id active, id overlay, int items, int media, int taps) {
    itemCalls = mediaCalls = tapCalls = logCalls = 0;
    POYONativeRetry action = POYOPrepareNativeRetry(controller, active, overlay);
    CHECK(!itemCalls && !mediaCalls && !tapCalls && !logCalls);
    CHECK((action != nil) == (items + media + taps > 0));
    if (action) action();
    CHECK(itemCalls == items && mediaCalls == media && tapCalls == taps);
    CHECK(logCalls == items + media + taps);
}

int main(void) {
    @autoreleasepool {
        Overlay *overlay = [Overlay new];
        overlay.parentResponder = expectedResponder = [NSObject new];
        MediaVideo *modern = [MediaVideo new];
        modern.mediaPlayer = expectedMedia = [NSObject new];
        LegacyVideo *older = [LegacyVideo new];
        older.mediaPlayer = expectedMedia;
        id wrapper = [NSObject new];
        exercise(older, older, overlay, 1, 0, 0);
        exercise(modern, modern, overlay, 0, 1, 0);
        exercise(wrapper, modern, overlay, 0, 1, 0);
        exercise(modern, wrapper, overlay, 0, 1, 0);
        exercise([IncompatibleVideo new], nil, overlay, 0, 0, 1);
        rejectContext = YES;
        exercise(modern, modern, overlay, 0, 0, 1);
        exercise(older, older, nil, 0, 0, 0);
        rejectContext = NO;
        modern.mediaPlayer = nil;
        exercise(modern, modern, overlay, 0, 0, 1);
        exercise(nil, nil, overlay, 0, 0, 1);
        exercise(nil, nil, nil, 0, 0, 0);
        overlay.parentResponder = nil;
        exercise(modern, modern, overlay, 0, 0, 0);
        exercise(wrapper, wrapper, wrapper, 0, 0, 0);
        expectedMedia = expectedResponder = nil;
    }
    printf("%d native retry checks, %d failed\n", checks, failures);
    return failures != 0;
}
