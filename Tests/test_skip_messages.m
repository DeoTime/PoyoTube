#import "SegmentsMessages.h"
#include <stdio.h>

static int checks, failures;
#define CHECK(c) do { checks++; if (!(c)) { failures++; printf("%s:%d: %s\n", __FILE__, __LINE__, #c); } } while (0)

int main(void) {
    @autoreleasepool {
        CHECK([POYOSegmentLabel(@"sponsor", 28.467, 1400, YES) isEqual:@"Skipped sponsor"]);
        CHECK([POYOSegmentLabel(@"sponsor", 28.467, 1400, NO) isEqual:@"Skip sponsor"]);
        CHECK([POYOSegmentLabel(@"intro", 25, 0, YES) isEqual:@"Skipped intro"]);
        CHECK([POYOSegmentLabel(@"intro", 24.99, 100, NO) isEqual:@"Skip intro"]);
        CHECK([POYOSegmentLabel(@"intro", 25, 100, YES) isEqual:@"Skipped intermission"]);
        CHECK([POYOSegmentLabel(@"preview", 74.99, 100, YES) isEqual:@"Skipped preview"]);
        CHECK([POYOSegmentLabel(@"preview", 75, 100, NO) isEqual:@"Skip recap"]);
        CHECK([POYOSegmentLabel(@"poi_highlight", 10, 100, YES) isEqual:@"Skipped to highlight"]);

        NSMutableArray *events = [NSMutableArray new];
        void (^record)(NSString *) = ^(NSString *text) { [events addObject:text]; };
        POYOSkipMessages *messages = [POYOSkipMessages new];
        [messages enqueue:@"Previous video" count:1 show:record];
        [messages cancel];
        [messages enqueue:@"Skipped sponsor" count:1 show:record];
        CHECK(!events.count);
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.5]];
        CHECK(events.count == 1 && [events.firstObject isEqual:@"Skipped sponsor"]);

        [events removeAllObjects];
        [messages enqueue:@"Skipped sponsor" count:1 show:record];
        [messages enqueue:@"Skipped intro" count:1 show:record];
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.5]];
        CHECK(events.count == 1 && [events.firstObject isEqual:@"Skipped multiple segments"]);

        [events removeAllObjects];
        [messages enqueue:@"Skipped sponsor" count:2 show:record];
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.5]];
        CHECK(events.count == 1 && [events.firstObject isEqual:@"Skipped multiple segments"]);
        printf("%d skip message checks, %d failed\n", checks, failures);
    }
    return failures != 0;
}
