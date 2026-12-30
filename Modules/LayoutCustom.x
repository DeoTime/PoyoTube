// Rules written by the user, for components that have no switch or that YouTube has renamed.
#import "LayoutItem.h"
#import <os/lock.h>

static NSString *const kRules = @"layout.custom.rules";

@interface OVLOwnRule : NSObject
@property (nonatomic, copy) NSArray<NSString *> *names, *contents; // one entry at most; an array suits the item's methods
@end
@implementation OVLOwnRule
@end

static NSArray<OVLOwnRule *> *ownRules(void) {
    static os_unfair_lock lock = OS_UNFAIR_LOCK_INIT;
    static NSArray *rules;
    static NSUInteger generation;
    os_unfair_lock_lock(&lock);
    if (!rules || generation != OVLLayoutGeneration()) {
        generation = OVLLayoutGeneration();
        NSMutableArray *parsed = [NSMutableArray new];
        for (NSString *line in OVLLines(kRules)) {
            NSRange plus = [line rangeOfString:@" + "];
            NSString *name = plus.location == NSNotFound ? line : [line substringWithRange:NSMakeRange(0, plus.location)];
            // Very short names would match nearly every component and leave an empty app.
            if (name.length < 5 || [name isEqualToString:@".eml"]) continue;
            OVLOwnRule *rule = [OVLOwnRule new];
            rule.names = @[name];
            if (plus.location != NSNotFound) rule.contents = @[[line substringWithRange:NSMakeRange(NSMaxRange(plus), line.length - NSMaxRange(plus))]];
            [parsed addObject:rule];
        }
        rules = parsed;
    }
    NSArray *current = rules;
    os_unfair_lock_unlock(&lock);
    return current;
}

%ctor {
    NSString *section = @"Your own rules";
    OVLAddBool(@"layout.custom.on", NO, OVLPageFeed, section, @"Use your own rules", @"Hides components by YouTube's internal names, anywhere in the app.");
    OVLAddString(kRules, OVLKindString, @"", OVLPageFeed, section, @"Rules",
        @"One per line. \u201Cimage_shelf\u201D hides components with that name. \u201Cbutton.eml + yt_outline_share\u201D hides them only if they also contain the second text. Names need at least 5 characters.").dependsOn = @"layout.custom.on";
    OVLLayoutHideIf(@"layout.custom.on", OVLSurfaceAny, nil, ^BOOL(OVLLayoutItem *item) {
        for (OVLOwnRule *rule in ownRules())
            if ([item isNamed:rule.names] && (!rule.contents || [item mentions:rule.contents])) return YES;
        return NO;
    });
}
