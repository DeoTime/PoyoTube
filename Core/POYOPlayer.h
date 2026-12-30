// Player state shared between modules. Posted and read on the main thread.
#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
extern NSString *const POYOVideoChanged;    // new video ID, or nil when playback closes
extern NSString *const POYOTimeChanged;     // roughly every playback tick
extern NSString *const POYOFullscreenChanged;
extern NSString *const POYOOverlayShown;    // userInfo[@"visible"]

@interface POYOPlayer : NSObject
@property (class, readonly) POYOPlayer *shared;
@property (nonatomic, weak, nullable) UIViewController *controller; // YTPlayerViewController
@property (nonatomic, readonly, nullable) NSString *videoID;
@property (nonatomic, readonly) double time, duration; // seconds
@property (nonatomic, readonly) BOOL isShort, isFullscreen, isAd;
- (void)seekTo:(double)seconds;
// Called by the Player module hooks only.
- (void)noteVideo:(nullable NSString *)videoID isShort:(BOOL)isShort;
- (void)noteTime:(double)time duration:(double)duration isAd:(BOOL)isAd;
- (void)noteFullscreen:(BOOL)fullscreen;
@end

// Adds a button to the player's top overlay row. visible is asked on every layout. Implemented in Core.
@interface POYOOverlayButton : NSObject
@property (nonatomic, copy) NSString *identifier, *symbol, *label; // symbol is an SF Symbol name
@property (nonatomic, copy) BOOL (^visible)(void);
@property (nonatomic, copy) void (^tap)(UIView *source);
@property (nonatomic, copy, nullable) void (^longPress)(UIView *source);
@end
void POYOAddOverlayButton(POYOOverlayButton *button);
NSArray<POYOOverlayButton *> *POYOOverlayButtons(void);

void POYOToast(NSString *message);
UIViewController *_Nullable POYOTopController(void);
// iPad requires an anchor for sheets; this sets one.
void POYOPresentSheet(UIAlertController *sheet, UIView *_Nullable source);
NS_ASSUME_NONNULL_END
