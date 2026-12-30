// Removes server-driven components ("elements") by identifier before they are laid out.
#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN

typedef NS_OPTIONS(NSUInteger, OVLSurface) {
    OVLSurfaceHome = 1 << 0, OVLSurfaceSubscriptions = 1 << 1, OVLSurfaceLibrary = 1 << 2, OVLSurfaceSearch = 1 << 3,
    OVLSurfaceChannel = 1 << 4, OVLSurfaceWatch = 1 << 5, OVLSurfaceShorts = 1 << 6, OVLSurfaceOther = 1 << 7,
    OVLSurfaceAny = NSUIntegerMax,
};

@interface OVLComponent : NSObject
@property (nonatomic, copy) NSString *identifier; // e.g. "video_action_bar.eml"; may be empty
@property (nonatomic, copy) NSString *text;       // printable description, used for substring rules
@property (nonatomic) OVLSurface surface;
@end

typedef BOOL (^OVLPredicate)(OVLComponent *c);

// Hide when the setting is on and identifier/text contains any needle. Matching is case sensitive.
void OVLHide(NSString *settingKey, OVLSurface surfaces, NSArray<NSString *> *needles);
// As above, but the predicate must also agree.
void OVLHideWhen(NSString *settingKey, OVLSurface surfaces, NSArray<NSString *> *needles, OVLPredicate _Nullable also);
// Never hide components containing one of these, whatever else matches.
void OVLNeverHide(NSArray<NSString *> *needles);

BOOL OVLShouldHide(OVLComponent *c);
OVLSurface OVLCurrentSurface(void);        // main thread writes, any thread reads
void OVLSetCurrentSurface(OVLSurface s);
NS_ASSUME_NONNULL_END
