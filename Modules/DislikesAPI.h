// Return YouTube Dislike web API: cached counts, and votes confirmed with a small proof of work.
#import <Foundation/Foundation.h>
#import "ovl_logic.h"
NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, OVLVote) { OVLVoteNone = 0, OVLVoteLike = 1, OVLVoteDislike = -1 };

extern NSString *const OVLDislikesArrived; // main thread, userInfo[@"video"]

@interface OVLDislikes : NSObject
// Thread safe and immediate. YES if the counts are known; they include a vote cast on this device since they were fetched.
+ (BOOL)cached:(NSString *)videoID into:(ovl_votes *)votes;
// Fetches unless known, under way, failed recently, or the service asked for a pause.
+ (void)want:(NSString *)videoID;
// Votes run one after the other. The latest one for a video wins.
+ (void)vote:(OVLVote)vote on:(NSString *)videoID;
@end
NS_ASSUME_NONNULL_END
