// Hides videos whose title, channel or details contain a word or phrase chosen by the user.
#import "LayoutItem.h"
#import "POYOPlayer.h"
#import <os/lock.h>

static NSString *const kPhrases = @"layout.keywords.phrases";

@interface POYOKeyword : NSObject
@property (nonatomic, copy) NSString *text; // lowercase
@property (nonatomic) BOOL wholeWord;
@end
@implementation POYOKeyword
@end

// Thai, Lao, Tibetan, Burmese, Khmer, Japanese and Chinese are written without spaces, so short phrases are meaningful.
static BOOL hasUnspacedScript(NSString *s) {
    for (NSUInteger i = 0; i < s.length; i++) {
        unichar c = [s characterAtIndex:i];
        if ((c >= 0x0E00 && c <= 0x109F) || (c >= 0x1780 && c <= 0x17FF) || (c >= 0x3040 && c <= 0x30FF) || (c >= 0x3400 && c <= 0x9FFF)) return YES;
    }
    return NO;
}

static NSArray<POYOKeyword *> *parse(NSMutableArray<NSString *> *tooShort) {
    NSMutableArray *out = [NSMutableArray new];
    for (NSString *line in POYOLines(kPhrases)) {
        POYOKeyword *k = [POYOKeyword new];
        k.wholeWord = line.length > 2 && [line hasPrefix:@"\""] && [line hasSuffix:@"\""];
        k.text = (k.wholeWord ? [line substringWithRange:NSMakeRange(1, line.length - 2)] : line).lowercaseString;
        if (k.wholeWord || k.text.length >= 3 || hasUnspacedScript(k.text)) [out addObject:k];
        else [tooShort addObject:line];
    }
    return out;
}

static BOOL isLetterAt(NSString *s, NSInteger i) {
    return i >= 0 && i < (NSInteger)s.length && [NSCharacterSet.letterCharacterSet characterIsMember:[s characterAtIndex:(NSUInteger)i]];
}

static BOOL matches(POYOKeyword *k, NSString *lowercased) {
    NSRange left = NSMakeRange(0, lowercased.length);
    while (left.length) {
        NSRange hit = [lowercased rangeOfString:k.text options:NSLiteralSearch range:left];
        if (hit.location == NSNotFound) return NO;
        if (!k.wholeWord || (!isLetterAt(lowercased, (NSInteger)hit.location - 1) && !isLetterAt(lowercased, (NSInteger)NSMaxRange(hit)))) return YES;
        left = NSMakeRange(hit.location + 1, lowercased.length - hit.location - 1);
    }
    return NO;
}

static os_unfair_lock gLock = OS_UNFAIR_LOCK_INIT;
static NSArray<POYOKeyword *> *gKeywords;
static NSUInteger gJudged, gHidden;
static CFAbsoluteTime gPausedUntil;

// A phrase that also occurs in something every video carries would empty the app. If nearly a whole batch is
// rejected, filtering rests for a minute and says why.
static BOOL tally(BOOL hidden, NSString *phrase) {
    enum { kBatch = 50, kTooMany = 48 };
    os_unfair_lock_lock(&gLock);
    gJudged++; gHidden += hidden;
    BOOL tooBroad = gHidden >= kTooMany;
    if (tooBroad) gPausedUntil = CFAbsoluteTimeGetCurrent() + 60;
    if (tooBroad || gJudged >= kBatch) gJudged = gHidden = 0;
    os_unfair_lock_unlock(&gLock);
    if (tooBroad) POYOToast([NSString stringWithFormat:@"\u201C%@\u201D hides almost every video. Keyword filtering is paused for a minute.", phrase]);
    return hidden && !tooBroad;
}

static BOOL rejects(POYOLayoutItem *item) {
    // Rows were judged before layout. Only cards inside a shelf reach this point as parts.
    if (item.scope == POYOScopeMenu || (item.scope == POYOScopePart && (item.isOutermost || !item.templateRoot))) return NO;
    os_unfair_lock_lock(&gLock);
    if (!gKeywords) gKeywords = parse(nil);
    NSArray<POYOKeyword *> *keywords = gKeywords;
    BOOL paused = CFAbsoluteTimeGetCurrent() < gPausedUntil;
    os_unfair_lock_unlock(&gLock);
    if (!keywords.count) return NO;
    NSString *words = item.words.lowercaseString; // read even while paused, so that the engine does not reuse this verdict
    if (!words.length || paused) return NO;
    for (POYOKeyword *k in keywords) if (matches(k, words)) return tally(YES, k.text);
    return tally(NO, nil);
}

%ctor {
    NSString *page = POYOPageFeed, *section = @"Keywords";
    POYOAddBool(@"layout.keywords.home", NO, page, section, @"Filter Home", @"Also applies to suggestions under a video.");
    POYOAddBool(@"layout.keywords.subscriptions", NO, page, section, @"Filter Subscriptions", nil);
    POYOAddBool(@"layout.keywords.search", NO, page, section, @"Filter search results", @"Searching for one of your own keywords can return nothing.");
    POYOAddString(kPhrases, POYOKindString, @"", page, section, @"Words and phrases",
        @"One per line; capitals do not matter. Put a phrase in double quotes to match whole words only, so \"cat\" leaves \u201Ceducation\u201D alone. Without quotes, use at least 3 letters.");

    NSMutableArray *names = [POYOVideoRowNames() mutableCopy];
    [names addObjectsFromArray:@[@"inline_shorts", @"shorts_video_cell", @"shorts_lockup_cell", @"shorts_pivot_item"]];
    BOOL (^test)(POYOLayoutItem *) = ^BOOL(POYOLayoutItem *item) { return rejects(item); };
    POYOLayoutHideIf(@"layout.keywords.home", POYOSurfaceHome | POYOSurfaceWatch | POYOSurfaceOther, names, test);
    POYOLayoutHideIf(@"layout.keywords.subscriptions", POYOSurfaceSubscriptions, names, test);
    POYOLayoutHideIf(@"layout.keywords.search", POYOSurfaceSearch, names, test);

    [NSNotificationCenter.defaultCenter addObserverForName:POYOSettingChanged object:nil queue:nil usingBlock:^(NSNotification *n) {
        if (![n.userInfo[@"key"] isEqual:kPhrases]) return;
        NSMutableArray *tooShort = [NSMutableArray new];
        NSArray *parsed = parse(tooShort);
        os_unfair_lock_lock(&gLock);
        gKeywords = parsed; gJudged = gHidden = 0; gPausedUntil = 0;
        os_unfair_lock_unlock(&gLock);
        if (tooShort.count) POYOToast([NSString stringWithFormat:@"Too short, so ignored: %@", [tooShort componentsJoinedByString:@", "]]);
    }];
}
