#import "SegmentsMessages.h"

// ReVanced's short button labels sometimes differ from the description after a skip. See docs/NOTICES.md.
NSString *POYOSegmentLabel(NSString *category, double start, double duration, BOOL skipped) {
    if ([category isEqualToString:@"sponsor"]) return skipped ? @"Skipped sponsor" : @"Skip sponsor";
    if ([category isEqualToString:@"selfpromo"]) return skipped ? @"Skipped self promotion" : @"Skip promo";
    if ([category isEqualToString:@"interaction"]) return skipped ? @"Skipped annoying reminder" : @"Skip interact";
    if ([category isEqualToString:@"poi_highlight"]) return skipped ? @"Skipped to highlight" : @"Skip to highlight";
    if ([category isEqualToString:@"intro"]) {
        if (duration > 0 && start >= duration * 0.25) return skipped ? @"Skipped intermission" : @"Skip intermission";
        return skipped ? @"Skipped intro" : @"Skip intro";
    }
    if ([category isEqualToString:@"outro"]) return skipped ? @"Skipped outro" : @"Skip outro";
    if ([category isEqualToString:@"preview"]) {
        if (duration > 0 && start >= duration * 0.75) return skipped ? @"Skipped recap" : @"Skip recap";
        return skipped ? @"Skipped preview" : @"Skip preview";
    }
    if ([category isEqualToString:@"hook"]) return skipped ? @"Skipped hook" : @"Skip hook";
    if ([category isEqualToString:@"filler"]) return skipped ? @"Skipped tangent" : @"Skip tangent";
    if ([category isEqualToString:@"music_offtopic"]) return skipped ? @"Skipped a non-music section" : @"Skip non-music";
    return skipped ? @"Skipped unsubmitted segment" : @"Skip segment";
}

@implementation POYOSkipMessages {
    NSString *_pending;
    NSUInteger _turn;
}

- (void)enqueue:(NSString *)message count:(NSUInteger)count show:(void (^)(NSString *))show {
    if (!count) return;
    BOOL scheduled = _pending != nil;
    _pending = scheduled || count > 1 ? @"Skipped multiple segments" : [message copy];
    if (scheduled) return; // Measure 250 ms from the first skip, even if more arrive.
    NSUInteger turn = ++_turn;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 250 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        if (turn != self->_turn) return;
        NSString *text = self->_pending;
        self->_pending = nil;
        show(text);
    });
}

- (void)cancel {
    _turn++;
    _pending = nil;
}
@end
