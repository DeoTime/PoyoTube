// Connects segment skipping to the app: seek bars, the duration label, overlay buttons and a keyboard shortcut.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <YouTubeHeader/WatchTimestampView.h>
#import <YouTubeHeader/YTInlinePlayerBarContainerView.h>
#import <YouTubeHeader/YTMainWindow.h>
#import <YouTubeHeader/YTSegmentableInlinePlayerBarView.h>
#import "SegmentsController.h"
#import "POYOPlayer.h"
#import "POYOSettings.h"

#pragma mark - Seek bars

// Three generations of the bar. An app version shows one of them, and decorating twice changes nothing.
%hook YTInlinePlayerBarView // [21.51.1]
- (void)layoutSubviews { %orig; [POYOSegments.shared decorateBar:(UIView *)self]; }
%end
%hook YTSegmentableInlinePlayerBarView // [header] older versions
- (void)layoutSubviews { %orig; [POYOSegments.shared decorateBar:(UIView *)self]; }
%end
%hook YTModularPlayerBarView // [21.51.1] the one in the current player
- (void)layoutSubviews { %orig; [POYOSegments.shared decorateBar:(UIView *)self]; }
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
    NSString *old = objc_getAssociatedObject(label, kSuffix), *suffix = text.length ? POYOSegments.shared.lengthSuffix : nil;
    if (old && [text hasSuffix:old]) text = [text substringToIndex:text.length - old.length];
    objc_setAssociatedObject(label, kSuffix, suffix, OBJC_ASSOCIATION_COPY_NONATOMIC);
    if ((old || suffix) && ![old isEqualToString:suffix]) { // The width changed. The label can sit in a background view, whose parents size it.
        UIView *v = label.superview;
        for (int i = 0; v && i < 4; i++, v = v.superview) [v setNeedsLayout];
    }
    return suffix ? [text stringByAppendingString:suffix] : text;
}

// [21.51.1] class; setText: is UILabel's.
%hook YTLabel
- (void)setText:(NSString *)text { %orig(objc_getAssociatedObject(self, kDuration) ? withLength((UILabel *)self, text) : text); }
// [21.51.1] May set the text without setText:. If it does use it, the suffix is found there and not added again.
- (void)setFontAttributes:(id)attributes text:(NSString *)text {
    %orig(attributes, objc_getAssociatedObject(self, kDuration) && [text isKindOfClass:NSString.class] ? withLength((UILabel *)self, text) : text);
}
%end
// [header] Held the label until 21.50.
%hook YTInlinePlayerBarContainerView
- (void)layoutSubviews {
    %orig;
    if ([self respondsToSelector:@selector(durationLabel)]) adopt(self.durationLabel);
}
%end
// [21.51.1] Holds the label now.
%hook WatchTimestampView
- (void)layoutSubviews {
    %orig;
    if ([self respondsToSelector:@selector(durationLabel)]) adopt(self.durationLabel);
}
%end

#pragma mark - Keyboard

// [21.51.1] class; keyCommands is UIResponder's. The player is rarely in the responder chain, but its window always is.
%hook YTMainWindow
- (NSArray<UIKeyCommand *> *)keyCommands {
    NSArray *existing = %orig;
    UIWindow *window = (UIWindow *)self;
    if (!POYOSegments.shared.canSkipByKey || POYOPlayer.shared.controller.viewIfLoaded.window != window || window.rootViewController.presentedViewController) return existing;
    UIKeyCommand *skip = [UIKeyCommand keyCommandWithInput:@"s" modifierFlags:UIKeyModifierAlternate action:@selector(poyo_skipSegment)];
    skip.discoverabilityTitle = @"Skip segment";
    return [existing ?: @[] arrayByAddingObject:skip];
}
%new
- (void)poyo_skipSegment { [POYOSegments.shared skipCurrent]; }
%end

#pragma mark - Tools button in PoyoTube's own settings

%hook POYOPageController
- (void)viewDidLoad {
    %orig;
    UIViewController *page = (UIViewController *)self;
    if (![page.title isEqualToString:POYOPageSegments] || page.navigationItem.rightBarButtonItem) return;
    __weak UIViewController *weak = page;
    page.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithPrimaryAction:[UIAction actionWithTitle:@"Tools" image:nil identifier:nil handler:^(UIAction *a) {
        [weak.navigationController pushViewController:POYOSegmentsToolsController() animated:YES];
    }]];
}
%end

static void addButton(NSString *key, NSString *symbol, NSString *label, void (^tap)(UIView *)) {
    POYOOverlayButton *b = [POYOOverlayButton new];
    b.identifier = key; b.symbol = symbol; b.label = label; b.tap = tap;
    b.visible = ^BOOL { return POYOBool(key) && POYOSegments.shared.isActive; };
    b.longPress = ^(UIView *source) { POYOSegmentsShowTools(); };
    POYOAddOverlayButton(b);
}

%ctor {
    @autoreleasepool {
        POYOSegmentsRegisterSettings();
        POYOSegmentsSplitColors(); // colours stored by an earlier version
        addButton(@"segments.vote_button", @"hand.thumbsup.circle", @"Vote on segments", ^(UIView *source) { [POYOSegments.shared showVotingFrom:source]; });
        addButton(@"segments.create_button", @"scissors", @"New segment", ^(UIView *source) { [POYOSegments.shared toggleDraftPanelFrom:source]; });
        durationLabels = [NSHashTable weakObjectsHashTable];
        POYOSegments.shared.lengthChanged = ^{ for (UILabel *label in durationLabels.allObjects) if (label.text.length) label.text = label.text; };
        [POYOSegments.shared start];
        %init;
    }
}
