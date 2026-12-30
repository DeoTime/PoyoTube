#import "OVLFilter.h"
#import "OVLSettings.h"
#import <stdatomic.h>

@implementation OVLComponent
@end

@interface OVLRule : NSObject
@property (nonatomic, copy) NSString *key;
@property (nonatomic) OVLSurface surfaces;
@property (nonatomic, copy) NSArray<NSString *> *needles;
@property (nonatomic, copy) OVLPredicate also;
@end
@implementation OVLRule
@end

static NSMutableArray<OVLRule *> *gRules;
static NSMutableArray<NSString *> *gKeep;
static _Atomic(NSUInteger) gSurface = OVLSurfaceOther;

// Created on first use, because a module's %ctor may run before this file's constructors.
static NSMutableArray<OVLRule *> *rulesStore(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{ gRules = [NSMutableArray new]; gKeep = [NSMutableArray new]; });
    return gRules;
}

static BOOL containsAny(OVLComponent *c, NSArray<NSString *> *needles) {
    for (NSString *n in needles)
        if ((c.identifier.length && [c.identifier containsString:n]) || (c.text.length && [c.text containsString:n])) return YES;
    return NO;
}
void OVLHideWhen(NSString *key, OVLSurface surfaces, NSArray<NSString *> *needles, OVLPredicate also) {
    OVLRule *r = [OVLRule new];
    r.key = key; r.surfaces = surfaces; r.needles = needles; r.also = also;
    @synchronized (rulesStore()) { [gRules addObject:r]; }
}
void OVLHide(NSString *key, OVLSurface surfaces, NSArray<NSString *> *needles) { OVLHideWhen(key, surfaces, needles, nil); }
void OVLNeverHide(NSArray<NSString *> *needles) { @synchronized (rulesStore()) { [gKeep addObjectsFromArray:needles]; } }

BOOL OVLShouldHide(OVLComponent *c) {
    if (!c.identifier.length && !c.text.length) return NO;
    NSArray *rules, *keep;
    @synchronized (rulesStore()) { rules = [gRules copy]; keep = [gKeep copy]; }
    if (containsAny(c, keep)) return NO;
    for (OVLRule *r in rules)
        if ((r.surfaces & c.surface) && OVLBool(r.key) && containsAny(c, r.needles) && (!r.also || r.also(c))) return YES;
    return NO;
}
OVLSurface OVLCurrentSurface(void) { return atomic_load(&gSurface); }
void OVLSetCurrentSurface(OVLSurface s) { atomic_store(&gSurface, s); }
