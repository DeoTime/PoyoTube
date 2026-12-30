// What the layout module knows about one server-driven piece of UI while deciding whether to remove it.
#import <UIKit/UIKit.h>
#import "OVLFilter.h"
#import "OVLSettings.h"
NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, OVLScope) {
    OVLScopeRow,  // an entry of a feed, result list or panel, judged before the list is built
    OVLScopePart, // a template nested in a row or overlay, judged while its node is configured
    OVLScopeMenu, // an entry of a menu or action sheet
};

@interface OVLLayoutItem : OVLComponent
@property (nonatomic) OVLScope scope;
@property (nonatomic) BOOL inPanel, isAd;
@property (nonatomic) BOOL templateRoot;              // parts only: the outermost node of its template
@property (nonatomic, copy) NSString *path;           // own template name, then each enclosing one, joined by ">"
@property (nonatomic, copy, nullable) NSString *accessID;
@property (nonatomic, copy, nullable) NSString *asset; // icon name derived from a native icon number
@property (nonatomic, copy, nullable) NSString *_Nullable (^lateText)(void); // parts only, asked at most once
@property (nonatomic, readonly) BOOL usedEvidence;    // the verdict depends on more than names, so do not cache by name

- (instancetype)initWithPayload:(nullable NSData *)payload; // serialized element or renderer
@property (nonatomic, readonly) NSArray<NSString *> *strings; // every string field of the payload, or of a part's lateText
@property (nonatomic, readonly) NSString *words;              // the ones a person would read, one per line

- (BOOL)isNamed:(NSArray<NSString *> *)names;     // template or accessibility identifier contains one of these
- (BOOL)isWithin:(NSArray<NSString *> *)names;    // the item or anything around it is one of these
- (BOOL)mentions:(NSArray<NSString *> *)needles;  // content contains one of these
@property (nonatomic, readonly) BOOL isOutermost; // nothing encloses it
@property (nonatomic, readonly) BOOL isProtected; // belongs to an ordinary video row or to a comment
@end

// Rules. names are matched like isNamed:, and nil means any template. OVLLayoutHide leaves ordinary videos and comments alone; the other one does not.
void OVLLayoutHide(NSString *key, OVLSurface surfaces, NSArray<NSString *> *names);
void OVLLayoutHideIf(NSString *key, OVLSurface surfaces, NSArray<NSString *> *_Nullable names, BOOL (^test)(OVLLayoutItem *item));

NSArray<NSString *> *OVLVideoRowNames(void);
NSString *_Nullable OVLTemplateName(NSString *_Nullable text); // "x/y_z.eml|12" gives "y_z.eml"
NSArray<NSString *> *OVLLines(NSString *key);                  // non-empty trimmed lines of a string setting
NSUInteger OVLLayoutGeneration(void);                          // changes whenever a setting changes

// Which part of the app a controller belongs to; 0 when it cannot tell. Main thread.
OVLSurface OVLSurfaceOfController(UIViewController *_Nullable controller, BOOL *_Nullable inPanel);
NS_ASSUME_NONNULL_END
