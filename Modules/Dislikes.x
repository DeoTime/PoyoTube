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
#import "OVLFilter.h"
#import "OVLPlayer.h"
#import "OVLSettings.h"

static NSString *const kOn = @"dislikes.enabled", *const kShorts = @"dislikes.shorts", *const kPercent = @"dislikes.percent",
    *const kCompact = @"dislikes.compact", *const kEstimate = @"dislikes.estimate_likes";

#pragma mark - Text

static NSString *shortCount(int64_t n) {
    NSLocale *locale = NSLocale.currentLocale;
    char text[48];
    ovl_format_count(n, locale.localeIdentifier.UTF8String ?: "en", locale.decimalSeparator.UTF8String ?: ".", text, sizeof text);
    return @(text);
}
static NSString *dislikeText(const ovl_votes *v) {
    if (!OVLBool(kPercent)) return shortCount(v->dislikes);
    static NSNumberFormatter *whole, *fine; static dispatch_once_t once;
    dispatch_once(&once, ^{
        whole = [NSNumberFormatter new]; whole.numberStyle = NSNumberFormatterPercentStyle; whole.maximumFractionDigits = 0;
        fine = [NSNumberFormatter new]; fine.numberStyle = NSNumberFormatterPercentStyle; fine.maximumFractionDigits = 1;
    });
    double share = ovl_dislike_share(v);
    return [share >= 0.01 ? whole : fine stringFromNumber:@(share)] ?: @"";
}

#pragma mark - Places that show a count

typedef NS_ENUM(NSInteger, OVLRole) { OVLRoleUnknown, OVLRoleOther, OVLRoleLike, OVLRoleShortsLike, OVLRoleDislike, OVLRoleShortsDislike };

// One text that belongs to a like or dislike button. Written on the main thread, read on any.
@interface OVLCountSpot : NSObject
@property (atomic) OVLRole role;
@property (atomic, copy) NSString *video;
@property (atomic, copy) NSString *shown; // what this module produced last
@property (atomic, copy) id original;     // the app's own NSString or NSAttributedString
@property (atomic) BOOL queued, labelled; // labelled: the VoiceOver text is ours
@end
@implementation OVLCountSpot
- (NSString *)likesFor:(NSString *)text votes:(const ovl_votes *)v {
    // Without a number the label is just the word "Like": the uploader hides the count.
    if (!OVLBool(kEstimate) || [text rangeOfCharacterFromSet:NSCharacterSet.decimalDigitCharacterSet].location != NSNotFound) return text;
    int64_t likes = ovl_estimated_likes(v);
    return likes > 0 ? shortCount(likes) : text;
}
- (NSString *)textFor:(NSString *)text {
    OVLRole role = self.role;
    ovl_votes v;
    if (role < OVLRoleLike || !OVLBool(kOn) || ![OVLDislikes cached:self.video into:&v]) return text;
    BOOL isShort = role == OVLRoleShortsLike || role == OVLRoleShortsDislike;
    if (isShort && !OVLBool(kShorts)) return text;
    if (role == OVLRoleDislike || role == OVLRoleShortsDislike) return dislikeText(&v);
    text = [self likesFor:text votes:&v];
    return isShort ? text : [NSString stringWithFormat:OVLBool(kCompact) ? @"%@ · %@" : @"%@  |  %@", text, dislikeText(&v)];
}
@end

static const void *kSpot = &kSpot, *kModel = &kModel, *kTitle = &kTitle, *kCount = &kCount;
static NSHashTable *spots; // nodes with a like or dislike role, main thread only

static OVLCountSpot *spotOf(id node, BOOL create) {
    OVLCountSpot *s = objc_getAssociatedObject(node, kSpot);
    if (!s && create) {
        s = [OVLCountSpot new];
        objc_setAssociatedObject(node, kSpot, s, OBJC_ASSOCIATION_RETAIN);
    }
    return s;
}

static OVLRole roleNamed(NSString *name) {
    if (!name.length) return OVLRoleUnknown;
    if ([name containsString:@"comment"]) return OVLRoleOther;
    // Component names as served by the app's backend; the "id.video" ones are [unverified].
    static NSArray<NSArray *> *table; static dispatch_once_t once;
    dispatch_once(&once, ^{
        table = @[@[@"shorts_dislike_button", @(OVLRoleShortsDislike)], @[@"reel_dislike_button", @(OVLRoleShortsDislike)],
                  @[@"shorts_like_button", @(OVLRoleShortsLike)], @[@"reel_like_button", @(OVLRoleShortsLike)],
                  @[@"id.video.dislike.button", @(OVLRoleDislike)], @[@"id.video.like.button", @(OVLRoleLike)],
                  @[@"segmented_like_dislike_button", @(OVLRoleLike)]];
    });
    for (NSArray *row in table) if ([name containsString:row[0]]) return [row[1] integerValue];
    return OVLRoleUnknown;
}
static id call(id target, NSString *name) {
    SEL sel = NSSelectorFromString(name);
    return [target respondsToSelector:sel] ? ((id (*)(id, SEL))objc_msgSend)(target, sel) : nil;
}
// Looks at the node and everything around it. The nearest button decides, but a comment anywhere above rules it out.
static OVLRole findRole(id node) {
    OVLRole found = OVLRoleUnknown;
    int depth = 0;
    for (id n = node; n && depth < 24; n = call(n, @"yogaParent") ?: call(n, @"supernode"), depth++) { // [header]
        id identifier = call(n, @"accessibilityIdentifier"), template = call(call(call(n, @"controller"), @"owningComponent"), @"templateURI"); // [header]
        for (id name in @[identifier ?: @"", template ?: @""]) {
            OVLRole r = [name isKindOfClass:NSString.class] ? roleNamed(name) : OVLRoleUnknown;
            if (r == OVLRoleOther) return r;
            if (!found) found = r;
        }
    }
    return found;
}

static NSString *videoFor(id node, OVLRole role) {
    if (role != OVLRoleShortsLike && role != OVLRoleShortsDislike) return OVLPlayer.shared.isShort ? nil : OVLPlayer.shared.videoID;
    // Neighbouring Shorts are laid out ahead of time, so ask the page that holds this button.
    Class page = NSClassFromString(@"YTReelPlayerViewController");
    for (UIResponder *r = call(node, @"closestViewController"); r && page; r = r.nextResponder) // [header]
        if ([r isKindOfClass:page]) {
            NSString *video = call(r, @"videoId"); // [header]
            if ([video isKindOfClass:NSString.class] && video.length) return video;
        }
    return OVLPlayer.shared.isShort ? OVLPlayer.shared.videoID : nil;
}

static BOOL isRolling(id node) { Class c = NSClassFromString(@"YTRollingNumberNode"); return c && [node isKindOfClass:c]; }
static YTRollingNumberView *numberViewOf(id node) {
    Class c = NSClassFromString(@"YTRollingNumberView");
    if (!c || ![node respondsToSelector:@selector(isNodeLoaded)] || ![node isNodeLoaded]) return nil;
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
static void describe(id node, OVLCountSpot *s, NSString *plain) {
    ovl_votes v;
    if (s.shown && s.role != OVLRoleShortsLike && [OVLDislikes cached:s.video into:&v]) {
        NSString *spoken = [dislikeText(&v) stringByAppendingString:@" dislikes"];
        [node setAccessibilityLabel:s.role == OVLRoleLike ? [NSString stringWithFormat:@"%@, %@", [s likesFor:plain votes:&v], spoken] : spoken];
        s.labelled = YES;
    } else if (s.labelled) {
        [node setAccessibilityLabel:isRolling(node) ? nil : plain];
        s.labelled = NO;
    }
}

// Finds out what the node is, then brings its text up to date. Main thread.
static void refresh(id node) {
    OVLCountSpot *s = spotOf(node, NO);
    if (!s || !s.original) return;
    if (s.role == OVLRoleUnknown) {
        s.role = findRole(node);
        if (s.role >= OVLRoleLike) [spots addObject:node];
    }
    if (s.role < OVLRoleLike) return;
    s.video = videoFor(node, s.role);
    if (OVLBool(kOn) && s.video && (OVLBool(kShorts) || !OVLPlayer.shared.isShort)) [OVLDislikes want:s.video];

    // Handing back the original lets the setter hook below compose the text again.
    id original = s.original;
    NSString *plain = [original isKindOfClass:NSAttributedString.class] ? [original string] : original;
    NSString *wanted = [s textFor:plain];
    if ([wanted isEqualToString:s.shown ?: plain]) { describe(node, s, plain); return; }
    if (isRolling(node)) {
        YTRollingNumberView *view = numberViewOf(node);
        if (!view) return;
        renumber(node, view, original);
        if ([node respondsToSelector:@selector(relayoutNode)]) [node relayoutNode];
    } else {
        [(ELMTextNode *)node setAttributedText:original];
        [(ELMTextNode *)node setNeedsLayout];
    }
    describe(node, s, plain);
}
static void refreshSoon(id node, OVLCountSpot *s) {
    if (s.queued) return;
    s.queued = YES;
    __weak id weak = node;
    // The tree around a node is complete only after the current pass.
    dispatch_async(dispatch_get_main_queue(), ^{ s.queued = NO; id n = weak; if (n) refresh(n); });
}

#pragma mark - Text nodes

static BOOL mayBeCount(NSAttributedString *text) {
    if (!text.length || text.length > 24 || !(OVLCurrentSurface() & (OVLSurfaceWatch | OVLSurfaceShorts))) return NO;
    return [text.string rangeOfString:@"\uFFFC"].location == NSNotFound; // no embedded images
}

// [header]
%hook ELMTextNode
- (void)setAttributedText:(NSAttributedString *)text {
    OVLCountSpot *s = spotOf(self, NO);
    if (s.shown && [text.string isEqualToString:s.shown]) { %orig; return; } // our own text coming back
    if (!OVLBool(kOn) && !s.shown) { %orig; return; }
    if (!mayBeCount(text) && s.role < OVLRoleLike) { %orig; return; }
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
    if (s.role != OVLRoleOther) refreshSoon(self, s);
}
- (void)updateAttributedText {
    %orig;
    NSAttributedString *text = self.attributedText;
    if (!OVLBool(kOn) || !mayBeCount(text)) return;
    OVLCountSpot *s = spotOf(self, NO);
    NSString *seen = s.shown ?: [(NSAttributedString *)s.original string];
    if (![text.string isEqualToString:seen]) self.attributedText = text; // it was stored without the setter
}
%end

#pragma mark - Rolling numbers

static NSString *rolled(YTRollingNumberView *view, NSString *text) {
    id node = currentNode;
    if (!node && NSThread.isMainThread)
        for (UIView *v = view.superview; v && !node; v = v.superview) { // [header] the view behind a node knows it
            id n = call(v, @"keepalive_node");
            if (isRolling(n)) node = n;
        }
    if (!node || ![text isKindOfClass:NSString.class] || !text.length) return text;
    OVLCountSpot *s = spotOf(node, NO);
    if (s.shown && [text isEqualToString:s.shown]) return text;
    if (!OVLBool(kOn) && !s.shown) return text;
    if (!s) s = spotOf(node, YES);
    s.original = text;
    NSString *composed = [s textFor:text];
    s.shown = [composed isEqualToString:text] ? nil : composed;
    if (s.role != OVLRoleOther) refreshSoon(node, s);
    return composed;
}

// [header]
%hook YTRollingNumberNode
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
%hook YTRollingNumberView
// [header] Two generations of the same method.
- (void)setUpdatedCount:(NSString *)count updatedCountNumber:(NSNumber *)number font:(UIFont *)font color:(UIColor *)color skipAnimation:(BOOL)skip {
    %orig(rolled((YTRollingNumberView *)self, count), number, font, color, skip);
}
- (void)setUpdatedCount:(NSString *)count updatedCountNumber:(NSNumber *)number font:(UIFont *)font fontAttributes:(id)attributes color:(UIColor *)color skipAnimation:(BOOL)skip {
    %orig(rolled((YTRollingNumberView *)self, count), number, font, attributes, color, skip);
}
%end

#pragma mark - Shorts with native buttons

static NSHashTable *reelButtons; // main thread only

static void labelReel(YTReelWatchLikesController *c) {
    YTReelLikeModel *model = objc_getAssociatedObject(c, kModel);
    if (![c respondsToSelector:@selector(dislikeButton)] || ![model respondsToSelector:@selector(videoID)]) return;
    UIButton *button = (UIButton *)c.dislikeButton;
    if (![button isKindOfClass:UIButton.class]) return;
    NSString *before = objc_getAssociatedObject(button, kTitle);
    ovl_votes v;
    if (OVLBool(kOn) && OVLBool(kShorts)) {
        [OVLDislikes want:model.videoID];
        if ([OVLDislikes cached:model.videoID into:&v]) {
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

static void voted(int status, id target) { // the app's numbers: 0 like, 1 dislike, 2 neither
    NSString *video = call(target, @"videoId");
    if (status < 0 || status > 2 || ![video isKindOfClass:NSString.class] || !video.length) return;
    [OVLDislikes vote:status == 0 ? OVLVoteLike : status == 1 ? OVLVoteDislike : OVLVoteNone on:video];
}

// [header]
%hook YTELMDispatcher
- (void)handleCommand:(id)command sender:(id)sender completionBlock:(id)completion {
    %orig;
    if (![command isKindOfClass:NSClassFromString(@"YTICommand")] || ![command respondsToSelector:@selector(hasLikeEndpoint)] || ![command hasLikeEndpoint]) return;
    YTILikeEndpoint *like = [(YTICommand *)command likeEndpoint];
    if ([like respondsToSelector:@selector(status)]) voted(like.status, like.target);
}
%end
// [unverified] The request that every kind of like button ends in. Two generations of the method.
%hook YTLikeService
- (void)makeRequestWithStatus:(int)status target:(id)target clickTrackingParams:(id)tracking requestParams:(id)params responseBlock:(id)response errorBlock:(id)error {
    %orig;
    voted(status, target);
}
- (void)makeRequestWithStatus:(int)status target:(id)target clickTrackingParams:(id)tracking requestParams:(id)params queueContextParams:(id)queue responseBlock:(id)response errorBlock:(id)error {
    %orig;
    voted(status, target);
}
%end

%ctor {
    @autoreleasepool {
        NSString *page = OVLPageDislikes;
        OVLAddBool(kOn, YES, page, nil, @"Show dislikes", @"Counts come from Return YouTube Dislike, which receives the video ID. Your likes and dislikes are shared with it under a random ID.");
        OVLAddBool(kShorts, YES, page, nil, @"Include Shorts", nil).dependsOn = kOn;
        OVLAddBool(kPercent, NO, page, nil, @"Show as percentage", @"The share of dislikes among all votes.").dependsOn = kOn;
        OVLAddBool(kCompact, NO, page, nil, @"Narrow spacing", @"Puts the two counts closer together.").dependsOn = kOn;
        OVLAddBool(kEstimate, YES, page, nil, @"Estimate hidden likes", @"Shows a likely number when the uploader hides the like count.").dependsOn = kOn;
        OVLAddBool(@"dislikes.error_notice", YES, page, nil, @"Tell me when the service fails", nil).dependsOn = kOn;

        spots = [NSHashTable weakObjectsHashTable];
        reelButtons = [NSHashTable weakObjectsHashTable];
        void (^refreshAll)(NSNotification *) = ^(NSNotification *n) {
            NSString *key = n.userInfo[@"key"];
            if (key && ![key hasPrefix:@"dislikes."]) return;
            for (id node in spots.allObjects) refresh(node);
            for (id c in reelButtons.allObjects) labelReel(c);
        };
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        for (NSString *name in @[OVLDislikesArrived, OVLSettingChanged, OVLVideoChanged])
            [center addObserverForName:name object:nil queue:NSOperationQueue.mainQueue usingBlock:refreshAll];
        // Ask early, so the count is usually there before the button.
        [center addObserverForName:OVLVideoChanged object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) {
            OVLPlayer *p = OVLPlayer.shared;
            if (p.videoID && (!p.isShort || OVLBool(kShorts))) [OVLDislikes want:p.videoID];
        }];
        %init;
    }
}
