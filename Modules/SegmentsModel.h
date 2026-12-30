// Segment categories, segment values and the SponsorBlock web API.
#import <UIKit/UIKit.h>
#import "poyo_logic.h"
NS_ASSUME_NONNULL_BEGIN

@interface POYOSegmentKind : NSObject
@property (nonatomic, readonly) NSString *api;      // category name used by the service
@property (nonatomic, readonly) NSString *title, *detail;
@property (nonatomic, readonly) NSString *noun;     // completes "Skip ..." and "Skipped ..."
@property (nonatomic, readonly) BOOL isHighlight, isDraft;
@property (nonatomic, readonly) poyo_seg_mode mode;
@property (nonatomic, readonly) UIColor *color; // with its opacity
@property (nonatomic, readonly) NSString *modeKey, *colorKey, *opacityKey; // settings keys
@property (class, readonly) NSArray<POYOSegmentKind *> *all;   // without the draft
@property (class, readonly) POYOSegmentKind *draft;            // a new segment being previewed
+ (nullable POYOSegmentKind *)named:(NSString *)api;
@end

@interface POYOVideoSegment : NSObject
@property (nonatomic) POYOSegmentKind *kind;
@property (nonatomic, copy, nullable) NSString *uuid;
@property (nonatomic) double start, end;
@property (nonatomic) BOOL locked;   // confirmed by a moderator
@property (nonatomic) BOOL spent, counted;
- (NSString *)timeText;
@end

extern NSString *const POYOSegmentsDefaultServer;
void POYOSegmentsRegisterSettings(void);
// Moves an opacity typed or imported as part of a colour (#AARRGGBB) to its own setting.
void POYOSegmentsSplitColors(void);
NSString *POYOSegmentModeValue(poyo_seg_mode mode);

// The service knows a contributor only by this random secret. Empty until something needs it.
NSString *POYOSegmentsUserID(BOOL create);
BOOL POYOSegmentsSetUserID(NSString *userID); // NO if too short
BOOL POYOSegmentsIsServerAddress(NSString *address);
// The service lets trusted contributors change confirmed segments. This is what it said last; it only changes our wording.
BOOL POYOSegmentsIsModerator(void);
void POYOSegmentsCheckModerator(void); // asks again if there is an ID and the last answer is old. Main thread.

// Completions run on the main queue. problem is nil on success.
void POYOSegmentsFetch(NSString *videoID, void (^done)(NSArray<POYOVideoSegment *> *_Nullable segments, NSString *_Nullable problem));
void POYOSegmentsReportView(POYOVideoSegment *segment);
void POYOSegmentsVote(POYOVideoSegment *segment, BOOL up, POYOSegmentKind *_Nullable newKind, void (^done)(NSString *_Nullable problem));
// A highlight is a single moment, so end is ignored for it.
void POYOSegmentsSubmit(NSString *videoID, POYOSegmentKind *kind, double start, double end, double duration, void (^done)(NSString *_Nullable problem));
void POYOSegmentsStatistics(void (^done)(NSDictionary *_Nullable info));
void POYOSegmentsSetUserName(NSString *name, void (^done)(NSString *_Nullable problem));

// Local statistics.
NSInteger POYOSegmentsSkipCount(void);
double POYOSegmentsSecondsSaved(void);
void POYOSegmentsAddSaved(NSInteger count, double seconds);
void POYOSegmentsSetSaved(NSInteger count, double seconds);

// JSON shared with other SponsorBlock clients. Includes the user ID when there is one.
NSString *POYOSegmentsExport(void);
NSString *_Nullable POYOSegmentsImport(NSString *json); // returns a problem or nil
NS_ASSUME_NONNULL_END
