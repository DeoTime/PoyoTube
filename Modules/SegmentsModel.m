#import "SegmentsModel.h"
#import "NetClient.h"
#import "OVLSettings.h"

NSString *const OVLSegmentsDefaultServer = @"https://sponsor.ajay.app";
static NSString *const kUserID = @"segments.user", *const kCount = @"segments.count", *const kSaved = @"segments.seconds";
static const CGFloat kMarkAlpha = 0.8; // for colours stored without their own alpha

#pragma mark - Categories

typedef struct { __unsafe_unretained NSString *api, *title, *detail, *noun, *mode, *color; } KindRow;
static const KindRow kKinds[] = {
    {@"sponsor", @"Sponsor", @"Paid promotion inside the video.", @"sponsor", @"once", @"#00D400"},
    {@"selfpromo", @"Self-promotion", @"Merchandise, donations, or unpaid shout-outs.", @"self-promotion", @"button", @"#FFFF00"},
    {@"interaction", @"Interaction reminder", @"Asks viewers to like, subscribe, or follow.", @"reminder", @"button", @"#CC00FF"},
    {@"poi_highlight", @"Highlight", @"The moment most viewers come for. Offers a jump to it.", @"highlight", @"button", @"#FF1684"},
    {@"intro", @"Intro or intermission", @"Animations and pauses without content.", @"intro", @"button", @"#00FFFF"},
    {@"outro", @"Credits or end cards", @"Closing credits and end screens.", @"outro", @"button", @"#0202ED"},
    {@"preview", @"Preview or recap", @"Clips of what is coming or what came before.", @"preview", @"off", @"#008FD6"},
    {@"hook", @"Hook or greeting", @"Teasers, hellos and goodbyes.", @"hook", @"off", @"#395699"},
    {@"filler", @"Tangent or joke", @"Asides that the main topic does not need.", @"tangent", @"off", @"#7300FF"},
    {@"music_offtopic", @"Non-music part", @"Talking or skits in a music video.", @"non-music part", @"button", @"#FF9900"},
};
static NSArray<NSString *> *modeValues(void) { return @[@"off", @"mark", @"button", @"once", @"auto"]; } // same order as ovl_seg_mode
NSString *OVLSegmentModeValue(ovl_seg_mode mode) { return modeValues()[mode]; }

static UIColor *colorFrom(NSString *text) {
    NSString *digits = [text hasPrefix:@"#"] ? [text substringFromIndex:1] : text;
    unsigned int v = 0;
    NSScanner *scanner = [NSScanner scannerWithString:digits];
    if ((digits.length != 6 && digits.length != 8) || ![scanner scanHexInt:&v] || !scanner.atEnd) return nil;
    CGFloat alpha = digits.length == 8 ? (v >> 24) / 255.0 : kMarkAlpha; // eight digits are AARRGGBB
    return [UIColor colorWithRed:(v >> 16 & 255) / 255.0 green:(v >> 8 & 255) / 255.0 blue:(v & 255) / 255.0 alpha:alpha];
}

@implementation OVLSegmentKind { KindRow _row; }
- (instancetype)initWithRow:(KindRow)row { if ((self = [super init])) _row = row; return self; }
+ (NSArray<OVLSegmentKind *> *)all {
    static NSArray *all; static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableArray *a = [NSMutableArray new];
        for (size_t i = 0; i < sizeof kKinds / sizeof *kKinds; i++) [a addObject:[[OVLSegmentKind alloc] initWithRow:kKinds[i]]];
        all = a;
    });
    return all;
}
+ (OVLSegmentKind *)draft {
    static OVLSegmentKind *d; static dispatch_once_t once;
    dispatch_once(&once, ^{ d = [[OVLSegmentKind alloc] initWithRow:(KindRow){@"", @"New segment", @"", @"new segment", @"auto", @"#FFFFFFFF"}]; });
    return d;
}
+ (OVLSegmentKind *)named:(NSString *)api {
    for (OVLSegmentKind *k in self.all) if ([k.api isEqualToString:api]) return k;
    return nil;
}
- (NSString *)api { return _row.api; }
- (NSString *)title { return _row.title; }
- (NSString *)detail { return _row.detail; }
- (NSString *)noun { return _row.noun; }
- (BOOL)isHighlight { return [_row.api isEqualToString:@"poi_highlight"]; }
- (BOOL)isDraft { return !_row.api.length; }
- (NSString *)modeKey { return [@"segments.mode." stringByAppendingString:_row.api]; }
- (NSString *)colorKey { return [@"segments.color." stringByAppendingString:_row.api]; }
- (ovl_seg_mode)mode {
    NSUInteger i = [modeValues() indexOfObject:self.isDraft ? _row.mode : OVLString(self.modeKey)];
    return i == NSNotFound ? OVL_SEG_OFF : (ovl_seg_mode)i;
}
- (UIColor *)color { return (self.isDraft ? nil : colorFrom(OVLString(self.colorKey))) ?: colorFrom(_row.color); }
@end

@implementation OVLVideoSegment
- (NSString *)timeText {
    char a[32], b[32];
    ovl_format_time(self.start, true, a, sizeof a);
    if (self.kind.isHighlight) return @(a);
    return [NSString stringWithFormat:@"%s – %s", a, ovl_format_time(self.end, true, b, sizeof b)];
}
@end

#pragma mark - Settings

void OVLSegmentsRegisterSettings(void) {
    NSString *page = OVLPageSegments, *on = @"segments.enabled";
    OVLAddBool(on, YES, page, nil, @"Skip segments", @"Uses times that viewers submit to SponsorBlock. Only the first four characters of a hash of the video ID are sent.");

    NSArray *titles = @[@"Off", @"Only mark it", @"Ask with a button", @"Skip the first time", @"Skip every time"];
    for (OVLSegmentKind *k in OVLSegmentKind.all) {
        NSArray *values = modeValues(), *names = titles;
        NSString *def = nil, *color = nil;
        for (size_t i = 0; i < sizeof kKinds / sizeof *kKinds; i++) if ([kKinds[i].api isEqualToString:k.api]) { def = kKinds[i].mode; color = kKinds[i].color; }
        if (k.isHighlight) { // happens once per video anyway
            values = @[@"off", @"mark", @"button", @"auto"];
            names = @[@"Off", @"Only mark it", @"Ask with a button", @"Jump there when the video opens"];
        }
        OVLAddChoice(k.modeKey, def, values, names, page, @"Categories", k.title, k.detail).dependsOn = on;
        OVLAddString(k.colorKey, OVLKindColor, color, page, @"Colors", k.title, nil).dependsOn = on;
    }

    NSString *look = @"Skip button";
    OVLAddBool(@"segments.autohide", YES, page, look, @"Hide the button after a while", @"It comes back together with the player controls.").dependsOn = on;
    OVLAddNumber(@"segments.autohide_seconds", OVLKindInt, 4, 1, 10, page, look, @"Seconds until it hides", @"Also used for the highlight button.").dependsOn = @"segments.autohide";
    OVLAddBool(@"segments.compact", NO, page, look, @"Short label", @"Says only “Skip”.").dependsOn = on;
    OVLAddBool(@"segments.square", NO, page, look, @"Square corners", nil).dependsOn = on;

    NSString *notice = @"After an automatic skip";
    OVLAddBool(@"segments.notice", YES, page, notice, @"Offer to undo", @"Shows what was skipped. Tap it to go back.").dependsOn = on;
    OVLAddNumber(@"segments.notice_seconds", OVLKindInt, 4, 1, 10, page, notice, @"Seconds to show it", nil).dependsOn = @"segments.notice";

    NSString *general = @"General";
    OVLAddBool(@"segments.length_without", NO, page, general, @"Show length without segments", @"Added after the video length.").dependsOn = on;
    OVLAddNumber(@"segments.min_length", OVLKindFloat, 0, 0, 600, page, general, @"Ignore segments shorter than", @"In seconds.").dependsOn = on;
    OVLAddBool(@"segments.report_views", YES, page, general, @"Count skips for contributors", @"Tells the service that a segment was skipped, without saying by whom.").dependsOn = on;
    OVLAddBool(@"segments.error_notice", YES, page, general, @"Tell me when the service fails", nil).dependsOn = on;
    OVLAddString(@"segments.server", OVLKindString, OVLSegmentsDefaultServer, page, general, @"Service address", @"An https address without a path.").dependsOn = on;

    NSString *help = @"Contributing";
    OVLAddBool(@"segments.vote_button", NO, page, help, @"Voting button in the player", nil).dependsOn = on;
    OVLAddBool(@"segments.create_button", NO, page, help, @"New segment button in the player", nil).dependsOn = on;
    OVLAddNumber(@"segments.step_ms", OVLKindInt, 150, 1, 10000, page, help, @"Fine adjustment step", @"In milliseconds, for the arrows of the new segment panel.").dependsOn = @"segments.create_button";
}

#pragma mark - Identity and statistics

NSString *OVLSegmentsUserID(BOOL create) {
    NSString *s = OVLPrivateValue(kUserID);
    if ([s isKindOfClass:NSString.class] && s.length) return s;
    if (!create) return @"";
    s = OVLRandomToken(48);
    OVLSetPrivateValue(kUserID, s);
    return s;
}
BOOL OVLSegmentsSetUserID(NSString *userID) {
    NSString *s = [userID stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (s.length < 30) return NO; // the service refuses shorter ones
    OVLSetPrivateValue(kUserID, s);
    return YES;
}
BOOL OVLSegmentsIsServerAddress(NSString *address) {
    NSURL *url = OVLNetURL([address stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet], @"", nil);
    return url && url.path.length <= 1 && !url.query && !url.fragment && !url.user;
}
static NSURL *endpoint(NSString *path, NSDictionary *query) {
    NSString *server = [OVLString(@"segments.server") stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    return OVLNetURL(OVLSegmentsIsServerAddress(server) ? server : OVLSegmentsDefaultServer, path, query);
}

static double privateNumber(NSString *key) { id v = OVLPrivateValue(key); return [v isKindOfClass:NSNumber.class] ? MAX(0, [v doubleValue]) : 0; }
NSInteger OVLSegmentsSkipCount(void) { return (NSInteger)privateNumber(kCount); }
double OVLSegmentsSecondsSaved(void) { return privateNumber(kSaved); }
void OVLSegmentsSetSaved(NSInteger count, double seconds) { OVLSetPrivateValue(kCount, @(count)); OVLSetPrivateValue(kSaved, @(seconds)); }
void OVLSegmentsAddSaved(NSInteger count, double seconds) {
    OVLSegmentsSetSaved(OVLSegmentsSkipCount() + count, OVLSegmentsSecondsSaved() + MAX(0, seconds));
}

#pragma mark - API

static void onMain(dispatch_block_t block) { dispatch_async(dispatch_get_main_queue(), block); }
static NSString *jsonText(id value) {
    NSData *d = [NSJSONSerialization dataWithJSONObject:value options:0 error:NULL];
    return d ? [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] : @"[]";
}
static double numberIn(id array, NSUInteger i) {
    if (![array isKindOfClass:NSArray.class] || [array count] <= i || ![array[i] isKindOfClass:NSNumber.class]) return NAN;
    return [array[i] doubleValue];
}

static NSArray<OVLVideoSegment *> *parseSegments(id json, NSString *videoID) {
    NSMutableArray *out = [NSMutableArray new];
    if (![json isKindOfClass:NSArray.class]) return nil;
    for (NSDictionary *video in json) {
        // The answer covers every video whose hash shares the prefix.
        if (![video isKindOfClass:NSDictionary.class] || ![video[@"videoID"] isEqual:videoID] || ![video[@"segments"] isKindOfClass:NSArray.class]) continue;
        for (NSDictionary *s in video[@"segments"]) {
            if (![s isKindOfClass:NSDictionary.class] || ![s[@"category"] isKindOfClass:NSString.class] || ![s[@"UUID"] isKindOfClass:NSString.class]) continue;
            OVLSegmentKind *kind = [OVLSegmentKind named:s[@"category"]];
            double start = numberIn(s[@"segment"], 0), end = numberIn(s[@"segment"], 1);
            if (!kind || !(start >= 0) || !(kind.isHighlight ? end >= start : end > start)) continue;
            OVLVideoSegment *one = [OVLVideoSegment new];
            one.kind = kind; one.uuid = s[@"UUID"]; one.start = start; one.end = end;
            one.locked = [s[@"locked"] respondsToSelector:@selector(boolValue)] && [s[@"locked"] boolValue];
            [out addObject:one];
        }
    }
    return out;
}

void OVLSegmentsFetch(NSString *videoID, void (^done)(NSArray<OVLVideoSegment *> *, NSString *)) {
    char prefix[8];
    ovl_hash_prefix(videoID.UTF8String ?: "", 4, prefix);
    // All categories are requested every time, so changed settings apply at once and reveal nothing to the service.
    NSDictionary *query = @{@"categories": jsonText([OVLSegmentKind.all valueForKey:@"api"]), @"actionTypes": jsonText(@[@"skip", @"poi"])};
    OVLNetGet(endpoint([NSString stringWithFormat:@"/api/skipSegments/%s", prefix], query), 10, ^(NSInteger status, id json, NSString *text) {
        NSArray *found = status == 200 ? parseSegments(json, videoID) : status == 404 ? @[] : nil;
        onMain(^{ done(found, found ? nil : OVLNetProblem(status)); });
    });
}

void OVLSegmentsReportView(OVLVideoSegment *segment) {
    if (!segment.uuid.length) return;
    OVLNetPost(endpoint(@"/api/viewedVideoSponsorTime", @{@"UUID": segment.uuid}), nil, 10, ^(NSInteger status, id json, NSString *text) {});
}

// Moderation answers explain themselves, so show their text when there is one.
static NSString *explain(NSInteger status, NSString *text, NSString *duplicate) {
    if (status == 200) return nil;
    if (status == 409 && duplicate) return duplicate;
    if ((status == 400 || status == 403) && text.length && ![text containsString:@"<html"]) return text;
    return OVLNetProblem(status);
}

void OVLSegmentsVote(OVLVideoSegment *segment, BOOL up, OVLSegmentKind *newKind, void (^done)(NSString *)) {
    if (!segment.uuid.length) { done(@"This segment is not published."); return; }
    // The service accepts these values only as query items.
    NSMutableDictionary *query = [@{@"UUID": segment.uuid, @"userID": OVLSegmentsUserID(YES)} mutableCopy];
    if (newKind) query[@"category"] = newKind.api; else query[@"type"] = up ? @"1" : @"0";
    OVLNetPost(endpoint(@"/api/voteOnSponsorTime", query), nil, 15, ^(NSInteger status, id json, NSString *text) {
        onMain(^{ done(explain(status, text, nil)); });
    });
}

void OVLSegmentsSubmit(NSString *videoID, OVLSegmentKind *kind, double start, double end, double duration, void (^done)(NSString *)) {
    NSNumber *(^ms)(double) = ^(double v) { return @(round(v * 1000) / 1000); };
    NSDictionary *body = @{@"videoID": videoID, @"userID": OVLSegmentsUserID(YES), @"service": @"YouTube", @"userAgent": @"Overlook/0.1",
        @"videoDuration": ms(duration), @"segments": @[@{@"segment": @[ms(start), ms(end)], @"category": kind.api, @"actionType": @"skip"}]};
    OVLNetPost(endpoint(@"/api/skipSegments", nil), body, 20, ^(NSInteger status, id json, NSString *text) {
        onMain(^{ done(explain(status, text, @"This segment has already been submitted.")); });
    });
}

void OVLSegmentsStatistics(void (^done)(NSDictionary *)) {
    NSString *user = OVLSegmentsUserID(NO);
    if (!user.length) { done(nil); return; }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        char public[65];
        ovl_public_id(user.UTF8String, public);
        NSString *values = jsonText(@[@"userID", @"userName", @"reputation", @"segmentCount", @"ignoredSegmentCount", @"viewCount", @"minutesSaved"]);
        OVLNetGet(endpoint(@"/api/userInfo", @{@"publicUserID": @(public), @"values": values}), 10, ^(NSInteger status, id json, NSString *text) {
            NSDictionary *info = status == 200 && [json isKindOfClass:NSDictionary.class] ? json : nil;
            onMain(^{ done(info); });
        });
    });
}

void OVLSegmentsSetUserName(NSString *name, void (^done)(NSString *)) {
    OVLNetPost(endpoint(@"/api/setUsername", @{@"userID": OVLSegmentsUserID(YES), @"username": name}), nil, 15, ^(NSInteger status, id json, NSString *text) {
        onMain(^{ done(explain(status, text, nil)); });
    });
}

#pragma mark - Transfer between clients

static NSInteger sharedOption(ovl_seg_mode mode) { return mode == OVL_SEG_ONCE ? 3 : mode == OVL_SEG_AUTO ? 2 : mode == OVL_SEG_BUTTON ? 1 : mode == OVL_SEG_MARK ? 0 : -1; }

NSString *OVLSegmentsExport(void) {
    NSMutableArray *selections = [NSMutableArray new];
    NSMutableDictionary *bars = [NSMutableDictionary new];
    for (OVLSegmentKind *k in OVLSegmentKind.all) {
        if (k.mode != OVL_SEG_OFF) [selections addObject:@{@"name": k.api, @"option": @(sharedOption(k.mode))}];
        CGFloat r = 0, g = 0, b = 0, a = 1;
        [k.color getRed:&r green:&g blue:&b alpha:&a];
        bars[k.api] = @{@"color": [NSString stringWithFormat:@"#%02lX%02lX%02lX", lround(r * 255), lround(g * 255), lround(b * 255)], @"opacity": @(a)};
    }
    NSMutableDictionary *out = [@{@"categorySelections": selections, @"barTypes": bars, @"serverAddress": OVLString(@"segments.server"),
        @"dontShowNotice": @(!OVLBool(@"segments.notice")), @"showTimeWithSkips": @(OVLBool(@"segments.length_without")),
        @"minDuration": @(OVLFloat(@"segments.min_length")), @"trackViewCount": @(OVLBool(@"segments.report_views")), @"isVip": @NO,
        @"skipCount": @(OVLSegmentsSkipCount()), @"minutesSaved": @(OVLSegmentsSecondsSaved() / 60)} mutableCopy];
    NSString *user = OVLSegmentsUserID(NO);
    if (user.length) out[@"userID"] = user;
    NSData *data = [NSJSONSerialization dataWithJSONObject:out options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys error:NULL];
    return data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : @"";
}

NSString *OVLSegmentsImport(NSString *json) {
    NSData *data = [json dataUsingEncoding:NSUTF8StringEncoding];
    NSDictionary *source = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
    if (![source isKindOfClass:NSDictionary.class] || ![source[@"categorySelections"] isKindOfClass:NSArray.class]) return @"This is not a SponsorBlock settings text.";
    NSNumber *(^number)(NSString *) = ^NSNumber *(NSString *key) { return [source[key] isKindOfClass:NSNumber.class] ? source[key] : nil; };

    NSMutableDictionary<NSString *, NSNumber *> *options = [NSMutableDictionary new];
    for (NSDictionary *s in source[@"categorySelections"])
        if ([s isKindOfClass:NSDictionary.class] && [s[@"name"] isKindOfClass:NSString.class] && [s[@"option"] isKindOfClass:NSNumber.class]) options[s[@"name"]] = s[@"option"];
    NSDictionary *bars = [source[@"barTypes"] isKindOfClass:NSDictionary.class] ? source[@"barTypes"] : @{};
    for (OVLSegmentKind *k in OVLSegmentKind.all) {
        ovl_seg_mode mode = OVL_SEG_OFF; // clients leave disabled categories out
        if (options[k.api]) for (int m = OVL_SEG_MARK; m <= OVL_SEG_AUTO; m++) if (sharedOption(m) == options[k.api].integerValue) mode = m;
        if (k.isHighlight && mode == OVL_SEG_ONCE) mode = OVL_SEG_AUTO;
        OVLSet(k.modeKey, OVLSegmentModeValue(mode));
        NSDictionary *bar = [bars[k.api] isKindOfClass:NSDictionary.class] ? bars[k.api] : nil;
        NSString *color = [bar[@"color"] isKindOfClass:NSString.class] ? bar[@"color"] : nil;
        if (color.length != 7 || !colorFrom(color)) continue;
        double alpha = [bar[@"opacity"] isKindOfClass:NSNumber.class] ? [bar[@"opacity"] doubleValue] : kMarkAlpha;
        BOOL usual = !(alpha >= 0 && alpha <= 1) || fabs(alpha - kMarkAlpha) < 0.01;
        OVLSet(k.colorKey, usual ? color.uppercaseString : [NSString stringWithFormat:@"#%02lX%@", lround(alpha * 255), [color substringFromIndex:1].uppercaseString]);
    }
    if (number(@"dontShowNotice")) OVLSet(@"segments.notice", @(!number(@"dontShowNotice").boolValue));
    if (number(@"showTimeWithSkips")) OVLSet(@"segments.length_without", number(@"showTimeWithSkips"));
    if (number(@"trackViewCount")) OVLSet(@"segments.report_views", number(@"trackViewCount"));
    if (number(@"minDuration")) OVLSet(@"segments.min_length", number(@"minDuration"));
    NSString *server = source[@"serverAddress"];
    if ([server isKindOfClass:NSString.class] && OVLSegmentsIsServerAddress(server)) OVLSet(@"segments.server", server);
    if ([source[@"userID"] isKindOfClass:NSString.class]) OVLSegmentsSetUserID(source[@"userID"]);
    NSInteger count = number(@"skipCount") ? MAX(0, number(@"skipCount").integerValue) : OVLSegmentsSkipCount();
    double seconds = number(@"minutesSaved") ? MAX(0, number(@"minutesSaved").doubleValue * 60) : OVLSegmentsSecondsSaved();
    OVLSegmentsSetSaved(count, seconds);
    return nil;
}
