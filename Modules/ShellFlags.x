// The app's own yes/no flags: a list to look through, and a way to keep single ones off.
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import "NetClient.h"
#import "POYOPlayer.h"
#import "POYOSettings.h"
#import "ShellLog.h"

static NSString *const kKey = @"flags_blocked";

#pragma mark - Finding flags

// [21.51.1] Both objects answer for every flag under its full name. Newer code asks one of many helper objects instead, where
// the name lacks the part that is already in the class name:
//   YTColdConfig            mainAppCoreClientEnableSomething
//   YTColdConfigMainAppCoreClientImpl          enableSomething
@interface POYOFlag : NSObject
@property (nonatomic, copy) NSString *name;
@property (nonatomic, strong) NSMutableArray<NSArray<NSString *> *> *places; // class, getter
@end
@implementation POYOFlag
@end

static NSArray<NSString *> *yesNoGetters(Class cls) {
    unsigned count = 0;
    Method *methods = class_copyMethodList(cls, &count);
    NSMutableArray *out = [NSMutableArray arrayWithCapacity:count];
    for (unsigned i = 0; i < count; i++) {
        const char *type = method_getTypeEncoding(methods[i]);
        if (type && strcmp(type, "B16@0:8") == 0) [out addObject:NSStringFromSelector(method_getName(methods[i]))];
    }
    free(methods);
    return out;
}

static NSString *fullName(NSString *helper, NSString *base, NSString *getter) {
    NSString *part = [helper substringWithRange:NSMakeRange(base.length, helper.length - base.length - 4)]; // without "Impl"
    if (!part.length || !getter.length) return getter;
    return [NSString stringWithFormat:@"%@%@%@%@", [part substringToIndex:1].lowercaseString, [part substringFromIndex:1],
            [getter substringToIndex:1].uppercaseString, [getter substringFromIndex:1]];
}

// Reads some ten thousand names, so not on the main thread. Only names are looked at; nothing in the app is called.
static NSDictionary<NSString *, POYOFlag *> *allFlags(void) {
    NSMutableDictionary<NSString *, POYOFlag *> *flags = [NSMutableDictionary new];
    void (^add)(NSString *, NSString *, NSString *) = ^(NSString *name, NSString *cls, NSString *getter) {
        POYOFlag *flag = flags[name];
        if (!flag) { flag = [POYOFlag new]; flag.name = name; flag.places = [NSMutableArray new]; flags[name] = flag; }
        [flag.places addObject:@[cls, getter]];
    };
    for (NSString *base in @[@"YTColdConfig", @"YTHotConfig"]) {
        Class main = NSClassFromString(base);
        if (!main) continue;
        for (NSString *getter in yesNoGetters(main)) add(getter, base, getter);
        const char *image = class_getImageName(main);
        unsigned count = 0;
        const char **names = image ? objc_copyClassNamesForImage(image, &count) : NULL;
        size_t length = strlen(base.UTF8String);
        for (unsigned i = 0; i < count; i++) {
            size_t whole = strlen(names[i]);
            if (whole < length + 5 || strncmp(names[i], base.UTF8String, length) || strcmp(names[i] + whole - 4, "Impl")) continue;
            NSString *helper = @(names[i]);
            for (NSString *getter in yesNoGetters(NSClassFromString(helper))) {
                NSString *full = fullName(helper, base, getter);
                add(!flags[full] && flags[getter] ? getter : full, helper, getter); // some kept their short name everywhere
            }
        }
        free(names);
    }
    return flags;
}

#pragma mark - Current values

static __weak id gCold, gHot; // written on whichever thread builds the helpers; weak references are safe for that

%group Instances
// [21.51.1] The helper objects are given the object that knows every flag.
%hook YTColdConfigMainAppCoreClientImpl
- (id)initWithColdConfig:(id)config { gCold = config; return %orig; }
%end
%hook YTHotConfigMainAppCoreClientImpl
- (id)initWithHotConfig:(id)config { gHot = config; return %orig; }
%end
%end

// 1, 0, or -1 when it cannot be told: the object has not been seen, or only a helper knows the flag.
static int currentValue(POYOFlag *flag) {
    NSArray<NSString *> *place = flag.places.firstObject;
    id owner = [place[0] isEqualToString:@"YTColdConfig"] ? gCold : [place[0] isEqualToString:@"YTHotConfig"] ? gHot : nil;
    SEL getter = NSSelectorFromString(place[1]);
    return [owner respondsToSelector:getter] ? ((BOOL (*)(id, SEL))objc_msgSend)(owner, getter) : -1;
}

#pragma mark - Blocking

static NSSet<NSString *> *gActive; // blocked since launch; these answer no until the next one

static NSArray<NSString *> *blocked(void) {
    NSMutableOrderedSet *names = [NSMutableOrderedSet new];
    NSCharacterSet *other = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"].invertedSet;
    for (NSString *name in [POYOString(kKey) componentsSeparatedByCharactersInSet:other]) if (name.length) [names addObject:name];
    return names.array;
}
NSString *POYOShellFlagSummary(void) {
    NSUInteger count = blocked().count;
    return !count ? @"None blocked" : count == 1 ? @"1 blocked" : [NSString stringWithFormat:@"%lu blocked", (unsigned long)count];
}

// A blocked flag can stop the app from opening, and then there would be no way back to this list. Each launch with blocked flags
// is counted in a file that is removed once the launch went well. After two failures in a row the list is emptied.
static BOOL gLaunchSettled; // main thread only; how this launch went is already on record
static BOOL writeFailures(NSInteger count) {
    NSURL *file = POYOShellFile(@"launch-trial");
    if (!file) return NO;
    if (count > 0) return [[NSString stringWithFormat:@"%ld", (long)count] writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    [NSFileManager.defaultManager removeItemAtURL:file error:NULL];
    return YES;
}
static NSInteger readFailures(void) {
    NSURL *file = POYOShellFile(@"launch-trial");
    return file ? [[NSString stringWithContentsOfURL:file encoding:NSUTF8StringEncoding error:NULL] integerValue] : 0;
}
static void settleLaunch(NSInteger failures) {
    if (gLaunchSettled) return;
    gLaunchSettled = YES;
    writeFailures(failures);
}
void POYOShellLaunchWentWell(void) { if (gActive.count) settleLaunch(0); }

// NO without a safety net, which is the case while the file cannot be written.
static BOOL startTrial(NSInteger failures) {
    const char *early = getenv("ActivePrewarm"); // iPadOS may load an app ahead of time and throw it away again unopened
    if (early && strcmp(early, "1") == 0) {
        if (!writeFailures(failures)) return NO;
        dispatch_async(dispatch_get_main_queue(), ^{ if (!gLaunchSettled) writeFailures(failures + 1); }); // runs once it is really opened
    } else if (!writeFailures(failures + 1)) return NO;
    // Started only to receive a notification or the like: nothing was opened, so it says nothing about the flags.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if (UIApplication.sharedApplication.applicationState == UIApplicationStateBackground) settleLaunch(failures);
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 15 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ settleLaunch(0); }); // a frozen app never gets here
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:nil usingBlock:^(NSNotification *n) { settleLaunch(0); }];
    return YES;
}

static void blockAtLaunch(void) {
    NSArray<NSString *> *names = blocked();
    if (!names.count) return;
    NSInteger failures = readFailures();
    if (failures >= 2) {
        POYOSet(kKey, nil);
        writeFailures(0);
        POYOShellError(@"YouTube did not open properly twice, so no flags are blocked any more. They were: %@", [names componentsJoinedByString:@", "]);
        return;
    }
    if (!startTrial(failures)) { // the list stays as it is for next time
        POYOShellError(@"no flags are blocked this time, because a failed launch could not be noticed");
        return;
    }
    gActive = [NSSet setWithArray:names];
    NSDictionary<NSString *, POYOFlag *> *flags = allFlags(); // has to be done before the app reads the first one
    for (NSString *name in names) {
        NSUInteger changed = 0;
        for (NSArray<NSString *> *place in flags[name].places) changed += POYOShellForceFlag(place[0], place[1], NO);
        if (changed) POYOShellLog(@"Flag blocked: %@", name); else POYOShellLog(@"Flag not in this version: %@", name);
    }
}

#pragma mark - List

typedef NS_ENUM(NSInteger, POYOFlagFilter) { POYOFlagsAll, POYOFlagsOn, POYOFlagsBlocked };

@interface POYOFlagsController : UITableViewController <UISearchResultsUpdating>
@end
@implementation POYOFlagsController {
    NSDictionary<NSString *, POYOFlag *> *_flags; // nil while loading
    NSArray<NSString *> *_names, *_on, *_shown;
    NSMutableOrderedSet<NSString *> *_blocked;
    UISegmentedControl *_filter;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Feature flags";
    _blocked = [NSMutableOrderedSet orderedSetWithArray:blocked()];
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"flag"];
    __weak typeof(self) weakSelf = self;
    _filter = [[UISegmentedControl alloc] initWithItems:@[@"All", @"On", @"Blocked"]];
    _filter.selectedSegmentIndex = _blocked.count ? POYOFlagsBlocked : POYOFlagsAll;
    _filter.accessibilityLabel = @"Which flags to list";
    [_filter addAction:[UIAction actionWithHandler:^(UIAction *a) { [weakSelf refilter]; }] forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = _filter;
    UISearchController *search = [[UISearchController alloc] initWithSearchResultsController:nil];
    search.searchResultsUpdater = self;
    search.obscuresBackgroundDuringPresentation = NO;
    search.searchBar.placeholder = @"Find a flag";
    search.searchBar.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.navigationItem.searchController = search;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.definesPresentationContext = YES;
    UIAction *copy = [UIAction actionWithTitle:@"Copy blocked flags" image:[UIImage systemImageNamed:@"doc.on.doc"] identifier:nil handler:^(UIAction *a) { [weakSelf copyBlocked]; }];
    UIAction *clear = [UIAction actionWithTitle:@"Unblock all" image:[UIImage systemImageNamed:@"arrow.uturn.backward"] identifier:nil handler:^(UIAction *a) { [weakSelf unblockAll]; }];
    UIBarButtonItem *more = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"ellipsis.circle"] menu:[UIMenu menuWithTitle:@"" children:@[copy, clear]]];
    more.accessibilityLabel = @"More";
    self.navigationItem.rightBarButtonItem = more;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSDictionary<NSString *, POYOFlag *> *flags = allFlags();
        NSArray *names = [flags.allKeys sortedArrayUsingSelector:@selector(localizedStandardCompare:)];
        // That these getters can be asked from any thread is [unverified]; thousands of them would hold up the main one.
        NSMutableArray *on = [NSMutableArray new];
        for (NSString *name in names) if (currentValue(flags[name]) == 1) [on addObject:name];
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf show:flags names:names on:on]; });
    });
}
- (void)show:(NSDictionary *)flags names:(NSArray *)names on:(NSArray *)on { _flags = flags; _names = names; _on = on; [self refilter]; }
- (void)updateSearchResultsForSearchController:(UISearchController *)search { [self refilter]; }
- (void)refilter {
    NSArray<NSString *> *from = _filter.selectedSegmentIndex == POYOFlagsBlocked ? _blocked.array : _filter.selectedSegmentIndex == POYOFlagsOn ? _on : _names;
    NSString *query = self.navigationItem.searchController.searchBar.text ?: @"";
    NSMutableArray<NSString *> *words = [[query componentsSeparatedByString:@" "] mutableCopy];
    [words removeObject:@""];
    if (words.count) from = [from filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSString *name, NSDictionary *b) {
        for (NSString *word in words) if ([name rangeOfString:word options:NSCaseInsensitiveSearch].location == NSNotFound) return NO;
        return YES;
    }]];
    _shown = [from copy];
    [self.tableView reloadData];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)section { return _flags ? _shown.count : 0; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)section {
    return @"Tap a flag to keep it off. These are YouTube's own switches for features it is testing. Blocking the wrong one can break the app; if YouTube fails to open twice, the list is emptied.";
}
// Lists of this style put their headings in capitals, which a whole paragraph is hard to read in.
- (void)tableView:(UITableView *)t willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
    if ([view isKindOfClass:UITableViewHeaderFooterView.class]) ((UITableViewHeaderFooterView *)view).textLabel.text = [self tableView:t titleForHeaderInSection:section];
}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)section {
    if (!_flags) return @"Loading…";
    if (_shown.count) return nil;
    return _filter.selectedSegmentIndex == POYOFlagsOn && !_on.count ? @"The current values could not be read." : @"No flags to show.";
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [t dequeueReusableCellWithIdentifier:@"flag" forIndexPath:ip];
    NSString *name = _shown[ip.row];
    POYOFlag *flag = _flags[name];
    BOOL off = [_blocked containsObject:name];
    int value = flag ? currentValue(flag) : -1;
    UIListContentConfiguration *c = UIListContentConfiguration.subtitleCellConfiguration;
    c.text = name;
    c.secondaryText = off ? !flag ? @"Blocked, but not in this version of YouTube" : [gActive containsObject:name] ? @"Blocked" : @"Blocked after YouTube restarts"
        : [gActive containsObject:name] ? @"Allowed after YouTube restarts" : value == 1 ? @"On" : value == 0 ? @"Off" : @"Value not known";
    c.secondaryTextProperties.color = off ? UIColor.systemRedColor : UIColor.secondaryLabelColor;
    cell.contentConfiguration = c;
    cell.accessoryType = off ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    cell.accessibilityTraits = off ? UIAccessibilityTraitButton | UIAccessibilityTraitSelected : UIAccessibilityTraitButton;
    return cell;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    NSString *name = _shown[ip.row];
    if ([_blocked containsObject:name]) [_blocked removeObject:name]; else [_blocked addObject:name];
    [self save];
    [t reloadRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationNone];
}
- (void)save { POYOSet(kKey, _blocked.count ? [_blocked.array componentsJoinedByString:@"\n"] : nil); }
- (void)copyBlocked {
    if (!_blocked.count) { POYOToast(@"No flags are blocked."); return; }
    UIPasteboard.generalPasteboard.string = [_blocked.array componentsJoinedByString:@"\n"];
    POYOToast(@"Copied.");
}
- (void)unblockAll { [_blocked removeAllObjects]; [self save]; [self refilter]; }
@end

UIViewController *POYOShellFlagsController(void) { return [[POYOFlagsController alloc] initWithStyle:UITableViewStyleInsetGrouped]; }

%ctor {
    @autoreleasepool {
        POYOAddString(kKey, POYOKindString, @"", POYOPageMisc, @"Troubleshooting", @"Feature flags", @"Every yes/no switch inside YouTube, with its current value. Single ones can be kept off.").needsRestart = YES;
        %init(Instances);
        blockAtLaunch();
    }
}
