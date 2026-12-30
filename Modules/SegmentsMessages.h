// English SponsorBlock labels and the short delay used to combine adjacent automatic skips.
#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN

NSString *POYOSegmentLabel(NSString *category, double start, double duration, BOOL skipped);

// Main queue only. Cancel on a video change, even if the next video has an identical skip.
@interface POYOSkipMessages : NSObject
- (void)enqueue:(NSString *)message count:(NSUInteger)count show:(void (^)(NSString *text))show;
- (void)cancel;
@end
NS_ASSUME_NONNULL_END
