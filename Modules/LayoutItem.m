#import "LayoutItem.h"
#import <stdatomic.h>

#pragma mark Reading serialized elements

// Elements arrive as protocol buffers whose schema is not available here. The wire format is enough to list
// their strings: a length-delimited field is either text or a nested message.
typedef void (^StringSink)(const uint8_t *bytes, size_t length, int depth);

static BOOL readVarint(const uint8_t **cursor, const uint8_t *end, uint64_t *out) {
    uint64_t value = 0;
    for (int shift = 0; shift < 64 && *cursor < end; shift += 7) {
        uint8_t b = *(*cursor)++;
        value |= (uint64_t)(b & 0x7F) << shift;
        if (!(b & 0x80)) { *out = value; return YES; }
    }
    return NO;
}

// Moves past one field. For length-delimited fields, body and size describe the contents.
static BOOL nextField(const uint8_t **cursor, const uint8_t *end, const uint8_t **body, size_t *size) {
    uint64_t tag, n = 0;
    *body = NULL;
    if (!readVarint(cursor, end, &tag) || !(tag >> 3)) return NO;
    switch (tag & 7) {
        case 0: return readVarint(cursor, end, &n);
        case 1: n = 8; break;
        case 5: n = 4; break;
        case 2:
            if (!readVarint(cursor, end, &n)) return NO;
            *body = *cursor; *size = (size_t)n;
            break;
        default: return NO;
    }
    if (n > (uint64_t)(end - *cursor)) return NO;
    *cursor += n;
    return YES;
}

static BOOL isMessage(const uint8_t *p, size_t n) {
    const uint8_t *end = p + n, *body; size_t size;
    while (p < end) if (!nextField(&p, end, &body, &size)) return NO;
    return YES;
}

static BOOL isText(const uint8_t *p, size_t n) {
    if (!n) return NO;
    // A message holding one long string can consist of printable bytes only; its length byte gives it away.
    if (n > 2 && (p[0] & 7) == 2 && p[1] == n - 2) return NO;
    for (size_t i = 0; i < n;) {
        uint8_t b = p[i];
        size_t more = b < 0x80 ? 0 : b >= 0xC2 && b <= 0xDF ? 1 : (b & 0xF0) == 0xE0 ? 2 : b >= 0xF0 && b <= 0xF4 ? 3 : n;
        if (more >= n - i || b == 0x7F || (b < 0x20 && b != '\n' && b != '\t' && b != '\r')) return NO;
        for (size_t k = 1; k <= more; k++) if ((p[i + k] & 0xC0) != 0x80) return NO;
        i += more + 1;
    }
    return YES;
}

static void walk(const uint8_t *p, const uint8_t *end, int depth, StringSink sink) {
    const uint8_t *body; size_t size = 0;
    while (p < end && nextField(&p, end, &body, &size)) {
        if (!body || !size) continue;
        if (isText(body, size)) sink(body, size, depth);
        else if (depth < 64 && isMessage(body, size)) walk(body, body + size, depth + 1, sink);
    }
}

static void eachString(NSData *data, StringSink sink) {
    const uint8_t *p = data.bytes, *end = p + data.length;
    if (!data.length) return;
    if (isMessage(p, data.length)) { walk(p, end, 0, sink); return; }
    // Unknown encoding: settle for runs of printable ASCII.
    for (const uint8_t *start = p; p <= end; p++) {
        if (p < end && *p >= 0x20 && *p < 0x7F) continue;
        if (p - start >= 4) sink(start, (size_t)(p - start), 0);
        start = p + 1;
    }
}

static NSString *stringFrom(const uint8_t *p, size_t n) {
    return [[NSString alloc] initWithBytes:p length:n encoding:NSUTF8StringEncoding];
}

#pragma mark Helpers

static BOOL containsAny(NSString *text, NSArray<NSString *> *needles) {
    if (!text.length) return NO;
    for (NSString *n in needles) if ([text containsString:n]) return YES;
    return NO;
}

NSString *POYOTemplateName(NSString *text) {
    NSRange dot = text ? [text rangeOfString:@".eml"] : NSMakeRange(NSNotFound, 0);
    if (dot.location == NSNotFound) return nil;
    NSUInteger start = dot.location;
    while (start > 0) {
        unichar c = [text characterAtIndex:start - 1];
        if (!(c == '_' || c == '-' || c == '.' || (c < 128 && isalnum(c)))) break;
        start--;
    }
    return start == dot.location ? nil : [text substringWithRange:NSMakeRange(start, NSMaxRange(dot) - start)];
}

NSArray<NSString *> *POYOLines(NSString *key) {
    NSMutableArray *out = [NSMutableArray new];
    for (NSString *line in [POYOString(key) componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]) {
        NSString *t = [line stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        if (t.length) [out addObject:t];
    }
    return out;
}

static _Atomic(NSUInteger) gGeneration = 1;
NSUInteger POYOLayoutGeneration(void) { return atomic_load(&gGeneration); }
__attribute__((constructor)) static void watchSettings(void) {
    [NSNotificationCenter.defaultCenter addObserverForName:POYOSettingChanged object:nil queue:nil usingBlock:^(NSNotification *n) {
        atomic_fetch_add(&gGeneration, 1);
    }];
}

NSArray<NSString *> *POYOVideoRowNames(void) {
    static NSArray *names; static dispatch_once_t once;
    // "video_with_context" also covers the home_, search_ and related_ variants.
    dispatch_once(&once, ^{ names = @[@"video_with_context", @"video_lockup_with_attachment", @"compact_video", @"video_card", @"grid_video"]; });
    return names;
}

#pragma mark Item

@implementation POYOLayoutItem {
    NSData *_payload;
    NSArray *_strings;
    NSString *_words, *_late;
    BOOL _askedLate;
}

- (instancetype)initWithPayload:(NSData *)payload {
    if ((self = [super init])) {
        _payload = payload;
        // Nested templates are listed too, so the item's own name is the one closest to the root.
        __block int best = INT_MAX;
        __block NSString *name = nil;
        eachString(payload ?: [NSData data], ^(const uint8_t *p, size_t n, int depth) {
            if (depth >= best || !memmem(p, n, ".eml", 4)) return;
            NSString *found = POYOTemplateName(stringFrom(p, n));
            if (found) { best = depth; name = found; }
        });
        self.identifier = name ?: @"";
        self.path = self.identifier;
        _templateRoot = YES;
    }
    return self;
}

// Only rules written by other modules read this, so it is built when first needed. Parts are judged by name there,
// because dumping every node's element while scrolling would be far too slow.
- (NSString *)text {
    if (super.text) return super.text;
    if (_scope == POYOScopePart) return @"";
    NSMutableOrderedSet *parts = [NSMutableOrderedSet new];
    for (NSString *s in self.strings) if (s.length <= 200) [parts addObject:s];
    super.text = [parts.array componentsJoinedByString:@"\n"];
    return super.text;
}

// An element dump looks like: title { text: "caf\303\251" }. Returns the quoted values, so that field names never count as content.
static NSArray<NSString *> *quotedStrings(NSString *dump) {
    NSMutableArray *out = [NSMutableArray new];
    NSMutableData *value = nil;
    const char *p = dump.UTF8String;
    for (; p && *p; p++) {
        if (*p == '"') {
            NSString *s = value.length ? stringFrom(value.bytes, value.length) : nil;
            if (s) [out addObject:s];
            value = value ? nil : [NSMutableData new];
            continue;
        }
        if (!value) continue;
        char c = *p;
        if (c == '\\' && p[1]) {
            c = *++p;
            if (c >= '0' && c <= '7') {
                int code = c - '0';
                for (int digits = 1; digits < 3 && p[1] >= '0' && p[1] <= '7'; digits++) code = code * 8 + (*++p - '0');
                c = (char)code;
            } else if (c == 'n' || c == 'r' || c == 't') c = ' ';
        }
        [value appendBytes:&c length:1];
    }
    return out;
}

- (NSArray<NSString *> *)strings {
    if (_strings) return _strings;
    if (_scope == POYOScopePart) return _strings = quotedStrings([self late]);
    NSMutableArray *out = [NSMutableArray new];
    eachString(_payload ?: [NSData data], ^(const uint8_t *p, size_t n, int depth) {
        NSString *s = stringFrom(p, n);
        if (s) [out addObject:s];
    });
    return _strings = out;
}

// Links, asset names and opaque identifiers would otherwise match short keywords by accident.
static BOOL isReadable(NSString *s) {
    if ([s containsString:@"://"] || [s containsString:@".eml"]) return NO;
    if ([s rangeOfCharacterFromSet:NSCharacterSet.whitespaceCharacterSet].location != NSNotFound) return YES;
    if (s.length > 40 || [s containsString:@"_"] || [s containsString:@"/"] || [s containsString:@"="]) return NO;
    BOOL upper = NO, lower = NO, digit = NO;
    for (NSUInteger i = 0; i < s.length; i++) {
        unichar c = [s characterAtIndex:i];
        upper |= c >= 'A' && c <= 'Z'; lower |= c >= 'a' && c <= 'z'; digit |= c >= '0' && c <= '9';
    }
    return s.length < 8 || !(upper && lower && digit);
}

- (NSString *)late {
    if (!_askedLate) { _askedLate = YES; _late = _lateText ? _lateText() : nil; }
    return _late;
}

- (NSString *)words {
    _usedEvidence = YES;
    if (_words) return _words;
    NSMutableOrderedSet *lines = [NSMutableOrderedSet new];
    for (NSString *s in self.strings) if (isReadable(s)) [lines addObject:s];
    return _words = [lines.array componentsJoinedByString:@"\n"];
}

- (BOOL)isNamed:(NSArray<NSString *> *)names { return containsAny(self.identifier, names) || containsAny(_accessID, names); }
- (BOOL)isWithin:(NSArray<NSString *> *)names { return containsAny(_path, names); }
- (BOOL)isOutermost { return ![_path containsString:@">"]; }
- (BOOL)isProtected {
    static NSArray *names; static dispatch_once_t once;
    dispatch_once(&once, ^{ names = @[@"home_video_with_context", @"related_video_with_context", @"search_video_with_context",
                                      @"comment_thread", @"comment.eml", @"library_recent_shelf"]; });
    return [self isWithin:names];
}

- (BOOL)mentions:(NSArray<NSString *> *)needles {
    // Only a template's outermost node describes all of it, and asking every inner node would be slow.
    if (_scope == POYOScopePart && !_templateRoot) return NO;
    _usedEvidence = YES;
    if (containsAny(_asset, needles)) return YES;
    if (_scope == POYOScopePart) return containsAny([self late], needles);
    for (NSString *n in needles) {
        const char *raw = n.UTF8String;
        if (_payload.length && raw && memmem(_payload.bytes, _payload.length, raw, strlen(raw))) return YES;
    }
    return NO;
}
@end

#pragma mark Rules

void POYOLayoutHideIf(NSString *key, POYOSurface surfaces, NSArray<NSString *> *names, BOOL (^test)(POYOLayoutItem *)) {
    // Core also searches the full text for each needle. Every template name contains ".eml", so that search is
    // skipped and the precise, much cheaper name check happens in the predicate.
    POYOHideWhen(key, surfaces, @[@".eml"], ^BOOL(POYOComponent *c) {
        if (![c isKindOfClass:POYOLayoutItem.class]) return NO;
        POYOLayoutItem *item = (POYOLayoutItem *)c;
        return (!names || [item isNamed:names]) && test(item);
    });
}
void POYOLayoutHide(NSString *key, POYOSurface surfaces, NSArray<NSString *> *names) {
    POYOLayoutHideIf(key, surfaces, names, ^BOOL(POYOLayoutItem *item) { return !item.isProtected; });
}
