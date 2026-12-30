#import "POYOFilter.h"
#import "POYOSettings.h"
#import <stdatomic.h>

@implementation POYOComponent
@end

@interface POYORule : NSObject
@property (nonatomic, copy) NSString *key;
@property (nonatomic) POYOSurface surfaces;
@property (nonatomic, copy) NSArray<NSString *> *needles;
@property (nonatomic, copy) POYOPredicate also;
@end
@implementation POYORule
@end

static NSMutableArray<POYORule *> *gRules;
static NSMutableArray<NSString *> *gKeep;
static _Atomic(NSUInteger) gSurface = POYOSurfaceOther;

// Created on first use, because a module's %ctor may run before this file's constructors.
static NSMutableArray<POYORule *> *rulesStore(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{ gRules = [NSMutableArray new]; gKeep = [NSMutableArray new]; });
    return gRules;
}

static BOOL containsAny(POYOComponent *c, NSArray<NSString *> *needles) {
    for (NSString *n in needles)
        if ((c.identifier.length && [c.identifier containsString:n]) || (c.text.length && [c.text containsString:n])) return YES;
    return NO;
}
void POYOHideWhen(NSString *key, POYOSurface surfaces, NSArray<NSString *> *needles, POYOPredicate also) {
    POYORule *r = [POYORule new];
    r.key = key; r.surfaces = surfaces; r.needles = needles; r.also = also;
    @synchronized (rulesStore()) { [gRules addObject:r]; }
}
void POYOHide(NSString *key, POYOSurface surfaces, NSArray<NSString *> *needles) { POYOHideWhen(key, surfaces, needles, nil); }
void POYONeverHide(NSArray<NSString *> *needles) { @synchronized (rulesStore()) { [gKeep addObjectsFromArray:needles]; } }

BOOL POYOShouldHide(POYOComponent *c) {
    if (!c.identifier.length && !c.text.length) return NO;
    NSArray *rules, *keep;
    @synchronized (rulesStore()) { rules = [gRules copy]; keep = [gKeep copy]; }
    if (containsAny(c, keep)) return NO;
    for (POYORule *r in rules)
        if ((r.surfaces & c.surface) && POYOBool(r.key) && containsAny(c, r.needles) && (!r.also || r.also(c))) return YES;
    return NO;
}
POYOSurface POYOCurrentSurface(void) { return atomic_load(&gSurface); }
void POYOSetCurrentSurface(POYOSurface s) { atomic_store(&gSurface, s); }
