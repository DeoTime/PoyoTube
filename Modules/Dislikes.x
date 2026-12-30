// Shows dislike counts next to Like, on videos and Shorts, and passes the user's own votes on.
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <YouTubeHeader/ELMNodeController.h>
#import <YouTubeHeader/ELMTextNode.h>
#import <YouTubeHeader/YTELMDispatcher.h>
#import <YouTubeHeader/YTICommand.h>
#import <YouTubeHeader/YTReelLikeModel.h>
#import <YouTubeHeader/YTReelWatchLikesController.h>
#import <YouTubeHeader/YTRollingNumberNode.h>
#import "DislikesAPI.h"
#import "POYOFilter.h"
#import "POYOPlayer.h"
#import "POYOSettings.h"

static NSString *const kOn = @"dislikes.enabled", *const kShorts = @"dislikes.shorts", *const kPercent = @"dislikes.percent",
    *const kCompact = @"dislikes.compact", *const kEstimate = @"dislikes.estimate_likes";

#pragma mark - Text

static NSString *shortCount(int64_t n) {
    NSLocale *locale = NSLocale.currentLocale;
    char text[48];
    poyo_format_count(n, locale.localeIdentifier.UTF8String ?: "en", locale.decimalSeparator.UTF8String ?: ".", text, sizeof text);
    return @(text);
}
static NSString *dislikeText(const poyo_votes *v) {
    if (!POYOBool(kPercent)) return shortCount(v->dislikes);
    static NSNumberFormatter *whole, *fine; static dispatch_once_t once;
    dispatch_once(&once, ^{
        whole = [NSNumberFormatter new]; whole.numberStyle = NSNumberFormatterPercentStyle; whole.maximumFractionDigits = 0;
        fine = [NSNumberFormatter new]; fine.numberStyle = NSNumberFormatterPercentStyle; fine.maximumFractionDigits = 1;
    });
    double share = poyo_dislike_share(v);
    return [share >= 0.01 ? whole : fine stringFromNumber:@(share)] ?: @"";
}

#pragma mark - Places that show a count

typedef NS_ENUM(NSInteger, POYORole) { POYORoleUnknown, POYORoleOther, POYORoleLike, POYORoleShortsLike, POYORoleDislike, POYORoleShortsDislike };

// One text that belongs to a like or dislike button. Written on the main thread, read on any.
@interface POYOCountSpot : NSObject
@property (atomic) POYORole role;
@property (atomic, copy) NSString *video;
@property (atomic, copy) NSString *shown; // what this module produced last
@property (atomic, copy) id original;     // the app's own NSString or NSAttributedString
@property (atomic) BOOL queued, labelled; // labelled: the VoiceOver text is ours
@end
@implementation POYOCountSpot
- (NSString *)likesFor:(NSString *)text votes:(const poyo_votes *)v {
    // Without a number the label is just the word "Like": the uploader hides the count.
    if (!POYOBool(kEstimate) || [text rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet].location != NSNotFound) return text;
    int64_t likes = poyo_estimated_likes(v);
    return likes > 0 ? shortCount(likes) : text;
}
- (NSString *)textFor:(NSString *)text {
    POYORole role = self.role;
    poyo_votes v;
    if (role < POYORoleLike || !POYOBool(kOn) || ![POYODislikes cached:self.video into:&v]) return text;
    BOOL isShort = role == POYORoleShortsLike || role == POYORoleShortsDislike;
    if (isShort && !POYOBool(kShorts)) return text;
    if (role == POYORoleDislike || role == POYORoleShortsDislike) return dislikeText(&v);
    text = [self likesFor:text votes:&v];
    return isShort ? text : [NSString stringWithFormat:POYOBool(kCompact) ? @"%@ · %@" : @"%@  |  %@", text, dislikeText(&v)];
}
@end

static const void *kSpot = &kSpot, *kModel = &kModel, *kTitle = &kTitle, *kCount = &kCount;
static NSHashTable *spots; // nodes with a like or dislike role, main thread only

static POYOCountSpot *spotOf(id node, BOOL create) {
    POYOCountSpot *s = objc_getAssociatedObject(node, kSpot);
    if (!s && create) {
        s = [POYOCountSpot new];
        objc_setAssociatedObject(node, kSpot, s, OBJC_ASSOCIATION_RETAIN);
    }
    return s;
}

static POYORole roleNamed(NSString *name) {
    if (!name.length) return POYORoleUnknown;
    if ([name containsString:@"comment"]) return POYORoleOther;
    // Component names as served by the app's backend; the "id.video" ones are [unverified].
    static NSArray<NSArray *> *table; static dispatch_once_t once;
    dispatch_once(&once, ^{
        table = @[@[@"shorts_dislike_button", @(POYORoleShortsDislike)], @[@"reel_dislike_button", @(POYORoleShortsDislike)],
                  @[@"shorts_like_button", @(POYORoleShortsLike)], @[@"reel_like_button", @(POYORoleShortsLike)],
                  @[@"id.video.dislike.button", @(POYORoleDislike)], @[@"id.video.like.button", @(POYORoleLike)],
                  @[@"segmented_like_dislike_button", @(POYORoleLike)]];
    });
    for (NSArray *row in table) if ([name containsString:row[0]]) return [row[1] integerValue];
    return POYORoleUnknown;
}
static id call(id target, NSString *name) {
    SEL sel = NSSelectorFromString(name);
    return [target respondsToSelector:sel] ? ((id (*)(id, SEL))objc_msgSend)(target, sel) : nil;
}
// Looks at the node and everything around it. The nearest button decides, but a comment anywhere above rules it out.
static POYORole findRole(id node) {
    POYORole found = POYORoleUnknown;
    int depth = 0;
    for (id n = node; n && depth < 24; n = call(n, @"yogaParent") ?: call(n, @"supernode"), depth++) { // [21.51.1]
        id identifier = call(n, @"accessibilityIdentifier"), template = call(call(call(n, @"controller"), @"owningComponent"), @"templateURI"); // [21.51.1]
        for (id name in @[identifier ?: @"", template ?: @""]) {
            POYORole r = [name isKindOfClass:NSString.class] ? roleNamed(name) : POYORoleUnknown;
            if (r == POYORoleOther) return r;
            if (!found) found = r;
        }
    }
    return found;
}

static NSString *videoFor(id node, POYORole role) {
    if (role != POYORoleShortsLike && role != POYORoleShortsDislike) return POYOPlayer.shared.isShort ? nil : POYOPlayer.shared.videoID;
    // Neighbouring Shorts are laid out ahead of time, so ask the page that holds this button.
    Class page = NSClassFromString(@"YTReelPlayerViewController");
    for (UIResponder *r = call(node, @"closestViewController"); r && page; r = r.nextResponder) // [21.51.1]
        if ([r isKindOfClass:page]) {
            NSString *video = call(r, @"videoId"); // [21.51.1]
            if ([video isKindOfClass:NSString.class] && video.length) return video;
        }
    return POYOPlayer.shared.isShort ? POYOPlayer.shared.videoID : nil;
}

static BOOL isRolling(id node) { Class c = NSClassFromString(@"YTRollingNumberNode"); return c && [node isKindOfClass:c]; }
static YTRollingNumberView *numberViewOf(id node) {
    Class c = NSClassFromString(@"YTRollingNumberView");
    if (!c || ![node respondsToSelector:@selector(isNodeLoaded)] || ![node isNodeLoaded]) return nil;
    id known = call(node, @"rollingNumberView"); // [21.51.1] Older nodes only have it among their subviews.
    if ([known isKindOfClass:c]) return known;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:[node view]];
    for (NSUInteger i = 0; i < queue.count && i < 16; i++) {
        if ([queue[i] isKindOfClass:c]) return (YTRollingNumberView *)queue[i];
        [queue addObjectsFromArray:queue[i].subviews];
    }
    return nil;
}
static _Thread_local __unsafe_unretained id currentNode; // the node that is filling its number view on this thread

static void renumber(id node, YTRollingNumberView *view, NSString *text) {
    if (![view respondsToSelector:@selector(updatedCountNumber)] || ![view respondsToSelector:@selector(font)] || ![view respondsToSelector:@selector(color)]) return;
    id outer = currentNode;
    currentNode = node;
    if ([view respondsToSelector:@selector(setUpdatedCount:updatedCountNumber:font:fontAttributes:color:skipAnimation:)] && [view respondsToSelector:@selector(fontAttributes)])
        [view setUpdatedCount:text updatedCountNumber:view.updatedCountNumber font:view.font fontAttributes:view.fontAttributes color:view.color skipAnimation:YES];
    else if ([view respondsToSelector:@selector(setUpdatedCount:updatedCountNumber:font:color:skipAnimation:)])
        [view setUpdatedCount:text updatedCountNumber:view.updatedCountNumber font:view.font color:view.color skipAnimation:YES];
    currentNode = outer;
}

// Two bare numbers would be meaningless when read aloud.
static void describe(id node, POYOCountSpot *s, NSString *plain) {
    poyo_votes v;
    if (s.shown && s.role != POYORoleShortsLike && [POYODislikes cached:s.video into:&v]) {
        NSString *spoken = [dislikeText(&v) stringByAppendingString:@" dislikes"];
        [node setAccessibilityLabel:s.role == POYORoleLike ? [NSString stringWithFormat:@"%@, %@", [s likesFor:plain votes:&v], spoken] : spoken];
        s.labelled = YES;
    } else if (s.labelled) {
        [node setAccessibilityLabel:isRolling(node) ? nil : plain];
        s.labelled = NO;
    }
}

// Finds out what the node is, then brings its text up to date. Main thread.
static void refresh(id node) {
    POYOCountSpot *s = spotOf(node, NO);
    if (!s || !s.original) return;
    if (s.role == POYORoleUnknown) {
        s.role = findRole(node);
        if (s.role >= POYORoleLike) [spots addObject:node];
    }
    if (s.role < POYORoleLike) return;
    s.video = videoFor(node, s.role);
    if (POYOBool(kOn) && s.video && (POYOBool(kShorts) || !POYOPlayer.shared.isShort)) [POYODislikes want:s.video];

    // Handing back the original lets the setter hook below compose the text again.
    id original = s.original;
    NSString *plain = [original isKindOfClass:NSAttributedString.class] ? [original string] : original;
    NSString *wanted = [s textFor:plain];
    if ([wanted isEqualToString:s.shown ?: plain]) { describe(node, s, plain); return; }
    if (isRolling(node)) {
        YTRollingNumberView *view = numberViewOf(node);
        if (!view) return;
        renumber(node, view, original);
        SEL forget = NSSelectorFromString(@"invalidateCachedCalculatedSize"); // [21.51.1] the node keeps the width of the old text
        if ([node respondsToSelector:forget]) ((void (*)(id, SEL))objc_msgSend)(node, forget);
        if ([node respondsToSelector:@selector(relayoutNode)]) [node relayoutNode];
    } else {
        [(ELMTextNode *)node setAttributedText:original];
        [(ELMTextNode *)node setNeedsLayout];
    }
    describe(node, s, plain);
}
static void refreshSoon(id node, POYOCountSpot *s) {
    if (s.queued) return;
    s.queued = YES;
    __weak id weak = node;
    // The tree around a node is complete only after the current pass.
    dispatch_async(dispatch_get_main_queue(), ^{ s.queued = NO; id n = weak; if (n) refresh(n); });
}

#pragma mark - Text nodes

static BOOL mayBeCount(NSAttributedString *text) {
    if (!text.length || text.length > 24 || !(POYOCurrentSurface() & (POYOSurfaceWatch | POYOSurfaceShorts))) return NO;
    return [text.string rangeOfString:@"\uFFFC"].location == NSNotFound; // no embedded images
}

// [21.51.1] setAttributedText: is inherited from ASTextNode.
%hook ELMTextNode
- (void)setAttributedText:(NSAttributedString *)text {
    POYOCountSpot *s = spotOf(self, NO);
    if (s.shown && [text.string isEqualToString:s.shown]) { %orig; return; } // our own text coming back
    if (!POYOBool(kOn) && !s.shown) { %orig; return; }
    if (!mayBeCount(text) && s.role < POYORoleLike) { %orig; return; }
    if (!s) s = spotOf(self, YES);
    s.original = text;
    NSString *plain = text.string ?: @"", *composed = plain.length ? [s textFor:plain] : plain;
    if ([composed isEqualToString:plain]) {
        s.shown = nil;
        %orig;
    } else {
        s.shown = composed;
        NSAttributedString *styled = [[NSAttributedString alloc] initWithString:composed attributes:[text attributesAtIndex:0 effectiveRange:NULL]];
        %orig(styled);
    }
    if (s.role != POYORoleOther) refreshSoon(self, s);
}
- (void)updateAttributedText {
    %orig;
    NSAttributedString *text = self.attributedText;
    if (!POYOBool(kOn) || !mayBeCount(text)) return;
    POYOCountSpot *s = spotOf(self, NO);
    NSString *seen = s.shown ?: [(NSAttributedString *)s.original string];
    if (![text.string isEqualToString:seen]) self.attributedText = text; // it was stored without the setter
}
%end

#pragma mark - Rolling numbers

static NSString *rolled(YTRollingNumberView *view, NSString *text) {
    id node = currentNode;
    if (!node && NSThread.isMainThread)
        for (UIView *v = view.superview; v && !node; v = v.superview) { // [21.51.1] the view behind a node knows it
            id n = call(v, @"keepalive_node");
            if (isRolling(n)) node = n;
        }
    if (!node || ![text isKindOfClass:NSString.class] || !text.length) return text;
    POYOCountSpot *s = spotOf(node, NO);
    if (s.shown && [text isEqualToString:s.shown]) return text;
    if (!POYOBool(kOn) && !s.shown) return text;
    if (!s) s = spotOf(node, YES);
    s.original = text;
    NSString *composed = [s textFor:text];
    s.shown = [composed isEqualToString:text] ? nil : composed;
    if (s.role != POYORoleOther) refreshSoon(node, s);
    return composed;
}

// [21.51.1]
%hook YTRollingNumberNode
- (void)prepareInitialRollingNumberView {
    id outer = currentNode;
    currentNode = self;
    %orig;
    currentNode = outer;
}
- (void)updateRollingNumberView {
    id outer = currentNode;
    currentNode = self;
    %orig;
    currentNode = outer;
}
- (void)controllerDidApplyProperties {
    id outer = currentNode;
    currentNode = self;
    %orig;
    currentNode = outer;
}
%end
// Three forms of the same method. If one calls another, the inner one recognises the finished text and leaves it alone.
%hook YTRollingNumberView
// [header] Before 19.14.
- (void)setUpdatedCount:(NSString *)count updatedCountNumber:(NSNumber *)number font:(UIFont *)font color:(UIColor *)color skipAnimation:(BOOL)skip {
    %orig(rolled((YTRollingNumberView *)self, count), number, font, color, skip);
}
// [21.51.1]
- (void)setUpdatedCount:(NSString *)count updatedCountNumber:(NSNumber *)number font:(UIFont *)font fontAttributes:(id)attributes color:(UIColor *)color skipAnimation:(BOOL)skip {
    %orig(rolled((YTRollingNumberView *)self, count), number, font, attributes, color, skip);
}
// [21.51.1] The digits of a changed text do not line up with those of the old number, so it appears without rolling.
- (void)setUpdatedCount:(NSString *)count updatedCountNumber:(NSNumber *)number rollFromCount:(NSString *)from rollFromCountNumber:(NSNumber *)fromNumber font:(UIFont *)font fontAttributes:(id)attributes color:(UIColor *)color skipAnimation:(BOOL)skip {
    NSString *shown = rolled((YTRollingNumberView *)self, count);
    %orig(shown, number, from, fromNumber, font, attributes, color, skip || shown != count);
}
%end

#pragma mark - Shorts with native buttons

// Older versions only. In 21.51.1 this controller has no buttons and the method below is gone: Shorts buttons are built from
// elements there, which the text nodes above cover.

static NSHashTable *reelButtons; // main thread only

static void labelReel(YTReelWatchLikesController *c) {
    YTReelLikeModel *model = objc_getAssociatedObject(c, kModel);
    if (![c respondsToSelector:@selector(dislikeButton)] || ![model respondsToSelector:@selector(videoID)]) return;
    UIButton *button = (UIButton *)c.dislikeButton;
    if (![button isKindOfClass:UIButton.class]) return;
    NSString *before = objc_getAssociatedObject(button, kTitle);
    poyo_votes v;
    if (POYOBool(kOn) && POYOBool(kShorts)) {
        [POYODislikes want:model.videoID];
        if ([POYODislikes cached:model.videoID into:&v]) {
            NSString *text = dislikeText(&v), *now = [button titleForState:UIControlStateNormal] ?: @"";
            // Anything but our own last count is the app's title, which may have changed since.
            if (!before || ![now isEqualToString:objc_getAssociatedObject(button, kCount) ?: @""]) objc_setAssociatedObject(button, kTitle, now, OBJC_ASSOCIATION_COPY_NONATOMIC);
            objc_setAssociatedObject(button, kCount, text, OBJC_ASSOCIATION_COPY_NONATOMIC);
            [button setTitle:text forState:UIControlStateNormal];
            button.accessibilityValue = text;
            return;
        }
    }
    if (before) { // off, or nothing known about this Short
        if ([[button titleForState:UIControlStateNormal] isEqualToString:objc_getAssociatedObject(button, kCount)]) [button setTitle:before forState:UIControlStateNormal];
        button.accessibilityValue = nil;
        objc_setAssociatedObject(button, kTitle, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
    }
}
// [header]
%hook YTReelWatchLikesController
- (void)updateLikeButtonWithModel:(id)model animated:(BOOL)animated {
    %orig;
    if (!NSThread.isMainThread) return;
    objc_setAssociatedObject(self, kModel, model, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [reelButtons addObject:self];
    labelReel((YTReelWatchLikesController *)self);
}
%end

#pragma mark - The user's votes

static _Atomic(BOOL) serviceReports; // the like service is known to see the votes, so the dispatcher need not

static void voted(int status, id target) { // the app's numbers: 0 like, 1 dislike, 2 neither
    NSString *video = call(target, @"videoId");
    if (status < 0 || status > 2 || ![video isKindOfClass:NSString.class] || !video.length) return;
    [POYODislikes vote:status == 0 ? POYOVoteLike : status == 1 ? POYOVoteDislike : POYOVoteNone on:video];
}

// [21.51.1] Stands in for the like service until that has reported something. POYODislikes drops a repeated vote, so the first
// one cannot count twice either.
%hook YTELMDispatcher
- (void)handleCommand:(id)command sender:(id)sender completionBlock:(id)completion {
    %orig;
    if (serviceReports || ![command isKindOfClass:NSClassFromString(@"YTICommand")] || ![command respondsToSelector:@selector(hasLikeEndpoint)] || ![command hasLikeEndpoint]) return;
    YTILikeEndpoint *like = [(YTICommand *)command likeEndpoint];
    if ([like respondsToSelector:@selector(status)] && [like respondsToSelector:@selector(target)]) voted(like.status, like.target);
}
%end
static void requested(int status, id target) { serviceReports = YES; voted(status, target); }
// [21.51.1] The request behind the like buttons. One form may call the other; the repeated vote is dropped.
%hook YTLikeServiceImpl
- (void)makeRequestWithStatus:(int)status target:(id)target clickTrackingParams:(id)tracking queueContextParams:(id)queue requestParams:(id)params responseBlock:(id)response errorBlock:(id)error {
    %orig;
    requested(status, target);
}
- (void)makeRequestWithStatus:(int)status target:(id)target clickTrackingParams:(id)tracking queueContextParams:(id)queue requestParams:(id)params requestDispatchType:(int)type responseBlock:(id)response errorBlock:(id)error {
    %orig;
    requested(status, target);
}
%end
// [unverified] Its name in older versions, with two generations of the method.
%hook YTLikeService
- (void)makeRequestWithStatus:(int)status target:(id)target clickTrackingParams:(id)tracking requestParams:(id)params responseBlock:(id)response errorBlock:(id)error {
    %orig;
    requested(status, target);
}
- (void)makeRequestWithStatus:(int)status target:(id)target clickTrackingParams:(id)tracking requestParams:(id)params queueContextParams:(id)queue responseBlock:(id)response errorBlock:(id)error {
    %orig;
    requested(status, target);
}
%end

#pragma mark - Statistics button in PoyoTube's own settings

%hook POYOPageController
- (void)viewDidLoad {
    %orig;
    UIViewController *page = (UIViewController *)self;
    if (![page.title isEqualToString:POYOPageDislikes] || page.navigationItem.rightBarButtonItem) return;
    __weak UIViewController *weak = page;
    page.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithPrimaryAction:[UIAction actionWithTitle:@"Statistics" image:nil identifier:nil handler:^(UIAction *a) {
        [weak.navigationController pushViewController:POYODislikesStatisticsController() animated:YES];
    }]];
}
%end

%ctor {
    @autoreleasepool {
        NSString *page = POYOPageDislikes;
        POYOAddBool(kOn, YES, page, nil, @"Show dislikes", @"Counts come from Return YouTube Dislike, which receives the video ID. Your likes and dislikes are shared with it under a random ID.");
        POYOAddBool(kShorts, YES, page, nil, @"Include Shorts", nil).dependsOn = kOn;
        POYOAddBool(kPercent, NO, page, nil, @"Show as percentage", @"The share of dislikes among all votes.").dependsOn = kOn;
        POYOAddBool(kCompact, NO, page, nil, @"Narrow spacing", @"Puts the two counts closer together.").dependsOn = kOn;
        POYOAddBool(kEstimate, YES, page, nil, @"Estimate hidden likes", @"Shows a likely number when the uploader hides the like count.").dependsOn = kOn;
        POYOAddBool(@"dislikes.error_notice", YES, page, nil, @"Tell me when the service fails", nil).dependsOn = kOn;

        spots = [NSHashTable weakObjectsHashTable];
        reelButtons = [NSHashTable weakObjectsHashTable];
        void (^refreshAll)(NSNotification *) = ^(NSNotification *n) {
            NSString *key = n.userInfo[@"key"];
            if (key && ![key hasPrefix:@"dislikes."]) return;
            for (id node in spots.allObjects) refresh(node);
            for (id c in reelButtons.allObjects) labelReel(c);
        };
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        for (NSString *name in @[POYODislikesArrived, POYOSettingChanged, POYOVideoChanged])
            [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:refreshAll];
        // Ask early, so the count is usually there before the button.
        [center addObserverForName:POYOVideoChanged object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) {
            POYOPlayer *p = POYOPlayer.shared;
            if (p.videoID && (!p.isShort || POYOBool(kShorts))) [POYODislikes want:p.videoID];
        }];
        %init;
    }
}
