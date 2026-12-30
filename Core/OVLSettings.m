#import "OVLSettings.h"

NSString *const OVLPageAds = @"Ads", *const OVLPageFeed = @"Feed", *const OVLPagePlayer = @"Player", *const OVLPageShorts = @"Shorts",
    *const OVLPageNavigation = @"Navigation", *const OVLPageAppearance = @"Appearance", *const OVLPageGestures = @"Gestures",
    *const OVLPageVideo = @"Video", *const OVLPageThumbnails = @"Thumbnails", *const OVLPageDislikes = @"Dislike counts",
    *const OVLPageSegments = @"Segment skipping", *const OVLPageMisc = @"Other";
NSString *const OVLSettingChanged = @"OVLSettingChanged";
static NSString *const kPrefix = @"overlook.";

@interface OVLSetting ()
@property (nonatomic, readwrite) NSString *key, *page, *title;
@property (nonatomic, readwrite, nullable) NSString *section, *detail;
@property (nonatomic, readwrite) OVLKind kind;
@property (nonatomic, readwrite) id defaultValue;
@property (nonatomic, readwrite, nullable) NSArray *choices, *choiceTitles;
@end
@implementation OVLSetting
@end

static NSMutableDictionary<NSString *, OVLSetting *> *gByKey;
static NSMutableArray<OVLSetting *> *gOrder;
static NSMutableDictionary<NSString *, id> *gCache;
static NSLock *gLock;

// Created on first use: Mach-O runs constructors in link order, so a module's %ctor may come before any of ours.
static void prepare(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gByKey = [NSMutableDictionary new]; gOrder = [NSMutableArray new]; gCache = [NSMutableDictionary new]; gLock = [NSLock new];
    });
}

static NSLock *lock(void) { prepare(); return gLock; }

// Returns a value of the right class and range for the setting, or nil if it cannot be used.
static id OVLNormalize(OVLSetting *s, id v) {
    switch (s.kind) {
        case OVLKindBool: return [v isKindOfClass:NSNumber.class] ? @([v boolValue]) : nil;
        case OVLKindInt: case OVLKindFloat: {
            if (![v isKindOfClass:NSNumber.class]) return nil;
            double d = [v doubleValue];
            if (d != d) return nil;
            if (s.minimum < s.maximum) d = MIN(MAX(d, s.minimum), s.maximum);
            return s.kind == OVLKindInt ? @((NSInteger)d) : @(d);
        }
        case OVLKindChoice: return [v isKindOfClass:NSString.class] && [s.choices containsObject:v] ? v : nil;
        case OVLKindString: case OVLKindColor: return [v isKindOfClass:NSString.class] ? v : nil;
    }
    return nil;
}

static OVLSetting *add(NSString *key, OVLKind kind, id def, NSString *page, NSString *section, NSString *title, NSString *detail) {
    OVLSetting *s = [OVLSetting new];
    s.key = key; s.kind = kind; s.defaultValue = def; s.page = page; s.section = section; s.title = title; s.detail = detail;
    [lock() lock];
    if (gByKey[key]) NSLog(@"[Overlook] duplicate setting %@", key);
    else { gByKey[key] = s; [gOrder addObject:s]; }
    [lock() unlock];
    return s;
}
OVLSetting *OVLAddBool(NSString *key, BOOL def, NSString *page, NSString *section, NSString *title, NSString *detail) {
    return add(key, OVLKindBool, @(def), page, section, title, detail);
}
OVLSetting *OVLAddNumber(NSString *key, OVLKind kind, double def, double min, double max, NSString *page, NSString *section, NSString *title, NSString *detail) {
    OVLSetting *s = add(key, kind, @(def), page, section, title, detail);
    s.minimum = min; s.maximum = max;
    return s;
}
OVLSetting *OVLAddString(NSString *key, OVLKind kind, NSString *def, NSString *page, NSString *section, NSString *title, NSString *detail) {
    return add(key, kind, def, page, section, title, detail);
}
OVLSetting *OVLAddChoice(NSString *key, NSString *def, NSArray *values, NSArray *titles, NSString *page, NSString *section, NSString *title, NSString *detail) {
    OVLSetting *s = add(key, OVLKindChoice, def, page, section, title, detail);
    s.choices = values; s.choiceTitles = titles;
    return s;
}

static id value(NSString *key) {
    [lock() lock];
    id v = gCache[key];
    OVLSetting *s = v ? nil : gByKey[key];
    [lock() unlock];
    if (v || !s) return v;
    v = OVLNormalize(s, [NSUserDefaults.standardUserDefaults objectForKey:[kPrefix stringByAppendingString:key]]) ?: s.defaultValue;
    [lock() lock];
    if (gCache[key]) v = gCache[key]; else gCache[key] = v;
    [lock() unlock];
    return v;
}
BOOL OVLBool(NSString *key) { return [value(key) boolValue]; }
NSInteger OVLInt(NSString *key) { return [value(key) integerValue]; }
double OVLFloat(NSString *key) { return [value(key) doubleValue]; }
NSString *OVLString(NSString *key) { id v = value(key); return [v isKindOfClass:NSString.class] ? v : @""; }

void OVLSet(NSString *key, id v) {
    OVLSetting *s = OVLSettingForKey(key);
    if (!s) return;
    id clean = v ? OVLNormalize(s, v) : nil;
    if (v && !clean) return;
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    NSString *stored = [kPrefix stringByAppendingString:key];
    if (clean) [d setObject:clean forKey:stored]; else [d removeObjectForKey:stored];
    [lock() lock]; gCache[key] = clean ?: s.defaultValue; [lock() unlock];
    [NSNotificationCenter.defaultCenter postNotificationName:OVLSettingChanged object:nil userInfo:@{@"key": key}];
}

static NSArray<OVLSetting *> *snapshot(void) { [lock() lock]; NSArray *a = [gOrder copy]; [lock() unlock]; return a; }
OVLSetting *OVLSettingForKey(NSString *key) { [lock() lock]; OVLSetting *s = gByKey[key]; [lock() unlock]; return s; }
NSArray<OVLSetting *> *OVLSettingsForPage(NSString *page) {
    NSMutableArray *out = [NSMutableArray new];
    for (OVLSetting *s in snapshot()) if ([s.page isEqualToString:page]) [out addObject:s];
    return out;
}
NSArray<NSString *> *OVLAllPages(void) {
    return @[OVLPageAds, OVLPageFeed, OVLPagePlayer, OVLPageVideo, OVLPageGestures, OVLPageShorts, OVLPageNavigation, OVLPageAppearance,
             OVLPageThumbnails, OVLPageSegments, OVLPageDislikes, OVLPageMisc];
}
NSData *OVLExportSettings(void) {
    NSMutableDictionary *out = [NSMutableDictionary new];
    for (OVLSetting *s in snapshot()) { id v = value(s.key); if (![v isEqual:s.defaultValue]) out[s.key] = v; }
    return [NSJSONSerialization dataWithJSONObject:out options:NSJSONWritingPrettyPrinted error:NULL] ?: [NSData data];
}
BOOL OVLImportSettings(NSData *json, NSError **error) {
    id o = json.length ? [NSJSONSerialization JSONObjectWithData:json options:0 error:error] : nil;
    if (![o isKindOfClass:NSDictionary.class]) {
        if (error && !*error) *error = [NSError errorWithDomain:@"Overlook" code:1 userInfo:@{NSLocalizedDescriptionKey: @"This is not an Overlook settings file."}];
        return NO;
    }
    for (OVLSetting *s in snapshot()) OVLSet(s.key, OVLNormalize(s, o[s.key]));
    return YES;
}
void OVLResetSettings(void) { for (OVLSetting *s in snapshot()) OVLSet(s.key, nil); }
