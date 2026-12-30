#import "DislikesAPI.h"
#import "NetClient.h"
#import "OVLPlayer.h"
#import "OVLSettings.h"

NSString *const OVLDislikesArrived = @"OVLDislikesArrived";
static NSString *const kServer = @"https://returnyoutubedislikeapi.com", *const kUserID = @"dislikes.user";
static const NSTimeInterval kKeep = 7 * 60, kRetry = 3 * 60, kPauseLimited = 10 * 60, kPauseOffline = 2 * 60, kCounted = 60;

@interface OVLDislikeEntry : NSObject {
    @public
    ovl_votes votes;
    BOOL known, loading;
    CFTimeInterval at, asked, voted;
    OVLVote mine;
}
@end
@implementation OVLDislikeEntry
@end

static NSMutableDictionary<NSString *, OVLDislikeEntry *> *entries; // guarded by the class
static CFTimeInterval pausedUntil;
static BOOL toldAboutFailure;

static CFTimeInterval uptime(void) { return NSProcessInfo.processInfo.systemUptime; }
static int64_t count(NSDictionary *json, NSString *key) {
    id v = json[key];
    return [v isKindOfClass:NSNumber.class] && [v longLongValue] >= 0 ? [v longLongValue] : -1;
}

@implementation OVLDislikes
+ (void)initialize { if (self == OVLDislikes.class) entries = [NSMutableDictionary new]; }

+ (BOOL)cached:(NSString *)videoID into:(ovl_votes *)votes {
    if (!videoID.length) return NO;
    @synchronized (self) {
        OVLDislikeEntry *e = entries[videoID];
        if (!e || !e->known) return NO;
        *votes = ovl_votes_with(e->votes, (int)e->mine);
        return YES;
    }
}

+ (void)want:(NSString *)videoID {
    if (!videoID.length || !OVLBool(@"dislikes.enabled")) return;
    @synchronized (self) {
        CFTimeInterval now = uptime();
        OVLDislikeEntry *e = entries[videoID];
        if (now < pausedUntil || e->loading || (e && e->at > 0 && now - e->at < (e->known ? kKeep : kRetry))) return;
        if (!e) {
            [self makeRoom];
            e = entries[videoID] = [OVLDislikeEntry new];
        }
        e->loading = YES; e->asked = now;
    }
    OVLNetGet(OVLNetURL(kServer, @"/votes", @{@"videoId": videoID}), 6, ^(NSInteger status, id json, NSString *text) {
        [self store:status == 200 && [json isKindOfClass:NSDictionary.class] ? json : nil for:videoID status:status];
    });
}
// Called with the lock held.
+ (void)makeRoom {
    if (entries.count < 200) return;
    NSArray *byAge = [entries keysSortedByValueUsingComparator:^NSComparisonResult(OVLDislikeEntry *a, OVLDislikeEntry *b) { return [@(a->at) compare:@(b->at)]; }];
    for (NSString *k in [byAge subarrayWithRange:NSMakeRange(0, 100)]) if (!entries[k]->loading) [entries removeObjectForKey:k];
}

+ (void)store:(NSDictionary *)json for:(NSString *)videoID status:(NSInteger)status {
    ovl_votes v = {.likes = count(json, @"likes"), .dislikes = count(json, @"dislikes"), .raw_likes = count(json, @"rawLikes"), .raw_dislikes = count(json, @"rawDislikes")};
    BOOL good = json && v.likes >= 0 && v.dislikes >= 0, tell = NO;
    @synchronized (self) {
        OVLDislikeEntry *e = entries[videoID];
        if (!e) return;
        e->loading = NO;
        e->at = uptime();
        if (good) {
            e->votes = v; e->known = YES;
            if (e->voted + kCounted < e->asked) e->mine = OVLVoteNone; // part of the service's numbers by now
            toldAboutFailure = NO;
        } else if (status == 429) pausedUntil = uptime() + kPauseLimited;
        else if (status == 0 || status >= 500) pausedUntil = uptime() + kPauseOffline;
        tell = !good && status != 404 && status != 401 && !toldAboutFailure && OVLBool(@"dislikes.error_notice");
        if (tell) toldAboutFailure = YES;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        if (tell) OVLToast(status == 429 ? @"The dislike service asked for a pause." : [NSString stringWithFormat:@"Dislikes are unavailable: %@.", OVLNetProblem(status)]);
        if (good) [self announce:videoID];
    });
}
+ (void)announce:(NSString *)videoID { [NSNotificationCenter.defaultCenter postNotificationName:OVLDislikesArrived object:nil userInfo:@{@"video": videoID}]; }

#pragma mark - Voting

// The puzzle: base64 challenge and difficulty in, base64 answer out.
+ (NSString *)solve:(id)json {
    if (![json isKindOfClass:NSDictionary.class] || ![json[@"challenge"] isKindOfClass:NSString.class] || ![json[@"difficulty"] isKindOfClass:NSNumber.class]) return nil;
    NSData *challenge = [[NSData alloc] initWithBase64EncodedString:json[@"challenge"] options:NSDataBase64DecodingIgnoreUnknownCharacters];
    uint8_t answer[4];
    if (challenge.length != 16 || !ovl_solve_puzzle(challenge.bytes, [json[@"difficulty"] intValue], answer)) return nil;
    return [[NSData dataWithBytes:answer length:sizeof answer] base64EncodedStringWithOptions:0];
}
// Waits for one request. Only used on the voting queue.
+ (id)ask:(NSString *)path query:(NSDictionary *)query post:(NSDictionary *)body status:(NSInteger *)status {
    dispatch_semaphore_t arrived = dispatch_semaphore_create(0);
    __block id answer = nil;
    __block NSInteger code = 0;
    @synchronized (self) { if (uptime() < pausedUntil) { *status = 429; return nil; } }
    OVLNetDone done = ^(NSInteger s, id json, NSString *text) { code = s; answer = json; dispatch_semaphore_signal(arrived); };
    NSURL *url = OVLNetURL(kServer, path, query);
    if (body) OVLNetPost(url, body, 15, done); else OVLNetGet(url, 15, done);
    dispatch_semaphore_wait(arrived, DISPATCH_TIME_FOREVER); // the request always ends, at the latest by its timeout
    *status = code;
    if (code == 429) @synchronized (self) { pausedUntil = uptime() + kPauseLimited; }
    return code == 200 ? answer : nil;
}
+ (NSString *)registeredUser {
    NSString *user = OVLPrivateValue(kUserID);
    if ([user isKindOfClass:NSString.class] && user.length) return user;
    NSInteger status = 0;
    user = OVLRandomToken(36);
    NSString *answer = [self solve:[self ask:@"/puzzle/registration" query:@{@"userId": user} post:nil status:&status]];
    if (!answer) return nil;
    id accepted = [self ask:@"/puzzle/registration" query:@{@"userId": user} post:@{@"solution": answer} status:&status];
    if (![accepted respondsToSelector:@selector(boolValue)] || ![accepted boolValue]) return nil;
    OVLSetPrivateValue(kUserID, user);
    return user;
}
+ (void)send:(OVLVote)vote on:(NSString *)videoID {
    NSString *user = [self registeredUser];
    if (!user) return;
    NSInteger status = 0;
    NSDictionary *body = @{@"userId": user, @"videoId": videoID, @"value": [NSString stringWithFormat:@"%ld", (long)vote]};
    id puzzle = [self ask:@"/interact/vote" query:nil post:body status:&status];
    if (status == 401) { // the service no longer knows this ID
        OVLSetPrivateValue(kUserID, nil);
        if (!(user = [self registeredUser])) return;
        body = @{@"userId": user, @"videoId": videoID, @"value": body[@"value"]};
        puzzle = [self ask:@"/interact/vote" query:nil post:body status:&status];
    }
    NSString *answer = [self solve:puzzle];
    if (answer) [self ask:@"/interact/confirmVote" query:nil post:@{@"userId": user, @"videoId": videoID, @"solution": answer} status:&status];
}

+ (void)vote:(OVLVote)vote on:(NSString *)videoID {
    if (!videoID.length || !OVLBool(@"dislikes.enabled")) return;
    static dispatch_queue_t queue; static dispatch_once_t once;
    static NSMutableDictionary<NSString *, NSNumber *> *latest; // guarded by the class
    dispatch_once(&once, ^{
        queue = dispatch_queue_create("overlook.dislikes.vote", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
        latest = [NSMutableDictionary new];
    });
    @synchronized (self) {
        // The app can report one tap through two paths.
        if (latest[videoID] && latest[videoID].integerValue == vote) return;
        latest[videoID] = @(vote);
        OVLDislikeEntry *e = entries[videoID];
        if (e) { e->mine = vote; e->voted = uptime(); }
    }
    dispatch_async(dispatch_get_main_queue(), ^{ [self announce:videoID]; });
    dispatch_async(queue, ^{
        @synchronized (self) { if (latest[videoID].integerValue != vote) return; } // changed again while waiting
        [self send:vote on:videoID];
    });
}
@end
