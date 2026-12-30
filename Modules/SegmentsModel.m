#import "SegmentsModel.h"
#import "NetClient.h"
#import "POYOSettings.h"

NSString *const POYOSegmentsDefaultServer = @"https://sponsor.ajay.app";
static NSString *const kUserID = @"segments.user", *const kCount = @"segments.count", *const kSaved = @"segments.seconds",
    *const kModerator = @"segments.moderator"; // {vip, at, server}
static const int kOpacity = 80; // percent
static const NSTimeInterval kModeratorKeep = 3 * 24 * 3600, kModeratorRetry = 3600;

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
static NSArray<NSString *> *modeValues(void) { return @[@"off", @"mark", @"button", @"once", @"auto"]; } // same order as poyo_seg_mode
NSString *POYOSegmentModeValue(poyo_seg_mode mode) { return modeValues()[mode]; }

// An opacity inside the text wins: it is there only until POYOSegmentsSplitColors has moved it.
static UIColor *colorFrom(NSString *text, NSInteger opacity) {
    uint32_t v = 0;
    int own = -1;
    if (!poyo_parse_color(text.UTF8String, &v, &own)) return nil;
    return [UIColor colorWithRed:(v >> 16 & 255) / 255.0 green:(v >> 8 & 255) / 255.0 blue:(v & 255) / 255.0 alpha:(own >= 0 ? own : opacity) / 100.0];
}

@implementation POYOSegmentKind { KindRow _row; }
- (instancetype)initWithRow:(KindRow)row { if ((self = [super init])) _row = row; return self; }
+ (NSArray<POYOSegmentKind *> *)all {
    static NSArray *all; static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableArray *a = [NSMutableArray new];
        for (size_t i = 0; i < sizeof kKinds / sizeof *kKinds; i++) [a addObject:[[POYOSegmentKind alloc] initWithRow:kKinds[i]]];
        all = a;
    });
    return all;
}
+ (POYOSegmentKind *)draft {
    static POYOSegmentKind *d; static dispatch_once_t once;
    dispatch_once(&once, ^{ d = [[POYOSegmentKind alloc] initWithRow:(KindRow){@"", @"New segment", @"", @"new segment", @"auto", @"#FFFFFFFF"}]; });
    return d;
}
+ (POYOSegmentKind *)named:(NSString *)api {
    for (POYOSegmentKind *k in self.all) if ([k.api isEqualToString:api]) return k;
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
- (NSString *)opacityKey { return [@"segments.opacity." stringByAppendingString:_row.api]; }
- (poyo_seg_mode)mode {
    NSUInteger i = [modeValues() indexOfObject:self.isDraft ? _row.mode : POYOString(self.modeKey)];
    return i == NSNotFound ? POYO_SEG_OFF : (poyo_seg_mode)i;
}
- (UIColor *)color {
    if (self.isDraft) return colorFrom(_row.color, 100);
    NSInteger opacity = POYOInt(self.opacityKey);
    return colorFrom(POYOString(self.colorKey), opacity) ?: colorFrom(_row.color, opacity);
}
@end

@implementation POYOVideoSegment
- (NSString *)timeText {
    char a[32], b[32];
    poyo_format_time(self.start, true, a, sizeof a);
    if (self.kind.isHighlight) return @(a);
    return [NSString stringWithFormat:@"%s – %s", a, poyo_format_time(self.end, true, b, sizeof b)];
}
@end

#pragma mark - Settings

void POYOSegmentsRegisterSettings(void) {
    NSString *page = POYOPageSegments, *on = @"segments.enabled";
    POYOAddBool(on, YES, page, nil, @"Skip segments", @"Uses times that viewers submit to SponsorBlock. Only the first four characters of a hash of the video ID are sent.");

    NSArray *titles = @[@"Off", @"Only mark it", @"Ask with a button", @"Skip the first time", @"Skip every time"];
    for (POYOSegmentKind *k in POYOSegmentKind.all) {
        NSArray *values = modeValues(), *names = titles;
        NSString *def = nil, *color = nil;
        for (size_t i = 0; i < sizeof kKinds / sizeof *kKinds; i++) if ([kKinds[i].api isEqualToString:k.api]) { def = kKinds[i].mode; color = kKinds[i].color; }
        if (k.isHighlight) { // happens once per video anyway
            values = @[@"off", @"mark", @"button", @"auto"];
            names = @[@"Off", @"Only mark it", @"Ask with a button", @"Jump there when the video opens"];
        }
        POYOAddChoice(k.modeKey, def, values, names, page, @"Categories", k.title, k.detail).dependsOn = on;
        POYOAddString(k.colorKey, POYOKindColor, color, page, @"Colors", k.title, nil).dependsOn = on;
        POYOAddNumber(k.opacityKey, POYOKindInt, kOpacity, 0, 100, page, @"Mark opacity in percent", k.title, nil).dependsOn = on;
    }

    NSString *look = @"Skip button";
    POYOAddBool(@"segments.autohide", YES, page, look, @"Hide the button after a while", @"It comes back together with the player controls.").dependsOn = on;
    POYOAddNumber(@"segments.autohide_seconds", POYOKindInt, 4, 1, 10, page, look, @"Seconds until it hides", @"Also used for the highlight button.").dependsOn = @"segments.autohide";
    POYOAddBool(@"segments.compact", NO, page, look, @"Short label", @"Says only “Skip”.").dependsOn = on;
    POYOAddBool(@"segments.square", NO, page, look, @"Square corners", nil).dependsOn = on;

    NSString *notice = @"After an automatic skip";
    POYOAddBool(@"segments.notice", YES, page, notice, @"Offer to undo", @"Shows what was skipped. Tap it to go back.").dependsOn = on;
    POYOAddNumber(@"segments.notice_seconds", POYOKindInt, 4, 1, 10, page, notice, @"Seconds to show it", nil).dependsOn = @"segments.notice";

    NSString *general = @"General";
    POYOAddBool(@"segments.length_without", NO, page, general, @"Show length without segments", @"Added after the video length.").dependsOn = on;
    POYOAddNumber(@"segments.min_length", POYOKindFloat, 0, 0, 600, page, general, @"Ignore segments shorter than", @"In seconds.").dependsOn = on;
    POYOAddBool(@"segments.report_views", YES, page, general, @"Count skips for contributors", @"Tells the service that a segment was skipped, without saying by whom.").dependsOn = on;
    POYOAddBool(@"segments.error_notice", YES, page, general, @"Tell me when the service fails", nil).dependsOn = on;
    POYOAddString(@"segments.server", POYOKindString, POYOSegmentsDefaultServer, page, general, @"Service address", @"An https address without a path.").dependsOn = on;

    NSString *help = @"Contributing";
    POYOAddBool(@"segments.vote_button", NO, page, help, @"Voting button in the player", nil).dependsOn = on;
    POYOAddBool(@"segments.create_button", NO, page, help, @"New segment button in the player", @"Marks a part of the video, or its highlight, and submits it.").dependsOn = on;
    POYOAddNumber(@"segments.step_ms", POYOKindInt, 150, 1, 10000, page, help, @"Fine adjustment step", @"In milliseconds, for the arrows of the new segment panel.").dependsOn = @"segments.create_button";
}

void POYOSegmentsSplitColors(void) {
    for (POYOSegmentKind *k in POYOSegmentKind.all) {
        uint32_t rgb = 0;
        int percent = -1;
        if (!poyo_parse_color(POYOString(k.colorKey).UTF8String, &rgb, &percent) || percent < 0) continue;
        // A visible settings page redraws the other rows after each change, but not the changed one if it is a slider or a colour
        // well. So the opacity goes first, for the slider to be right, and once more, for the colour.
        POYOSet(k.opacityKey, @(percent));
        POYOSet(k.colorKey, [NSString stringWithFormat:@"#%06X", rgb]);
        POYOSet(k.opacityKey, @(percent));
    }
}

#pragma mark - Identity and statistics

NSString *POYOSegmentsUserID(BOOL create) {
    NSString *s = POYOPrivateValue(kUserID);
    if ([s isKindOfClass:NSString.class] && s.length) return s;
    if (!create) return @"";
    s = POYORandomToken(48);
    POYOSetPrivateValue(kUserID, s);
    return s;
}
BOOL POYOSegmentsSetUserID(NSString *userID) {
    NSString *s = [userID stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (s.length < 30) return NO; // the service refuses shorter ones
    if (![s isEqualToString:POYOSegmentsUserID(NO)]) POYOSetPrivateValue(kModerator, nil);
    POYOSetPrivateValue(kUserID, s);
    return YES;
}
BOOL POYOSegmentsIsServerAddress(NSString *address) {
    NSURL *url = POYONetURL([address stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet], @"", nil);
    return url && url.path.length <= 1 && !url.query && !url.fragment && !url.user;
}
static NSString *serverInUse(void) {
    NSString *server = [POYOString(@"segments.server") stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    return POYOSegmentsIsServerAddress(server) ? server : POYOSegmentsDefaultServer;
}
static NSURL *endpoint(NSString *path, NSDictionary *query) { return POYONetURL(serverInUse(), path, query); }

static double privateNumber(NSString *key) { id v = POYOPrivateValue(key); return [v isKindOfClass:NSNumber.class] ? MAX(0, [v doubleValue]) : 0; }
NSInteger POYOSegmentsSkipCount(void) { return (NSInteger)privateNumber(kCount); }
double POYOSegmentsSecondsSaved(void) { return privateNumber(kSaved); }
void POYOSegmentsSetSaved(NSInteger count, double seconds) { POYOSetPrivateValue(kCount, @(count)); POYOSetPrivateValue(kSaved, @(seconds)); }
void POYOSegmentsAddSaved(NSInteger count, double seconds) {
    POYOSegmentsSetSaved(POYOSegmentsSkipCount() + count, POYOSegmentsSecondsSaved() + MAX(0, seconds));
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

static NSArray<POYOVideoSegment *> *parseSegments(id json, NSString *videoID) {
    NSMutableArray *out = [NSMutableArray new];
    if (![json isKindOfClass:NSArray.class]) return nil;
    for (NSDictionary *video in json) {
        // The answer covers every video whose hash shares the prefix.
        if (![video isKindOfClass:NSDictionary.class] || ![video[@"videoID"] isEqual:videoID] || ![video[@"segments"] isKindOfClass:NSArray.class]) continue;
        for (NSDictionary *s in video[@"segments"]) {
            if (![s isKindOfClass:NSDictionary.class] || ![s[@"category"] isKindOfClass:NSString.class] || ![s[@"UUID"] isKindOfClass:NSString.class]) continue;
            POYOSegmentKind *kind = [POYOSegmentKind named:s[@"category"]];
            double start = numberIn(s[@"segment"], 0), end = numberIn(s[@"segment"], 1);
            if (!kind || !(start >= 0) || !(kind.isHighlight ? end >= start : end > start)) continue;
            POYOVideoSegment *one = [POYOVideoSegment new];
            one.kind = kind; one.uuid = s[@"UUID"]; one.start = start; one.end = end;
            one.locked = [s[@"locked"] respondsToSelector:@selector(boolValue)] && [s[@"locked"] boolValue];
            [out addObject:one];
        }
    }
    return out;
}

void POYOSegmentsFetch(NSString *videoID, void (^done)(NSArray<POYOVideoSegment *> *, NSString *)) {
    char prefix[8];
    poyo_hash_prefix(videoID.UTF8String ?: "", 4, prefix);
    // All categories are requested every time, so changed settings apply at once and reveal nothing to the service.
    NSDictionary *query = @{@"categories": jsonText([POYOSegmentKind.all valueForKey:@"api"]), @"actionTypes": jsonText(@[@"skip", @"poi"])};
    POYONetGet(endpoint([NSString stringWithFormat:@"/api/skipSegments/%s", prefix], query), 10, ^(NSInteger status, id json, NSString *text) {
        NSArray *found = status == 200 ? parseSegments(json, videoID) : status == 404 ? @[] : nil;
        onMain(^{ done(found, found ? nil : POYONetProblem(status)); });
    });
}

void POYOSegmentsReportView(POYOVideoSegment *segment) {
    if (!segment.uuid.length) return;
    POYONetPost(endpoint(@"/api/viewedVideoSponsorTime", @{@"UUID": segment.uuid}), nil, 10, ^(NSInteger status, id json, NSString *text) {});
}

// Moderation answers explain themselves, so show their text when there is one.
static NSString *explain(NSInteger status, NSString *text, NSString *duplicate) {
    if (status == 200) return nil;
    if (status == 409 && duplicate) return duplicate;
    if ((status == 400 || status == 403) && text.length && ![text containsString:@"<html"]) return text;
    return POYONetProblem(status);
}

void POYOSegmentsVote(POYOVideoSegment *segment, BOOL up, POYOSegmentKind *newKind, void (^done)(NSString *)) {
    if (!segment.uuid.length) { done(@"This segment is not published."); return; }
    // The service accepts these values only as query items.
    NSMutableDictionary *query = [@{@"UUID": segment.uuid, @"userID": POYOSegmentsUserID(YES)} mutableCopy];
    if (newKind) query[@"category"] = newKind.api; else query[@"type"] = up ? @"1" : @"0";
    POYONetPost(endpoint(@"/api/voteOnSponsorTime", query), nil, 15, ^(NSInteger status, id json, NSString *text) {
        onMain(^{ done(explain(status, text, nil)); });
    });
}

void POYOSegmentsSubmit(NSString *videoID, POYOSegmentKind *kind, double start, double end, double duration, void (^done)(NSString *)) {
    NSNumber *(^ms)(double) = ^(double v) { return @(round(v * 1000) / 1000); };
    if (kind.isHighlight) end = start; // the service insists on it
    NSDictionary *body = @{@"videoID": videoID, @"userID": POYOSegmentsUserID(YES), @"service": @"YouTube", @"userAgent": @"PoyoTube/0.1",
        @"videoDuration": ms(duration), @"segments": @[@{@"segment": @[ms(start), ms(end)], @"category": kind.api, @"actionType": kind.isHighlight ? @"poi" : @"skip"}]};
    POYONetPost(endpoint(@"/api/skipSegments", nil), body, 20, ^(NSInteger status, id json, NSString *text) {
        onMain(^{ done(explain(status, text, @"This segment has already been submitted.")); });
    });
}

// Stores what an answer says about being a moderator. NO if it says nothing. Any thread.
static BOOL noteModerator(id json, NSString *user, NSString *server) {
    NSNumber *vip = [json isKindOfClass:NSDictionary.class] ? json[@"vip"] : nil;
    if (![vip isKindOfClass:NSNumber.class]) return NO;
    BOOL yes = vip.boolValue;
    onMain(^{ // the ID or the server may have been replaced meanwhile
        if ([user isEqualToString:POYOSegmentsUserID(NO)] && [server isEqualToString:serverInUse()])
            POYOSetPrivateValue(kModerator, @{@"vip": @(yes), @"at": @(NSDate.date.timeIntervalSince1970), @"server": server});
    });
    return YES;
}

void POYOSegmentsStatistics(void (^done)(NSDictionary *)) {
    NSString *user = POYOSegmentsUserID(NO), *server = serverInUse();
    if (!user.length) { done(nil); return; }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        char public[65];
        poyo_public_id(user.UTF8String, public);
        NSString *values = jsonText(@[@"userID", @"userName", @"reputation", @"segmentCount", @"ignoredSegmentCount", @"viewCount", @"minutesSaved", @"vip"]);
        POYONetGet(POYONetURL(server, @"/api/userInfo", @{@"publicUserID": @(public), @"values": values}), 10, ^(NSInteger status, id json, NSString *text) {
            NSDictionary *info = status == 200 && [json isKindOfClass:NSDictionary.class] ? json : nil;
            noteModerator(info, user, server); // before done, which shows it
            onMain(^{ done(info); });
        });
    });
}

// The last answer, if it came from the server in use.
static NSDictionary *moderatorAnswer(void) {
    NSDictionary *d = POYOPrivateValue(kModerator);
    return [d isKindOfClass:NSDictionary.class] && [d[@"server"] isEqual:serverInUse()] && [d[@"vip"] isKindOfClass:NSNumber.class] && [d[@"at"] isKindOfClass:NSNumber.class] ? d : nil;
}
BOOL POYOSegmentsIsModerator(void) { return POYOSegmentsUserID(NO).length && [moderatorAnswer()[@"vip"] boolValue]; }

void POYOSegmentsCheckModerator(void) {
    static NSString *askedAbout; static NSTimeInterval askedAt;
    NSString *user = POYOSegmentsUserID(NO), *server = serverInUse();
    if (!user.length) return; // nobody can be a moderator without ever having contributed
    NSDictionary *last = moderatorAnswer();
    if (!poyo_check_due(last ? [last[@"at"] doubleValue] : -1, NSDate.date.timeIntervalSince1970, kModeratorKeep)) return;
    // After a failure, do not ask again with every video.
    NSString *about = [NSString stringWithFormat:@"%@ %@", server, user];
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    if ([about isEqualToString:askedAbout] && now - askedAt < kModeratorRetry) return;
    askedAbout = about; askedAt = now;

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        char public[65];
        poyo_public_id(user.UTF8String, public);
        // The public name is enough for this question. Only a server that does not answer it that way is asked with the ID
        // itself, which it receives with every vote anyway.
        POYONetGet(POYONetURL(server, @"/api/userInfo", @{@"publicUserID": @(public), @"values": jsonText(@[@"vip"])}), 10, ^(NSInteger status, id json, NSString *text) {
            if ((status == 200 && noteModerator(json, user, server)) || (status != 200 && status != 400 && status != 404)) return;
            POYONetGet(POYONetURL(server, @"/api/isUserVIP", @{@"userID": user}), 10, ^(NSInteger second, id answer, NSString *t) { if (second == 200) noteModerator(answer, user, server); });
        });
    });
}

void POYOSegmentsSetUserName(NSString *name, void (^done)(NSString *)) {
    POYONetPost(endpoint(@"/api/setUsername", @{@"userID": POYOSegmentsUserID(YES), @"username": name}), nil, 15, ^(NSInteger status, id json, NSString *text) {
        onMain(^{ done(explain(status, text, nil)); });
    });
}

#pragma mark - Transfer between clients

static NSInteger sharedOption(poyo_seg_mode mode) { return mode == POYO_SEG_ONCE ? 3 : mode == POYO_SEG_AUTO ? 2 : mode == POYO_SEG_BUTTON ? 1 : mode == POYO_SEG_MARK ? 0 : -1; }

NSString *POYOSegmentsExport(void) {
    NSMutableArray *selections = [NSMutableArray new];
    NSMutableDictionary *bars = [NSMutableDictionary new];
    for (POYOSegmentKind *k in POYOSegmentKind.all) {
        if (k.mode != POYO_SEG_OFF) [selections addObject:@{@"name": k.api, @"option": @(sharedOption(k.mode))}];
        CGFloat r = 0, g = 0, b = 0, a = 1;
        [k.color getRed:&r green:&g blue:&b alpha:&a];
        bars[k.api] = @{@"color": [NSString stringWithFormat:@"#%02lX%02lX%02lX", lround(r * 255), lround(g * 255), lround(b * 255)], @"opacity": @(a)};
    }
    NSMutableDictionary *out = [@{@"categorySelections": selections, @"barTypes": bars, @"serverAddress": POYOString(@"segments.server"),
        @"dontShowNotice": @(!POYOBool(@"segments.notice")), @"showTimeWithSkips": @(POYOBool(@"segments.length_without")),
        @"minDuration": @(POYOFloat(@"segments.min_length")), @"trackViewCount": @(POYOBool(@"segments.report_views")), @"isVip": @(POYOSegmentsIsModerator()),
        @"skipCount": @(POYOSegmentsSkipCount()), @"minutesSaved": @(POYOSegmentsSecondsSaved() / 60)} mutableCopy];
    NSString *user = POYOSegmentsUserID(NO);
    if (user.length) out[@"userID"] = user;
    NSData *data = [NSJSONSerialization dataWithJSONObject:out options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys error:NULL];
    return data ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : @"";
}

NSString *POYOSegmentsImport(NSString *json) {
    NSData *data = [json dataUsingEncoding:NSUTF8StringEncoding];
    NSDictionary *source = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
    if (![source isKindOfClass:NSDictionary.class] || ![source[@"categorySelections"] isKindOfClass:NSArray.class]) return @"This is not a SponsorBlock settings text.";
    NSNumber *(^number)(NSString *) = ^NSNumber *(NSString *key) { return [source[key] isKindOfClass:NSNumber.class] ? source[key] : nil; };

    NSMutableDictionary<NSString *, NSNumber *> *options = [NSMutableDictionary new];
    for (NSDictionary *s in source[@"categorySelections"])
        if ([s isKindOfClass:NSDictionary.class] && [s[@"name"] isKindOfClass:NSString.class] && [s[@"option"] isKindOfClass:NSNumber.class]) options[s[@"name"]] = s[@"option"];
    NSDictionary *bars = [source[@"barTypes"] isKindOfClass:NSDictionary.class] ? source[@"barTypes"] : @{};
    for (POYOSegmentKind *k in POYOSegmentKind.all) {
        poyo_seg_mode mode = POYO_SEG_OFF; // clients leave disabled categories out
        if (options[k.api]) for (int m = POYO_SEG_MARK; m <= POYO_SEG_AUTO; m++) if (sharedOption(m) == options[k.api].integerValue) mode = m;
        if (k.isHighlight && mode == POYO_SEG_ONCE) mode = POYO_SEG_AUTO;
        POYOSet(k.modeKey, POYOSegmentModeValue(mode));
        NSDictionary *bar = [bars[k.api] isKindOfClass:NSDictionary.class] ? bars[k.api] : nil;
        NSString *color = [bar[@"color"] isKindOfClass:NSString.class] ? bar[@"color"] : nil;
        if (color.length != 7 || !colorFrom(color, 100)) continue;
        double alpha = [bar[@"opacity"] isKindOfClass:NSNumber.class] ? [bar[@"opacity"] doubleValue] : -1;
        POYOSet(k.colorKey, color.uppercaseString);
        POYOSet(k.opacityKey, alpha >= 0 && alpha <= 1 ? @(lround(alpha * 100)) : nil);
    }
    if (number(@"dontShowNotice")) POYOSet(@"segments.notice", @(!number(@"dontShowNotice").boolValue));
    if (number(@"showTimeWithSkips")) POYOSet(@"segments.length_without", number(@"showTimeWithSkips"));
    if (number(@"trackViewCount")) POYOSet(@"segments.report_views", number(@"trackViewCount"));
    if (number(@"minDuration")) POYOSet(@"segments.min_length", number(@"minDuration"));
    NSString *server = source[@"serverAddress"];
    if ([server isKindOfClass:NSString.class] && POYOSegmentsIsServerAddress(server)) POYOSet(@"segments.server", server);
    if ([source[@"userID"] isKindOfClass:NSString.class]) POYOSegmentsSetUserID(source[@"userID"]);
    NSInteger count = number(@"skipCount") ? MAX(0, number(@"skipCount").integerValue) : POYOSegmentsSkipCount();
    double seconds = number(@"minutesSaved") ? MAX(0, number(@"minutesSaved").doubleValue * 60) : POYOSegmentsSecondsSaved();
    POYOSegmentsSetSaved(count, seconds);
    return nil;
}
