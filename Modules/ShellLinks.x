// Links leaving the app, links being shared, and a check that watch history can be saved.
#import <UIKit/UIKit.h>
#import <SafariServices/SafariServices.h>
#import <arpa/inet.h>
#import <netdb.h>
#import <netinet/in.h>
#import <objc/runtime.h>
#import <YouTubeHeader/YTUIUtils.h>
#import "POYOSettings.h"
#import "POYOPlayer.h"
#import "ShellLog.h"

#pragma mark - Rewriting

static BOOL isWeb(NSURL *url) { return [@[@"http", @"https"] containsObject:url.scheme.lowercaseString ?: @""]; }
static BOOL hostIs(NSURL *url, NSString *domain) {
    NSString *host = url.host.lowercaseString;
    return [host isEqualToString:domain] || [host hasSuffix:[@"." stringByAppendingString:domain]];
}

// youtube.com/redirect?q=<target> becomes <target>, as long as that is an ordinary web address.
static NSURL *skipRedirect(NSURL *url) {
    if (![url isKindOfClass:NSURL.class] || !POYOBool(@"links_skip_redirect") || !isWeb(url) || !hostIs(url, @"youtube.com") || ![url.path isEqualToString:@"/redirect"]) return url;
    for (NSURLQueryItem *item in [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO].queryItems)
        if ([item.name isEqualToString:@"q"]) {
            NSURL *target = item.value.length ? [NSURL URLWithString:item.value] : nil;
            return target.host.length && isWeb(target) ? target : url;
        }
    return url;
}

static NSURL *cleanLink(NSURL *url) {
    if (!isWeb(url) || !(hostIs(url, @"youtube.com") || hostIs(url, @"youtu.be"))) return url;
    NSURLComponents *parts = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    BOOL changed = NO;
    if (POYOBool(@"share_strip_tracking") && parts.percentEncodedQueryItems.count) {
        NSMutableArray *kept = [NSMutableArray new];
        for (NSURLQueryItem *item in parts.percentEncodedQueryItems)
            if (![@[@"si", @"feature"] containsObject:item.name]) [kept addObject:item];
        if (kept.count != parts.percentEncodedQueryItems.count) { parts.percentEncodedQueryItems = kept.count ? kept : nil; changed = YES; }
    }
    if (POYOBool(@"share_music_as_youtube") && [parts.host.lowercaseString isEqualToString:@"music.youtube.com"]) { parts.host = @"www.youtube.com"; changed = YES; }
    return changed ? parts.URL ?: url : url;
}

static NSString *cleanText(NSString *text) {
    if (![text isKindOfClass:NSString.class] || [text rangeOfString:@"youtu" options:NSCaseInsensitiveSearch].location == NSNotFound) return text;
    static NSRegularExpression *links;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ links = [NSRegularExpression regularExpressionWithPattern:@"https?://[^\\s<>\"]+" options:NSRegularExpressionCaseInsensitive error:NULL]; });
    NSMutableString *out = [text mutableCopy];
    for (NSTextCheckingResult *m in [links matchesInString:text options:0 range:NSMakeRange(0, text.length)].reverseObjectEnumerator) {
        NSURL *url = [NSURL URLWithString:[text substringWithRange:m.range]], *clean = url ? cleanLink(url) : nil;
        if (clean && clean != url) [out replaceCharactersInRange:m.range withString:clean.absoluteString];
    }
    return [out isEqualToString:text] ? text : [out copy];
}

// Stands in front of an item source, whose link is only asked for once a destination is picked. Everything else goes to the original.
@interface POYOShellCleanSource : NSObject <UIActivityItemSource>
@property (nonatomic, strong) id<UIActivityItemSource> source;
@end

static id cleanItem(id item) {
    if ([item isKindOfClass:NSURL.class]) return cleanLink(item);
    if ([item isKindOfClass:NSString.class]) return cleanText(item);
    // UIActivityItemProvider is an operation that UIKit runs itself, so it cannot be wrapped.
    if (![item conformsToProtocol:@protocol(UIActivityItemSource)] || [item isKindOfClass:NSOperation.class] || [item isKindOfClass:POYOShellCleanSource.class]) return item;
    POYOShellCleanSource *front = [POYOShellCleanSource new];
    front.source = item;
    return front;
}

@implementation POYOShellCleanSource
- (id)activityViewControllerPlaceholderItem:(UIActivityViewController *)sheet { return [self.source activityViewControllerPlaceholderItem:sheet]; }
- (id)activityViewController:(UIActivityViewController *)sheet itemForActivityType:(UIActivityType)type {
    id item = [self.source activityViewController:sheet itemForActivityType:type];
    return [item isKindOfClass:NSURL.class] || [item isKindOfClass:NSString.class] ? cleanItem(item) : item;
}
- (BOOL)respondsToSelector:(SEL)sel { return [super respondsToSelector:sel] || [self.source respondsToSelector:sel]; }
- (id)forwardingTargetForSelector:(SEL)sel { return self.source; }
@end

// Google sign-in has to come back to the app, so it stays inside it.
static BOOL mustStayInApp(NSURL *url) { return !isWeb(url) || hostIs(url, @"accounts.google.com") || hostIs(url, @"accounts.youtube.com"); }

#pragma mark - Opening

static const void *kPageURL = &kPageURL;

// [21.51.1] There it returns nothing, in [header] and older versions a BOOL. Passing the result on is right for both.
%hook YTUIUtils
+ (BOOL)openURL:(NSURL *)url { return %orig(skipRedirect(url)); }
%end

// Public UIKit and SafariServices API from here on.
%hook UIApplication
- (void)openURL:(NSURL *)url options:(NSDictionary *)options completionHandler:(void (^)(BOOL))completion { %orig(skipRedirect(url), options, completion); }
%end

%hook SFSafariViewController
- (id)initWithURL:(NSURL *)url configuration:(SFSafariViewControllerConfiguration *)configuration {
    NSURL *target = skipRedirect(url);
    id made = %orig(target, configuration);
    if (made) objc_setAssociatedObject(made, kPageURL, target, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return made;
}
- (id)initWithURL:(NSURL *)url {
    NSURL *target = skipRedirect(url);
    id made = %orig(target);
    if (made) objc_setAssociatedObject(made, kPageURL, target, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return made;
}
%end

%hook UIViewController
- (void)presentViewController:(UIViewController *)shown animated:(BOOL)animated completion:(void (^)(void))completion {
    NSURL *url = [shown isKindOfClass:SFSafariViewController.class] ? objc_getAssociatedObject(shown, kPageURL) : nil;
    if (!url || !POYOBool(@"links_external") || mustStayInApp(url)) { %orig; return; }
    [UIApplication.sharedApplication openURL:url options:@{} completionHandler:^(BOOL opened) {
        if (!opened) { POYOShellError(@"a link could not be opened in the browser"); %orig(shown, animated, completion); return; }
        if (completion) completion();
        SFSafariViewController *page = (SFSafariViewController *)shown; // lets the app tidy up as if the page had been closed
        if ([page.delegate respondsToSelector:@selector(safariViewControllerDidFinish:)]) [page.delegate safariViewControllerDidFinish:page];
    }];
}
%end

#pragma mark - Sharing

%hook UIActivityViewController
- (id)initWithActivityItems:(NSArray *)items applicationActivities:(NSArray<UIActivity *> *)activities {
    NSMutableArray *clean = [NSMutableArray new];
    BOOL active = POYOBool(@"share_strip_tracking") || POYOBool(@"share_music_as_youtube");
    for (id item in items) [clean addObject:active ? cleanItem(item) : item];
    return %orig(clean, activities);
}
%end

// "Copy link" in the app's own share panel. The general pasteboard is an instance of a private subclass, named in the constructor.
%group Pasteboard
%hook UIPasteboard
- (void)setString:(NSString *)string { %orig(cleanText(string)); }
- (void)setURL:(NSURL *)url { %orig(cleanItem(url)); }
%end
%end

#pragma mark - Watch history

// NO if the name does not resolve, or resolves to an address ad-blocking DNS servers answer with.
static BOOL resolves(const char *name) {
    struct addrinfo *list = NULL;
    if (getaddrinfo(name, NULL, NULL, &list) != 0) return NO;
    BOOL usable = NO;
    for (struct addrinfo *a = list; a && !usable; a = a->ai_next) {
        if (a->ai_family == AF_INET) {
            uint32_t ip = ntohl(((struct sockaddr_in *)a->ai_addr)->sin_addr.s_addr);
            usable = ip != 0 && ip >> 24 != 127;
        } else if (a->ai_family == AF_INET6) {
            struct in6_addr *ip = &((struct sockaddr_in6 *)a->ai_addr)->sin6_addr;
            usable = !IN6_IS_ADDR_UNSPECIFIED(ip) && !IN6_IS_ADDR_LOOPBACK(ip);
        }
    }
    freeaddrinfo(list);
    return usable;
}
static BOOL historyBlocked(void) { return resolves("youtube.com") && !resolves("s.youtube.com"); }

static void checkHistory(void) {
    if (!POYOBool(@"history_check") || !historyBlocked() || !historyBlocked()) return; // twice, so one lost packet raises no alarm
    dispatch_async(dispatch_get_main_queue(), ^{
        UIAlertController *note = [UIAlertController alertControllerWithTitle:@"YouTube cannot record what you watch"
            message:@"This network blocks s.youtube.com, the address YouTube reports watched videos to. Allow it in your DNS or ad blocker if you want to keep a history."
            preferredStyle:UIAlertControllerStyleAlert];
        [note addAction:[UIAlertAction actionWithTitle:@"Do not check again" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { POYOSet(@"history_check", @NO); }]];
        [note addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
        [POYOTopController() presentViewController:note animated:YES completion:nil];
    });
}

#pragma mark - Settings

static void launched(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 8 * NSEC_PER_SEC), dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ checkHistory(); });
}

%ctor {
    @autoreleasepool {
        NSString *page = POYOPageMisc;
        POYOAddBool(@"links_external", YES, page, @"Links", @"Open links in your browser", @"Uses your default browser instead of a page inside YouTube. Google sign-in stays in the app.");
        POYOAddBool(@"links_skip_redirect", YES, page, @"Links", @"Skip YouTube's redirect page", @"Links in descriptions go straight to their address.");
        POYOAddBool(@"share_strip_tracking", YES, page, @"Sharing", @"Remove tracking from shared links", @"Drops the part of a shared or copied link that identifies you as the sender.");
        POYOAddBool(@"share_music_as_youtube", NO, page, @"Sharing", @"Share music links as YouTube links", nil);
        POYOAddBool(@"history_check", YES, page, @"Privacy", @"Warn if watch history is blocked", @"Looks up YouTube's history address once at launch.");
        %init;
        Class board = NSClassFromString(@"_UIConcretePasteboard") ?: UIPasteboard.class; // [unverified] name
        %init(Pasteboard, UIPasteboard = board);
        __block id token = [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidFinishLaunchingNotification object:nil queue:nil usingBlock:^(NSNotification *note) {
            [NSNotificationCenter.defaultCenter removeObserver:token];
            token = nil;
            launched();
        }];
    }
}
