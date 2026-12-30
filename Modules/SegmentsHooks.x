// Connects segment skipping to the app: seek bars, the duration label, overlay buttons and a keyboard shortcut.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <YouTubeHeader/WatchTimestampView.h>
#import <YouTubeHeader/YTInlinePlayerBarContainerView.h>
#import <YouTubeHeader/YTMainWindow.h>
#import <YouTubeHeader/YTSegmentableInlinePlayerBarView.h>
#import "SegmentsController.h"
#import "OVLPlayer.h"
#import "OVLSettings.h"

#pragma mark - Seek bars

// Three generations of the bar. [header] classes; layoutSubviews is UIView's.
%hook YTInlinePlayerBarView
- (void)layoutSubviews { %orig; [OVLSegments.shared decorateBar:(UIView *)self]; }
%end
%hook YTSegmentableInlinePlayerBarView
- (void)layoutSubviews { %orig; [OVLSegments.shared decorateBar:(UIView *)self]; }
%end
%hook YTModularPlayerBarView
- (void)layoutSubviews { %orig; [OVLSegments.shared decorateBar:(UIView *)self]; }
%end

#pragma mark - Duration label

static const void *kDuration = &kDuration, *kSuffix = &kSuffix;

static NSHashTable<UILabel *> *durationLabels;

static void adopt(UILabel *label) {
    if (![label isKindOfClass:UILabel.class] || objc_getAssociatedObject(label, kDuration)) return;
    objc_setAssociatedObject(label, kDuration, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [durationLabels addObject:label];
    if (label.text.length) label.text = label.text; // once more, now through the hook
}
// Removes what an earlier call added, in case the app reads the label and writes it back.
static NSString *withLength(UILabel *label, NSString *text) {
    NSString *old = objc_getAssociatedObject(label, kSuffix), *suffix = text.length ? OVLSegments.shared.lengthSuffix : nil;
    if (old && [text hasSuffix:old]) text = [text substringToIndex:text.length - old.length];
    objc_setAssociatedObject(label, kSuffix, suffix, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if ((old || suffix) && ![old isEqualToString:suffix]) [label.superview setNeedsLayout]; // the width changed
    return suffix ? [text stringByAppendingString:suffix] : text;
}

// [header] class; setText: is UILabel's.
%hook YTLabel
- (void)setText:(NSString *)text { %orig(objc_getAssociatedObject(self, kDuration) ? withLength((UILabel *)self, text) : text); }
%end
// [header]
%hook YTInlinePlayerBarContainerView
- (void)layoutSubviews {
    %orig;
    if ([self respondsToSelector:@selector(durationLabel)]) adopt(self.durationLabel);
}
%end
// [header] Holds the label in newer versions.
%hook WatchTimestampView
- (void)layoutSubviews {
    %orig;
    if ([self respondsToSelector:@selector(durationLabel)]) adopt(self.durationLabel);
}
%end

#pragma mark - Keyboard

// [header] class; keyCommands is UIResponder's. The player is rarely in the responder chain, but its window always is.
%hook YTMainWindow
- (NSArray<UIKeyCommand *> *)keyCommands {
    NSArray *existing = %orig;
    UIWindow *window = (UIWindow *)self;
    if (!OVLSegments.shared.canSkipByKey || OVLPlayer.shared.controller.viewIfLoaded.window != window || window.rootViewController.presentedViewController) return existing;
    UIKeyCommand *skip = [UIKeyCommand keyCommandWithInput:@"s" modifierFlags:UIKeyModifierAlternate action:@selector(ovl_skipSegment)];
    skip.discoverabilityTitle = @"Skip segment";
    return [existing ?: @[] arrayByAddingObject:skip];
}
%new
- (void)ovl_skipSegment { [OVLSegments.shared skipCurrent]; }
%end

#pragma mark - Tools button in Overlook's own settings

%hook OVLPageController
- (void)viewDidLoad {
    %orig;
    UIViewController *page = (UIViewController *)self;
    if (![page.title isEqualToString:OVLPageSegments] || page.navigationItem.rightBarButtonItem) return;
    __weak UIViewController *weak = page;
    page.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithPrimaryAction:[UIAction actionWithTitle:@"Tools" image:nil identifier:nil handler:^(UIAction *a) {
        [weak.navigationController pushViewController:OVLSegmentsToolsController() animated:YES];
    }]];
}
%end

static void addButton(NSString *key, NSString *symbol, NSString *label, void (^tap)(UIView *)) {
    OVLOverlayButton *b = [OVLOverlayButton new];
    b.identifier = key; b.symbol = symbol; b.label = label; b.tap = tap;
    b.visible = ^BOOL { return OVLBool(key) && OVLSegments.shared.isActive; };
    b.longPress = ^(UIView *source) { OVLSegmentsShowTools(); };
    OVLAddOverlayButton(b);
}

%ctor {
    @autoreleasepool {
        OVLSegmentsRegisterSettings();
        addButton(@"segments.vote_button", @"hand.thumbsup.circle", @"Vote on segments", ^(UIView *source) { [OVLSegments.shared showVotingFrom:source]; });
        addButton(@"segments.create_button", @"scissors", @"New segment", ^(UIView *source) { [OVLSegments.shared toggleDraftPanelFrom:source]; });
        durationLabels = [NSHashTable weakObjectsHashTable];
        OVLSegments.shared.lengthChanged = ^{ for (UILabel *label in durationLabels.allObjects) if (label.text.length) label.text = label.text; };
        [OVLSegments.shared start];
        %init;
    }
}
