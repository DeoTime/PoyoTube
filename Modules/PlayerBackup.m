// YouTube's embedded player, presented over the watch page. No stream URLs, app cookies or sign-in tokens are copied.
#import <WebKit/WebKit.h>
#import "POYOPlayer.h"
#import "poyo_recovery.h"
#import <math.h>

extern void POYORecordPlayback(NSString *message); // PlayerErrors.x

@interface POYOBackupPlayer : UIViewController <WKNavigationDelegate>
@property (nonatomic, copy) NSURLRequest *request;
@property (nonatomic, strong) WKWebView *web;
@end

static __weak POYOBackupPlayer *gBackup;
BOOL POYOBackupVisible(void) { return gBackup != nil; }

@implementation POYOBackupPlayer {
    BOOL _started;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
        target:self action:@selector(close)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh
        target:self action:@selector(reload)];
    WKWebViewConfiguration *config = [WKWebViewConfiguration new];
    config.allowsInlineMediaPlayback = YES;
    config.mediaTypesRequiringUserActionForPlayback = WKAudiovisualMediaTypeNone;
    config.websiteDataStore = WKWebsiteDataStore.nonPersistentDataStore;
    WKWebView *web = [[WKWebView alloc] initWithFrame:CGRectZero configuration:config];
    self.web = web;
    web.navigationDelegate = self;
    web.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:web];
    UILayoutGuide *area = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [web.leadingAnchor constraintEqualToAnchor:area.leadingAnchor],
        [web.trailingAnchor constraintEqualToAnchor:area.trailingAnchor],
        [web.topAnchor constraintEqualToAnchor:area.topAnchor],
        [web.bottomAnchor constraintEqualToAnchor:area.bottomAnchor]]];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!_started) [self reload]; // Returning from full screen must not restart playback.
}
- (void)reload {
    _started = YES;
    self.title = @"Loading YouTube…";
    [self.web loadRequest:self.request];
}
- (void)close {
    self.web.navigationDelegate = nil;
    [self.web stopLoading];
    [self.web pauseAllMediaPlaybackWithCompletionHandler:nil];
    [self dismissViewControllerAnimated:YES completion:^{ if (gBackup == self) gBackup = nil; }];
}
- (void)webView:(WKWebView *)web didFinishNavigation:(WKNavigation *)navigation {
    self.title = @"YouTube · Backup player";
}
- (void)webView:(WKWebView *)web didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    if (error.code == NSURLErrorCancelled) return;
    self.title = @"Couldn’t load YouTube. Tap refresh.";
    POYORecordPlayback([NSString stringWithFormat:@"Backup player load failed (%ld)", (long)error.code]);
}
- (void)webView:(WKWebView *)web didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    [self webView:web didFailNavigation:navigation withError:error];
}
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)web {
    self.title = @"Player stopped. Tap refresh.";
    POYORecordPlayback(@"Backup player process stopped");
}
@end

// https://developers.google.com/youtube/terms/required-minimum-functionality (direct embed in WKWebView)
void POYOPresentBackup(UIViewController *top, NSString *videoID, double position) {
    // The ID the app is installed under. NSBundle may name the original one instead, see Sideload.x.
    NSString *bundle = ((__bridge NSString *)CFBundleGetIdentifier(CFBundleGetMainBundle())).lowercaseString;
    if (gBackup || !bundle.length || videoID.length != 11 || !poyo_recovery_video_id(videoID.UTF8String)) return;
    NSString *address = [NSString stringWithFormat:@"https://www.youtube.com/embed/%@?start=%.0f&autoplay=1&playsinline=1&controls=1",
        videoID, isfinite(position) && position > 0 ? floor(position) : 0];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:address]];
    [request setValue:[@"https://" stringByAppendingString:bundle] forHTTPHeaderField:@"Referer"];
    POYOBackupPlayer *player = [POYOBackupPlayer new];
    player.request = request;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:player];
    nav.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    nav.modalPresentationStyle = UIModalPresentationOverFullScreen;
    gBackup = player;
    [top presentViewController:nav animated:YES completion:nil];
    POYORecordPlayback([NSString stringWithFormat:@"Opening in-app backup player at %.1f s", position]);
}
