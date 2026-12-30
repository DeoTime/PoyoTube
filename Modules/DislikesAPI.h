// Return YouTube Dislike web API: cached counts, and votes confirmed with a small proof of work.
#import <UIKit/UIKit.h>
#import "poyo_logic.h"
NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, POYOVote) { POYOVoteNone = 0, POYOVoteLike = 1, POYOVoteDislike = -1 };

extern NSString *const POYODislikesArrived; // main thread, userInfo[@"video"]

@interface POYODislikes : NSObject
// Thread safe and immediate. YES if the counts are known; they include a vote cast on this device since they were fetched.
+ (BOOL)cached:(NSString *)videoID into:(poyo_votes *)votes;
// Fetches unless known, under way, failed recently, or the service asked for a pause.
+ (void)want:(NSString *)videoID;
// Votes run one after the other. The latest one for a video wins.
+ (void)vote:(POYOVote)vote on:(NSString *)videoID;
// Requests for counts since the app started. Votes are not included.
+ (poyo_net_stats)statistics;
@end

UIViewController *POYODislikesStatisticsController(void); // DislikesStats.m
NS_ASSUME_NONNULL_END
