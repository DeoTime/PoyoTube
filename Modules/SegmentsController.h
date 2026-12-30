// Runs the segment scheduler against the player and owns everything drawn for it.
#import <UIKit/UIKit.h>
#import "SegmentsModel.h"
NS_ASSUME_NONNULL_BEGIN

@interface POYOSegments : NSObject
@property (class, readonly) POYOSegments *shared;
@property (nonatomic, readonly) NSArray<POYOVideoSegment *> *segments; // sorted, without categories that are off
@property (nonatomic, readonly) BOOL isActive;       // on, and a regular recorded video is playing
@property (nonatomic, readonly) BOOL canSkipByKey;   // a skip or highlight button is on screen
@property (nonatomic, readonly, nullable) NSString *lengthSuffix; // " (9:12)" for the duration label
@property (nonatomic, copy, nullable) void (^lengthChanged)(void);
- (void)start;
- (void)skipCurrent;
- (void)toggleDraftPanelFrom:(UIView *)source;
- (void)showVotingFrom:(UIView *)source;
// Keeps coloured marks on a seek bar. Call whenever the bar lays out.
- (void)decorateBar:(UIView *)bar;
@end

void POYOSegmentsShowTools(void);                    // SegmentsTools.m
UIViewController *POYOSegmentsToolsController(void); // SegmentsTools.m
void POYOOpenPage(NSString *address);                // SegmentsTools.m
NS_ASSUME_NONNULL_END
