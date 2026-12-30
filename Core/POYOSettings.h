// Settings registry. Modules declare their settings; the settings screen is generated from them.
#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, POYOKind) { POYOKindBool, POYOKindInt, POYOKindFloat, POYOKindString, POYOKindChoice, POYOKindColor };

extern NSString *const POYOPageAds, *const POYOPageFeed, *const POYOPagePlayer, *const POYOPageShorts, *const POYOPageNavigation,
    *const POYOPageAppearance, *const POYOPageGestures, *const POYOPageVideo, *const POYOPageThumbnails, *const POYOPageDislikes,
    *const POYOPageSegments, *const POYOPageMisc;

extern NSString *const POYOSettingChanged; // userInfo[@"key"]

@interface POYOSetting : NSObject
@property (nonatomic, readonly) NSString *key, *page, *title;
@property (nonatomic, readonly, nullable) NSString *section, *detail;
@property (nonatomic, readonly) POYOKind kind;
@property (nonatomic, readonly) id defaultValue;
@property (nonatomic, readonly, nullable) NSArray<NSString *> *choices;      // stored values
@property (nonatomic, readonly, nullable) NSArray<NSString *> *choiceTitles; // display
@property (nonatomic) double minimum, maximum;      // numbers; equal means unbounded
@property (nonatomic) BOOL needsRestart;
@property (nonatomic, copy, nullable) NSString *dependsOn; // key of a bool that must be on
@end

// Call from %ctor. page is an POYOPage constant, section a heading in that page.
POYOSetting *POYOAddBool(NSString *key, BOOL def, NSString *page, NSString *_Nullable section, NSString *title, NSString *_Nullable detail);
POYOSetting *POYOAddNumber(NSString *key, POYOKind kind, double def, double min, double max, NSString *page, NSString *_Nullable section, NSString *title, NSString *_Nullable detail);
POYOSetting *POYOAddString(NSString *key, POYOKind kind, NSString *def, NSString *page, NSString *_Nullable section, NSString *title, NSString *_Nullable detail);
POYOSetting *POYOAddChoice(NSString *key, NSString *def, NSArray<NSString *> *values, NSArray<NSString *> *titles, NSString *page, NSString *_Nullable section, NSString *title, NSString *_Nullable detail);

// Reads are cached and thread safe. Unknown keys return NO / 0 / @"".
BOOL POYOBool(NSString *key);
NSInteger POYOInt(NSString *key);
double POYOFloat(NSString *key);
NSString *POYOString(NSString *key);
void POYOSet(NSString *key, id _Nullable value); // nil resets to default

NSArray<POYOSetting *> *POYOSettingsForPage(NSString *page);
NSArray<NSString *> *POYOAllPages(void);
POYOSetting *_Nullable POYOSettingForKey(NSString *key);
NSData *POYOExportSettings(void);
BOOL POYOImportSettings(NSData *json, NSError **error);
void POYOResetSettings(void);

NS_ASSUME_NONNULL_END
