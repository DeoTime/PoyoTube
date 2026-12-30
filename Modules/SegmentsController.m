#import "SegmentsController.h"
#import "SegmentsMessages.h"
#import "SegmentsOverlay.h"
#import "NetClient.h"
#import "POYOPlayer.h"
#import "POYOSettings.h"
#import <objc/message.h>

// PlayerCore.x
extern BOOL POYOPlayerIsLive(void);
extern float POYOPlayerRate(void);
extern BOOL POYOPlayerInPiP(void); // PlayerPlayback.x
extern BOOL POYOBackupVisible(void); // PlayerBackup.m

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

@implementation POYOSegments {
    NSArray<POYOVideoSegment *> *_fetched; // nil until the service answered
    POYOVideoSegment *_preview;            // the user's unsent segment while it is tried out
    POYOVideoSegment *_nextPreview;        // the same before playback has gone back to its start
    poyo_segment *_plan;                   // same order as segments
    poyo_sched _sched;
    poyo_step _now;
    POYOSegmentOverlay *_overlay;
    POYOSkipMessages *_messages;
    NSHashTable<UIView *> *_bars;
    NSMapTable<UIView *, POYOSegmentMarks *> *_marks;
    NSUInteger _loadTurn, _wakeTurn;
    double _lastTime, _lastDuration;
    BOOL _controlsVisible, _failedBefore, _barsStale, _barsActive;
    double _draftStart, _draftEnd; // -1 if unset
    BOOL _draftOpen, _draftTried;
}

+ (POYOSegments *)shared { static POYOSegments *s; static dispatch_once_t once; dispatch_once(&once, ^{ s = [POYOSegments new]; }); return s; }
- (instancetype)init {
    if ((self = [super init])) {
        _segments = @[];
        _messages = [POYOSkipMessages new];
        _bars = [NSHashTable weakObjectsHashTable];
        _marks = [NSMapTable weakToStrongObjectsMapTable];
        _draftStart = _draftEnd = -1;
        poyo_sched_init(&_sched, NULL, 0, true, 4);
    }
    return self;
}
- (void)start {
    NSNotificationCenter *c = NSNotificationCenter.defaultCenter;
    [c addObserver:self selector:@selector(videoChanged) name:POYOVideoChanged object:nil];
    [c addObserver:self selector:@selector(timeChanged) name:POYOTimeChanged object:nil];
    [c addObserver:self selector:@selector(controlsChanged:) name:POYOOverlayShown object:nil];
    [c addObserver:self selector:@selector(settingChanged:) name:POYOSettingChanged object:nil];
    [c addObserver:self selector:@selector(clearNotice) name:UIApplicationDidEnterBackgroundNotification object:nil];
}

#pragma mark - State

// The feed's previews have seek bars too. Older bars name their player, current ones are inside its view. A bar without a
// known player counts as ours.
- (BOOL)ownsBar:(UIView *)bar {
    UIViewController *mine = POYOPlayer.shared.controller;
    Class player = NSClassFromString(@"YTPlayerViewController"); // [21.51.1]
    if (!mine || !player) return YES;
    id its = object(bar, @"playerViewController"); // [header]
    for (UIResponder *r = bar; r && ![its isKindOfClass:player]; r = r.nextResponder) its = r;
    return its == mine || ![its isKindOfClass:player];
}
// The shared state can be a tick old, and seeking with content times during an ad would go wrong.
- (BOOL)inAd { return POYOPlayer.shared.isAd || flag(POYOPlayer.shared.controller, @"isPlayingAd"); } // [21.51.1]
- (BOOL)isLive {
    if (POYOPlayerIsLive()) return YES;
    for (UIView *bar in _bars) if (bar.window && [self ownsBar:bar] && flag(bar, @"isVideoModeLive")) return YES; // [21.51.1]
    return NO;
}
- (BOOL)isActive {
    POYOPlayer *p = POYOPlayer.shared;
    return POYOBool(@"segments.enabled") && p.videoID.length && !p.isShort && ![self isLive];
}
- (BOOL)canSkipByKey { return _overlay.offersSkip || _overlay.offersHighlight; }
- (double)duration { return POYOPlayer.shared.duration; }
- (double)wallTime { return CACurrentMediaTime(); }
// Ticks can be a second old. The player itself knows better, but during an ad it reports the ad's time.
- (double)mediaTime { return number(POYOPlayer.shared.controller, @"currentVideoMediaTime", POYOPlayer.shared.time); } // [21.51.1]
- (double)rate { float r = POYOPlayerRate(); return r > 0 ? r : 1; }

- (void)clearNotice {
    [_messages cancel];
    [_overlay showNotice:nil seconds:0];
}
- (void)videoChanged {
    _fetched = nil; _preview = _nextPreview = nil;
    _draftOpen = _draftTried = NO; _draftStart = _draftEnd = -1;
    _lastTime = 0; _lastDuration = 0;
    poyo_sched_init(&_sched, NULL, 0, true, 4); // nothing carries over from the last video
    [self clearNotice];
    [_overlay showDraft:nil];
    [self rebuild];
    [self load];
}
- (void)load {
    NSUInteger turn = ++_loadTurn;
    NSString *videoID = POYOPlayer.shared.videoID;
    if (!videoID.length || POYOPlayer.shared.isShort || !POYOBool(@"segments.enabled")) return;
    __weak typeof(self) weak = self;
    POYOSegmentsFetch(videoID, ^(NSArray<POYOVideoSegment *> *found, NSString *problem) {
        POYOSegments *s = weak;
        if (!s || s->_loadTurn != turn) return; // another video by now
        if (problem) {
            // Say it once, not for every video while the service is down.
            if (!s->_failedBefore && POYOBool(@"segments.error_notice")) POYOToast([NSString stringWithFormat:@"Segments are unavailable: %@.", problem]);
            s->_failedBefore = YES;
            return;
        }
        s->_failedBefore = NO;
        [s keepState];
        for (POYOVideoSegment *fresh in found) // after a reload, do not repeat what already happened
            for (POYOVideoSegment *old in s->_segments)
                if ([old.uuid isEqualToString:fresh.uuid]) { fresh.spent = old.spent; fresh.counted = old.counted; }
        s->_fetched = found;
        [s rebuild];
        [s timeChanged];
        if (found.count) POYOSegmentsCheckModerator();
    });
}
- (void)settingChanged:(NSNotification *)note {
    NSString *key = note.userInfo[@"key"];
    if (![key hasPrefix:@"segments."]) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        BOOL needsData = [key isEqualToString:@"segments.enabled"] || [key isEqualToString:@"segments.server"];
        if (needsData || !POYOBool(@"segments.notice")) [self clearNotice];
        if ([key hasPrefix:@"segments.color."]) POYOSegmentsSplitColors(); // later than the change, so an import is complete
        if (needsData) self->_fetched = nil;
        [self rebuild];
        if (needsData) [self load];
        [self timeChanged];
    });
}

// Turns what was fetched into the scheduler's plan. Skips that already happened are remembered on the segments.
- (void)rebuild {
    [self keepState];
    NSMutableArray<POYOVideoSegment *> *list = [NSMutableArray new];
    double shortest = POYOFloat(@"segments.min_length");
    if (POYOBool(@"segments.enabled"))
        for (POYOVideoSegment *s in _fetched)
            if (s.kind.mode != POYO_SEG_OFF && (s.kind.isHighlight || s.end - s.start >= shortest)) [list addObject:s];
    if (_preview) [list addObject:_preview];
    // Longer ones first when they start together, so that shorter ones are drawn on top.
    [list sortUsingComparator:^NSComparisonResult(POYOVideoSegment *a, POYOVideoSegment *b) {
        return a.start != b.start ? (a.start < b.start ? NSOrderedAscending : NSOrderedDescending) : [@(b.end) compare:@(a.end)];
    }];
    poyo_segment *old = _plan;
    _plan = calloc(MAX(list.count, 1), sizeof *_plan);
    int count = _plan ? (int)list.count : 0;
    for (int i = 0; i < count; i++) {
        POYOVideoSegment *s = list[i];
        _plan[i] = (poyo_segment){.start = s.start, .end = s.end, .mode = s.kind.mode, .point = s.kind.isHighlight, .spent = s.spent};
    }
    _segments = count ? [list copy] : @[];
    poyo_sched_replace(&_sched, _plan, count, POYOBool(@"segments.autohide"), POYOInt(@"segments.autohide_seconds"));
    free(old);
    _now = (poyo_step){.seek = -1, .button = -1, .highlight = -1, .wake = -1};
    _wakeTurn++;
    _barsStale = YES;
    [self showButtons];
}
- (void)keepState { for (int i = 0; i < _sched.count; i++) _segments[i].spent = _plan[i].spent; }

#pragma mark - Playback

- (void)controlsChanged:(NSNotification *)note { _controlsVisible = [note.userInfo[@"visible"] boolValue]; [self showButtons]; }

- (void)timeChanged {
    BOOL active = ![self inAd] && [self isActive];
    if (!active && _barsActive) [self clearNotice];
    if (_lastDuration != self.duration || active != _barsActive) { _lastDuration = self.duration; _barsActive = active; _barsStale = YES; }
    if (_barsStale) { _barsStale = NO; [self refreshBars]; }
    [self step];
    if (_draftOpen) [self refreshDraft];
}

- (void)step {
    POYOPlayer *p = POYOPlayer.shared;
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
    _now = poyo_sched_step(&_sched, t, self.duration, self.rate, self.wallTime);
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
        POYOSegments *s = weak;
        if (s && s->_wakeTurn == turn) [s step];
    });
}

- (void)didSkipFrom:(double)from position:(double)position to:(double)target {
    NSMutableArray<POYOVideoSegment *> *done = [NSMutableArray new];
    BOOL jumped = NO;
    for (NSUInteger i = 0; i < _segments.count; i++) {
        POYOVideoSegment *s = _segments[i];
        if (s.kind.isHighlight) { if (s.start == target && from == 0 && _plan[i].spent) { [done addObject:s]; jumped = YES; } continue; }
        if (s.kind.mode >= POYO_SEG_ONCE && s.start >= from - 0.01 && MIN(s.end, self.duration) <= target + 0.01) [done addObject:s];
    }
    if (jumped) [done filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(POYOVideoSegment *s, NSDictionary *b) { return s.kind.isHighlight; }]];
    [self count:done seconds:target - position];
    if (_preview && [done containsObject:_preview]) {
        _draftTried = YES; _preview = nil;
        // Not while the scheduler is still in use further up.
        dispatch_async(dispatch_get_main_queue(), ^{ [self rebuild]; [self timeChanged]; });
        POYOToast(@"That was the skip. Submit the segment if it felt right.");
        return;
    }
    if (!POYOBool(@"segments.notice") || !done.count) return;
    POYOVideoSegment *first = done.firstObject;
    NSString *message = POYOSegmentLabel(first.kind.api, first.start, self.duration, YES);
    __weak UIViewController *owner = POYOPlayer.shared.controller;
    [_messages enqueue:message count:done.count show:^(NSString *text) {
        if (!owner || owner != POYOPlayer.shared.controller || !owner.viewIfLoaded.window ||
            UIApplication.sharedApplication.applicationState != UIApplicationStateActive || POYOPlayerInPiP() ||
            POYOBackupVisible() || !POYOBool(@"segments.notice") || ![self isActive] || [self inAd]) return;
        [self attachOverlay];
        [self->_overlay showNotice:text seconds:POYOInt(@"segments.notice_seconds")];
    }];
}
- (void)count:(NSArray<POYOVideoSegment *> *)done seconds:(double)seconds {
    NSInteger fresh = 0;
    for (POYOVideoSegment *s in done) {
        if (s.counted || s.kind.isDraft) continue;
        s.counted = YES; fresh++;
        if (POYOBool(@"segments.report_views")) POYOSegmentsReportView(s);
    }
    if (fresh) POYOSegmentsAddSaved(fresh, seconds);
}

- (void)skipIndex:(int)i {
    if ([self inAd]) return;
    double t = self.mediaTime, target = poyo_sched_skip(&_sched, i, t, self.duration, self.wallTime);
    if (target < 0) return;
    POYOVideoSegment *s = _segments[i];
    _now.button = _now.highlight = -1;
    [self showButtons];
    [POYOPlayer.shared seekTo:target];
    [self count:@[s] seconds:target - t];
}
- (void)skipCurrent {
    if (_overlay.offersSkip && _now.button >= 0) [self skipIndex:_now.button];
    else if (_overlay.offersHighlight && _now.highlight >= 0) [self skipIndex:_now.highlight];
}

#pragma mark - Drawing

- (void)attachOverlay {
    UIViewController *c = POYOPlayer.shared.controller;
    UIView *host = object(c, @"playerView"); // [21.51.1]
    if (![host isKindOfClass:UIView.class]) host = c.viewIfLoaded;
    if (!host) return;
    if (!_overlay) {
        _overlay = [[POYOSegmentOverlay alloc] initWithFrame:host.bounds];
        __weak typeof(self) weak = self;
        _overlay.onSkip = ^{ POYOSegments *s = weak; if (s && s->_now.button >= 0) [s skipIndex:s->_now.button]; };
        _overlay.onHighlight = ^{ POYOSegments *s = weak; if (s && s->_now.highlight >= 0) [s skipIndex:s->_now.highlight]; };
        _overlay.onTools = ^{ POYOSegmentsShowTools(); };
        _overlay.onDraft = ^(POYODraftAction action, UIView *source) { [weak draft:action from:source]; };
    }
    [_overlay attachTo:host];
}
- (void)showButtons {
    BOOL skip = _now.button >= 0 && (NSUInteger)_now.button < _segments.count && (_now.button_fresh || _controlsVisible);
    BOOL jump = _now.highlight >= 0 && (NSUInteger)_now.highlight < _segments.count && (_now.highlight_fresh || _controlsVisible);
    if (skip || jump) [self attachOverlay];
    BOOL compact = POYOBool(@"segments.compact");
    POYOVideoSegment *s = skip ? _segments[_now.button] : nil, *h = jump ? _segments[_now.highlight] : nil;
    [_overlay showSkip:!s ? nil : compact ? @"Skip" : POYOSegmentLabel(s.kind.api, s.start, self.duration, NO) color:s.kind.color];
    [_overlay showHighlight:!h ? nil : compact ? @"Highlight" : POYOSegmentLabel(h.kind.api, h.start, self.duration, NO) color:h.kind.color];
}

- (NSArray<POYOSegmentMark *> *)currentMarks {
    double duration = self.duration;
    if (!(duration > 0) || [self inAd] || ![self isActive]) return @[];
    NSMutableArray *out = [NSMutableArray new];
    for (POYOVideoSegment *s in _segments) {
        if (s.start >= duration) continue;
        POYOSegmentMark *m = [POYOSegmentMark new];
        m.from = s.start / duration; m.to = MIN(s.end / duration, 1); m.point = s.kind.isHighlight; m.color = s.kind.color;
        [out addObject:m];
    }
    return out;
}
- (void)refreshBars {
    NSArray *marks = [self currentMarks];
    for (UIView *bar in _bars.allObjects) {
        POYOSegmentMarks *view = [_marks objectForKey:bar];
        if (view) view.marks = [self ownsBar:bar] ? marks : @[]; else if (marks.count) [self decorateBar:bar];
    }
    if (self.lengthChanged) self.lengthChanged();
}
- (void)decorateBar:(UIView *)bar {
    POYOSegmentMarks *view = [_marks objectForKey:bar];
    if (!view) {
        if (!_segments.count || ![self ownsBar:bar]) { [_bars addObject:bar]; return; } // still needed to recognise live streams
        view = [[POYOSegmentMarks alloc] initWithFrame:CGRectZero];
        [_marks setObject:view forKey:bar];
        [_bars addObject:bar];
        view.marks = [self currentMarks];
    }
    [view placeInBar:bar];
}

- (NSString *)lengthSuffix {
    double duration = self.duration;
    if (!POYOBool(@"segments.length_without") || !(duration > 0) || [self inAd] || !_sched.count || ![self isActive]) return nil;
    double left = poyo_length_without(_plan, _sched.count, duration);
    if (left >= duration) return nil;
    char text[32];
    return [NSString stringWithFormat:@" (%s)", poyo_format_time(left, false, text, sizeof text)];
}

#pragma mark - Creating segments

- (void)toggleDraftPanelFrom:(UIView *)source {
    if (_draftOpen) { [self closeDraft]; return; }
    if (![self isActive]) { POYOToast(@"Segments cannot be created for this video."); return; }
    if (![POYOPrivateValue(kSeenGuidelines) boolValue]) {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Before the first segment"
            message:@"Segments are published for everybody. The SponsorBlock guidelines explain what belongs in each category." preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"Read guidelines" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { POYOOpenPage(kGuidelines); }]];
        [a addAction:[UIAlertAction actionWithTitle:@"I know them" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x) { [self openDraft]; }]];
        POYOSetPrivateValue(kSeenGuidelines, @YES);
        [POYOTopController() presentViewController:a animated:YES completion:nil];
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
- (NSString *)text:(double)t { char b[32]; return t < 0 ? @"–" : @(poyo_format_time(t, true, b, sizeof b)); }
- (void)refreshDraft {
    if (!_draftOpen) return;
    [_overlay showDraft:[NSString stringWithFormat:@"Now %@\nStart %@   End %@", [self text:self.mediaTime], [self text:_draftStart], [self text:_draftEnd]]];
}
// The menus and dialogs stay open while the next video starts, and its draft must not get times from this one.
- (void)setDraft:(BOOL)start to:(double)t video:(NSString *)videoID {
    if (!_draftOpen || !videoID || ![POYOPlayer.shared.videoID isEqualToString:videoID]) { POYOToast(@"The video changed. The time was not used."); return; }
    if (start) _draftStart = t; else _draftEnd = t;
    _draftTried = NO;
    [self dropPreview];
    [self refreshDraft];
}
- (BOOL)draftIsComplete {
    if (_draftStart < 0 || _draftEnd < 0) POYOToast(@"Set the start and the end first.");
    else if (_draftStart >= _draftEnd) POYOToast(@"The start must be before the end.");
    else return YES;
    return NO;
}
- (UIAlertController *)sheet:(NSString *)title { return [UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleActionSheet]; }

- (void)draft:(POYODraftAction)action from:(UIView *)source {
    double t = self.mediaTime, step = POYOInt(@"segments.step_ms") / 1000.0;
    switch (action) {
        case POYODraftBack: [POYOPlayer.shared seekTo:t - step]; break;
        case POYODraftForward: [POYOPlayer.shared seekTo:t + step]; break;
        case POYODraftClose: [self closeDraft]; break;
        case POYODraftMark: {
            if ([self inAd]) { POYOToast(@"Wait for the ad to end."); return; } // the time would be the ad's
            NSString *videoID = POYOPlayer.shared.videoID;
            UIAlertController *a = [self sheet:[@"Use " stringByAppendingFormat:@"%@ as", [self text:t]]];
            [a addAction:[UIAlertAction actionWithTitle:@"Start" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { [self setDraft:YES to:t video:videoID]; }]];
            [a addAction:[UIAlertAction actionWithTitle:@"End" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { [self setDraft:NO to:t video:videoID]; }]];
            [a addAction:[UIAlertAction actionWithTitle:@"Highlight of the video…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { [self confirmHighlightAt:t video:videoID]; }]];
            [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
            POYOPresentSheet(a, source);
            break;
        }
        case POYODraftEdit: [self editDraft]; break;
        case POYODraftPreview: {
            if (![self draftIsComplete]) return;
            POYOVideoSegment *s = [POYOVideoSegment new];
            s.kind = POYOSegmentKind.draft; s.start = _draftStart; s.end = _draftEnd;
            [self dropPreview];
            _nextPreview = s; // counts only once playback is really in front of it
            [POYOPlayer.shared seekTo:_draftStart - 2];
            break;
        }
        case POYODraftSubmit: {
            if (![self draftIsComplete]) return;
            // A segment from the very start leaves nothing to watch before the skip.
            if (!_draftTried && _draftStart > 0) { POYOToast(@"Preview the segment before you submit it."); return; }
            [self chooseKindFrom:source title:[NSString stringWithFormat:@"Submit %@ – %@ as", [self text:_draftStart], [self text:_draftEnd]]
                          except:nil then:^(POYOSegmentKind *kind) { [self submitAs:kind]; }];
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
    NSString *videoID = POYOPlayer.shared.videoID;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        NSArray<UITextField *> *fields = weakAlert.textFields;
        if (fields.count < 2) return;
        double times[2];
        for (int i = 0; i < 2; i++) {
            NSString *text = [fields[i].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
            times[i] = text.length ? poyo_parse_time(text.UTF8String) : -1;
            if (text.length && (times[i] < 0 || (self.duration > 0 && times[i] > self.duration))) { POYOToast(@"That time was not understood, or lies after the end."); return; }
        }
        if (times[0] != self->_draftStart) [self setDraft:YES to:times[0] video:videoID];
        if (times[1] != self->_draftEnd) [self setDraft:NO to:times[1] video:videoID];
    }]];
    [POYOTopController() presentViewController:a animated:YES completion:nil];
}
- (void)chooseKindFrom:(UIView *)source title:(NSString *)title except:(POYOSegmentKind *)except then:(void (^)(POYOSegmentKind *))then {
    UIAlertController *a = [self sheet:title];
    for (POYOSegmentKind *k in POYOSegmentKind.all)
        if (!k.isHighlight && k != except) [a addAction:[UIAlertAction actionWithTitle:k.title style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { then(k); }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    POYOPresentSheet(a, source);
}
- (void)submitAs:(POYOSegmentKind *)kind {
    if (_draftStart < 0 || _draftStart >= _draftEnd) { POYOToast(@"The video changed. Nothing was submitted."); return; }
    [self submit:kind from:_draftStart to:_draftEnd video:POYOPlayer.shared.videoID];
}
// A single moment has nothing to try out, so this question takes the place of the preview.
- (void)confirmHighlightAt:(double)t video:(NSString *)videoID {
    POYOSegmentKind *kind = [POYOSegmentKind named:@"poi_highlight"];
    if (!kind) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"Submit %@ as the highlight?", [self text:t]]
        message:@"Viewers are offered a jump to this moment. It should be what most of them came for." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Submit" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { [self submit:kind from:t to:t video:videoID]; }]];
    [POYOTopController() presentViewController:a animated:YES completion:nil];
}
- (void)submit:(POYOSegmentKind *)kind from:(double)start to:(double)end video:(NSString *)videoID {
    // The dialogs stay open while the next video starts.
    if (!videoID || ![POYOPlayer.shared.videoID isEqualToString:videoID] || !(self.duration > 0)) { POYOToast(@"The video changed. Nothing was submitted."); return; }
    if ([self inAd]) { POYOToast(@"Wait for the ad to end."); return; } // so that the length is the video's
    __weak typeof(self) weak = self;
    POYOSegmentsSubmit(videoID, kind, start, end, self.duration, ^(NSString *problem) {
        POYOSegments *s = weak;
        if (problem) { [s explain:problem title:kind.isHighlight ? @"The highlight was not accepted" : @"The segment was not accepted"]; return; } // the draft stays, to try again
        POYOToast(kind.isHighlight ? @"Highlight submitted. Thank you!" : @"Segment submitted. Thank you!");
        if (!s || ![POYOPlayer.shared.videoID isEqualToString:videoID]) return;
        // A highlight can be sent while a segment is still being worked on.
        if (!kind.isHighlight || (s->_draftStart < 0 && s->_draftEnd < 0)) [s closeDraft];
        [s load];
    });
}
- (void)explain:(NSString *)problem title:(NSString *)title {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:problem preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [POYOTopController() presentViewController:a animated:YES completion:nil];
}

#pragma mark - Voting

- (void)showVotingFrom:(UIView *)source {
    NSMutableArray<POYOVideoSegment *> *published = [NSMutableArray new];
    for (POYOVideoSegment *s in _segments) if (s.uuid) [published addObject:s];
    if (!published.count) { POYOToast(@"This video has no segments to vote on."); return; }
    UIAlertController *a = [self sheet:@"Vote on a segment"];
    __weak UIView *weakSource = source;
    for (POYOVideoSegment *s in published)
        [a addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@, %@", s.kind.title, s.timeText] style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
            [self voteOn:s from:weakSource];
        }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    POYOPresentSheet(a, source);
}
- (void)voteOn:(POYOVideoSegment *)s from:(UIView *)source {
    UIAlertController *a = [self sheet:[NSString stringWithFormat:@"%@, %@", s.kind.title, s.timeText]];
    BOOL overrules = s.locked && POYOSegmentsIsModerator();
    if (s.locked) a.message = overrules ? @"This segment is confirmed. You are a moderator, so your vote changes it for everybody."
                                        : @"A moderator has confirmed this segment. Votes against it have no effect.";
    __weak UIView *weakSource = source;
    void (^done)(NSString *) = ^(NSString *problem) {
        if (problem) [self explain:problem title:@"The vote was not counted"]; else POYOToast(@"Vote sent.");
    };
    [a addAction:[UIAlertAction actionWithTitle:@"Correct" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { POYOSegmentsVote(s, YES, nil, done); }]];
    [a addAction:[UIAlertAction actionWithTitle:overrules ? @"Wrong (confirmed segment)" : @"Wrong" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) { POYOSegmentsVote(s, NO, nil, done); }]];
    if (!s.kind.isHighlight)
        [a addAction:[UIAlertAction actionWithTitle:overrules ? @"Wrong category (confirmed segment)…" : @"Wrong category…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
            [self chooseKindFrom:weakSource title:@"What is it?" except:s.kind then:^(POYOSegmentKind *k) { POYOSegmentsVote(s, YES, k, done); }];
        }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    POYOPresentSheet(a, source);
}
@end
