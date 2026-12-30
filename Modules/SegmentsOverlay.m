#import "SegmentsOverlay.h"
#import "POYOSettings.h"
#import <objc/message.h>

extern UIColor *POYOShellBackground(BOOL dark); // ShellTheme.x
extern UIUserInterfaceStyle POYOShellStyle(UIView *view);

@implementation POYOSegmentOverlay {
    UIButton *_skip, *_highlight;
    __weak UIView *_notice;
    UIStackView *_buttons, *_draft;
    UILabel *_draftLabel;
    NSArray<NSLayoutConstraint *> *_pins;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    __weak typeof(self) weak = self;
    _skip = [self pillWithSymbol:@"forward.end.fill" action:^{ POYOSegmentOverlay *s = weak; if (s.onSkip) s.onSkip(); }];
    _highlight = [self pillWithSymbol:@"star.fill" action:^{ POYOSegmentOverlay *s = weak; if (s.onHighlight) s.onHighlight(); }];
    for (UIButton *b in @[_skip, _highlight]) [b addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(held:)]];

    _buttons = [[UIStackView alloc] initWithArrangedSubviews:@[_highlight, _skip]];
    _buttons.axis = UILayoutConstraintAxisVertical; _buttons.alignment = UIStackViewAlignmentTrailing; _buttons.spacing = 8;
    [self buildDraftPanel];
    for (UIView *v in @[_buttons, _draft]) { v.translatesAutoresizingMaskIntoConstraints = NO; [self addSubview:v]; }
    UILayoutGuide *safe = self.safeAreaLayoutGuide;
    // Give way while the player has no size yet, or is minimised.
    NSLayoutConstraint *left = [_buttons.leadingAnchor constraintGreaterThanOrEqualToAnchor:safe.leadingAnchor constant:12];
    NSLayoutConstraint *right = [_draft.trailingAnchor constraintLessThanOrEqualToAnchor:safe.trailingAnchor constant:-12];
    left.priority = right.priority = UILayoutPriorityRequired - 1;
    [NSLayoutConstraint activateConstraints:@[
        [_buttons.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],
        left, right,
        [_buttons.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-64], // clear of the seek bar and its labels
        [_draft.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:12],
        [_draft.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-64]]];
    return self;
}

- (UIButton *)pillWithSymbol:(NSString *)symbol action:(dispatch_block_t)action {
    UIButtonConfiguration *c = UIButtonConfiguration.filledButtonConfiguration;
    c.baseBackgroundColor = [UIColor colorWithWhite:0.08 alpha:0.82]; // sits on video, so the same in light and dark
    c.baseForegroundColor = UIColor.whiteColor;
    c.image = [UIImage systemImageNamed:symbol];
    c.imagePadding = 8;
    c.preferredSymbolConfigurationForImage = [UIImageSymbolConfiguration configurationWithTextStyle:UIFontTextStyleFootnote];
    c.contentInsets = NSDirectionalEdgeInsetsMake(12, 16, 12, 16);
    UIButton *b = [UIButton buttonWithConfiguration:c primaryAction:[UIAction actionWithHandler:^(UIAction *a) { action(); }]];
    b.pointerInteractionEnabled = YES;
    b.hidden = YES;
    return b;
}

- (void)buildDraftPanel {
    _draftLabel = [UILabel new];
    _draftLabel.font = [UIFont monospacedDigitSystemFontOfSize:14 weight:UIFontWeightMedium];
    _draftLabel.textColor = UIColor.whiteColor; _draftLabel.numberOfLines = 0; _draftLabel.textAlignment = NSTextAlignmentCenter;
    NSArray *symbols = @[@"chevron.left", @"chevron.right", @"mappin.and.ellipse", @"pencil", @"play.circle", @"paperplane", @"xmark"];
    NSArray *labels = @[@"Step back", @"Step forward", @"Use this moment as start, end or highlight", @"Type the times", @"Preview the skip", @"Submit segment", @"Close"];
    UIStackView *row = [UIStackView new];
    row.distribution = UIStackViewDistributionFillEqually;
    __weak typeof(self) weak = self;
    [symbols enumerateObjectsUsingBlock:^(NSString *symbol, NSUInteger i, BOOL *stop) {
        UIButton *b = [UIButton systemButtonWithPrimaryAction:[UIAction actionWithTitle:@"" image:[UIImage systemImageNamed:symbol] identifier:nil handler:^(UIAction *a) {
            POYOSegmentOverlay *s = weak;
            if (s.onDraft) s.onDraft((POYODraftAction)i, a.sender);
        }]];
        b.tintColor = UIColor.whiteColor; b.accessibilityLabel = labels[i]; b.pointerInteractionEnabled = YES;
        NSLayoutConstraint *width = [b.widthAnchor constraintEqualToConstant:44];
        width.priority = UILayoutPriorityDefaultHigh; // may shrink in a narrow window
        [NSLayoutConstraint activateConstraints:@[width, [b.heightAnchor constraintEqualToConstant:44]]];
        [row addArrangedSubview:b];
    }];
    _draft = [[UIStackView alloc] initWithArrangedSubviews:@[_draftLabel, row]];
    _draft.axis = UILayoutConstraintAxisVertical;
    _draft.layoutMarginsRelativeArrangement = YES; _draft.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(8, 6, 0, 6);
    _draft.backgroundColor = [UIColor colorWithWhite:0.08 alpha:0.82];
    _draft.hidden = YES;
}

- (void)attachTo:(UIView *)host {
    if (self.superview == host) { if (host.subviews.lastObject != self) [host bringSubviewToFront:self]; return; }
    [NSLayoutConstraint deactivateConstraints:_pins ?: @[]];
    [self removeFromSuperview];
    self.translatesAutoresizingMaskIntoConstraints = NO;
    [host addSubview:self];
    _pins = @[[self.topAnchor constraintEqualToAnchor:host.topAnchor], [self.bottomAnchor constraintEqualToAnchor:host.bottomAnchor],
              [self.leadingAnchor constraintEqualToAnchor:host.leadingAnchor], [self.trailingAnchor constraintEqualToAnchor:host.trailingAnchor]];
    [NSLayoutConstraint activateConstraints:_pins];
}

// Everything except the visible controls belongs to the player underneath.
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    return hit == self || hit == _buttons ? nil : hit;
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window) [self showNotice:nil seconds:0];
}
- (BOOL)tooSmall { return self.bounds.size.width < 280 || self.bounds.size.height < 150; }
- (void)layoutSubviews {
    [super layoutSubviews];
    // The minimised player and tiny Stage Manager windows have no room for buttons.
    BOOL tiny = [self tooSmall];
    if (tiny && _notice) [self showNotice:nil seconds:0];
    _buttons.alpha = _draft.alpha = tiny ? 0 : 1;
    _buttons.userInteractionEnabled = _draft.userInteractionEnabled = !tiny;
}

- (void)held:(UILongPressGestureRecognizer *)g { if (g.state == UIGestureRecognizerStateBegan && self.onTools) self.onTools(); }
- (BOOL)offersSkip { return !_skip.hidden && _buttons.userInteractionEnabled; }
- (BOOL)offersHighlight { return !_highlight.hidden && _buttons.userInteractionEnabled; }

- (void)style:(UIButton *)b title:(NSString *)title color:(UIColor *)color {
    UIButtonConfiguration *c = b.configuration;
    c.title = title;
    c.titleLineBreakMode = NSLineBreakByTruncatingTail;
    c.cornerStyle = POYOBool(@"segments.square") ? UIButtonConfigurationCornerStyleFixed : UIButtonConfigurationCornerStyleCapsule;
    UIBackgroundConfiguration *background = c.background;
    background.cornerRadius = 0;
    c.background = background;
    if (color) c.imageColorTransformer = ^UIColor *(UIColor *old) { return [color colorWithAlphaComponent:1]; };
    b.configuration = c;
    _draft.layer.cornerRadius = POYOBool(@"segments.square") ? 0 : 14;
}
- (void)setButton:(UIButton *)b title:(NSString *)title color:(UIColor *)color {
    if (title && !b.hidden && [b.configuration.title isEqualToString:title]) return;
    if (!title) { b.hidden = YES; return; }
    [self style:b title:title color:color];
    if (b.hidden) UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, title);
    b.hidden = NO;
}
- (void)showSkip:(NSString *)title color:(UIColor *)color { [self setButton:_skip title:title color:color]; }
- (void)showHighlight:(NSString *)title color:(UIColor *)color { [self setButton:_highlight title:title color:color]; }

- (void)showNotice:(NSString *)text seconds:(double)seconds {
    [_notice removeFromSuperview];
    _notice = nil;
    UIWindow *window = self.window;
    if (!text.length || !window || [self tooSmall]) return;

    // ReVanced positions this message relative to the screen. Use this player's window in Split View.
    UIView *notice = [UIView new];
    notice.translatesAutoresizingMaskIntoConstraints = NO;
    notice.userInteractionEnabled = NO;
    notice.accessibilityElementsHidden = YES; // Announce once, without adding a focus stop.
    notice.layer.cornerRadius = 20;
    BOOL dark = (POYOShellStyle(self) ?: self.traitCollection.userInterfaceStyle) == UIUserInterfaceStyleDark;
    UIColor *light = POYOShellBackground(NO) ?: UIColor.whiteColor;
    UIColor *night = POYOShellBackground(YES) ?: [UIColor colorWithWhite:0.06 alpha:1];
    CGFloat white = 0;
    notice.backgroundColor = dark ? night : light;
    if (dark && [night getWhite:&white alpha:NULL] && white == 0)
        notice.backgroundColor = [UIColor colorWithWhite:8.0 / 255 alpha:1];

    UILabel *label = [UILabel new];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.font = [UIFontMetrics.defaultMetrics scaledFontForFont:[UIFont systemFontOfSize:14]];
    label.adjustsFontForContentSizeCategory = YES;
    label.textColor = dark ? light : night;
    label.textAlignment = NSTextAlignmentCenter;
    label.numberOfLines = 0;
    label.text = text;
    [notice addSubview:label];
    notice.alpha = 0;
    [window addSubview:notice];
    _notice = notice;
    // Keep 60% of the shorter window dimension through rotation and live resizing.
    NSLayoutConstraint *width = [notice.widthAnchor constraintEqualToAnchor:window.widthAnchor multiplier:0.6];
    width.priority = UILayoutPriorityRequired - 1;
    [NSLayoutConstraint activateConstraints:@[
        width, [notice.widthAnchor constraintLessThanOrEqualToAnchor:window.heightAnchor multiplier:0.6],
        [notice.heightAnchor constraintGreaterThanOrEqualToConstant:48],
        [notice.centerXAnchor constraintEqualToAnchor:window.centerXAnchor],
        [notice.bottomAnchor constraintEqualToAnchor:window.safeAreaLayoutGuide.bottomAnchor constant:-72],
        [label.leadingAnchor constraintEqualToAnchor:notice.leadingAnchor constant:16],
        [label.trailingAnchor constraintEqualToAnchor:notice.trailingAnchor constant:-16],
        [label.topAnchor constraintEqualToAnchor:notice.topAnchor constant:8],
        [label.bottomAnchor constraintEqualToAnchor:notice.bottomAnchor constant:-8]]];

    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, text);
    CGFloat opacity = UIAccessibilityIsReduceTransparencyEnabled() ? 1 : 0.8;
    double fade = UIAccessibilityIsReduceMotionEnabled() ? 0 : 0.15;
    [UIView animateWithDuration:fade animations:^{ notice.alpha = opacity; }];
    // A previous timeout may only remove its own view.
    __weak UIView *weakNotice = notice;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((seconds - 0.2) * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIView *shown = weakNotice;
        if (!shown.superview) return;
        [UIView animateWithDuration:fade animations:^{ shown.alpha = 0; }
                         completion:^(BOOL finished) { [shown removeFromSuperview]; }];
    });
}
- (void)showDraft:(NSString *)text {
    _draft.layer.cornerRadius = POYOBool(@"segments.square") ? 0 : 14;
    _draftLabel.text = text;
    _draft.hidden = !text;
}
@end

@implementation POYOSegmentMark
@end

@implementation POYOSegmentMarks
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.userInteractionEnabled = NO; self.opaque = NO; self.backgroundColor = UIColor.clearColor;
    self.contentMode = UIViewContentModeRedraw;
    self.isAccessibilityElement = NO;
    _marks = @[];
    return self;
}
- (void)setMarks:(NSArray<POYOSegmentMark *> *)marks { _marks = [marks copy]; self.hidden = !marks.count; [self setNeedsDisplay]; }

static BOOL isAny(UIView *view, NSArray<NSString *> *names) {
    for (NSString *n in names) { Class c = NSClassFromString(n); if (c && [view isKindOfClass:c]) return YES; }
    return NO;
}
static void findTrack(UIView *view, UIView *bar, int depth, CGRect *track) {
    for (UIView *s in view.subviews) {
        // [21.51.1] Views that draw the played, loaded and chapter parts of the line.
        if (isAny(s, @[@"YTPlayerBarSegmentedProgressView", @"YTPlayerBarSegmentView", @"YTPlayerBarProgressDecorationView", @"YTPlayerBarRectangleDecorationView",
                       @"YTPlayerBarSimpleRectangleDecorationView"])) {
            CGRect r = [s convertRect:s.bounds toView:bar];
            if (r.size.height > 0 && r.size.height <= 16 && r.size.width > 0) *track = CGRectIsNull(*track) ? r : CGRectUnion(*track, r);
        }
        if (depth > 0) findTrack(s, bar, depth - 1, track);
    }
}
// Where the bar itself says its line is, or CGRectNull. The app hands this rectangle to the pieces it adds to the bar.
static CGRect statedTrack(UIView *bar) {
    SEL sel = NSSelectorFromString(@"barFrame"); // [21.51.1]
    const char *type = [bar respondsToSelector:sel] ? [bar methodSignatureForSelector:sel].methodReturnType : NULL;
    if (!type || strncmp(type, "{CGRect=", 8)) return CGRectNull;
    CGRect r = ((CGRect (*)(id, SEL))objc_msgSend)(bar, sel);
    return r.size.width > 0 && r.size.height > 0 && CGRectContainsRect(CGRectInset(bar.bounds, -1, -1), r) ? r : CGRectNull;
}
- (void)placeInBar:(UIView *)bar {
    CGRect b = bar.bounds, track = CGRectNull, stated = statedTrack(bar);
    findTrack(bar, bar, 3, &track);
    if (CGRectIsNull(track) && stated.size.height <= 16) track = stated;
    // The pieces found may cover only the played part, so take just the line's height from them.
    CGFloat height = CGRectIsNull(track) ? MIN(4, b.size.height) : MIN(MAX(track.size.height, 3), b.size.height);
    CGFloat y = CGRectIsNull(track) ? CGRectGetMidY(b) - height / 2 : CGRectGetMidY(track) - height / 2;
    CGRect frame = CGRectIsNull(stated) ? CGRectMake(0, y, b.size.width, height) : CGRectMake(stated.origin.x, y, stated.size.width, height);
    if (!CGRectEqualToRect(self.frame, frame)) self.frame = frame;
    if (self.superview != bar) [bar addSubview:self];
    // Above the line, below the scrubber handle. Depth instead of view order: reordering here would ask for another layout
    // pass each time the app rebuilds its own pieces.
    self.layer.zPosition = 1;
    for (UIView *s in bar.subviews)
        if (isAny(s, @[@"YTPlayerBarScrubberDotDecorationView", @"YTPlayerBarScrubberDotView"]) && s.layer.zPosition < 2) s.layer.zPosition = 2; // [21.51.1]
    SEL circle = NSSelectorFromString(@"scrubberCircle"); // [21.51.1] the handle of YTInlinePlayerBarView
    UIView *handle = [bar respondsToSelector:circle] ? ((id (*)(id, SEL))objc_msgSend)(bar, circle) : nil;
    if ([handle isKindOfClass:UIView.class] && handle.superview == bar && handle.layer.zPosition < 2) handle.layer.zPosition = 2;
}
- (void)drawRect:(CGRect)rect {
    CGFloat width = self.bounds.size.width, height = self.bounds.size.height;
    for (POYOSegmentMark *m in self.marks) {
        CGFloat x = m.from * width, w = m.point ? 6 : MAX((m.to - m.from) * width, 2);
        [m.color setFill];
        UIRectFillUsingBlendMode(CGRectMake(MIN(x, width - w), 0, w, height), kCGBlendModeNormal);
    }
}
@end
