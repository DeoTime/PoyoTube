// Settings screen, generated from the registry. UIKit only: nothing here touches the host app's classes.
#import <UIKit/UIKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "NetClient.h"
#import "POYOSettings.h"
#import "POYOPlayer.h"

extern UIViewController *POYOShellDiagnosticsController(void); // ShellDiagnostics.m
extern NSArray<NSString *> *POYOShellTabOrder(void);           // ShellNav.x
extern NSString *POYOShellTabTitle(NSString *token);           // ShellNav.x
extern UIUserInterfaceStyle POYOShellStyle(UIView *view);      // ShellTheme.x
extern UIViewController *POYOShellFlagsController(void);       // ShellFlags.x
extern NSString *POYOShellFlagSummary(void);                   // ShellFlags.x
extern void POYOShellLaunchWentWell(void);                     // ShellFlags.x
extern void POYOShellCheckForUpdates(void);                    // ShellUpdates.m

static NSString *const kTabOrderKey = @"nav_tab_order", *const kFlagsKey = @"flags_blocked", *const kPictureKey = @"header_image"; // these have screens of their own
static NSString *const kIconsKey = @"settings_icons", *const kBoldKey = @"settings_bold_icons", *const kHistoryKey = @"settings_search_history";

#pragma mark - Values

UIColor *POYOShellColor(NSString *hex) {
    NSString *digits = [hex hasPrefix:@"#"] ? [hex substringFromIndex:1] : hex;
    NSCharacterSet *other = [NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdefABCDEF"].invertedSet;
    if (digits.length != 6 || [digits rangeOfCharacterFromSet:other].location != NSNotFound) return nil;
    unsigned int rgb = 0;
    [[NSScanner scannerWithString:digits] scanHexInt:&rgb];
    return [UIColor colorWithRed:((rgb >> 16) & 255) / 255.0 green:((rgb >> 8) & 255) / 255.0 blue:(rgb & 255) / 255.0 alpha:1];
}

static NSString *hexFromColor(UIColor *color) {
    CGFloat part[4] = {0};
    if (![color getRed:&part[0] green:&part[1] blue:&part[2] alpha:&part[3]]) return nil;
    int byte[3];
    for (int i = 0; i < 3; i++) byte[i] = (int)lround(MIN(MAX(part[i], 0), 1) * 255); // P3 colours can fall outside 0...1
    return [NSString stringWithFormat:@"#%02X%02X%02X", byte[0], byte[1], byte[2]];
}

static id currentValue(POYOSetting *s) {
    switch (s.kind) {
        case POYOKindBool: return @(POYOBool(s.key));
        case POYOKindInt: return @(POYOInt(s.key));
        case POYOKindFloat: return @(POYOFloat(s.key));
        default: return POYOString(s.key);
    }
}

static BOOL isAvailable(POYOSetting *s) {
    for (int depth = 0; s.dependsOn && depth < 8; depth++) {
        if (!POYOBool(s.dependsOn)) return NO;
        s = POYOSettingForKey(s.dependsOn);
    }
    return YES;
}

static BOOL isNumber(POYOSetting *s) { return s.kind == POYOKindInt || s.kind == POYOKindFloat; }
// Colours stored with an alpha byte cannot go through the colour well without losing it, so they are edited as text.
static BOOL isPlainColor(POYOSetting *s) { return s.kind == POYOKindColor && POYOShellColor(POYOString(s.key)) != nil; }
static BOOL opensEditor(POYOSetting *s) { return s.kind == POYOKindString || (s.kind == POYOKindColor && !isPlainColor(s)); }

static NSString *numberText(POYOSetting *s, double v) {
    static NSNumberFormatter *f;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ f = [NSNumberFormatter new]; f.numberStyle = NSNumberFormatterDecimalStyle; f.maximumFractionDigits = 2; f.usesGroupingSeparator = NO; });
    return s.kind == POYOKindInt ? [NSString stringWithFormat:@"%ld", (long)v] : [f stringFromNumber:@(v)];
}

static NSString *choiceTitle(POYOSetting *s, NSString *value) {
    NSUInteger i = [s.choices indexOfObject:value];
    return i != NSNotFound && i < s.choiceTitles.count ? s.choiceTitles[i] : value;
}

static NSString *symbolForPage(NSString *page) {
    NSDictionary *symbols = @{POYOPageAds: @"rectangle.badge.xmark", POYOPageFeed: @"square.grid.2x2", POYOPagePlayer: @"play.rectangle",
        POYOPageShorts: @"rectangle.portrait", POYOPageNavigation: @"dock.rectangle", POYOPageAppearance: @"paintpalette",
        POYOPageGestures: @"hand.draw", POYOPageVideo: @"film", POYOPageThumbnails: @"photo", POYOPageDislikes: @"hand.thumbsdown",
        POYOPageSegments: @"forward.end", POYOPageMisc: @"ellipsis.circle"};
    return symbols[page] ?: @"gearshape";
}

static UIImageSymbolConfiguration *symbolWeight(void) {
    return [UIImageSymbolConfiguration configurationWithWeight:POYOBool(kBoldKey) ? UIImageSymbolWeightBold : UIImageSymbolWeightRegular];
}
static void addIcon(UIListContentConfiguration *c, NSString *symbol) {
    if (!POYOBool(kIconsKey)) return;
    c.image = [UIImage systemImageNamed:symbol];
    c.imageProperties.preferredSymbolConfiguration = symbolWeight();
}

#pragma mark - Recent searches

static NSString *const kRecentKey = @"search.recent"; // private: what was searched for is not part of an exported file
static NSArray<NSString *> *recentSearches(void) {
    if (!POYOBool(kHistoryKey)) return @[];
    NSMutableArray *out = [NSMutableArray new];
    id stored = POYOPrivateValue(kRecentKey);
    if ([stored isKindOfClass:NSArray.class]) for (id text in stored) if ([text isKindOfClass:NSString.class] && [text length]) [out addObject:text];
    return out;
}
static void rememberSearch(NSString *text, BOOL keep) { // keep NO removes it
    text = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!text.length || text.length > 100 || !POYOBool(kHistoryKey)) return;
    NSMutableArray<NSString *> *list = [recentSearches() mutableCopy];
    for (NSString *old in [list copy]) if ([old caseInsensitiveCompare:text] == NSOrderedSame) [list removeObject:old];
    if (keep) [list insertObject:text atIndex:0];
    if (list.count > 10) [list removeObjectsInRange:NSMakeRange(10, list.count - 10)];
    POYOSetPrivateValue(kRecentKey, list.count ? list : nil);
}

#pragma mark - Restart tracking

static NSMutableDictionary<NSString *, id> *gFirstSeen; // values of restart-only settings when the screen was first opened

static void rememberValues(void) {
    if (gFirstSeen) return;
    gFirstSeen = [NSMutableDictionary new];
    for (NSString *page in POYOAllPages())
        for (POYOSetting *s in POYOSettingsForPage(page))
            if (s.needsRestart) gFirstSeen[s.key] = currentValue(s);
}

static BOOL restartPending(void) {
    for (NSString *key in gFirstSeen) {
        POYOSetting *s = POYOSettingForKey(key);
        if (s && ![currentValue(s) isEqual:gFirstSeen[key]]) return YES;
    }
    return NO;
}

#pragma mark - Editors

@interface POYOTextController : UIViewController <UITextViewDelegate>
- (instancetype)initWithSetting:(POYOSetting *)setting;
@end
@implementation POYOTextController {
    POYOSetting *_setting;
    UITextView *_text;
}
- (instancetype)initWithSetting:(POYOSetting *)setting {
    if ((self = [super initWithNibName:nil bundle:nil])) { _setting = setting; self.title = setting.title; }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;
    _text = [UITextView new];
    _text.text = POYOString(_setting.key);
    _text.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    _text.adjustsFontForContentSizeCategory = YES;
    _text.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
    _text.layer.cornerRadius = 10;
    _text.textContainerInset = UIEdgeInsetsMake(12, 8, 12, 8);
    _text.autocorrectionType = UITextAutocorrectionTypeNo;
    _text.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _text.smartQuotesType = UITextSmartQuotesTypeNo;
    _text.smartDashesType = UITextSmartDashesTypeNo;
    _text.accessibilityLabel = _setting.title;
    _text.delegate = self;
    UILabel *help = [UILabel new];
    help.text = _setting.detail;
    help.numberOfLines = 0;
    help.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    help.adjustsFontForContentSizeCategory = YES;
    help.textColor = UIColor.secondaryLabelColor;
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[help, _text]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stack];
    UILayoutGuide *edge = self.view.readableContentGuide;
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:16],
        [stack.leadingAnchor constraintEqualToAnchor:edge.leadingAnchor], [stack.trailingAnchor constraintEqualToAnchor:edge.trailingAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor constant:-16]]];
    __weak typeof(self) weakSelf = self;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithPrimaryAction:
        [UIAction actionWithTitle:@"Use default" image:nil identifier:nil handler:^(UIAction *a) { [weakSelf useDefault]; }]];
}
- (void)viewDidAppear:(BOOL)animated { [super viewDidAppear:animated]; [_text becomeFirstResponder]; }
- (void)viewWillDisappear:(BOOL)animated { [super viewWillDisappear:animated]; [self save]; }
- (void)textViewDidEndEditing:(UITextView *)text { [self save]; } // before Done checks whether a restart is needed
- (void)save {
    NSString *clean = [_text.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (![clean isEqualToString:POYOString(_setting.key)]) POYOSet(_setting.key, clean);
}
- (void)useDefault { _text.text = [_setting.defaultValue isKindOfClass:NSString.class] ? _setting.defaultValue : @""; [self save]; }
@end

@interface POYOOrderController : UITableViewController
@end
@implementation POYOOrderController { NSMutableArray<NSString *> *_tokens; }
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Tab order";
    _tokens = [POYOShellTabOrder() mutableCopy];
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"tab"];
    self.tableView.editing = YES;
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)section { return _tokens.count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [t dequeueReusableCellWithIdentifier:@"tab" forIndexPath:ip];
    UIListContentConfiguration *c = UIListContentConfiguration.cellConfiguration;
    c.text = POYOShellTabTitle(_tokens[ip.row]);
    cell.contentConfiguration = c;
    return cell;
}
- (UITableViewCellEditingStyle)tableView:(UITableView *)t editingStyleForRowAtIndexPath:(NSIndexPath *)ip { return UITableViewCellEditingStyleNone; }
- (BOOL)tableView:(UITableView *)t shouldIndentWhileEditingRowAtIndexPath:(NSIndexPath *)ip { return NO; }
- (void)tableView:(UITableView *)t moveRowAtIndexPath:(NSIndexPath *)from toIndexPath:(NSIndexPath *)to {
    NSString *token = _tokens[from.row];
    [_tokens removeObjectAtIndex:from.row];
    [_tokens insertObject:token atIndex:to.row];
    POYOSet(kTabOrderKey, [_tokens componentsJoinedByString:@","]);
}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)section {
    return @"Drag to reorder. Tabs the app does not offer, or that you have hidden, are skipped.";
}
@end

// The picture is kept as text inside the setting, so exporting, importing and resetting include it.
static NSString *storedPicture(NSData *data) {
    UIImage *image = data.length ? [UIImage imageWithData:data] : nil;
    if (image.size.width < 1 || image.size.height < 1) return nil;
    CGSize most = CGSizeMake(510, 120); // pixels; three times the space the logo has
    CGFloat shrink = MIN(1, MIN(most.width / image.size.width, most.height / image.size.height));
    CGRect frame = CGRectMake(0, 0, MAX(1, round(image.size.width * shrink)), MAX(1, round(image.size.height * shrink)));
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat new];
    format.scale = 1;
    format.opaque = NO;
    UIImage *small = [[[UIGraphicsImageRenderer alloc] initWithSize:frame.size format:format] imageWithActions:^(UIGraphicsImageRendererContext *c) { [image drawInRect:frame]; }];
    return [UIImagePNGRepresentation(small) base64EncodedStringWithOptions:0];
}

@interface POYOPictureController : UITableViewController <UIDocumentPickerDelegate>
@end
@implementation POYOPictureController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Logo picture";
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"action"];
    [self showPicture];
}
- (void)showPicture {
    NSString *text = POYOString(kPictureKey);
    NSData *data = text.length ? [[NSData alloc] initWithBase64EncodedString:text options:NSDataBase64DecodingIgnoreUnknownCharacters] : nil;
    UIImage *image = data ? [UIImage imageWithData:data] : nil;
    UIImageView *view = [[UIImageView alloc] initWithImage:image];
    view.contentMode = UIViewContentModeCenter;
    if (image.size.width > 260 || image.size.height > 80) view.contentMode = UIViewContentModeScaleAspectFit;
    view.frame = CGRectMake(0, 0, 0, image ? 110 : 0);
    view.isAccessibilityElement = image != nil;
    view.accessibilityLabel = @"The chosen picture";
    self.tableView.tableHeaderView = image ? view : nil;
    [self.tableView reloadData];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)section { return POYOString(kPictureKey).length ? 3 : 2; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)section {
    return @"A wide picture with a clear background works best. The same one is used in light and dark mode. To use a photo, copy it in Photos and paste it here.";
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [t dequeueReusableCellWithIdentifier:@"action" forIndexPath:ip];
    UIListContentConfiguration *c = UIListContentConfiguration.cellConfiguration;
    c.text = @[@"Choose a file", @"Paste a picture", @"Remove"][ip.row];
    c.textProperties.color = ip.row == 2 ? UIColor.systemRedColor : UIColor.labelColor;
    cell.contentConfiguration = c;
    cell.accessibilityTraits = UIAccessibilityTraitButton;
    return cell;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    if (ip.row == 2) { POYOSet(kPictureKey, nil); [self showPicture]; return; }
    if (ip.row == 1) {
        UIImage *copied = UIPasteboard.generalPasteboard.image;
        if (copied) [self take:UIImagePNGRepresentation(copied)]; else POYOToast(@"There is no picture to paste.");
        return;
    }
    UTType *pictures = [NSClassFromString(@"UTType") typeWithIdentifier:@"public.image"]; // by name for the same reason as in importSettings
    if (!pictures) return;
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[pictures] asCopy:YES];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}
- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *file = urls.firstObject;
    if (!file) return;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BOOL scoped = [file startAccessingSecurityScopedResource];
        NSNumber *size = nil;
        [file getResourceValue:&size forKey:NSURLFileSizeKey error:NULL];
        NSData *data = size.unsignedLongLongValue < (30 << 20) ? [NSData dataWithContentsOfURL:file] : nil;
        if (scoped) [file stopAccessingSecurityScopedResource];
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf take:data]; });
    });
}
- (void)take:(NSData *)data {
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *text = storedPicture(data);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!text) { POYOToast(@"This file is not a picture iPadOS can read."); return; }
            POYOSet(kPictureKey, text);
            if (![POYOString(@"header_logo") isEqualToString:@"image"]) POYOToast(@"Set the logo to Your picture to use it.");
            [weakSelf showPicture];
        });
    });
}
@end

// Settings whose text is not meant to be typed.
static UIViewController *ownScreen(POYOSetting *s) {
    if ([s.key isEqualToString:kTabOrderKey]) return [[POYOOrderController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    if ([s.key isEqualToString:kPictureKey]) return [[POYOPictureController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    return [s.key isEqualToString:kFlagsKey] ? POYOShellFlagsController() : nil;
}
static NSString *editorSummary(POYOSetting *s) {
    NSString *value = POYOString(s.key);
    if ([s.key isEqualToString:kFlagsKey]) return POYOShellFlagSummary();
    if ([s.key isEqualToString:kPictureKey]) return value.length ? @"Chosen" : @"Not chosen";
    if ([s.key isEqualToString:kTabOrderKey]) {
        NSMutableArray *names = [NSMutableArray new];
        for (NSString *token in POYOShellTabOrder()) [names addObject:POYOShellTabTitle(token)];
        return [names componentsJoinedByString:@", "];
    }
    return value.length > 80 ? [[value substringToIndex:80] stringByAppendingString:@"…"] : value.length ? value : @"Not set";
}

#pragma mark - One page

@interface POYOPageController : UITableViewController
- (instancetype)initWithPage:(NSString *)page focus:(NSString *)key;
@end
@implementation POYOPageController {
    NSString *_focus;
    NSMutableArray<NSString *> *_headings;
    NSMutableArray<NSMutableArray<POYOSetting *> *> *_groups;
}
- (instancetype)initWithPage:(NSString *)page focus:(NSString *)key {
    if (!(self = [super initWithStyle:UITableViewStyleInsetGrouped])) return nil;
    self.title = page;
    _focus = [key copy];
    _headings = [NSMutableArray new];
    _groups = [NSMutableArray new];
    for (POYOSetting *s in POYOSettingsForPage(page)) {
        NSString *heading = s.section ?: @"";
        NSUInteger i = [_headings indexOfObject:heading];
        if (i == NSNotFound) { i = _headings.count; [_headings addObject:heading]; [_groups addObject:[NSMutableArray new]]; }
        [_groups[i] addObject:s];
    }
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(settingChanged:) name:POYOSettingChanged object:nil];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"row"];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    NSIndexPath *ip = _focus ? [self pathForKey:_focus] : nil;
    _focus = nil;
    if (!ip) return;
    [self.tableView selectRowAtIndexPath:ip animated:YES scrollPosition:UITableViewScrollPositionMiddle];
    __weak UITableView *table = self.tableView;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [table deselectRowAtIndexPath:ip animated:YES]; });
}
- (void)viewWillTransitionToSize:(CGSize)size withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)coordinator {
    [super viewWillTransitionToSize:size withTransitionCoordinator:coordinator];
    __weak typeof(self) weakSelf = self; // sliders are sized from the table width
    [coordinator animateAlongsideTransition:nil completion:^(id<UIViewControllerTransitionCoordinatorContext> c) { [weakSelf.tableView reloadData]; }];
}

- (POYOSetting *)settingAt:(NSIndexPath *)ip { return _groups[ip.section][ip.row]; }
- (NSIndexPath *)pathForKey:(NSString *)key {
    for (NSUInteger section = 0; section < _groups.count; section++)
        for (NSUInteger row = 0; row < _groups[section].count; row++)
            if ([_groups[section][row].key isEqualToString:key]) return [NSIndexPath indexPathForRow:row inSection:section];
    return nil;
}
- (void)settingChanged:(NSNotification *)note {
    NSString *key = note.userInfo[@"key"];
    __weak typeof(self) weakSelf = self;
    void (^update)(void) = ^{ [weakSelf refreshAfterChangeTo:key]; };
    if (NSThread.isMainThread) update(); else dispatch_async(dispatch_get_main_queue(), update);
}
- (void)refreshAfterChangeTo:(NSString *)key {
    if (!self.viewIfLoaded.window) return;
    for (NSIndexPath *ip in self.tableView.indexPathsForVisibleRows) {
        POYOSetting *s = [self settingAt:ip];
        // Rebuilding a slider or switch that is being used would interrupt it, and it already shows its new value.
        BOOL showsOwnValue = s.kind == POYOKindBool || isNumber(s) || isPlainColor(s);
        if ([s.key isEqualToString:key] ? !showsOwnValue : s.dependsOn != nil) {
            UITableViewCell *cell = [self.tableView cellForRowAtIndexPath:ip];
            if (cell) [self configure:cell with:s];
        }
    }
}
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; [self.tableView reloadData]; }

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return _groups.count; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)section { return _groups[section].count; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)section { return _headings[section].length ? _headings[section] : nil; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [t dequeueReusableCellWithIdentifier:@"row" forIndexPath:ip];
    [self configure:cell with:[self settingAt:ip]];
    return cell;
}

- (void)configure:(UITableViewCell *)cell with:(POYOSetting *)s {
    BOOL usable = isAvailable(s);
    NSMutableArray<NSString *> *lines = [NSMutableArray new];
    if (s.detail.length) [lines addObject:s.detail];
    if (opensEditor(s)) [lines addObject:editorSummary(s)];
    if (s.needsRestart) [lines addObject:@"Applies after YouTube restarts."];
    UIListContentConfiguration *c = UIListContentConfiguration.subtitleCellConfiguration;
    c.text = s.title;
    c.secondaryText = lines.count ? [lines componentsJoinedByString:@"\n"] : nil;
    c.textToSecondaryTextVerticalPadding = 3;
    c.textProperties.color = usable ? UIColor.labelColor : UIColor.tertiaryLabelColor;
    c.secondaryTextProperties.color = usable ? UIColor.secondaryLabelColor : UIColor.tertiaryLabelColor;
    cell.contentConfiguration = c;
    BOOL editor = opensEditor(s);
    UIView *control = editor ? nil : [self controlFor:s];
    control.userInteractionEnabled = usable;
    if ([control isKindOfClass:UIControl.class]) ((UIControl *)control).enabled = usable; else control.alpha = usable ? 1 : 0.4;
    cell.accessoryView = control;
    cell.accessoryType = editor ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
    cell.selectionStyle = usable && (editor || isNumber(s)) ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
}

- (UIView *)controlFor:(POYOSetting *)s {
    NSString *key = s.key;
    if (s.kind == POYOKindBool) {
        UISwitch *toggle = [UISwitch new];
        toggle.on = POYOBool(key);
        toggle.accessibilityLabel = s.title;
        [toggle addAction:[UIAction actionWithHandler:^(UIAction *a) { POYOSet(key, @(((UISwitch *)a.sender).on)); }] forControlEvents:UIControlEventValueChanged];
        return toggle;
    }
    if (s.kind == POYOKindChoice) return [self choiceButtonFor:s];
    if (s.kind == POYOKindColor) {
        UIColorWell *well = [[UIColorWell alloc] initWithFrame:CGRectMake(0, 0, 36, 36)];
        well.supportsAlpha = NO;
        well.title = s.title;
        well.accessibilityLabel = s.title;
        well.selectedColor = POYOShellColor(POYOString(key));
        [well addAction:[UIAction actionWithHandler:^(UIAction *a) {
            NSString *hex = hexFromColor(((UIColorWell *)a.sender).selectedColor);
            if (hex) POYOSet(key, hex);
        }] forControlEvents:UIControlEventValueChanged];
        return well;
    }
    return [self numberControlFor:s];
}

- (UIView *)choiceButtonFor:(POYOSetting *)s {
    NSString *key = s.key, *now = POYOString(key);
    NSMutableArray<UIAction *> *items = [NSMutableArray new];
    for (NSString *value in s.choices) {
        UIAction *item = [UIAction actionWithTitle:choiceTitle(s, value) image:nil identifier:nil handler:^(UIAction *a) { POYOSet(key, value); }];
        item.state = [value isEqualToString:now] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [items addObject:item];
    }
    UIButtonConfiguration *look = UIButtonConfiguration.plainButtonConfiguration;
    look.title = choiceTitle(s, now);
    look.image = [UIImage systemImageNamed:@"chevron.up.chevron.down"];
    look.imagePlacement = NSDirectionalRectEdgeTrailing;
    look.imagePadding = 4;
    look.preferredSymbolConfigurationForImage = [UIImageSymbolConfiguration configurationWithScale:UIImageSymbolScaleSmall];
    look.contentInsets = NSDirectionalEdgeInsetsMake(6, 6, 6, 0);
    UIButton *button = [UIButton buttonWithConfiguration:look primaryAction:nil];
    button.menu = [UIMenu menuWithTitle:@"" children:items];
    button.showsMenuAsPrimaryAction = YES;
    button.pointerInteractionEnabled = YES;
    button.accessibilityLabel = s.title;
    button.accessibilityValue = look.title;
    CGSize fit = [button sizeThatFits:CGSizeMake(CGFLOAT_MAX, 44)];
    button.frame = CGRectMake(0, 0, MIN(ceil(fit.width), [self controlWidth] + 40), 40);
    return button;
}

- (CGFloat)controlWidth { return MIN(220, MAX(120, CGRectGetWidth(self.tableView.bounds) * 0.4)); }

- (UIView *)numberControlFor:(POYOSetting *)s {
    NSString *key = s.key;
    double now = [currentValue(s) doubleValue], span = s.maximum - s.minimum;
    BOOL bounded = span > 0;
    double step = s.kind == POYOKindInt ? 1 : bounded && span > 20 ? 0.5 : 0.05;
    UILabel *label = [UILabel new];
    label.text = numberText(s, now);
    label.font = [UIFont monospacedDigitSystemFontOfSize:15 weight:UIFontWeightRegular];
    label.textColor = UIColor.secondaryLabelColor;
    label.textAlignment = NSTextAlignmentRight;
    label.isAccessibilityElement = NO;
    [label.widthAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    UIControl *control;
    if (bounded && span / step > 40) {
        UISlider *slider = [UISlider new];
        slider.minimumValue = s.minimum; slider.maximumValue = s.maximum; slider.value = now;
        [slider addAction:[UIAction actionWithHandler:^(UIAction *a) {
            UISlider *me = a.sender;
            double v = round(me.value / step) * step;
            label.text = me.accessibilityValue = numberText(s, v);
            if (!me.tracking) POYOSet(key, @(v)); // VoiceOver adjustments arrive without a touch
        }] forControlEvents:UIControlEventValueChanged];
        [slider addAction:[UIAction actionWithHandler:^(UIAction *a) { POYOSet(key, @(round(((UISlider *)a.sender).value / step) * step)); }]
          forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
        control = slider;
    } else {
        UIStepper *stepper = [UIStepper new];
        stepper.minimumValue = bounded ? s.minimum : -1e6; stepper.maximumValue = bounded ? s.maximum : 1e6;
        stepper.stepValue = step; stepper.value = now;
        [stepper addAction:[UIAction actionWithHandler:^(UIAction *a) {
            UIStepper *me = a.sender;
            double v = round(me.value / step) * step;
            label.text = me.accessibilityValue = numberText(s, v);
            POYOSet(key, @(v));
        }] forControlEvents:UIControlEventValueChanged];
        control = stepper;
    }
    control.accessibilityLabel = s.title;
    control.accessibilityValue = label.text;
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[label, control]];
    stack.spacing = 10;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.frame = CGRectMake(0, 0, [control isKindOfClass:UIStepper.class] ? 152 : [self controlWidth], 34);
    return stack;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    POYOSetting *s = [self settingAt:ip];
    [t deselectRowAtIndexPath:ip animated:YES];
    if (!isAvailable(s)) return;
    if (opensEditor(s)) [self.navigationController pushViewController:ownScreen(s) ?: [[POYOTextController alloc] initWithSetting:s] animated:YES];
    else if (isNumber(s)) [self askNumberFor:s];
}
- (void)askNumberFor:(POYOSetting *)s {
    NSString *range = s.minimum < s.maximum ? [NSString stringWithFormat:@"%@ to %@", numberText(s, s.minimum), numberText(s, s.maximum)] : nil;
    UIAlertController *ask = [UIAlertController alertControllerWithTitle:s.title message:range preferredStyle:UIAlertControllerStyleAlert];
    [ask addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = numberText(s, [currentValue(s) doubleValue]);
        field.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
        field.accessibilityLabel = s.title;
    }];
    __weak UIAlertController *weakAsk = ask;
    __weak typeof(self) weakSelf = self;
    [ask addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [ask addAction:[UIAlertAction actionWithTitle:@"Set" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSNumberFormatter *reader = [NSNumberFormatter new];
        reader.numberStyle = NSNumberFormatterDecimalStyle;
        NSNumber *n = [reader numberFromString:weakAsk.textFields.firstObject.text ?: @""];
        if (n) POYOSet(s.key, n);
        [weakSelf.tableView reloadData];
    }]];
    [self presentViewController:ask animated:YES completion:nil];
}
// Long press, or secondary click with a pointer.
- (UIContextMenuConfiguration *)tableView:(UITableView *)t contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)ip point:(CGPoint)point {
    POYOSetting *s = [self settingAt:ip];
    if ([currentValue(s) isEqual:s.defaultValue]) return nil;
    __weak typeof(self) weakSelf = self;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggested) {
        UIAction *reset = [UIAction actionWithTitle:@"Restore default" image:[UIImage systemImageNamed:@"arrow.uturn.backward"] identifier:nil handler:^(UIAction *a) {
            POYOSet(s.key, nil);
            [weakSelf.tableView reloadData];
        }];
        return [UIMenu menuWithTitle:@"" children:@[reset]];
    }];
}
@end

#pragma mark - Page list, search and tools

typedef NS_ENUM(NSInteger, POYOTool) { POYOToolExport, POYOToolImport, POYOToolReset, POYOToolDiagnostics, POYOToolUpdates, POYOToolLanguage, POYOToolCount };

@interface POYOMenuController : UITableViewController <UISearchResultsUpdating, UISearchBarDelegate, UIDocumentPickerDelegate>
@property (nonatomic) BOOL opened; // a page was chosen, rather than just filling the second column
- (void)openPage:(NSString *)page focus:(NSString *)key reveal:(BOOL)reveal;
- (void)startSearch;
@end
@implementation POYOMenuController {
    NSMutableArray<NSString *> *_pages;
    NSArray<POYOSetting *> *_hits; // nil when nothing has been typed
    NSArray<NSString *> *_recent;  // nil unless the search field is in use and still empty
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"PoyoTube";
    _pages = [NSMutableArray new];
    for (NSString *page in POYOAllPages()) if (POYOSettingsForPage(page).count) [_pages addObject:page];
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"item"];
    UISearchController *search = [[UISearchController alloc] initWithSearchResultsController:nil];
    search.searchResultsUpdater = self;
    search.obscuresBackgroundDuringPresentation = NO;
    search.searchBar.placeholder = @"Find an option";
    search.searchBar.delegate = self;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(settingChanged:) name:POYOSettingChanged object:nil];
    self.navigationItem.searchController = search;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.definesPresentationContext = YES;
}
- (void)startSearch { [self.navigationItem.searchController.searchBar becomeFirstResponder]; }

- (void)settingChanged:(NSNotification *)note {
    NSString *key = note.userInfo[@"key"];
    if ([key isEqualToString:kHistoryKey] && !POYOBool(kHistoryKey)) POYOSetPrivateValue(kRecentKey, nil); // off means gone, not just out of sight
    if (![@[kIconsKey, kBoldKey] containsObject:key]) return;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf.tableView reloadData]; });
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)bar { rememberSearch(bar.text, YES); }

- (void)updateSearchResultsForSearchController:(UISearchController *)search {
    NSString *query = [search.searchBar.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    NSMutableArray *hits = query.length ? [NSMutableArray new] : nil;
    if (hits) for (NSString *page in _pages)
        for (POYOSetting *s in POYOSettingsForPage(page)) {
            NSString *all = [@[s.title, s.detail ?: @"", s.section ?: @"", page] componentsJoinedByString:@"\n"];
            BOOL every = YES;
            for (NSString *word in [query componentsSeparatedByString:@" "])
                if (word.length && ![all localizedStandardContainsString:word]) { every = NO; break; }
            if (every) [hits addObject:s];
        }
    _hits = hits;
    NSArray *recent = !hits && search.active ? recentSearches() : nil;
    _recent = recent.count ? recent : nil;
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return _hits || _recent ? 1 : 2; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)section {
    if (_recent) return _recent.count + 1; // and one to clear them
    return _hits ? _hits.count : section == 0 ? _pages.count : POYOToolCount;
}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)section { return _recent ? @"Recent searches" : nil; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)section {
    if (_recent) return nil;
    if (_hits) return _hits.count ? nil : @"No matching settings.";
    return section == 1 ? @"Importing replaces every setting, including ones missing from the file.\n\nThe language of YouTube is set in iPadOS Settings, on the page this opens. "
        @"Language appears there once your iPad has more than one language. PoyoTube's own screens are in English only." : nil;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [t dequeueReusableCellWithIdentifier:@"item" forIndexPath:ip];
    UIListContentConfiguration *c = cell.defaultContentConfiguration;
    cell.accessibilityTraits = UIAccessibilityTraitButton;
    if (_recent) {
        BOOL clear = ip.row == (NSInteger)_recent.count;
        c.text = clear ? @"Clear recent searches" : _recent[ip.row];
        if (clear) c.textProperties.color = c.imageProperties.tintColor = UIColor.systemRedColor;
        addIcon(c, clear ? @"trash" : @"clock");
    } else if (_hits) {
        POYOSetting *s = _hits[ip.row];
        c = UIListContentConfiguration.subtitleCellConfiguration;
        c.text = s.title;
        c.secondaryText = s.section.length ? [NSString stringWithFormat:@"%@ · %@", s.page, s.section] : s.page;
        c.secondaryTextProperties.color = UIColor.secondaryLabelColor;
    } else if (ip.section == 0) {
        c.text = _pages[ip.row];
        addIcon(c, symbolForPage(_pages[ip.row]));
    } else {
        c.text = @[@"Export settings", @"Import settings", @"Reset all settings", @"Diagnostics", @"Check for a new version", @"YouTube's language"][ip.row];
        addIcon(c, @[@"square.and.arrow.up", @"square.and.arrow.down", @"arrow.counterclockwise", @"stethoscope", @"arrow.down.circle", @"globe"][ip.row]);
        if (ip.row == POYOToolReset) c.textProperties.color = c.imageProperties.tintColor = UIColor.systemRedColor;
    }
    cell.contentConfiguration = c;
    return cell;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    if (_recent) {
        [t deselectRowAtIndexPath:ip animated:YES];
        if (ip.row < (NSInteger)_recent.count) {
            NSString *text = _recent[ip.row];
            rememberSearch(text, YES); // moves it to the top
            self.navigationItem.searchController.searchBar.text = text;
        } else POYOSetPrivateValue(kRecentKey, nil);
        [self updateSearchResultsForSearchController:self.navigationItem.searchController];
        return;
    }
    if (_hits) rememberSearch(self.navigationItem.searchController.searchBar.text, YES);
    if (_hits) { [self openPage:_hits[ip.row].page focus:_hits[ip.row].key reveal:YES]; return; }
    if (ip.section == 0) { [self openPage:_pages[ip.row] focus:nil reveal:YES]; return; }
    [t deselectRowAtIndexPath:ip animated:YES];
    switch ((POYOTool)ip.row) {
        case POYOToolExport: [self exportSettings]; break;
        case POYOToolImport: [self importSettings]; break;
        case POYOToolReset: [self confirmReset]; break;
        case POYOToolDiagnostics: [self showDetail:POYOShellDiagnosticsController() reveal:YES]; break;
        case POYOToolUpdates: POYOShellCheckForUpdates(); break;
        case POYOToolLanguage: [UIApplication.sharedApplication openURL:[NSURL URLWithString:UIApplicationOpenSettingsURLString] options:@{} completionHandler:nil]; break;
        case POYOToolCount: break;
    }
}
- (UISwipeActionsConfiguration *)tableView:(UITableView *)t trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)ip {
    if (!_recent || ip.row >= (NSInteger)_recent.count) return nil;
    NSString *text = _recent[ip.row];
    __weak typeof(self) weakSelf = self;
    UIContextualAction *remove = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:@"Delete" handler:^(UIContextualAction *a, UIView *source, void (^done)(BOOL)) {
        rememberSearch(text, NO);
        done(NO); // the whole list is drawn again instead
        [weakSelf updateSearchResultsForSearchController:weakSelf.navigationItem.searchController];
    }];
    return [UISwipeActionsConfiguration configurationWithActions:@[remove]];
}
- (void)openPage:(NSString *)page focus:(NSString *)key reveal:(BOOL)reveal {
    if (!page && !(page = _pages.firstObject)) return;
    [self showDetail:[[POYOPageController alloc] initWithPage:page focus:key] reveal:reveal];
}
- (void)showDetail:(UIViewController *)detail reveal:(BOOL)reveal {
    UISplitViewController *split = self.splitViewController;
    [split setViewController:[[UINavigationController alloc] initWithRootViewController:detail] forColumn:UISplitViewControllerColumnSecondary];
    if (!reveal) return;
    self.opened = YES;
    [split showColumn:UISplitViewControllerColumnSecondary];
}

- (void)exportSettings {
    NSData *data = POYOExportSettings();
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSURL *file = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"PoyoTube settings.json"]];
        BOOL written = [data writeToURL:file atomically:YES];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!written) { POYOToast(@"The settings file could not be written."); return; }
            [weakSelf presentViewController:[[UIDocumentPickerViewController alloc] initForExportingURLs:@[file] asCopy:YES] animated:YES completion:nil];
        });
    });
}
- (void)importSettings {
    // Looked up by name because the build does not link UniformTypeIdentifiers; UIKit always loads it.
    UTType *json = [NSClassFromString(@"UTType") typeWithIdentifier:@"public.json"];
    if (!json) return;
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[json] asCopy:YES];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}
- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *file = urls.firstObject;
    if (!file) return;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BOOL scoped = [file startAccessingSecurityScopedResource];
        NSNumber *size = nil;
        [file getResourceValue:&size forKey:NSURLFileSizeKey error:NULL];
        NSData *data = size.unsignedLongLongValue < (4 << 20) ? [NSData dataWithContentsOfURL:file] : nil;
        if (scoped) [file stopAccessingSecurityScopedResource];
        dispatch_async(dispatch_get_main_queue(), ^{
            NSError *error = nil;
            BOOL done = POYOImportSettings(data ?: [NSData data], &error);
            POYOToast(done ? @"Settings imported." : error.localizedDescription ?: @"The file could not be read.");
            if (done) [weakSelf openPage:nil focus:nil reveal:NO];
        });
    });
}
- (void)confirmReset {
    UIAlertController *ask = [UIAlertController alertControllerWithTitle:@"Reset all settings?" message:@"Everything goes back to its default. Export first if you want a copy."
                                                          preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) weakSelf = self;
    [ask addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [ask addAction:[UIAlertAction actionWithTitle:@"Reset" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        POYOResetSettings();
        [weakSelf openPage:nil focus:nil reveal:NO];
    }]];
    [self presentViewController:ask animated:YES completion:nil];
}
@end

#pragma mark - Container

@interface POYOSplitController : UISplitViewController <UISplitViewControllerDelegate>
@end
@implementation POYOSplitController { POYOMenuController *_menu; }
- (void)viewDidLoad {
    [super viewDidLoad];
    self.delegate = self;
    self.preferredDisplayMode = UISplitViewControllerDisplayModeOneBesideSecondary;
    self.preferredSplitBehavior = UISplitViewControllerSplitBehaviorTile;
    self.presentsWithGesture = NO;
    _menu = [[POYOMenuController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    _menu.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(finish)];
    [self setViewController:[[UINavigationController alloc] initWithRootViewController:_menu] forColumn:UISplitViewControllerColumnPrimary];
    [_menu loadViewIfNeeded];
    [_menu openPage:nil focus:nil reveal:NO];
}
// In a narrow window start from the list, not from whichever page fills the second column.
- (UISplitViewControllerColumn)splitViewController:(UISplitViewController *)split topColumnForCollapsingToProposedTopColumn:(UISplitViewControllerColumn)proposed {
    return _menu.opened ? proposed : UISplitViewControllerColumnPrimary;
}
- (NSArray<UIKeyCommand *> *)keyCommands {
    return @[[UIKeyCommand commandWithTitle:@"Close PoyoTube settings" image:nil action:@selector(finish) input:UIKeyInputEscape modifierFlags:0 propertyList:nil],
             [UIKeyCommand commandWithTitle:@"Find an option" image:nil action:@selector(findSetting) input:@"f" modifierFlags:UIKeyModifierCommand propertyList:nil]];
}
- (void)findSetting {
    [self showColumn:UISplitViewControllerColumnPrimary];
    [_menu startSearch];
}
- (BOOL)accessibilityPerformEscape { [self finish]; return YES; }
- (void)finish {
    if (self.presentedViewController) return;
    [self.view endEditing:YES];
    if (!restartPending()) { [self dismissViewControllerAnimated:YES completion:nil]; return; }
    UIAlertController *ask = [UIAlertController alertControllerWithTitle:@"Restart YouTube?" message:@"Some of your changes only apply after YouTube is closed and opened again."
                                                          preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) weakSelf = self;
    [ask addAction:[UIAlertAction actionWithTitle:@"Later" style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) { [weakSelf dismissViewControllerAnimated:YES completion:nil]; }]];
    [ask addAction:[UIAlertAction actionWithTitle:@"Close YouTube" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [NSUserDefaults.standardUserDefaults synchronize];
        POYOShellLaunchWentWell(); // leaving on purpose is not a failed launch
        exit(0);
    }]];
    [self presentViewController:ask animated:YES completion:nil];
}
@end

void POYOShellOpenSettings(void) {
    UIViewController *top = POYOTopController();
    if (!top) return;
    for (UIViewController *c = top; c; c = c.presentingViewController) if ([c isKindOfClass:POYOSplitController.class]) return;
    rememberValues();
    POYOSplitController *split = [[POYOSplitController alloc] initWithStyle:UISplitViewControllerStyleDoubleColumn];
    // Sheets are always compact on iPad, which would rule out two columns.
    split.modalPresentationStyle = UIModalPresentationFullScreen;
    split.overrideUserInterfaceStyle = POYOShellStyle(top.view);
    [top presentViewController:split animated:YES completion:nil];
}

__attribute__((constructor)) static void start(void) {
    @autoreleasepool {
        NSString *section = @"These screens";
        POYOAddBool(kIconsKey, YES, POYOPageMisc, section, @"Icons in the list", @"Shows a symbol next to each page of PoyoTube's settings.");
        POYOAddBool(kBoldKey, NO, POYOPageMisc, section, @"Bold icons", nil).dependsOn = kIconsKey;
        POYOAddBool(kHistoryKey, YES, POYOPageMisc, section, @"Remember searches", @"Lists what you last looked for in PoyoTube's settings. Turning this off deletes the list.");
    }
}
