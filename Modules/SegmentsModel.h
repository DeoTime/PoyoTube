// Segment categories, segment values and the SponsorBlock web API.
#import <UIKit/UIKit.h>
#import "ovl_logic.h"
NS_ASSUME_NONNULL_BEGIN

@interface OVLSegmentKind : NSObject
@property (nonatomic, readonly) NSString *api;      // category name used by the service
@property (nonatomic, readonly) NSString *title, *detail;
@property (nonatomic, readonly) NSString *noun;     // completes "Skip ..." and "Skipped ..."
@property (nonatomic, readonly) BOOL isHighlight, isDraft;
@property (nonatomic, readonly) ovl_seg_mode mode;
@property (nonatomic, readonly) UIColor *color;
@property (nonatomic, readonly) NSString *modeKey, *colorKey; // settings keys
@property (class, readonly) NSArray<OVLSegmentKind *> *all;   // without the draft
@property (class, readonly) OVLSegmentKind *draft;            // a new segment being previewed
+ (nullable OVLSegmentKind *)named:(NSString *)api;
@end

@interface OVLVideoSegment : NSObject
@property (nonatomic) OVLSegmentKind *kind;
@property (nonatomic, copy, nullable) NSString *uuid;
@property (nonatomic) double start, end;
@property (nonatomic) BOOL locked;   // confirmed by a moderator
@property (nonatomic) BOOL spent, counted;
- (NSString *)timeText;
@end

extern NSString *const OVLSegmentsDefaultServer;
void OVLSegmentsRegisterSettings(void);
NSString *OVLSegmentModeValue(ovl_seg_mode mode);

// The service knows a contributor only by this random secret. Empty until something needs it.
NSString *OVLSegmentsUserID(BOOL create);
BOOL OVLSegmentsSetUserID(NSString *userID); // NO if too short
BOOL OVLSegmentsIsServerAddress(NSString *address);

// Completions run on the main queue. problem is nil on success.
void OVLSegmentsFetch(NSString *videoID, void (^done)(NSArray<OVLVideoSegment *> *_Nullable segments, NSString *_Nullable problem));
void OVLSegmentsReportView(OVLVideoSegment *segment);
void OVLSegmentsVote(OVLVideoSegment *segment, BOOL up, OVLSegmentKind *_Nullable newKind, void (^done)(NSString *_Nullable problem));
void OVLSegmentsSubmit(NSString *videoID, OVLSegmentKind *kind, double start, double end, double duration, void (^done)(NSString *_Nullable problem));
void OVLSegmentsStatistics(void (^done)(NSDictionary *_Nullable info));
void OVLSegmentsSetUserName(NSString *name, void (^done)(NSString *_Nullable problem));

// Local statistics.
NSInteger OVLSegmentsSkipCount(void);
double OVLSegmentsSecondsSaved(void);
void OVLSegmentsAddSaved(NSInteger count, double seconds);
void OVLSegmentsSetSaved(NSInteger count, double seconds);

// JSON shared with other SponsorBlock clients. Includes the user ID when there is one.
NSString *OVLSegmentsExport(void);
NSString *_Nullable OVLSegmentsImport(NSString *json); // returns a problem or nil
NS_ASSUME_NONNULL_END
