#import "POYOSettings.h"

NSString *const POYOPageAds = @"Ads", *const POYOPageFeed = @"Feed", *const POYOPagePlayer = @"Player", *const POYOPageShorts = @"Shorts",
    *const POYOPageNavigation = @"Navigation", *const POYOPageAppearance = @"Appearance", *const POYOPageGestures = @"Gestures",
    *const POYOPageVideo = @"Video", *const POYOPageThumbnails = @"Thumbnails", *const POYOPageDislikes = @"Dislike counts",
    *const POYOPageSegments = @"Segment skipping", *const POYOPageMisc = @"Other";
NSString *const POYOSettingChanged = @"POYOSettingChanged";
static NSString *const kPrefix = @"poyotube.";

@interface POYOSetting ()
@property (nonatomic, readwrite) NSString *key, *page, *title;
@property (nonatomic, readwrite, nullable) NSString *section, *detail;
@property (nonatomic, readwrite) POYOKind kind;
@property (nonatomic, readwrite) id defaultValue;
@property (nonatomic, readwrite, nullable) NSArray *choices, *choiceTitles;
@end
@implementation POYOSetting
@end

static NSMutableDictionary<NSString *, POYOSetting *> *gByKey;
static NSMutableArray<POYOSetting *> *gOrder;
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
static id POYONormalize(POYOSetting *s, id v) {
    switch (s.kind) {
        case POYOKindBool: return [v isKindOfClass:NSNumber.class] ? @([v boolValue]) : nil;
        case POYOKindInt: case POYOKindFloat: {
            if (![v isKindOfClass:NSNumber.class]) return nil;
            double d = [v doubleValue];
            if (d != d) return nil;
            if (s.minimum < s.maximum) d = MIN(MAX(d, s.minimum), s.maximum);
            return s.kind == POYOKindInt ? @((NSInteger)d) : @(d);
        }
        case POYOKindChoice: return [v isKindOfClass:NSString.class] && [s.choices containsObject:v] ? v : nil;
        case POYOKindString: case POYOKindColor: return [v isKindOfClass:NSString.class] ? v : nil;
    }
    return nil;
}

static POYOSetting *add(NSString *key, POYOKind kind, id def, NSString *page, NSString *section, NSString *title, NSString *detail) {
    POYOSetting *s = [POYOSetting new];
    s.key = key; s.kind = kind; s.defaultValue = def; s.page = page; s.section = section; s.title = title; s.detail = detail;
    [lock() lock];
    if (gByKey[key]) NSLog(@"[PoyoTube] duplicate setting %@", key);
    else { gByKey[key] = s; [gOrder addObject:s]; }
    [lock() unlock];
    return s;
}
POYOSetting *POYOAddBool(NSString *key, BOOL def, NSString *page, NSString *section, NSString *title, NSString *detail) {
    return add(key, POYOKindBool, @(def), page, section, title, detail);
}
POYOSetting *POYOAddNumber(NSString *key, POYOKind kind, double def, double min, double max, NSString *page, NSString *section, NSString *title, NSString *detail) {
    POYOSetting *s = add(key, kind, @(def), page, section, title, detail);
    s.minimum = min; s.maximum = max;
    return s;
}
POYOSetting *POYOAddString(NSString *key, POYOKind kind, NSString *def, NSString *page, NSString *section, NSString *title, NSString *detail) {
    return add(key, kind, def, page, section, title, detail);
}
POYOSetting *POYOAddChoice(NSString *key, NSString *def, NSArray *values, NSArray *titles, NSString *page, NSString *section, NSString *title, NSString *detail) {
    POYOSetting *s = add(key, POYOKindChoice, def, page, section, title, detail);
    s.choices = values; s.choiceTitles = titles;
    return s;
}

static id value(NSString *key) {
    [lock() lock];
    id v = gCache[key];
    POYOSetting *s = v ? nil : gByKey[key];
    [lock() unlock];
    if (v || !s) return v;
    v = POYONormalize(s, [NSUserDefaults.standardUserDefaults objectForKey:[kPrefix stringByAppendingString:key]]) ?: s.defaultValue;
    [lock() lock];
    if (gCache[key]) v = gCache[key]; else gCache[key] = v;
    [lock() unlock];
    return v;
}
BOOL POYOBool(NSString *key) { return [value(key) boolValue]; }
NSInteger POYOInt(NSString *key) { return [value(key) integerValue]; }
double POYOFloat(NSString *key) { return [value(key) doubleValue]; }
NSString *POYOString(NSString *key) { id v = value(key); return [v isKindOfClass:NSString.class] ? v : @""; }

void POYOSet(NSString *key, id v) {
    POYOSetting *s = POYOSettingForKey(key);
    if (!s) return;
    id clean = v ? POYONormalize(s, v) : nil;
    if (v && !clean) return;
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    NSString *stored = [kPrefix stringByAppendingString:key];
    if (clean) [d setObject:clean forKey:stored]; else [d removeObjectForKey:stored];
    [lock() lock]; gCache[key] = clean ?: s.defaultValue; [lock() unlock];
    [NSNotificationCenter.defaultCenter postNotificationName:POYOSettingChanged object:nil userInfo:@{@"key": key}];
}

static NSArray<POYOSetting *> *snapshot(void) { [lock() lock]; NSArray *a = [gOrder copy]; [lock() unlock]; return a; }
POYOSetting *POYOSettingForKey(NSString *key) { [lock() lock]; POYOSetting *s = gByKey[key]; [lock() unlock]; return s; }
NSArray<POYOSetting *> *POYOSettingsForPage(NSString *page) {
    NSMutableArray *out = [NSMutableArray new];
    for (POYOSetting *s in snapshot()) if ([s.page isEqualToString:page]) [out addObject:s];
    return out;
}
NSArray<NSString *> *POYOAllPages(void) {
    return @[POYOPageAds, POYOPageFeed, POYOPagePlayer, POYOPageVideo, POYOPageGestures, POYOPageShorts, POYOPageNavigation, POYOPageAppearance,
             POYOPageThumbnails, POYOPageSegments, POYOPageDislikes, POYOPageMisc];
}
NSData *POYOExportSettings(void) {
    NSMutableDictionary *out = [NSMutableDictionary new];
    for (POYOSetting *s in snapshot()) { id v = value(s.key); if (![v isEqual:s.defaultValue]) out[s.key] = v; }
    return [NSJSONSerialization dataWithJSONObject:out options:NSJSONWritingPrettyPrinted error:NULL] ?: [NSData data];
}
BOOL POYOImportSettings(NSData *json, NSError **error) {
    id o = json.length ? [NSJSONSerialization JSONObjectWithData:json options:0 error:error] : nil;
    if (![o isKindOfClass:NSDictionary.class]) {
        if (error && !*error) *error = [NSError errorWithDomain:@"PoyoTube" code:1 userInfo:@{NSLocalizedDescriptionKey: @"This is not an PoyoTube settings file."}];
        return NO;
    }
    for (POYOSetting *s in snapshot()) POYOSet(s.key, POYONormalize(s, o[s.key]));
    return YES;
}
void POYOResetSettings(void) { for (POYOSetting *s in snapshot()) POYOSet(s.key, nil); }
