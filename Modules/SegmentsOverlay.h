// Views on top of the video: skip and highlight buttons, the undo notice, and the panel for new segments.
#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, OVLDraftAction) { OVLDraftBack, OVLDraftForward, OVLDraftMark, OVLDraftEdit, OVLDraftPreview, OVLDraftSubmit, OVLDraftClose };

@interface OVLSegmentOverlay : UIView
@property (nonatomic, copy, nullable) void (^onSkip)(void), (^onHighlight)(void), (^onUndo)(void);
@property (nonatomic, copy, nullable) void (^onTools)(void);
@property (nonatomic, copy, nullable) void (^onDraft)(OVLDraftAction action, UIView *source);
@property (nonatomic, readonly) BOOL offersSkip, offersHighlight;
- (void)attachTo:(UIView *)host;
- (void)showSkip:(nullable NSString *)title color:(nullable UIColor *)color;      // nil hides
- (void)showHighlight:(nullable NSString *)title color:(nullable UIColor *)color; // nil hides
- (void)showNotice:(nullable NSString *)text seconds:(double)seconds;             // nil hides
- (void)showDraft:(nullable NSString *)text;                                      // nil hides
@end

// Coloured stretches on a seek bar.
@interface OVLSegmentMark : NSObject
@property (nonatomic) double from, to; // 0...1
@property (nonatomic) BOOL point;
@property (nonatomic) UIColor *color;
@end
@interface OVLSegmentMarks : UIView
@property (nonatomic, copy) NSArray<OVLSegmentMark *> *marks;
- (void)placeInBar:(UIView *)bar;
@end
NS_ASSUME_NONNULL_END
