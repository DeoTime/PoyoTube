#import "SegmentsController.h"
#import "SegmentsOverlay.h"
#import "NetClient.h"
#import "OVLPlayer.h"
#import "OVLSettings.h"
#import <objc/message.h>

// PlayerCore.x
extern BOOL OVLPlayerIsLive(void);
extern float OVLPlayerRate(void);

static NSString *const kSeenGuidelines = @"segments.guidelines";
static NSString *const kGuidelines = @"https://wiki.sponsor.ajay.app/w/Guidelines";

// Calls a getter that returns a CGFloat, or gives the fallback.
static double number(id target, NSString *name, double fallback) {
    SEL sel = NSSelectorFromString(name);
    if (![target respondsToSelector:sel]) return fallback;
    double v = ((CGFloat (*)(id, SEL))objc_msgSend)(target, sel);
    return isfinite(v) ? v : fallback;
}
static id object(id target, NSString *name) {
    SEL sel = NSSelectorFromString(name);
    return [target respondsToSelector:sel] ? ((id (*)(id, SEL))objc_msgSend)(target, sel) : nil;
}
static BOOL flag(id target, NSString *name) {
    SEL sel = NSSelectorFromString(name);
    return [target respondsToSelector:sel] && ((BOOL (*)(id, SEL))objc_msgSend)(target, sel);
}

@implementation OVLSegments {
    NSArray<OVLVideoSegment *> *_fetched; // nil until the service answered
    OVLVideoSegment *_preview;            // the user's unsent segment while it is tried out
    OVLVideoSegment *_nextPreview;        // the same before playback has gone back to its start
    ovl_segment *_plan;                   // same order as segments
    ovl_sched _sched;
    ovl_step _now;
    OVLSegmentOverlay *_overlay;
    NSHashTable<UIView *> *_bars;
    NSMapTable<UIView *, OVLSegmentMarks *> *_marks;
    NSUInteger _loadTurn, _wakeTurn, _noticeCount;
    double _lastTime, _noticeAt, _lastDuration;
    BOOL _controlsVisible, _failedBefore, _barsStale, _barsActive;
    double _draftStart, _draftEnd; // -1 if unset
    BOOL _draftOpen, _draftTried;
}

+ (OVLSegments *)shared { static OVLSegments *s; static dispatch_once_t once; dispatch_once(&once, ^{ s = [OVLSegments new]; }); return s; }
- (instancetype)init {
    if ((self = [super init])) {
        _segments = @[];
        _bars = [NSHashTable weakObjectsHashTable];
        _marks = [NSMapTable weakToStrongObjectsMapTable];
        _draftStart = _draftEnd = -1;
        ovl_sched_init(&_sched, NULL, 0, true, 4);
    }
    return self;
}
- (void)start {
    NSNotificationCenter *c = NSNotificationCenter.defaultCenter;
    [c addObserver:self selector:@selector(videoChanged) name:OVLVideoChanged object:nil];
    [c addObserver:self selector:@selector(timeChanged) name:OVLTimeChanged object:nil];
    [c addObserver:self selector:@selector(controlsChanged:) name:OVLOverlayShown object:nil];
    [c addObserver:self selector:@selector(settingChanged:) name:OVLSettingChanged object:nil];
}

#pragma mark - State

// The feed's previews have seek bars too. Bars that name their player can be told apart.
- (BOOL)ownsBar:(UIView *)bar {
    UIViewController *mine = OVLPlayer.shared.controller, *its = object(bar, @"playerViewController"); // [header]
    return !mine || its == mine || ![its isKindOfClass:NSClassFromString(@"YTPlayerViewController")];
}
// The shared state can be a tick old, and seeking with content times during an ad would go wrong.
- (BOOL)inAd { return OVLPlayer.shared.isAd || flag(OVLPlayer.shared.controller, @"isPlayingAd"); } // [header]
- (BOOL)isLive {
    if (OVLPlayerIsLive()) return YES;
    for (UIView *bar in _bars) if (bar.window && [self ownsBar:bar] && flag(bar, @"isVideoModeLive")) return YES; // [header]
    return NO;
}
- (BOOL)isActive {
    OVLPlayer *p = OVLPlayer.shared;
    return OVLBool(@"segments.enabled") && p.videoID.length && !p.isShort && ![self isLive];
}
- (BOOL)canSkipByKey { return _overlay.offersSkip || _overlay.offersHighlight; }
- (double)duration { return OVLPlayer.shared.duration; }
- (double)wallTime { return CACurrentMediaTime(); }
// Ticks can be a second old. The player itself knows better, but during an ad it reports the ad's time.
- (double)mediaTime { return number(OVLPlayer.shared.controller, @"currentVideoMediaTime", OVLPlayer.shared.time); } // [header]
- (double)rate { float r = OVLPlayerRate(); return r > 0 ? r : 1; }

- (void)videoChanged {
    _fetched = nil; _preview = _nextPreview = nil;
    _draftOpen = _draftTried = NO; _draftStart = _draftEnd = -1;
    _lastTime = 0; _lastDuration = 0; _noticeCount = 0;
    ovl_sched_init(&_sched, NULL, 0, true, 4); // nothing carries over from the last video
    [_overlay showNotice:nil seconds:0];
    [_overlay showDraft:nil];
    [self rebuild];
    [self load];
}
- (void)load {
    NSUInteger turn = ++_loadTurn;
    NSString *videoID = OVLPlayer.shared.videoID;
    if (!videoID.length || OVLPlayer.shared.isShort || !OVLBool(@"segments.enabled")) return;
    __weak typeof(self) weak = self;
    OVLSegmentsFetch(videoID, ^(NSArray<OVLVideoSegment *> *found, NSString *problem) {
        OVLSegments *s = weak;
        if (!s || s->_loadTurn != turn) return; // another video by now
        if (problem) {
            // Say it once, not for every video while the service is down.
            if (!s->_failedBefore && OVLBool(@"segments.error_notice")) OVLToast([NSString stringWithFormat:@"Segments are unavailable: %@.", problem]);
            s->_failedBefore = YES;
            return;
        }
        s->_failedBefore = NO;
        [s keepState];
        for (OVLVideoSegment *fresh in found) // after a reload, do not repeat what already happened
            for (OVLVideoSegment *old in s->_segments)
                if ([old.uuid isEqualToString:fresh.uuid]) { fresh.spent = old.spent; fresh.counted = old.counted; }
        s->_fetched = found;
        [s rebuild];
        [s timeChanged];
    });
}
- (void)settingChanged:(NSNotification *)note {
    NSString *key = note.userInfo[@"key"];
    if (![key hasPrefix:@"segments."]) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL needsData = [key isEqualToString:@"segments.enabled"] || [key isEqualToString:@"segments.server"];
        if (needsData) self->_fetched = nil;
        [self rebuild];
        if (needsData) [self load];
        [self timeChanged];
    });
}

// Turns what was fetched into the scheduler's plan. Skips that already happened are remembered on the segments.
- (void)rebuild {
    [self keepState];
    NSMutableArray<OVLVideoSegment *> *list = [NSMutableArray new];
    double shortest = OVLFloat(@"segments.min_length");
    if (OVLBool(@"segments.enabled"))
        for (OVLVideoSegment *s in _fetched)
            if (s.kind.mode != OVL_SEG_OFF && (s.kind.isHighlight || s.end - s.start >= shortest)) [list addObject:s];
    if (_preview) [list addObject:_preview];
    // Longer ones first when they start together, so that shorter ones are drawn on top.
    [list sortUsingComparator:^NSComparisonResult(OVLVideoSegment *a, OVLVideoSegment *b) {
        return a.start != b.start ? (a.start < b.start ? NSOrderedAscending : NSOrderedDescending) : [@(b.end) compare:@(a.end)];
    }];
    ovl_segment *old = _plan;
    _plan = calloc(MAX(list.count, 1), sizeof *_plan);
    int count = _plan ? (int)list.count : 0;
    for (int i = 0; i < count; i++) {
        OVLVideoSegment *s = list[i];
        _plan[i] = (ovl_segment){.start = s.start, .end = s.end, .mode = s.kind.mode, .point = s.kind.isHighlight, .spent = s.spent};
    }
    _segments = count ? [list copy] : @[];
    ovl_sched_replace(&_sched, _plan, count, OVLBool(@"segments.autohide"), OVLInt(@"segments.autohide_seconds"));
    free(old);
    _now = (ovl_step){.seek = -1, .button = -1, .highlight = -1, .wake = -1};
    _wakeTurn++;
    _barsStale = YES;
    [self showButtons];
}
- (void)keepState { for (int i = 0; i < _sched.count; i++) _segments[i].spent = _plan[i].spent; }

#pragma mark - Playback

- (void)controlsChanged:(NSNotification *)note { _controlsVisible = [note.userInfo[@"visible"] boolValue]; [self showButtons]; }

- (void)timeChanged {
    BOOL active = ![self inAd] && [self isActive];
    if (_lastDuration != self.duration || active != _barsActive) { _lastDuration = self.duration; _barsActive = active; _barsStale = YES; }
    if (_barsStale) { _barsStale = NO; [self refreshBars]; }
    [self step];
    if (_draftOpen) [self refreshDraft];
}

- (void)step {
    OVLPlayer *p = OVLPlayer.shared;
    double t = self.mediaTime;
    if (_nextPreview && ![self inAd] && t <= _nextPreview.start + 0.1) { _preview = _nextPreview; _nextPreview = nil; [self rebuild]; }
    NSUInteger turn = ++_wakeTurn; // cancels any earlier wake-up
    if ([self inAd] || !_segments.count || ![self isActive]) {
        _now.button = _now.highlight = -1;
        [self showButtons];
        return;
    }
    BOOL moved = t != _lastTime;
    _lastTime = t;
    _now = ovl_sched_step(&_sched, t, self.duration, self.rate, self.wallTime);
    if (_now.seek >= 0) {
        double target = _now.seek, from = _now.range_start;
        BOOL again = _now.again; // seeking may report the new time, and so come back here, before it returns
        _now.button = _now.highlight = -1;
        [self showButtons];
        [p seekTo:target];
        if (!again) [self didSkipFrom:from position:t to:target];
    } else [self showButtons];

    // The regular ticks are too coarse for an exact start. A paused player only needs the button timeout.
    double wake = _now.wake;
    if (!moved && wake > 0) wake = _now.button_fresh || _now.highlight_fresh || _now.seek >= 0 ? MAX(wake, 0.5) : -1;
    if (wake <= 0 || wake > 2) return;
    __weak typeof(self) weak = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(wake * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        OVLSegments *s = weak;
        if (s && s->_wakeTurn == turn) [s step];
    });
}

- (NSString *)nounFor:(OVLVideoSegment *)s {
    // The same category means different things early and late in a video.
    double place = self.duration > 0 ? s.start / self.duration : 0;
    if ([s.kind.api isEqualToString:@"intro"] && place > 0.25) return @"intermission";
    if ([s.kind.api isEqualToString:@"preview"] && place > 0.75) return @"recap";
    return s.kind.noun;
}

- (void)didSkipFrom:(double)from position:(double)position to:(double)target {
    NSMutableArray<OVLVideoSegment *> *done = [NSMutableArray new];
    BOOL jumped = NO;
    for (NSUInteger i = 0; i < _segments.count; i++) {
        OVLVideoSegment *s = _segments[i];
        if (s.kind.isHighlight) { if (s.start == target && from == 0 && _plan[i].spent) { [done addObject:s]; jumped = YES; } continue; }
        if (s.kind.mode >= OVL_SEG_ONCE && s.start >= from - 0.01 && MIN(s.end, self.duration) <= target + 0.01) [done addObject:s];
    }
    if (jumped) [done filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(OVLVideoSegment *s, NSDictionary *b) { return s.kind.isHighlight; }]];
    [self count:done seconds:target - position];
    if (_preview && [done containsObject:_preview]) {
        _draftTried = YES; _preview = nil;
        // Not while the scheduler is still in use further up.
        dispatch_async(dispatch_get_main_queue(), ^{ [self rebuild]; [self timeChanged]; });
        OVLToast(@"That was the skip. Submit the segment if it felt right.");
        return; // no undo for a rehearsal
    }
    if (!OVLBool(@"segments.notice") || !done.count) return;
    double now = self.wallTime;
    _noticeCount = now - _noticeAt < 1 ? _noticeCount + done.count : done.count;
    _noticeAt = now;
    NSString *what = _noticeCount > 1 ? [NSString stringWithFormat:@"Skipped %lu segments", (unsigned long)_noticeCount]
        : jumped ? @"Jumped to the highlight" : [@"Skipped " stringByAppendingString:[self nounFor:done.firstObject]];
    [self attachOverlay];
    [_overlay showNotice:[what stringByAppendingString:@" · Undo"] seconds:OVLInt(@"segments.notice_seconds")];
}
- (void)count:(NSArray<OVLVideoSegment *> *)done seconds:(double)seconds {
    NSInteger fresh = 0;
    for (OVLVideoSegment *s in done) {
        if (s.counted || s.kind.isDraft) continue;
        s.counted = YES; fresh++;
        if (OVLBool(@"segments.report_views")) OVLSegmentsReportView(s);
    }
    if (fresh) OVLSegmentsAddSaved(fresh, seconds);
}

- (void)skipIndex:(int)i {
    if ([self inAd]) return;
    double t = self.mediaTime, target = ovl_sched_skip(&_sched, i, t, self.duration, self.wallTime);
    if (target < 0) return;
    OVLVideoSegment *s = _segments[i];
    _now.button = _now.highlight = -1;
    [self showButtons];
    [OVLPlayer.shared seekTo:target];
    [self count:@[s] seconds:target - t];
}
- (void)skipCurrent {
    if (_overlay.offersSkip && _now.button >= 0) [self skipIndex:_now.button];
    else if (_overlay.offersHighlight && _now.highlight >= 0) [self skipIndex:_now.highlight];
}
- (void)undo {
    if ([self inAd]) return;
    double back = ovl_sched_undo(&_sched, self.wallTime);
    if (back >= 0) [OVLPlayer.shared seekTo:back];
}

#pragma mark - Drawing

- (void)attachOverlay {
    UIViewController *c = OVLPlayer.shared.controller;
    UIView *host = object(c, @"playerView"); // [header]
    if (![host isKindOfClass:UIView.class]) host = c.viewIfLoaded;
    if (!host) return;
    if (!_overlay) {
        _overlay = [[OVLSegmentOverlay alloc] initWithFrame:host.bounds];
        __weak typeof(self) weak = self;
        _overlay.onSkip = ^{ OVLSegments *s = weak; if (s && s->_now.button >= 0) [s skipIndex:s->_now.button]; };
        _overlay.onHighlight = ^{ OVLSegments *s = weak; if (s && s->_now.highlight >= 0) [s skipIndex:s->_now.highlight]; };
        _overlay.onUndo = ^{ [weak undo]; };
        _overlay.onTools = ^{ OVLSegmentsShowTools(); };
        _overlay.onDraft = ^(OVLDraftAction action, UIView *source) { [weak draft:action from:source]; };
    }
    [_overlay attachTo:host];
}
- (void)showButtons {
    BOOL skip = _now.button >= 0 && (NSUInteger)_now.button < _segments.count && (_now.button_fresh || _controlsVisible);
    BOOL jump = _now.highlight >= 0 && (NSUInteger)_now.highlight < _segments.count && (_now.highlight_fresh || _controlsVisible);
    if (skip || jump) [self attachOverlay];
    BOOL compact = OVLBool(@"segments.compact");
    OVLVideoSegment *s = skip ? _segments[_now.button] : nil, *h = jump ? _segments[_now.highlight] : nil;
    [_overlay showSkip:!s ? nil : compact ? @"Skip" : [@"Skip " stringByAppendingString:[self nounFor:s]] color:s.kind.color];
    [_overlay showHighlight:!h ? nil : compact ? @"Highlight" : @"Go to highlight" color:h.kind.color];
}

- (NSArray<OVLSegmentMark *> *)currentMarks {
    double duration = self.duration;
    if (!(duration > 0) || [self inAd] || ![self isActive]) return @[];
    NSMutableArray *out = [NSMutableArray new];
    for (OVLVideoSegment *s in _segments) {
        if (s.start >= duration) continue;
        OVLSegmentMark *m = [OVLSegmentMark new];
        m.from = s.start / duration; m.to = MIN(s.end / duration, 1); m.point = s.kind.isHighlight; m.color = s.kind.color;
        [out addObject:m];
    }
    return out;
}
- (void)refreshBars {
    NSArray *marks = [self currentMarks];
    for (UIView *bar in _bars.allObjects) {
        OVLSegmentMarks *view = [_marks objectForKey:bar];
        if (view) view.marks = [self ownsBar:bar] ? marks : @[]; else if (marks.count) [self decorateBar:bar];
    }
    if (self.lengthChanged) self.lengthChanged();
}
- (void)decorateBar:(UIView *)bar {
    OVLSegmentMarks *view = [_marks objectForKey:bar];
    if (!view) {
        if (!_segments.count || ![self ownsBar:bar]) { [_bars addObject:bar]; return; } // still needed to recognise live streams
        view = [[OVLSegmentMarks alloc] initWithFrame:CGRectZero];
        [_marks setObject:view forKey:bar];
        [_bars addObject:bar];
        view.marks = [self currentMarks];
    }
    [view placeInBar:bar];
}

- (NSString *)lengthSuffix {
    double duration = self.duration;
    if (!OVLBool(@"segments.length_without") || !(duration > 0) || [self inAd] || !_sched.count || ![self isActive]) return nil;
    double left = ovl_length_without(_plan, _sched.count, duration);
    if (left >= duration) return nil;
    char text[32];
    return [NSString stringWithFormat:@" (%s)", ovl_format_time(left, false, text, sizeof text)];
}

#pragma mark - Creating segments

- (void)toggleDraftPanelFrom:(UIView *)source {
    if (_draftOpen) { [self closeDraft]; return; }
    if (![self isActive]) { OVLToast(@"Segments cannot be created for this video."); return; }
    if (![OVLPrivateValue(kSeenGuidelines) boolValue]) {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Before the first segment"
            message:@"Segments are published for everybody. The SponsorBlock guidelines explain what belongs in each category." preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"Read guidelines" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { OVLOpenPage(kGuidelines); }]];
        [a addAction:[UIAlertAction actionWithTitle:@"I know them" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x) { [self openDraft]; }]];
        OVLSetPrivateValue(kSeenGuidelines, @YES);
        [OVLTopController() presentViewController:a animated:YES completion:nil];
        return;
    }
    [self openDraft];
}
- (void)openDraft { _draftOpen = YES; [self attachOverlay]; [self refreshDraft]; }
- (void)closeDraft {
    _draftOpen = _draftTried = NO; _draftStart = _draftEnd = -1;
    [_overlay showDraft:nil];
    [self dropPreview];
    [self timeChanged];
}
- (void)dropPreview { _nextPreview = nil; if (_preview) { _preview = nil; [self rebuild]; } }
- (NSString *)text:(double)t { char b[32]; return t < 0 ? @"–" : @(ovl_format_time(t, true, b, sizeof b)); }
- (void)refreshDraft {
    if (!_draftOpen) return;
    [_overlay showDraft:[NSString stringWithFormat:@"Now %@\nStart %@   End %@", [self text:self.mediaTime], [self text:_draftStart], [self text:_draftEnd]]];
}
- (void)setDraft:(BOOL)start to:(double)t {
    if (start) _draftStart = t; else _draftEnd = t;
    _draftTried = NO;
    [self dropPreview];
    [self refreshDraft];
}
- (BOOL)draftIsComplete {
    if (_draftStart < 0 || _draftEnd < 0) OVLToast(@"Set the start and the end first.");
    else if (_draftStart >= _draftEnd) OVLToast(@"The start must be before the end.");
    else return YES;
    return NO;
}
- (UIAlertController *)sheet:(NSString *)title { return [UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleActionSheet]; }

- (void)draft:(OVLDraftAction)action from:(UIView *)source {
    double t = self.mediaTime, step = OVLInt(@"segments.step_ms") / 1000.0;
    switch (action) {
        case OVLDraftBack: [OVLPlayer.shared seekTo:t - step]; break;
        case OVLDraftForward: [OVLPlayer.shared seekTo:t + step]; break;
        case OVLDraftClose: [self closeDraft]; break;
        case OVLDraftMark: {
            UIAlertController *a = [self sheet:[@"Use " stringByAppendingFormat:@"%@ as", [self text:t]]];
            [a addAction:[UIAlertAction actionWithTitle:@"Start" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { [self setDraft:YES to:t]; }]];
            [a addAction:[UIAlertAction actionWithTitle:@"End" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { [self setDraft:NO to:t]; }]];
            [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
            OVLPresentSheet(a, source);
            break;
        }
        case OVLDraftEdit: [self editDraft]; break;
        case OVLDraftPreview: {
            if (![self draftIsComplete]) return;
            OVLVideoSegment *s = [OVLVideoSegment new];
            s.kind = OVLSegmentKind.draft; s.start = _draftStart; s.end = _draftEnd;
            [self dropPreview];
            _nextPreview = s; // counts only once playback is really in front of it
            [OVLPlayer.shared seekTo:_draftStart - 2];
            break;
        }
        case OVLDraftSubmit: {
            if (![self draftIsComplete]) return;
            // A segment from the very start leaves nothing to watch before the skip.
            if (!_draftTried && _draftStart > 0) { OVLToast(@"Preview the segment before you submit it."); return; }
            [self chooseKindFrom:source title:[NSString stringWithFormat:@"Submit %@ – %@ as", [self text:_draftStart], [self text:_draftEnd]]
                          except:nil then:^(OVLSegmentKind *kind) { [self submitAs:kind]; }];
            break;
        }
    }
}
- (void)editDraft {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Segment times" message:@"Hours:minutes:seconds, for example 1:02.350" preferredStyle:UIAlertControllerStyleAlert];
    for (int i = 0; i < 2; i++)
        [a addTextFieldWithConfigurationHandler:^(UITextField *f) {
            double t = i ? self->_draftEnd : self->_draftStart;
            f.placeholder = f.accessibilityLabel = i ? @"End" : @"Start";
            f.text = t < 0 ? @"" : [self text:t];
            f.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
            f.clearButtonMode = UITextFieldViewModeWhileEditing;
        }];
    __weak UIAlertController *weakAlert = a;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        NSArray<UITextField *> *fields = weakAlert.textFields;
        if (fields.count < 2) return;
        double times[2];
        for (int i = 0; i < 2; i++) {
            NSString *text = [fields[i].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
            times[i] = text.length ? ovl_parse_time(text.UTF8String) : -1;
            if (text.length && (times[i] < 0 || (self.duration > 0 && times[i] > self.duration))) { OVLToast(@"That time was not understood, or lies after the end."); return; }
        }
        if (times[0] != self->_draftStart) [self setDraft:YES to:times[0]];
        if (times[1] != self->_draftEnd) [self setDraft:NO to:times[1]];
    }]];
    [OVLTopController() presentViewController:a animated:YES completion:nil];
}
- (void)chooseKindFrom:(UIView *)source title:(NSString *)title except:(OVLSegmentKind *)except then:(void (^)(OVLSegmentKind *))then {
    UIAlertController *a = [self sheet:title];
    for (OVLSegmentKind *k in OVLSegmentKind.all)
        if (!k.isHighlight && k != except) [a addAction:[UIAlertAction actionWithTitle:k.title style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { then(k); }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    OVLPresentSheet(a, source);
}
- (void)submitAs:(OVLSegmentKind *)kind {
    NSString *videoID = OVLPlayer.shared.videoID;
    double start = _draftStart, end = _draftEnd;
    if (!videoID || !(self.duration > 0) || start < 0 || start >= end) { OVLToast(@"The video changed. Nothing was submitted."); return; }
    __weak typeof(self) weak = self;
    OVLSegmentsSubmit(videoID, kind, start, end, self.duration, ^(NSString *problem) {
        OVLSegments *s = weak;
        if (problem) { [s explain:problem title:@"The segment was not accepted"]; return; } // the draft stays, to try again
        OVLToast(@"Segment submitted. Thank you!");
        if (![OVLPlayer.shared.videoID isEqualToString:videoID]) return;
        [s closeDraft];
        [s load];
    });
}
- (void)explain:(NSString *)problem title:(NSString *)title {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:problem preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [OVLTopController() presentViewController:a animated:YES completion:nil];
}

#pragma mark - Voting

- (void)showVotingFrom:(UIView *)source {
    NSMutableArray<OVLVideoSegment *> *published = [NSMutableArray new];
    for (OVLVideoSegment *s in _segments) if (s.uuid) [published addObject:s];
    if (!published.count) { OVLToast(@"This video has no segments to vote on."); return; }
    UIAlertController *a = [self sheet:@"Vote on a segment"];
    __weak UIView *weakSource = source;
    for (OVLVideoSegment *s in published)
        [a addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@, %@", s.kind.title, s.timeText] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
            [self voteOn:s from:weakSource];
        }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    OVLPresentSheet(a, source);
}
- (void)voteOn:(OVLVideoSegment *)s from:(UIView *)source {
    UIAlertController *a = [self sheet:[NSString stringWithFormat:@"%@, %@", s.kind.title, s.timeText]];
    if (s.locked) a.message = @"A moderator has confirmed this segment. Votes against it have no effect.";
    __weak UIView *weakSource = source;
    void (^done)(NSString *) = ^(NSString *problem) {
        if (problem) [self explain:problem title:@"The vote was not counted"]; else OVLToast(@"Vote sent.");
    };
    [a addAction:[UIAlertAction actionWithTitle:@"Correct" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { OVLSegmentsVote(s, YES, nil, done); }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Wrong" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) { OVLSegmentsVote(s, NO, nil, done); }]];
    if (!s.kind.isHighlight)
        [a addAction:[UIAlertAction actionWithTitle:@"Wrong category…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
            [self chooseKindFrom:weakSource title:@"What is it?" except:s.kind then:^(OVLSegmentKind *k) { OVLSegmentsVote(s, YES, k, done); }];
        }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    OVLPresentSheet(a, source);
}
@end
