// Replaces video thumbnails with community ones or with still frames, and swaps blocked image hosts.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <YouTubeHeader/ELMImageNode.h>
#import "NetClient.h"
#import "POYOFilter.h"
#import "POYOPlayer.h"
#import "POYOSettings.h"
#import "poyo_logic.h"

static NSString *const kServer = @"thumbnails.dearrow_server", *const kDefaultServer = @"https://dearrow-thumb.ajay.app/api/v1/getThumbnail";
static NSString *const kFast = @"thumbnails.stills_fast", *const kMoment = @"thumbnails.still_time", *const kSwap = @"thumbnails.swap_host";
static const NSTimeInterval kServicePause = 5 * 60, kServiceTrust = 5 * 60, kStillRetry = 10 * 60;

static NSTimeInterval uptime(void) { return NSProcessInfo.processInfo.systemUptime; }
static void onMain(dispatch_block_t block) { dispatch_async(dispatch_get_main_queue(), block); }

#pragma mark - Is the service there?

typedef NS_ENUM(NSInteger, POYOHealth) { POYOHealthUnknown, POYOHealthUp, POYOHealthDown };
static POYOHealth health;
static NSTimeInterval healthUntil;
static BOOL asking;
static NSMutableArray<dispatch_block_t> *waiting; // run once the service has answered
static NSObject *lock; // guards everything in this section

// One question every few minutes replaces a check per image. later runs only if the answer is not known yet.
static POYOHealth serviceHealth(NSURL *example, dispatch_block_t later) {
    POYOHealth last;
    @synchronized (lock) {
        if (uptime() < healthUntil) return health;
        last = health == POYOHealthUp ? POYOHealthUp : POYOHealthUnknown; // keep going while asking again
        if (later && last == POYOHealthUnknown && waiting.count < 200) [waiting addObject:later];
        if (asking) return last;
        asking = YES;
    }
    POYONetProbe(example, ^(NSInteger status, BOOL isImage) {
        BOOL up = isImage;
        NSArray<dispatch_block_t> *blocks;
        BOOL wasDown;
        @synchronized (lock) {
            wasDown = health == POYOHealthDown;
            health = up ? POYOHealthUp : POYOHealthDown;
            healthUntil = uptime() + (up ? kServiceTrust : kServicePause);
            asking = NO;
            blocks = [waiting copy];
            [waiting removeAllObjects];
        }
        if (up) for (dispatch_block_t b in blocks) b();
        else if (!wasDown && POYOBool(@"thumbnails.error_notice"))
            onMain(^{ POYOToast(@"DeArrow is unavailable. Showing the original thumbnails for now."); });
    });
    return last;
}

#pragma mark - Which frames exist?

static NSCache<NSString *, NSNumber *> *stills; // URL -> 0 if it exists, else the time to ask again
static NSMutableDictionary<NSString *, NSMutableArray<void (^)(BOOL)> *> *probes; // questions under way, guarded by lock

// 1 yes, 0 no, -1 not known.
static int knownStill(NSString *address) {
    NSNumber *known = [stills objectForKey:address];
    if (known && known.doubleValue == 0) return 1;
    return known && known.doubleValue > uptime() ? 0 : -1;
}
// The same, but finds out if it is not known; later(exists) follows then.
static int askStill(NSString *address, void (^later)(BOOL)) {
    int known = knownStill(address);
    if (known >= 0) return known;
    @synchronized (lock) {
        NSMutableArray *list = probes[address];
        if (list) { if (later) [list addObject:later]; return -1; }
        list = [NSMutableArray new];
        if (later) [list addObject:later];
        probes[address] = list;
    }
    POYONetProbe([NSURL URLWithString:address], ^(NSInteger status, BOOL isImage) {
        [stills setObject:@(isImage ? 0 : uptime() + kStillRetry) forKey:address];
        NSArray<void (^)(BOOL)> *blocks;
        @synchronized (lock) { blocks = probes[address]; [probes removeObjectForKey:address]; }
        for (void (^block)(BOOL) in blocks) block(isImage);
    });
    return -1;
}

// A frame to show now, or nil if there is none. An unproven one is only used when again() can take it back.
static NSString *stillFor(NSString *address, const poyo_thumb *t, BOOL sharpenLater, dispatch_block_t again) {
    NSString *moment = POYOString(kMoment);
    int which = [moment isEqualToString:@"start"] ? 1 : [moment isEqualToString:@"end"] ? 3 : 2;
    char out[256];
    BOOL fast = POYOBool(kFast);
    int common = poyo_thumb_still_quality(t->quality, true), best = poyo_thumb_still_quality(t->quality, fast);
    if (!poyo_thumb_still(address.UTF8String, t, which, common, out, sizeof out)) return nil;
    NSString *small = @(out);
    if (fast) return small;
    if (best != common && poyo_thumb_still(address.UTF8String, t, which, best, out, sizeof out)) {
        NSString *large = @(out);
        int there = askStill(large, again ? ^(BOOL exists) { if (!exists || sharpenLater) again(); } : (void (^)(BOOL))nil);
        if (there == 1) return large;
        if (there < 0) { int known = knownStill(small); return known == 1 || (known < 0 && again) ? small : nil; }
    }
    int there = askStill(small, again ? ^(BOOL exists) { if (!exists) again(); } : (void (^)(BOOL))nil);
    return there == 1 || (there < 0 && again) ? small : nil;
}

#pragma mark - Choosing

static NSString *styleForSurface(POYOSurface s) {
    NSString *key = s & (POYOSurfaceWatch | POYOSurfaceShorts) ? @"player" : s & POYOSurfaceSearch ? @"search"
        : s & POYOSurfaceSubscriptions ? @"subscriptions" : s & POYOSurfaceLibrary ? @"library" : @"home";
    return POYOString([@"thumbnails.style." stringByAppendingString:key]);
}

// The address to show right now, or nil for the original. again is called, on any thread, when asking once more would give
// a different answer; pass nil when the image cannot be changed afterwards.
static NSURL *replacement(NSURL *url, dispatch_block_t again) {
    NSString *address = url.absoluteString;
    if (!address.length || [url isFileURL]) return nil;
    poyo_thumb t;
    if (!poyo_thumb_parse(address.UTF8String, &t)) {
        char out[2048];
        return POYOBool(kSwap) && poyo_swap_image_host(address.UTF8String, out, sizeof out) ? [NSURL URLWithString:@(out)] : nil;
    }
    NSString *style = styleForSurface(POYOCurrentSurface());
    BOOL onlyStills = [style isEqualToString:@"stills"], both = [style isEqualToString:@"dearrow_stills"];
    if (!onlyStills && !both && ![style isEqualToString:@"dearrow"]) return nil;
    NSString *still = onlyStills || both ? stillFor(address, &t, onlyStills, again) : nil;
    NSURL *stillURL = still ? [NSURL URLWithString:still] : nil;
    if (onlyStills) return stillURL;

    // The service redirects to the second address when nobody has submitted a thumbnail. The query of the original carries
    // tracking values that are none of its business.
    NSString *plain = [address substringToIndex:MIN((NSUInteger)t.end_at, address.length)];
    NSURL *(^community)(NSString *) = ^(NSString *fallback) { return POYONetURL(POYOString(kServer), @"", @{@"videoID": @(t.id), @"redirectUrl": fallback}); };
    NSURL *shown = community(still ?: plain);
    if (!shown) return stillURL;
    // The health question uses the original as fallback, which certainly exists, so anything but an image means trouble.
    return serviceHealth(community(plain), again) == POYOHealthUp ? shown : stillURL;
}

#pragma mark - Hooks

static const void *kOriginal = &kOriginal;

// [21.51.1] setURL: is inherited from ASNetworkImageNode.
%hook ELMImageNode
- (void)setURL:(NSURL *)url {
    BOOL usable = [url isKindOfClass:NSURL.class];
    if (usable || objc_getAssociatedObject(self, kOriginal)) objc_setAssociatedObject(self, kOriginal, usable ? url : nil, OBJC_ASSOCIATION_RETAIN);
    if (!usable) { %orig; return; }
    __weak ELMImageNode *weak = (ELMImageNode *)self;
    NSURL *now = replacement(url, ^{
        onMain(^{
            ELMImageNode *node = weak;
            // The node may show another video by now.
            if (node && [objc_getAssociatedObject(node, kOriginal) isEqual:url]) [node setURL:url];
        });
    });
    if (now) %orig(now); else %orig;
}
%end

// [21.51.1] Loads the images of views that are not built from elements. The answer must be immediate, so it relies on what is
// known and the first look at a video may show the original. An address replaced above is not recognised as a thumbnail any
// more and passes unchanged.
static NSURL *replacementNow(id url) { return [url isKindOfClass:NSURL.class] ? replacement(url, nil) : nil; }
%hook YTAccountScopedImageServiceImpl
// The cache is asked first. It has to be asked for the same image, or an original from earlier would win.
- (id)cachedImageWithURL:(NSURL *)url {
    NSURL *now = replacementNow(url);
    return now ? %orig(now) : %orig;
}
- (id)makeImageRequestWithURL:(NSURL *)url unmodifiedURL:(NSURL *)unmodified useOfflineImageSource:(BOOL)offline metrics:(id)metrics loggingNonce:(id)nonce responseBlock:(id)response errorBlock:(id)error {
    NSURL *now = offline ? nil : replacementNow(url); // downloads keep the image stored with them
    return now ? %orig(now, now, offline, metrics, nonce, response, error) : %orig;
}
%end

%ctor {
    @autoreleasepool {
        lock = [NSObject new];
        waiting = [NSMutableArray new];
        probes = [NSMutableDictionary new];
        stills = [NSCache new];
        stills.countLimit = 2000;

        NSString *page = POYOPageThumbnails, *where = @"Thumbnails in", *community = @"DeArrow", *frames = @"Still frames";
        NSArray *values = @[@"original", @"dearrow", @"dearrow_stills", @"stills"];
        NSArray *titles = @[@"Original", @"DeArrow", @"DeArrow, else still frame", @"Still frame"];
        NSArray *places = @[@[@"home", @"Home and other feeds"], @[@"subscriptions", @"Subscriptions"], @[@"library", @"You and playlists"],
                            @[@"player", @"Below the video"], @[@"search", @"Search results"]];
        for (NSArray *p in places) POYOAddChoice([@"thumbnails.style." stringByAppendingString:p[0]], @"original", values, titles, page, where, p[1], nil);
        POYOAddString(kServer, POYOKindString, kDefaultServer, page, community, @"Service address", @"DeArrow offers thumbnails chosen by viewers. It receives the IDs of the videos shown to you.");
        POYOAddBool(@"thumbnails.error_notice", YES, page, community, @"Tell me when the service fails", nil);
        POYOAddChoice(kMoment, @"middle", @[@"start", @"middle", @"end"], @[@"Beginning", @"Middle", @"End"], page, frames, @"Take the frame from the", nil);
        POYOAddBool(kFast, NO, page, frames, @"Medium quality only", @"Shows frames without checking first that they exist. Faster, but live streams and premieres can stay blank.");
        POYOAddBool(kSwap, NO, page, @"Connection", @"Use another image server", @"Try this if channel pictures or post images do not load in your region.");

        // Another server deserves a fresh question.
        [NSNotificationCenter.defaultCenter addObserverForName:POYOSettingChanged object:nil queue:nil usingBlock:^(NSNotification *n) {
            if ([n.userInfo[@"key"] isEqual:kServer]) @synchronized (lock) { health = POYOHealthUnknown; healthUntil = 0; }
        }];
        %init;
    }
}
