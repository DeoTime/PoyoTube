// The log: ordinary events, errors with their call stack, and what each page is made of.
#import <UIKit/UIKit.h>
#import <mach-o/dyld.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import "LayoutItem.h"
#import "POYOPlayer.h"
#import "POYOSettings.h"
#import "ShellLog.h"

#pragma mark - Writing

static const NSUInteger kLineLength = 800; // the system log cuts longer lines off

static NSString *shortened(NSString *text, NSUInteger most) {
    if (text.length <= most) return text;
    NSRange whole = [text rangeOfComposedCharacterSequencesForRange:NSMakeRange(0, most)];
    return [[text substringWithRange:whole] stringByAppendingString:@"…"];
}
static void writeLine(NSString *text) { NSLog(@"[PoyoTube] %@", shortened(text, kLineLength)); }

void POYOShellLog(NSString *format, ...) {
    if (!POYOBool(@"debug_log")) return;
    va_list arguments;
    va_start(arguments, format);
    NSString *text = [[NSString alloc] initWithFormat:format arguments:arguments];
    va_end(arguments);
    writeLine(text);
}

static NSString *gUnshown;      // main thread only; an error from before there was a window
static CFTimeInterval gShownAt; // main thread only

static void showError(NSString *text) {
    if (!POYOBool(@"debug_toast")) return;
    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) { gUnshown = text; return; }
    CFTimeInterval now = CACurrentMediaTime();
    if (gShownAt && now - gShownAt < 5) return;
    gShownAt = now;
    POYOToast([@"PoyoTube: " stringByAppendingString:text]);
}

void POYOShellError(NSString *format, ...) {
    va_list arguments;
    va_start(arguments, format);
    NSString *text = [[NSString alloc] initWithFormat:format arguments:arguments];
    va_end(arguments);
    writeLine([@"Error: " stringByAppendingString:text]);
    if (POYOBool(@"debug_log") && POYOBool(@"debug_stack")) {
        NSArray<NSString *> *stack = NSThread.callStackSymbols;
        for (NSUInteger i = 1; i < MIN(stack.count, 16); i++) writeLine([@"    " stringByAppendingString:stack[i]]); // 0 is this function
        // The app has no symbols, so its frames are bare addresses. They can be looked up with this.
        writeLine([NSString stringWithFormat:@"    app loaded at %p", (const void *)_dyld_get_image_header(0)]);
    }
    dispatch_async(dispatch_get_main_queue(), ^{ showError(text); });
}

#pragma mark - Shared helpers

static BOOL alwaysNo(id object, SEL getter) { return NO; }
static BOOL alwaysYes(id object, SEL getter) { return YES; }

BOOL POYOShellForceFlag(NSString *className, NSString *getter, BOOL value) {
    Class cls = NSClassFromString(className);
    SEL sel = NSSelectorFromString(getter);
    Method method = cls ? class_getInstanceMethod(cls, sel) : NULL;
    if (!method || method == class_getInstanceMethod(class_getSuperclass(cls), sel)) return NO; // an inherited one belongs to other classes too
    const char *type = method_getTypeEncoding(method);
    if (!type || strcmp(type, "B16@0:8") != 0) return NO;
    if (value && method_getImplementation(method) == (IMP)alwaysNo) return YES; // blocked in the list of flags, and that choice is the more exact one
    method_setImplementation(method, (IMP)(value ? alwaysYes : alwaysNo));
    return YES;
}

NSURL *POYOShellFile(NSString *name) {
    NSFileManager *files = NSFileManager.defaultManager;
    NSURL *folder = [[files URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject URLByAppendingPathComponent:@"PoyoTube" isDirectory:YES];
    if (!folder || ![files createDirectoryAtURL:folder withIntermediateDirectories:YES attributes:nil error:NULL]) return nil;
    return [folder URLByAppendingPathComponent:name isDirectory:NO];
}

#pragma mark - What a page is made of

static id ask(id object, NSString *getter) { // for getters that return an object
    SEL sel = NSSelectorFromString(getter);
    return [object respondsToSelector:sel] ? ((id (*)(id, SEL))objc_msgSend)(object, sel) : nil;
}
static NSString *surfaceName(POYOSurface s) {
    switch (s) {
        case POYOSurfaceHome: return @"home"; case POYOSurfaceSubscriptions: return @"subscriptions"; case POYOSurfaceLibrary: return @"you";
        case POYOSurfaceSearch: return @"search"; case POYOSurfaceChannel: return @"channel"; case POYOSurfaceWatch: return @"watch";
        case POYOSurfaceShorts: return @"shorts"; default: return @"other";
    }
}

static void describeEntry(id entry, POYOSurface surface, BOOL panel) {
    static char kDescribed;
    if (objc_getAssociatedObject(entry, &kDescribed)) return; // lists are handed around several times
    objc_setAssociatedObject(entry, &kDescribed, @YES, OBJC_ASSOCIATION_RETAIN);
    id element = ask(entry, @"elementRenderer");
    NSData *data = ask(element, @"elementData");
    NSString *place = [surfaceName(surface) stringByAppendingString:panel ? @" panel" : @""];
    if (![data isKindOfClass:NSData.class] || !data.length) { // drawn by the app itself rather than from a template
        writeLine([NSString stringWithFormat:@"Row on %@: %@ %@", place, NSStringFromClass([entry class]), shortened([entry description], 500)]);
        return;
    }
    POYOLayoutItem *item = [[POYOLayoutItem alloc] initWithPayload:data];
    if (!item.identifier.length) item.identifier = item.path = @"unnamed.eml";
    item.scope = POYOScopeRow; item.surface = surface; item.inPanel = panel; item.isAd = POYOElementIsAd(element);
    NSString *fate = POYOShouldHide(item) ? @"removed" : @"kept";
    writeLine([NSString stringWithFormat:@"Row on %@, %@%@: %@ | %@", place, fate, item.isAd ? @", ad" : @"", item.identifier, [item.strings componentsJoinedByString:@" | "]]);
}

static void describeSections(id sections, UIViewController *controller) {
    if (![sections isKindOfClass:NSArray.class]) return;
    BOOL panel = NO;
    POYOSurface surface = POYOSurfaceOfController(controller, &panel) ?: POYOCurrentSurface();
    for (id section in [sections copy]) {
        id list = ask(ask(section, @"itemSectionRenderer") ?: section, @"contentsArray");
        if (![list isKindOfClass:NSArray.class] || ![list count]) list = ask(ask(ask(section, @"content"), @"horizontalListRenderer"), @"itemsArray");
        if ([list isKindOfClass:NSArray.class]) for (id entry in [list copy]) describeEntry(entry, surface, panel);
    }
}

%group Components
// [21.51.1] The same three places the layout rules use, so rows that are about to be removed are listed as well.
%hook YTInnerTubeCollectionViewController
- (void)loadWithModel:(id)model { describeSections(ask(model, @"contentsArray"), (UIViewController *)self); %orig; }
- (void)addSectionsFromArray:(NSArray *)sections { describeSections(sections, (UIViewController *)self); %orig; }
- (id)sectionControllersForSectionRenderers:(id)sections reloadingSectionControllerByRenderer:(id)reloading {
    describeSections(sections, (UIViewController *)self);
    return %orig;
}
%end
%end

#pragma mark - Ordinary events

static void watch(NSString *name, void (^then)(NSNotification *note)) {
    [NSNotificationCenter.defaultCenter addObserverForName:name object:nil queue:nil usingBlock:then];
}

%ctor {
    @autoreleasepool {
        NSString *page = POYOPageMisc, *section = @"Troubleshooting";
        POYOAddBool(@"debug_toast", YES, page, section, @"Show PoyoTube's errors", @"A short message when something in PoyoTube fails. Turned off, errors only appear in Diagnostics.");
        POYOAddBool(@"debug_log", NO, page, section, @"Detailed log", @"Also writes ordinary events to the log in Diagnostics, not only errors.");
        POYOAddBool(@"debug_stack", NO, page, section, @"Call stacks", @"Adds the code path to every error in the log.").dependsOn = @"debug_log";
        POYOSetting *s = POYOAddBool(@"debug_components", NO, page, section, @"Log page contents",
            @"Lists the component names in every page you open, for writing your own filters. Scrolling gets slower, and the log then contains text from the screen, such as video titles.");
        s.dependsOn = @"debug_log"; s.needsRestart = YES;

        watch(UIApplicationDidBecomeActiveNotification, ^(NSNotification *n) {
            POYOShellLog(@"App in front");
            if (!gUnshown) return;
            NSString *text = gUnshown;
            gUnshown = nil;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ showError(text); });
        });
        watch(UIApplicationDidEnterBackgroundNotification, ^(NSNotification *n) { POYOShellLog(@"App in the background"); });
        // Neither values nor video IDs: a log is often passed on to someone else.
        watch(POYOSettingChanged, ^(NSNotification *n) { POYOShellLog(@"Setting changed: %@", n.userInfo[@"key"]); });
        watch(POYOVideoChanged, ^(NSNotification *n) {
            POYOPlayer *p = POYOPlayer.shared;
            POYOShellLog(@"%@", !p.videoID ? @"Player closed" : p.isShort ? @"Short opened" : @"Video opened");
        });
        watch(POYOFullscreenChanged, ^(NSNotification *n) { POYOShellLog(@"%@", POYOPlayer.shared.isFullscreen ? @"Full screen on" : @"Full screen off"); });
        if (POYOBool(@"debug_log") && POYOBool(@"debug_components")) {
            %init(Components);
        }
    }
}
