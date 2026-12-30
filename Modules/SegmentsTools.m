// Statistics, the contributor ID, exchange with other SponsorBlock clients, and links to the services.
#import "SegmentsController.h"
#import "NetClient.h"
#import "POYOPlayer.h"
#import "POYOSettings.h"

void POYOOpenPage(NSString *address) {
    NSURL *url = [NSURL URLWithString:address];
    if (url) [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
}

@interface POYOToolRow : NSObject
@property (nonatomic, copy) NSString *title, *detail;
@property (nonatomic, copy) void (^tap)(UIView *source);
@end
@implementation POYOToolRow
@end
static POYOToolRow *row(NSString *title, NSString *detail, void (^tap)(UIView *)) {
    POYOToolRow *r = [POYOToolRow new];
    r.title = title; r.detail = detail; r.tap = tap;
    return r;
}
static NSString *whole(double n) {
    static NSNumberFormatter *f; static dispatch_once_t once;
    dispatch_once(&once, ^{ f = [NSNumberFormatter new]; f.numberStyle = NSNumberFormatterDecimalStyle; f.maximumFractionDigits = 0; });
    return [f stringFromNumber:@(n)] ?: @"0";
}
static NSString *span(double seconds) {
    static NSDateComponentsFormatter *f; static dispatch_once_t once;
    dispatch_once(&once, ^{
        f = [NSDateComponentsFormatter new];
        f.unitsStyle = NSDateComponentsFormatterUnitsStyleFull; f.maximumUnitCount = 2;
        f.allowedUnits = NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitSecond;
    });
    return [f stringFromTimeInterval:MAX(0, seconds)] ?: @"0";
}
static double valueIn(NSDictionary *info, NSString *key) { return [info[key] isKindOfClass:NSNumber.class] ? [info[key] doubleValue] : 0; }
static NSString *stringIn(NSDictionary *info, NSString *key) { return [info[key] isKindOfClass:NSString.class] ? info[key] : @""; }

// Keeps a secret off other devices and clears it from the clipboard after two minutes.
static void copySecret(NSString *text) {
    [UIPasteboard.generalPasteboard setItems:@[@{@"public.utf8-plain-text": text}]
        options:@{UIPasteboardOptionLocalOnly: @YES, UIPasteboardOptionExpirationDate: [NSDate dateWithTimeIntervalSinceNow:120]}];
}

@interface POYOSegmentsTools : UITableViewController
@end
@implementation POYOSegmentsTools {
    NSArray<NSString *> *_headings, *_footers;
    NSArray<NSArray<POYOToolRow *> *> *_groups;
    NSDictionary *_account;
    BOOL _loading, _failed;
}
- (instancetype)init {
    if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) self.title = @"Segment tools";
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"tool"];
    [self loadAccount];
}
- (void)loadAccount {
    _account = nil; _failed = NO;
    _loading = POYOSegmentsUserID(NO).length > 0 && POYOBool(@"segments.enabled");
    [self build];
    if (!_loading) return;
    __weak typeof(self) weak = self;
    POYOSegmentsStatistics(^(NSDictionary *info) {
        POYOSegmentsTools *s = weak;
        if (!s) return;
        s->_loading = NO; s->_account = info; s->_failed = !info;
        [s build];
    });
}

- (void)build {
    __weak typeof(self) weak = self;
    BOOL hasID = POYOSegmentsUserID(NO).length > 0;
    NSArray *local = @[
        row(@"Segments skipped", whole(POYOSegmentsSkipCount()), nil),
        row(@"Time saved", span(POYOSegmentsSecondsSaved()), nil),
        row(@"Reset this count", nil, ^(UIView *source) { [weak confirmResetFrom:source]; })];

    NSMutableArray *account = [NSMutableArray new];
    if (!hasID) [account addObject:row(@"No contributions yet", @"An anonymous ID is created with your first vote or segment.", nil)];
    else if (_loading) [account addObject:row(@"Loading…", nil, nil)];
    else if (_account) {
        double sent = valueIn(_account, @"segmentCount"), all = sent + valueIn(_account, @"ignoredSegmentCount");
        NSString *page = [@"https://sb.ltn.fi/userid/" stringByAppendingString:stringIn(_account, @"userID")];
        [account addObject:row(@"Segments submitted", whole(sent), all > 0 ? ^(UIView *source) { POYOOpenPage(page); } : (void (^)(UIView *))nil)];
        if (all > 0) {
            [account addObject:row(@"Public name", stringIn(_account, @"userName"), ^(UIView *source) { [weak editName]; })];
            [account addObject:row(@"Skips by other viewers", whole(valueIn(_account, @"viewCount")), nil)];
            [account addObject:row(@"Time saved for them", span(valueIn(_account, @"minutesSaved") * 60), nil)];
        }
        if (valueIn(_account, @"reputation") != 0) [account addObject:row(@"Reputation", [NSString stringWithFormat:@"%.2f", valueIn(_account, @"reputation")], nil)];
        if (POYOSegmentsIsModerator()) [account addObject:row(@"Role", @"Moderator", nil)];
        [account addObject:row(@"Leaderboard", nil, ^(UIView *source) { POYOOpenPage(@"https://sponsor.ajay.app/stats/"); })];
    } else [account addObject:_failed ? row(@"Statistics are unavailable", @"Tap to try again.", ^(UIView *source) { [weak loadAccount]; })
                                      : row(@"Segment skipping is off", nil, nil)];

    NSMutableArray *identity = [NSMutableArray new];
    if (hasID) [identity addObject:row(@"Copy private ID", nil, ^(UIView *source) { copySecret(POYOSegmentsUserID(NO)); POYOToast(@"Copied for two minutes."); })];
    [identity addObject:row(hasID ? @"Replace private ID" : @"Use an existing private ID", nil, ^(UIView *source) { [weak editID]; })];

    NSArray *transfer = @[
        row(@"Copy settings", nil, ^(UIView *source) { copySecret(POYOSegmentsExport()); POYOToast(@"Copied for two minutes."); }),
        row(@"Paste settings", nil, ^(UIView *source) { [weak pasteSettings]; })];
    NSArray *links = @[
        row(@"Segment guidelines", nil, ^(UIView *source) { POYOOpenPage(@"https://wiki.sponsor.ajay.app/w/Guidelines"); }),
        row(@"SponsorBlock", @"Segment times", ^(UIView *source) { POYOOpenPage(@"https://sponsor.ajay.app"); }),
        row(@"Return YouTube Dislike", @"Dislike counts", ^(UIView *source) { POYOOpenPage(@"https://returnyoutubedislike.com"); }),
        row(@"DeArrow", @"Community thumbnails", ^(UIView *source) { POYOOpenPage(@"https://dearrow.ajay.app"); })];

    _headings = @[@"On this iPad", @"Your contributions", @"Private ID", @"Other SponsorBlock clients", @"About the services"];
    _footers = @[@"", @"", @"The ID works like a password. Anybody who has it can vote and submit in your name. It is not part of PoyoTube's settings export.",
        @"The copied text includes your private ID if you have one.", @"Independent community projects. PoyoTube is not affiliated with them."];
    _groups = @[local, account, identity, transfer, links];
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return _groups.count; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)section { return _groups[section].count; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)section { return _headings[section]; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)section { return _footers[section].length ? _footers[section] : nil; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [t dequeueReusableCellWithIdentifier:@"tool" forIndexPath:ip];
    POYOToolRow *r = _groups[ip.section][ip.row];
    UIListContentConfiguration *c = UIListContentConfiguration.valueCellConfiguration;
    c.text = r.title; c.secondaryText = r.detail;
    if (r.tap) c.textProperties.color = self.view.tintColor;
    cell.contentConfiguration = c;
    cell.selectionStyle = r.tap ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
    cell.accessibilityTraits = r.tap ? UIAccessibilityTraitButton : UIAccessibilityTraitNone;
    return cell;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    POYOToolRow *r = _groups[ip.section][ip.row];
    if (r.tap) r.tap([t cellForRowAtIndexPath:ip]);
}

- (void)confirmResetFrom:(UIView *)source {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Reset skipped segments and time saved?" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [a addAction:[UIAlertAction actionWithTitle:@"Reset" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) { POYOSegmentsSetSaved(0, 0); [self build]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    POYOPresentSheet(a, source);
}
- (void)ask:(NSString *)title message:(NSString *)message text:(NSString *)text secret:(BOOL)secret then:(void (^)(NSString *))then {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f) {
        f.text = text; f.secureTextEntry = secret; f.accessibilityLabel = title;
        f.autocorrectionType = UITextAutocorrectionTypeNo; f.autocapitalizationType = UITextAutocapitalizationTypeNone;
    }];
    __weak UIAlertController *weakAlert = a;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { then(weakAlert.textFields.firstObject.text ?: @""); }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)editName {
    __weak typeof(self) weak = self;
    [self ask:@"Public name" message:@"Shown on the leaderboard to everybody." text:stringIn(_account, @"userName") secret:NO then:^(NSString *name) {
        if (!name.length) return;
        POYOSegmentsSetUserName(name, ^(NSString *problem) {
            POYOToast(problem ? [@"The name was not changed: " stringByAppendingString:problem] : @"Name changed.");
            if (!problem) [weak loadAccount];
        });
    }];
}
- (void)editID {
    __weak typeof(self) weak = self;
    [self ask:@"Private ID" message:@"Paste the ID from another SponsorBlock client. It replaces the current one." text:@"" secret:YES then:^(NSString *text) {
        if (POYOSegmentsSetUserID(text)) [weak loadAccount]; else POYOToast(@"A private ID has at least 30 characters.");
    }];
}
- (void)pasteSettings {
    NSString *problem = POYOSegmentsImport(UIPasteboard.generalPasteboard.string ?: @"");
    POYOToast(problem ?: @"Settings imported.");
    if (!problem) [self loadAccount];
}
@end

UIViewController *POYOSegmentsToolsController(void) { return [POYOSegmentsTools new]; }
void POYOSegmentsShowTools(void) {
    UIViewController *tools = POYOSegmentsToolsController();
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:tools];
    nav.modalPresentationStyle = UIModalPresentationFormSheet;
    __weak UINavigationController *weak = nav;
    tools.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
        primaryAction:[UIAction actionWithHandler:^(UIAction *a) { [weak dismissViewControllerAnimated:YES completion:nil]; }]];
    [POYOTopController() presentViewController:nav animated:YES completion:nil];
}
