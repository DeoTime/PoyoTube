// Replaces video thumbnails with community ones or with still frames, and swaps blocked image hosts.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <YouTubeHeader/ELMImageNode.h>
#import <YouTubeHeader/YTIThumbnailDetails_Thumbnail.h>
#import "NetClient.h"
#import "OVLFilter.h"
#import "OVLPlayer.h"
#import "OVLSettings.h"
#import "ovl_logic.h"

static NSString *const kServer = @"thumbnails.dearrow_server", *const kDefaultServer = @"https://dearrow-thumb.ajay.app/api/v1/getThumbnail";
static NSString *const kFast = @"thumbnails.stills_fast", *const kMoment = @"thumbnails.still_time", *const kSwap = @"thumbnails.swap_host";
static const NSTimeInterval kServicePause = 5 * 60, kServiceTrust = 5 * 60, kStillRetry = 10 * 60;

static NSTimeInterval uptime(void) { return NSProcessInfo.processInfo.systemUptime; }
static void onMain(dispatch_block_t block) { dispatch_async(dispatch_get_main_queue(), block); }

#pragma mark - Is the service there?

typedef NS_ENUM(NSInteger, OVLHealth) { OVLHealthUnknown, OVLHealthUp, OVLHealthDown };
static OVLHealth health;
static NSTimeInterval healthUntil;
static BOOL asking;
static NSMutableArray<dispatch_block_t> *waiting; // run once the service has answered
static NSObject *lock; // guards everything in this section

// One question every few minutes replaces a check per image. later runs only if the answer is not known yet.
static OVLHealth serviceHealth(NSURL *example, dispatch_block_t later) {
    OVLHealth last;
    @synchronized (lock) {
        if (uptime() < healthUntil) return health;
        last = health == OVLHealthUp ? OVLHealthUp : OVLHealthUnknown; // keep going while asking again
        if (later && last == OVLHealthUnknown && waiting.count < 200) [waiting addObject:later];
        if (asking) return last;
        asking = YES;
    }
    OVLNetProbe(example, ^(NSInteger status, BOOL isImage) {
        BOOL up = isImage;
        NSArray<dispatch_block_t> *blocks;
        BOOL wasDown;
        @synchronized (lock) {
            wasDown = health == OVLHealthDown;
            health = up ? OVLHealthUp : OVLHealthDown;
            healthUntil = uptime() + (up ? kServiceTrust : kServicePause);
            asking = NO;
            blocks = [waiting copy];
            [waiting removeAllObjects];
        }
        if (up) for (dispatch_block_t b in blocks) b();
        else if (!wasDown && OVLBool(@"thumbnails.error_notice"))
            onMain(^{ OVLToast(@"DeArrow is unavailable. Showing the original thumbnails for now."); });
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
    OVLNetProbe([NSURL URLWithString:address], ^(NSInteger status, BOOL isImage) {
        [stills setObject:@(isImage ? 0 : uptime() + kStillRetry) forKey:address];
        NSArray<void (^)(BOOL)> *blocks;
        @synchronized (lock) { blocks = probes[address]; [probes removeObjectForKey:address]; }
        for (void (^block)(BOOL) in blocks) block(isImage);
    });
    return -1;
}

// A frame to show now, or nil if there is none. An unproven one is only used when again() can take it back.
static NSString *stillFor(NSString *address, const ovl_thumb *t, BOOL sharpenLater, dispatch_block_t again) {
    NSString *moment = OVLString(kMoment);
    int which = [moment isEqualToString:@"start"] ? 1 : [moment isEqualToString:@"end"] ? 3 : 2;
    char out[256];
    BOOL fast = OVLBool(kFast);
    int common = ovl_thumb_still_quality(t->quality, true), best = ovl_thumb_still_quality(t->quality, fast);
    if (!ovl_thumb_still(address.UTF8String, t, which, common, out, sizeof out)) return nil;
    NSString *small = @(out);
    if (fast) return small;
    if (best != common && ovl_thumb_still(address.UTF8String, t, which, best, out, sizeof out)) {
        NSString *large = @(out);
        int there = askStill(large, again ? ^(BOOL exists) { if (!exists || sharpenLater) again(); } : (void (^)(BOOL))nil);
        if (there == 1) return large;
        if (there < 0) { int known = knownStill(small); return known == 1 || (known < 0 && again) ? small : nil; }
    }
    int there = askStill(small, again ? ^(BOOL exists) { if (!exists) again(); } : (void (^)(BOOL))nil);
    return there == 1 || (there < 0 && again) ? small : nil;
}

#pragma mark - Choosing

static NSString *styleForSurface(OVLSurface s) {
    NSString *key = s & (OVLSurfaceWatch | OVLSurfaceShorts) ? @"player" : s & OVLSurfaceSearch ? @"search"
        : s & OVLSurfaceSubscriptions ? @"subscriptions" : s & OVLSurfaceLibrary ? @"library" : @"home";
    return OVLString([@"thumbnails.style." stringByAppendingString:key]);
}

// The address to show right now, or nil for the original. again is called, on any thread, when asking once more would give
// a different answer; pass nil when the image cannot be changed afterwards.
static NSURL *replacement(NSURL *url, dispatch_block_t again) {
    NSString *address = url.absoluteString;
    if (!address.length || [url isFileURL]) return nil;
    ovl_thumb t;
    if (!ovl_thumb_parse(address.UTF8String, &t)) {
        char out[2048];
        return OVLBool(kSwap) && ovl_swap_image_host(address.UTF8String, out, sizeof out) ? [NSURL URLWithString:@(out)] : nil;
    }
    NSString *style = styleForSurface(OVLCurrentSurface());
    BOOL onlyStills = [style isEqualToString:@"stills"], both = [style isEqualToString:@"dearrow_stills"];
    if (!onlyStills && !both && ![style isEqualToString:@"dearrow"]) return nil;
    NSString *still = onlyStills || both ? stillFor(address, &t, onlyStills, again) : nil;
    NSURL *stillURL = still ? [NSURL URLWithString:still] : nil;
    if (onlyStills) return stillURL;

    // The service redirects to the second address when nobody has submitted a thumbnail. The query of the original carries
    // tracking values that are none of its business.
    NSString *plain = [address substringToIndex:MIN((NSUInteger)t.end_at, address.length)];
    NSURL *(^community)(NSString *) = ^(NSString *fallback) { return OVLNetURL(OVLString(kServer), @"", @{@"videoID": @(t.id), @"redirectUrl": fallback}); };
    NSURL *shown = community(still ?: plain);
    if (!shown) return stillURL;
    // The health question uses the original as fallback, which certainly exists, so anything but an image means trouble.
    return serviceHealth(community(plain), again) == OVLHealthUp ? shown : stillURL;
}

#pragma mark - Hooks

static const void *kOriginal = &kOriginal;

// [header]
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

// [header] Used by views that are not built from elements. The answer must be immediate, so it relies on what is known and
// the first look at a video may show the original.
%hook YTIThumbnailDetails_Thumbnail
- (NSString *)URL {
    NSString *address = %orig;
    if (![address isKindOfClass:NSString.class] || !address.length) return address;
    NSURL *url = [NSURL URLWithString:address], *now = url ? replacement(url, nil) : nil;
    return now ? now.absoluteString : address;
}
%end

%ctor {
    @autoreleasepool {
        lock = [NSObject new];
        waiting = [NSMutableArray new];
        probes = [NSMutableDictionary new];
        stills = [NSCache new];
        stills.countLimit = 2000;

        NSString *page = OVLPageThumbnails, *where = @"Thumbnails in", *community = @"DeArrow", *frames = @"Still frames";
        NSArray *values = @[@"original", @"dearrow", @"dearrow_stills", @"stills"];
        NSArray *titles = @[@"Original", @"DeArrow", @"DeArrow, else still frame", @"Still frame"];
        NSArray *places = @[@[@"home", @"Home and other feeds"], @[@"subscriptions", @"Subscriptions"], @[@"library", @"You and playlists"],
                            @[@"player", @"Below the video"], @[@"search", @"Search results"]];
        for (NSArray *p in places) OVLAddChoice([@"thumbnails.style." stringByAppendingString:p[0]], @"original", values, titles, page, where, p[1], nil);
        OVLAddString(kServer, OVLKindString, kDefaultServer, page, community, @"Service address", @"DeArrow offers thumbnails chosen by viewers. It receives the IDs of the videos shown to you.");
        OVLAddBool(@"thumbnails.error_notice", YES, page, community, @"Tell me when the service fails", nil);
        OVLAddChoice(kMoment, @"middle", @[@"start", @"middle", @"end"], @[@"Beginning", @"Middle", @"End"], page, frames, @"Take the frame from the", nil);
        OVLAddBool(kFast, NO, page, frames, @"Medium quality only", @"Shows frames without checking first that they exist. Faster, but live streams and premieres can stay blank.");
        OVLAddBool(kSwap, NO, page, @"Connection", @"Use another image server", @"Try this if channel pictures or post images do not load in your region.");

        // Another server deserves a fresh question.
        [NSNotificationCenter.defaultCenter addObserverForName:OVLSettingChanged object:nil queue:nil usingBlock:^(NSNotification *n) {
            if ([n.userInfo[@"key"] isEqual:kServer]) @synchronized (lock) { health = OVLHealthUnknown; healthUntil = 0; }
        }];

        // Protobuf accessors appear on first use. Ask for this one, or there is nothing to hook.
        Class message = NSClassFromString(@"YTIThumbnailDetails_Thumbnail");
        if (message) class_getInstanceMethod(message, @selector(URL));
        %init;
    }
}
