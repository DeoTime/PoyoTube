// Tells the user about new versions and offers to install them. A copy that came from the user's own signer (see signer/) has that
// signer's address in its Info.plist and asks there, where a version is only listed once it is signed. Any other copy asks the
// project's public release list. Nothing about the user is sent. The signer's address is a secret, so it is never logged or shown.
#import <UIKit/UIKit.h>
#import "NetClient.h"
#import "POYOPlayer.h"
#import "POYOSettings.h"
#import "ShellLog.h"

#ifndef POYO_VERSION
#define POYO_VERSION 0.1.0 // the same number as in the control file; a release passes its own
#endif
#define POYO_TEXT_(x) #x
#define POYO_TEXT(x) POYO_TEXT_(x)

static NSString *const kProject = @"https://github.com/DeoTime/PoyoTube/releases";
static NSString *const kList = @"https://api.github.com/repos/DeoTime/PoyoTube/releases";
static NSString *const kCheckedKey = @"updates.checked", *const kSeenKey = @"updates.seen";
static NSString *const kSeenAtKey = @"updates.seenAt";
static const NSTimeInterval kDay = 24 * 60 * 60, kHour = 60 * 60, kMinute = 60;

static NSString *ownInfo(NSString *key) {
    id value = [NSBundle.mainBundle objectForInfoDictionaryKey:key];
    return [value isKindOfClass:NSString.class] ? value : nil;
}

NSString *POYOShellVersion(void) { return ownInfo(@"PoyoTubeVersion") ?: @POYO_TEXT(POYO_VERSION); }

static NSURL *signerFeed(void) {
    NSString *text = ownInfo(@"PoyoTubeFeed");
    NSURL *url = text ? [NSURL URLWithString:text] : nil;
    return [url.scheme isEqualToString:@"https"] && url.host.length ? url : nil;
}

@interface POYORelease : NSObject
@property (nonatomic, copy) NSString *version, *title, *notes;
@property (nonatomic, strong) id number; // tells one release from another
@property (nonatomic, strong) NSURL *page;
@property (nonatomic, strong, nullable) NSURL *install; // only from the signer
@end
@implementation POYORelease
@end

#pragma mark - Reading the list

static NSString *textOf(id value) { return [value isKindOfClass:NSString.class] ? value : @""; }
static NSString *plainVersion(NSString *tag) { return [tag.lowercaseString hasPrefix:@"v"] ? [tag substringFromIndex:1] : tag; }
static BOOL isNewer(NSString *a, NSString *b) { return [a compare:b options:NSNumericSearch] == NSOrderedDescending; }

static POYORelease *newest(id list) {
    if (![list isKindOfClass:NSArray.class]) return nil;
    POYORelease *best = nil;
    for (NSDictionary *entry in list) {
        if (![entry isKindOfClass:NSDictionary.class] || ![entry[@"id"] isKindOfClass:NSNumber.class]) continue;
        if ([entry[@"draft"] isEqual:@YES] || [entry[@"prerelease"] isEqual:@YES]) continue;
        NSString *version = plainVersion(textOf(entry[@"tag_name"]));
        if (![version rangeOfString:@"^\\d+(\\.\\d+)*$" options:NSRegularExpressionSearch].length || !isNewer(version, best.version ?: POYOShellVersion())) continue;
        best = [POYORelease new];
        best.version = version;
        best.number = entry[@"id"];
        best.title = textOf(entry[@"name"]);
        best.notes = [textOf(entry[@"body"]) stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        NSString *page = textOf(entry[@"html_url"]);
        best.page = [NSURL URLWithString:[page hasPrefix:[kProject stringByAppendingString:@"/"]] ? page : kProject];
    }
    return best;
}

// The signer's answer: one version, its install manifest and the install page. Only addresses beside the feed itself are accepted.
static POYORelease *signedRelease(id answer, NSURL *feed) {
    if (![answer isKindOfClass:NSDictionary.class]) return nil;
    NSString *version = textOf(answer[@"version"]), *manifest = textOf(answer[@"manifest"]), *page = textOf(answer[@"page"]);
    // The same version signed again with a certificate that lasts longer. Dates are written so that they sort as text.
    NSString *until = textOf(answer[@"until"]), *own = ownInfo(@"PoyoTubeUntil");
    BOOL renewed = [version isEqualToString:POYOShellVersion()] && own.length && until.length == own.length && [until compare:own] == NSOrderedDescending;
    NSString *beside = [feed.absoluteString substringToIndex:feed.absoluteString.length - feed.lastPathComponent.length];
    if (![version rangeOfString:@"^\\d+(\\.\\d+)*$" options:NSRegularExpressionSearch].length || !(renewed || isNewer(version, POYOShellVersion()))) return nil;
    if (![beside hasSuffix:@"/"] || ![manifest hasPrefix:beside] || ![page hasPrefix:beside]) return nil;
    NSString *escaped = [manifest stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.alphanumericCharacterSet];
    POYORelease *release = [POYORelease new];
    release.version = version;
    release.number = [version stringByAppendingString:until];
    release.title = @"";
    release.notes = renewed ? @"This is the version you have, with a newer signature. Without it the app stops opening when the old signature ends." : @"";
    release.page = [NSURL URLWithString:page];
    release.install = [NSURL URLWithString:[@"itms-services://?action=download-manifest&url=" stringByAppendingString:escaped]];
    return release.install && release.page ? release : nil;
}

#pragma mark - Showing it

static BOOL gTyping; // the keyboard is up; main thread only
static POYORelease *gWaiting; // main thread only; found, but there was no good moment yet

static void show(POYORelease *release) {
    NSString *notes = release.notes;
    if (notes.length > 700) notes = [[notes substringWithRange:[notes rangeOfComposedCharacterSequencesForRange:NSMakeRange(0, 700)]] stringByAppendingString:@"…"];
    NSString *installed = release.install
        ? [NSString stringWithFormat:@"You have %@. Tap Install, confirm when iPadOS asks, then go to the Home Screen while it installs. Your sign-in and settings stay.", POYOShellVersion()]
        : [NSString stringWithFormat:@"You have %@. The new version has to be built and signed again.", POYOShellVersion()];
    NSMutableArray *parts = [NSMutableArray new];
    for (NSString *part in @[[plainVersion(release.title) isEqualToString:release.version] ? @"" : release.title, notes, installed]) if (part.length) [parts addObject:part];
    UIAlertController *note = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"PoyoTube %@ is out", release.version]
                                                                  message:[parts componentsJoinedByString:@"\n\n"] preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction *go = [UIAlertAction actionWithTitle:release.install ? @"Install" : @"Open its page" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [UIApplication.sharedApplication openURL:release.install ?: release.page options:@{} completionHandler:^(BOOL opened) {
            // The same button is on the install page.
            if (!opened && release.install) [UIApplication.sharedApplication openURL:release.page options:@{} completionHandler:nil];
        }];
    }];
    [note addAction:go];
    note.preferredAction = go;
    [note addAction:[UIAlertAction actionWithTitle:@"Not now" style:UIAlertActionStyleCancel handler:nil]];
    if (POYOBool(@"updates_check"))
        [note addAction:[UIAlertAction actionWithTitle:@"Stop checking" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { POYOSet(@"updates_check", @NO); }]];
    UIViewController *top = POYOTopController();
    if (!top) return;
    POYOSetPrivateValue(kSeenKey, release.number);
    POYOSetPrivateValue(kSeenAtKey, NSDate.date);
    [top presentViewController:note animated:YES completion:nil];
}

// Never over a video, a sheet or another message, nor while typing.
static void showWaiting(void) {
    UIViewController *top = POYOTopController();
    if (!gWaiting || gTyping || !POYOBool(@"updates_check") || POYOPlayer.shared.videoID || !top || top.presentingViewController
        || UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    POYORelease *release = gWaiting;
    gWaiting = nil;
    show(release);
}

#pragma mark - Asking

static void ask(void (^done)(NSInteger status, POYORelease *release)) { // done runs on the main thread
    id before = POYOPrivateValue(kCheckedKey);
    POYOSetPrivateValue(kCheckedKey, NSDate.date);
    NSURL *feed = signerFeed();
    POYONetGet(feed ?: POYONetURL(kList, @"", @{@"per_page": @"10"}), 15, ^(NSInteger status, id json, NSString *text) {
        POYORelease *release = status != 200 ? nil : feed ? signedRelease(json, feed) : newest(json);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!status) POYOSetPrivateValue(kCheckedKey, before); // nobody was reached, so today's question is still open
            POYOShellLog(@"Release list: %@", status == 200 ? release ? [@"new version " stringByAppendingString:release.version] : @"nothing new" : POYONetProblem(status));
            done(status, release);
        });
    });
}

// Runs whenever the app is opened or returned to, and hourly while it stays open. The user's own signer is asked each time, except
// right after the last question, because closing Control Center counts as returning too. GitHub is asked once a day.
static void askIfDue(void) {
    if (!POYOBool(@"updates_check")) return;
    NSDate *last = POYOPrivateValue(kCheckedKey);
    if ([last isKindOfClass:NSDate.class] && fabs(last.timeIntervalSinceNow) < (signerFeed() ? kMinute : kDay)) return;
    ask(^(NSInteger status, POYORelease *release) {
        if (!release) return;
        if ([release.number isEqual:POYOPrivateValue(kSeenKey)]) {
            // One from the signer is a tap away, so it is mentioned again the next day. Others are announced once.
            NSDate *shown = POYOPrivateValue(kSeenAtKey);
            if (!release.install || ([shown isKindOfClass:NSDate.class] && fabs(shown.timeIntervalSinceNow) < kDay)) return;
        }
        gWaiting = release;
        showWaiting();
    });
}

// The button in the settings list.
void POYOShellCheckForUpdates(void) {
    ask(^(NSInteger status, POYORelease *release) {
        if (release) { gWaiting = nil; show(release); }
        else if (status == 200) POYOToast([NSString stringWithFormat:@"You have the newest version, %@.", POYOShellVersion()]);
        else POYOToast([NSString stringWithFormat:@"The release list could not be read: %@.", POYONetProblem(status)]);
    });
}

__attribute__((constructor)) static void start(void) {
    @autoreleasepool {
        POYOAddBool(@"updates_check", YES, POYOPageMisc, @"PoyoTube", @"Tell me about new versions",
            signerFeed() ? @"Asks your own signing server when you open the app, and every hour while it stays open, and offers to install what it has signed. Nothing about you or your account is sent."
            : @"Looks at PoyoTube's release list on GitHub at most once a day. GitHub sees your IP address, as with any website; nothing about you or your account is sent.");
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
            // Well after the feed has loaded.
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 6 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ askIfDue(); showWaiting(); });
        }];
        [center addObserverForName:UIKeyboardWillShowNotification object:nil queue:nil usingBlock:^(NSNotification *n) { gTyping = YES; }];
        [center addObserverForName:UIKeyboardDidHideNotification object:nil queue:nil usingBlock:^(NSNotification *n) { gTyping = NO; showWaiting(); }];
        dispatch_async(dispatch_get_main_queue(), ^{
            NSTimer *hourly = [NSTimer scheduledTimerWithTimeInterval:kHour repeats:YES block:^(NSTimer *timer) {
                if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) askIfDue();
            }];
            hourly.tolerance = 5 * kMinute;
        });
        [center addObserverForName:POYOVideoChanged object:nil queue:nil usingBlock:^(NSNotification *n) {
            if (gWaiting && !POYOPlayer.shared.videoID) dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ showWaiting(); });
        }];
    }
}
