// Settings registry. Modules declare their settings; the settings screen is generated from them.
#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, OVLKind) { OVLKindBool, OVLKindInt, OVLKindFloat, OVLKindString, OVLKindChoice, OVLKindColor };

extern NSString *const OVLPageAds, *const OVLPageFeed, *const OVLPagePlayer, *const OVLPageShorts, *const OVLPageNavigation,
    *const OVLPageAppearance, *const OVLPageGestures, *const OVLPageVideo, *const OVLPageThumbnails, *const OVLPageDislikes,
    *const OVLPageSegments, *const OVLPageMisc;

extern NSString *const OVLSettingChanged; // userInfo[@"key"]

@interface OVLSetting : NSObject
@property (nonatomic, readonly) NSString *key, *page, *title;
@property (nonatomic, readonly, nullable) NSString *section, *detail;
@property (nonatomic, readonly) OVLKind kind;
@property (nonatomic, readonly) id defaultValue;
@property (nonatomic, readonly, nullable) NSArray<NSString *> *choices;      // stored values
@property (nonatomic, readonly, nullable) NSArray<NSString *> *choiceTitles; // display
@property (nonatomic) double minimum, maximum;      // numbers; equal means unbounded
@property (nonatomic) BOOL needsRestart;
@property (nonatomic, copy, nullable) NSString *dependsOn; // key of a bool that must be on
@end

// Call from %ctor. page is an OVLPage constant, section a heading in that page.
OVLSetting *OVLAddBool(NSString *key, BOOL def, NSString *page, NSString *_Nullable section, NSString *title, NSString *_Nullable detail);
OVLSetting *OVLAddNumber(NSString *key, OVLKind kind, double def, double min, double max, NSString *page, NSString *_Nullable section, NSString *title, NSString *_Nullable detail);
OVLSetting *OVLAddString(NSString *key, OVLKind kind, NSString *def, NSString *page, NSString *_Nullable section, NSString *title, NSString *_Nullable detail);
OVLSetting *OVLAddChoice(NSString *key, NSString *def, NSArray<NSString *> *values, NSArray<NSString *> *titles, NSString *page, NSString *_Nullable section, NSString *title, NSString *_Nullable detail);

// Reads are cached and thread safe. Unknown keys return NO / 0 / @"".
BOOL OVLBool(NSString *key);
NSInteger OVLInt(NSString *key);
double OVLFloat(NSString *key);
NSString *OVLString(NSString *key);
void OVLSet(NSString *key, id _Nullable value); // nil resets to default

NSArray<OVLSetting *> *OVLSettingsForPage(NSString *page);
NSArray<NSString *> *OVLAllPages(void);
OVLSetting *_Nullable OVLSettingForKey(NSString *key);
NSData *OVLExportSettings(void);
BOOL OVLImportSettings(NSData *json, NSError **error);
void OVLResetSettings(void);

NS_ASSUME_NONNULL_END
