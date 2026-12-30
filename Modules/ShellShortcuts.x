// The menu that opens when the app's icon is held on the Home Screen.
#import <UIKit/UIKit.h>
#import "POYOSettings.h"

static BOOL isShorts(UIApplicationShortcutItem *item) {
    for (NSString *text in @[item.type ?: @"", item.localizedTitle ?: @""])
        if ([text rangeOfString:@"shorts" options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    return NO;
}

%hook UIApplication
- (void)setShortcutItems:(NSArray<UIApplicationShortcutItem *> *)items {
    if (!items.count || !POYOBool(@"home_menu_hide_shorts")) { %orig; return; }
    NSMutableArray *kept = [NSMutableArray new];
    for (UIApplicationShortcutItem *item in items) if (!isShorts(item)) [kept addObject:item];
    %orig(kept);
}
%end

%ctor {
    @autoreleasepool {
        POYOAddBool(@"home_menu_hide_shorts", NO, POYOPageNavigation, @"Home Screen", @"Hide Shorts when holding the app icon",
            @"Takes effect when you leave the app. After turning it off, Shorts returns when YouTube next builds the menu.");
        %init;
        // iPadOS keeps the menu between launches, so one from before the setting was turned on is gone through as well.
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
            UIApplication *app = UIApplication.sharedApplication;
            if (POYOBool(@"home_menu_hide_shorts") && app.shortcutItems.count) app.shortcutItems = app.shortcutItems;
        }];
    }
}
