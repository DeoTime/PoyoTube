// Ways into the settings screen: a row in the app's own settings, and a gesture that does not depend on the app at all.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <YouTubeHeader/YTSettingsGroupData.h>
#import <YouTubeHeader/YTSettingsSectionItem.h>
#import <YouTubeHeader/YTSettingsSectionItemManager.h>
#import <YouTubeHeader/YTSettingsViewController.h>
#import "OVLSettings.h"
#import "OVLPlayer.h"

extern void OVLShellOpenSettings(void); // ShellSettings.m

static const NSUInteger kCategory = 0x4F564C4B; // "OVLK", far away from the app's own small category numbers
static NSString *const kGestureName = @"overlook.open";

static NSArray<NSNumber *> *addingCategory(NSArray<NSNumber *> *order) {
    if (![order isKindOfClass:NSArray.class] || [order containsObject:@(kCategory)]) return order;
    NSMutableArray *out = [order mutableCopy];
    NSUInteger general = [out indexOfObject:@1];
    [out insertObject:@(kCategory) atIndex:general == NSNotFound ? 0 : general + 1];
    return out;
}

static BOOL takesSections(id host) {
    return [host respondsToSelector:@selector(setSectionItems:forCategory:title:icon:titleDescription:headerHidden:)]
        || [host respondsToSelector:@selector(setSectionItems:forCategory:title:titleDescription:headerHidden:)];
}

static YTSettingsViewController *settingsHost(YTSettingsSectionItemManager *manager) {
    // The ivar name is [unverified]; walking parentResponder ([header]) is the backup.
    Ivar ivar = class_getInstanceVariable(object_getClass(manager), "_settingsViewControllerDelegate");
    const char *type = ivar ? ivar_getTypeEncoding(ivar) : NULL;
    id host = type && type[0] == '@' ? object_getIvar(manager, ivar) : nil;
    if (takesSections(host)) return host;
    host = manager;
    for (int hops = 0; host && hops < 10; hops++) {
        host = [host respondsToSelector:@selector(parentResponder)] ? [host parentResponder] : nil;
        if (takesSections(host)) return host;
    }
    return nil;
}

static void addEntry(YTSettingsSectionItemManager *manager) {
    YTSettingsViewController *host = settingsHost(manager);
    Class itemClass = %c(YTSettingsSectionItem);
    if (!host || ![itemClass respondsToSelector:@selector(itemWithTitle:titleDescription:accessibilityIdentifier:detailTextBlock:selectBlock:)]) {
        NSLog(@"[Overlook] settings row could not be added; use the three-finger hold");
        return;
    }
    YTSettingsSectionItem *item = [itemClass itemWithTitle:@"Overlook" titleDescription:@"Feed, player, Shorts, tabs, colours and more" accessibilityIdentifier:nil
        detailTextBlock:nil selectBlock:^BOOL(YTSettingsCell *cell, NSUInteger index) { OVLShellOpenSettings(); return YES; }];
    if (!item) return;
    NSMutableArray *items = [NSMutableArray arrayWithObject:item];
    if ([host respondsToSelector:@selector(setSectionItems:forCategory:title:icon:titleDescription:headerHidden:)]) {
        YTIIcon *icon = [%c(YTIIcon) new];
        if ([icon respondsToSelector:@selector(setIconType:)]) icon.iconType = YT_SETTINGS;
        [host setSectionItems:items forCategory:kCategory title:@"Overlook" icon:icon titleDescription:nil headerHidden:NO];
    } else [host setSectionItems:items forCategory:kCategory title:@"Overlook" titleDescription:nil headerHidden:NO];
}

@interface YTAppSettingsPresentationData : NSObject
@end

// [unverified] class; order of the flat settings list in older versions.
%hook YTAppSettingsPresentationData
+ (NSArray<NSNumber *> *)settingsCategoryOrder { return addingCategory(%orig); }
%end

// [header] orderedCategories and type. That group 1 is the first, general group is [unverified].
%hook YTSettingsGroupData
- (NSArray<NSNumber *> *)orderedCategories { return self.type == 1 ? addingCategory(%orig) : %orig; }
%end

// [header] class, [unverified] selector.
%hook YTSettingsSectionItemManager
- (void)updateSectionForCategory:(NSUInteger)category withEntry:(id)entry {
    if (category == kCategory) addEntry(self); else %orig;
}
%end

#pragma mark - Gesture

@interface OVLShellGesture : NSObject <UIGestureRecognizerDelegate>
@end
@implementation OVLShellGesture
+ (OVLShellGesture *)shared { static OVLShellGesture *g; static dispatch_once_t once; dispatch_once(&once, ^{ g = [OVLShellGesture new]; }); return g; }
- (void)windowShown:(NSNotification *)note {
    UIWindow *w = note.object;
    if (![w isKindOfClass:UIWindow.class] || w.windowLevel != UIWindowLevelNormal) return;
    for (UIGestureRecognizer *g in w.gestureRecognizers) if ([g.name isEqualToString:kGestureName]) return;
    UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(held:)];
    hold.name = kGestureName;
    hold.numberOfTouchesRequired = 3;
    hold.minimumPressDuration = 0.8;
    hold.allowableMovement = 24;
    hold.cancelsTouchesInView = NO;
    hold.delegate = self;
    [w addGestureRecognizer:hold];
}
- (void)held:(UILongPressGestureRecognizer *)hold {
    if (hold.state == UIGestureRecognizerStateBegan && OVLBool(@"shell_hold_to_open")) OVLShellOpenSettings();
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other { return YES; }
- (void)firstActive:(NSNotification *)note {
    [NSNotificationCenter.defaultCenter removeObserver:self name:UIApplicationDidBecomeActiveNotification object:nil];
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    if ([d boolForKey:@"overlook.shell.welcomed"]) return;
    [d setBool:YES forKey:@"overlook.shell.welcomed"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        OVLToast(@"Overlook is on. Find it in YouTube's settings, or hold three fingers anywhere.");
    });
}
@end

%ctor {
    @autoreleasepool {
        OVLAddBool(@"shell_hold_to_open", YES, OVLPageMisc, @"Overlook", @"Hold three fingers to open", @"Opens this screen from anywhere, even if its row in YouTube's settings goes missing.");
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserver:OVLShellGesture.shared selector:@selector(windowShown:) name:UIWindowDidBecomeVisibleNotification object:nil];
        [center addObserver:OVLShellGesture.shared selector:@selector(firstActive:) name:UIApplicationDidBecomeActiveNotification object:nil];
        %init;
    }
}
