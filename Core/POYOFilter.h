// Removes server-driven components ("elements") by identifier before they are laid out.
#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN

typedef NS_OPTIONS(NSUInteger, POYOSurface) {
    POYOSurfaceHome = 1 << 0, POYOSurfaceSubscriptions = 1 << 1, POYOSurfaceLibrary = 1 << 2, POYOSurfaceSearch = 1 << 3,
    POYOSurfaceChannel = 1 << 4, POYOSurfaceWatch = 1 << 5, POYOSurfaceShorts = 1 << 6, POYOSurfaceOther = 1 << 7,
    POYOSurfaceAny = NSUIntegerMax,
};

@interface POYOComponent : NSObject
@property (nonatomic, copy) NSString *identifier; // e.g. "video_action_bar.eml"; may be empty
@property (nonatomic, copy) NSString *text;       // printable description, used for substring rules
@property (nonatomic) POYOSurface surface;
@end

typedef BOOL (^POYOPredicate)(POYOComponent *c);

// Hide when the setting is on and identifier/text contains any needle. Matching is case sensitive.
void POYOHide(NSString *settingKey, POYOSurface surfaces, NSArray<NSString *> *needles);
// As above, but the predicate must also agree.
void POYOHideWhen(NSString *settingKey, POYOSurface surfaces, NSArray<NSString *> *needles, POYOPredicate _Nullable also);
// Never hide components containing one of these, whatever else matches.
void POYONeverHide(NSArray<NSString *> *needles);

BOOL POYOShouldHide(POYOComponent *c);
POYOSurface POYOCurrentSurface(void);        // main thread writes, any thread reads
void POYOSetCurrentSurface(POYOSurface s);
NS_ASSUME_NONNULL_END
