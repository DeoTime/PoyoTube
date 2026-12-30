// What the layout module knows about one server-driven piece of UI while deciding whether to remove it.
#import <UIKit/UIKit.h>
#import "POYOFilter.h"
#import "POYOSettings.h"
NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, POYOScope) {
    POYOScopeRow,  // an entry of a feed, result list or panel, judged before the list is built
    POYOScopePart, // a template nested in a row or overlay, judged while its node is configured
    POYOScopeMenu, // an entry of a menu or action sheet
};

@interface POYOLayoutItem : POYOComponent
@property (nonatomic) POYOScope scope;
@property (nonatomic) BOOL inPanel, isAd;
@property (nonatomic) BOOL templateRoot;              // parts only: the outermost node of its template
@property (nonatomic, copy) NSString *path;           // own template name, then each enclosing one, joined by ">"
@property (nonatomic, copy, nullable) NSString *accessID;
@property (nonatomic, copy, nullable) NSString *asset; // menus only: an icon or entry name that the payload lacks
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

// Rules. names are matched like isNamed:, and nil means any template. POYOLayoutHide leaves ordinary videos and comments alone; the other one does not.
void POYOLayoutHide(NSString *key, POYOSurface surfaces, NSArray<NSString *> *names);
void POYOLayoutHideIf(NSString *key, POYOSurface surfaces, NSArray<NSString *> *_Nullable names, BOOL (^test)(POYOLayoutItem *item));

NSArray<NSString *> *POYOVideoRowNames(void);
NSString *_Nullable POYOTemplateName(NSString *_Nullable text); // "x/y_z.eml|12" gives "y_z.eml"
NSString *_Nullable POYOTemplatePath(id _Nullable controller);  // the path of the template a node controller belongs to
NSArray<NSString *> *POYOLines(NSString *key);                  // non-empty trimmed lines of a string setting
BOOL POYOElementIsAd(id _Nullable renderer);                    // the app's own ad flag on an element renderer
NSUInteger POYOLayoutGeneration(void);                          // changes whenever a setting changes

// Which part of the app a controller belongs to; 0 when it cannot tell. Main thread.
POYOSurface POYOSurfaceOfController(UIViewController *_Nullable controller, BOOL *_Nullable inPanel);
NS_ASSUME_NONNULL_END
