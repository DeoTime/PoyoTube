// Turns server-driven content into OVLLayoutItem and removes what the rules reject.
//   Rows   are taken out of the section models before the collection view counts them, so no gap is left.
//   Parts  nested in a row or overlay stay in the node tree, which the framework patches by index, but take no space.
//   Menus  lose entries before the sheet is built.
// Content that is already on screen changes the next time it is loaded.
#import "LayoutItem.h"
#import <objc/runtime.h>
#import <os/lock.h>
#import <YouTubeHeader/ASDisplayNode.h>
#import <YouTubeHeader/ELMComponent.h>
#import <YouTubeHeader/ELMElement.h>
#import <YouTubeHeader/ELMNodeController.h>
#import <YouTubeHeader/ELMPBShowActionSheetCommand.h>
#import <YouTubeHeader/ELMPBUpdateActionSheetCommand.h>
#import <YouTubeHeader/YTIIcon.h>
#import <YouTubeHeader/YTIHorizontalListRenderer.h>
#import <YouTubeHeader/YTIItemSectionRenderer.h>
#import <YouTubeHeader/YTIMenuItemSupportedRenderers.h>
#import <YouTubeHeader/YTISectionListRenderer.h>
#import <YouTubeHeader/YTIShelfRenderer.h>
#import <YouTubeHeader/YTInnerTubeCollectionViewController.h>

#pragma mark Rows

typedef struct { OVLSurface surface; BOOL panel; } Place;

static Place placeOf(UIViewController *controller) {
    Place p = {0, NO};
    p.surface = OVLSurfaceOfController(controller, &p.panel) ?: OVLCurrentSurface();
    return p;
}

static BOOL isAdEntry(id entry, YTIElementRenderer *renderer) {
    if ([entry isKindOfClass:%c(YTIItemSectionSupportedRenderers)]) {
        YTIItemSectionSupportedRenderers *e = entry;
        if (([e respondsToSelector:@selector(hasPromotedVideoRenderer)] && e.hasPromotedVideoRenderer)
            || ([e respondsToSelector:@selector(hasPromotedVideoInlineMutedRenderer)] && e.hasPromotedVideoInlineMutedRenderer)
            || ([e respondsToSelector:@selector(hasCompactPromotedVideoRenderer)] && e.hasCompactPromotedVideoRenderer)) return YES;
    }
    return [renderer respondsToSelector:@selector(hasCompatibilityOptions)] && renderer.hasCompatibilityOptions
        && [renderer.compatibilityOptions respondsToSelector:@selector(hasAdLoggingData)] && renderer.compatibilityOptions.hasAdLoggingData;
}

static BOOL shouldDropEntry(id entry, Place place) {
    static char kVerdict;
    YTIElementRenderer *renderer = [entry respondsToSelector:@selector(elementRenderer)] ? [entry elementRenderer] : nil;
    if (![renderer isKindOfClass:%c(YTIElementRenderer)] || ![renderer respondsToSelector:@selector(elementData)]) renderer = nil;
    NSData *data = renderer.elementData;
    BOOL ad = isAdEntry(entry, renderer);
    if (!data.length && !ad) return NO;

    // Lists are refiltered on every refresh, so each entry remembers its verdict for this place and these settings.
    unsigned long long stamp = ((unsigned long long)OVLLayoutGeneration() << 24) | ((place.surface & 0xFFFF) << 2) | (place.panel ? 2 : 0);
    NSNumber *known = objc_getAssociatedObject(entry, &kVerdict);
    if (known && (known.unsignedLongLongValue & ~1ULL) == stamp) return known.unsignedLongLongValue & 1;

    OVLLayoutItem *item = [[OVLLayoutItem alloc] initWithPayload:data];
    if (!item.identifier.length) { item.identifier = ad ? @"promoted_entry.eml" : @"unnamed.eml"; item.path = item.identifier; }
    item.scope = OVLScopeRow; item.isAd = ad; item.surface = place.surface; item.inPanel = place.panel;
    BOOL drop = OVLShouldHide(item);
    objc_setAssociatedObject(entry, &kVerdict, @(stamp | (drop ? 1 : 0)), OBJC_ASSOCIATION_RETAIN);
    return drop;
}

// Returns YES if entries were removed and none are left.
static BOOL pruneEntries(NSMutableArray *entries, Place place) {
    if (![entries isKindOfClass:NSMutableArray.class] || !entries.count) return NO;
    NSIndexSet *drop = [entries indexesOfObjectsPassingTest:^BOOL(id entry, NSUInteger i, BOOL *stop) { return shouldDropEntry(entry, place); }];
    if (!drop.count) return NO;
    [entries removeObjectsAtIndexes:drop];
    return !entries.count;
}

static BOOL sectionBecameEmpty(id section, Place place) {
    if ([section isKindOfClass:%c(YTISectionListSupportedRenderers)] && [section respondsToSelector:@selector(itemSectionRenderer)])
        section = [(YTISectionListSupportedRenderers *)section itemSectionRenderer];
    if ([section isKindOfClass:%c(YTIItemSectionRenderer)] && [section respondsToSelector:@selector(contentsArray)])
        return pruneEntries([(YTIItemSectionRenderer *)section contentsArray], place);
    if ([section isKindOfClass:%c(YTIShelfRenderer)] && [section respondsToSelector:@selector(content)]) {
        YTIShelfSupportedRenderers *content = [(YTIShelfRenderer *)section content];
        YTIHorizontalListRenderer *list = [content respondsToSelector:@selector(horizontalListRenderer)] ? content.horizontalListRenderer : nil;
        return [list respondsToSelector:@selector(itemsArray)] && pruneEntries(list.itemsArray, place);
    }
    return NO;
}

// Returns the same array if every section stays.
static NSArray *keptSections(NSArray *sections, Place place) {
    if (![sections isKindOfClass:NSArray.class] || !sections.count) return sections;
    NSMutableIndexSet *drop = [NSMutableIndexSet new];
    for (NSUInteger i = 0; i < sections.count; i++) if (sectionBecameEmpty(sections[i], place)) [drop addIndex:i];
    // A page that delivers no section at all could stop endless scrolling, so an empty one is left in.
    if (drop.count == sections.count) [drop removeIndex:sections.count - 1];
    if (!drop.count) return sections;
    NSMutableArray *kept = [sections mutableCopy];
    [kept removeObjectsAtIndexes:drop];
    return kept;
}

// [unverified] instance variable name; without it, sections are still filtered on the way in.
static void pruneStoredSections(UIViewController *controller) {
    Ivar ivar = class_getInstanceVariable(object_getClass(controller), "_sectionRenderers");
    const char *type = ivar ? ivar_getTypeEncoding(ivar) : NULL;
    if (!type || type[0] != '@') return;
    NSArray *stored = object_getIvar(controller, ivar);
    NSArray *kept = keptSections(stored, placeOf(controller));
    if (kept != stored) object_setIvarWithStrongDefault(controller, ivar, kept);
}

// [header]
%hook YTInnerTubeCollectionViewController
- (void)loadWithModel:(id)model {
    if ([model isKindOfClass:%c(YTISectionListRenderer)] && [model respondsToSelector:@selector(contentsArray)]) {
        YTISectionListRenderer *list = model;
        NSArray *now = list.contentsArray, *kept = keptSections(now, placeOf((UIViewController *)self));
        if (kept != now) list.contentsArray = [kept mutableCopy];
    }
    %orig;
}
- (void)addSectionsFromArray:(NSArray *)sections { %orig(keptSections(sections, placeOf((UIViewController *)self))); }
- (void)displaySections {
    pruneStoredSections((UIViewController *)self);
    %orig;
}
- (void)displaySectionsWithReloadingSectionControllerByRenderer:(id)renderer {
    pruneStoredSections((UIViewController *)self);
    %orig;
}
%end

#pragma mark Parts

// Own template name first, then every enclosing one.
static NSString *pathOf(ELMComponent *component) {
    static char kPath;
    NSString *path = objc_getAssociatedObject(component, &kPath);
    if (path) return path;
    NSMutableArray *names = [NSMutableArray new];
    ELMComponent *c = component;
    for (int depth = 0; c && depth < 24; depth++) {
        NSString *source = [c respondsToSelector:@selector(templateURI)] ? c.templateURI : nil;
        if (!source && [c respondsToSelector:@selector(key)]) source = c.key;
        NSString *name = [source isKindOfClass:NSString.class] ? OVLTemplateName(source) : nil;
        if (name) [names addObject:name];
        else if (!depth) break;
        c = [c respondsToSelector:@selector(owningComponent)] ? c.owningComponent : nil;
    }
    path = [names componentsJoinedByString:@">"];
    objc_setAssociatedObject(component, &kPath, path, OBJC_ASSOCIATION_COPY);
    return path;
}

static BOOL isTemplateRoot(ELMNodeController *controller, ELMComponent *component) {
    id parent = [controller respondsToSelector:@selector(parent)] ? controller.parent : nil;
    if (!parent || parent == component || ![parent respondsToSelector:@selector(owningComponent)]) return YES;
    return [parent owningComponent] != component;
}

// Nodes are configured on several threads and in large numbers. Most verdicts depend on names alone and are shared.
static os_unfair_lock gLock = OS_UNFAIR_LOCK_INIT;
static NSMutableDictionary<NSString *, NSNumber *> *gVerdicts;
static NSUInteger gVerdictGeneration;

static NSNumber *knownVerdict(NSString *key, NSUInteger now) {
    os_unfair_lock_lock(&gLock);
    if (!gVerdicts || gVerdictGeneration != now || gVerdicts.count > 4000) { gVerdicts = [NSMutableDictionary new]; gVerdictGeneration = now; }
    NSNumber *v = gVerdicts[key];
    os_unfair_lock_unlock(&gLock);
    return v;
}
static void rememberVerdict(NSString *key, NSUInteger generation, BOOL hide) {
    os_unfair_lock_lock(&gLock);
    if (gVerdictGeneration == generation) gVerdicts[key] = @(hide); // a setting may have changed while we were deciding
    os_unfair_lock_unlock(&gLock);
}

static BOOL shouldCollapse(ELMNodeController *controller, ASDisplayNode *node) {
    ELMComponent *component = [controller respondsToSelector:@selector(owningComponent)] ? controller.owningComponent : nil;
    NSString *path = component ? pathOf(component) : nil;
    if (!path.length) return NO;
    OVLSurface surface = OVLCurrentSurface();
    BOOL root = isTemplateRoot(controller, component);
    NSString *accessID = node.accessibilityIdentifier;
    NSString *key = [path stringByAppendingFormat:@"|%lu%d|%@", (unsigned long)surface, root, accessID ?: @""];
    NSUInteger generation = OVLLayoutGeneration();
    NSNumber *known = knownVerdict(key, generation);
    if (known) return known.boolValue;

    OVLLayoutItem *item = [[OVLLayoutItem alloc] initWithPayload:nil];
    item.scope = OVLScopePart; item.surface = surface; item.templateRoot = root; item.accessID = accessID;
    item.path = path; item.identifier = [path componentsSeparatedByString:@">"].firstObject ?: @"";
    __weak ELMNodeController *weakController = controller;
    item.lateText = ^NSString *{
        ELMNodeController *c = weakController;
        id element = [c respondsToSelector:@selector(element)] ? c.element : nil;
        id text = [element respondsToSelector:@selector(protoText)] ? [(ELMElement *)element protoText] : nil;
        return [text isKindOfClass:NSString.class] ? text : nil;
    };
    BOOL hide = OVLShouldHide(item);
    if (!item.usedEvidence) rememberVerdict(key, generation, hide);
    return hide;
}

typedef struct { ASDimension sides[6]; CGFloat numbers[3]; } Box;

static void moveBox(ASLayoutElementStyleYoga *style, Box *box, BOOL write) {
#define MOVE(getter, setter, slot) \
    if ([style respondsToSelector:@selector(getter)] && [style respondsToSelector:@selector(setter:)]) { if (write) style.getter = slot; else slot = style.getter; }
    MOVE(width, setWidth, box->sides[0]) MOVE(height, setHeight, box->sides[1])
    MOVE(minWidth, setMinWidth, box->sides[2]) MOVE(minHeight, setMinHeight, box->sides[3])
    MOVE(maxWidth, setMaxWidth, box->sides[4]) MOVE(maxHeight, setMaxHeight, box->sides[5])
    MOVE(flexGrow, setFlexGrow, box->numbers[0])
    MOVE(spacingBefore, setSpacingBefore, box->numbers[1]) MOVE(spacingAfter, setSpacingAfter, box->numbers[2])
#undef MOVE
}

// What the server wanted for a node that is collapsed at the moment.
@interface OVLCollapsedNode : NSObject { @public Box box; BOOL hidden; }
@end
@implementation OVLCollapsedNode
@end

// Nodes are reused for other content, and the framework then applies only the properties that differ. Without
// undoing our own changes, a button hidden for one Short could stay hidden for all that follow.
static void setCollapsed(ASDisplayNode *node, BOOL collapse) {
    static char kSaved;
    OVLCollapsedNode *saved = objc_getAssociatedObject(node, &kSaved);
    if (!saved && !collapse) return;
    ASLayoutElementStyleYoga *style = [node respondsToSelector:@selector(style)] ? node.style : nil;
    Box now = {0};
    moveBox(style, &now, NO);
    if (!saved) {
        saved = [OVLCollapsedNode new];
        saved->box = now; saved->hidden = node.hidden;
        objc_setAssociatedObject(node, &kSaved, saved, OBJC_ASSOCIATION_RETAIN);
    } else {
        // Whatever is no longer as we left it has been set by the server since.
        for (int i = 0; i < 6; i++) if (now.sides[i].unit != 1 || now.sides[i].value != 0) saved->box.sides[i] = now.sides[i];
        for (int i = 0; i < 3; i++) if (now.numbers[i] != 0) saved->box.numbers[i] = now.numbers[i];
        if (!node.hidden) saved->hidden = NO;
    }
    if (collapse) {
        Box none = {0};
        for (int i = 0; i < 6; i++) none.sides[i].unit = 1; // points
        moveBox(style, &none, YES);
        node.hidden = YES; // also hides children and removes them from VoiceOver
    } else {
        moveBox(style, &saved->box, YES);
        node.hidden = saved->hidden;
        objc_setAssociatedObject(node, &kSaved, nil, OBJC_ASSOCIATION_RETAIN);
    }
}

// [header] Runs after the server's own size has been applied to the node and before it is measured.
%hook ELMNodeController
- (void)locked_applyPropertiesWithPreviousElement:(id)previous {
    %orig;
    ELMNodeController *me = (ELMNodeController *)self;
    ASDisplayNode *node = [me respondsToSelector:@selector(node)] ? me.node : nil;
    if (node) setCollapsed(node, shouldCollapse(me, node));
}
%end

#pragma mark Menus

static NSString *assetForIcon(int type) {
    switch (type) {
        case YT_HELP_OUTLINE: return @"yt_outline_question_circle_";
        case YT_LOCK: return @"yt_outline_lock_";
        case YT_OUTLINE_ADJUST: return @"yt_outline_adjust_";
        case YT_MOON_Z: return @"yt_outline_moon_z_";
        case YT_SETTINGS: case YT_SETTINGS_CAIRO: return @"yt_outline_gear_";
        default: return nil;
    }
}

static BOOL shouldDropMenuEntry(NSData *payload, int icon) {
    if (![payload isKindOfClass:NSData.class] || !payload.length) return NO;
    OVLLayoutItem *item = [[OVLLayoutItem alloc] initWithPayload:payload];
    if (!item.identifier.length) { item.identifier = @"native_menu_item.eml"; item.path = item.identifier; }
    item.scope = OVLScopeMenu; item.surface = OVLCurrentSurface(); item.asset = assetForIcon(icon);
    return OVLShouldHide(item);
}

static BOOL shouldDropMenuRenderer(id entry) {
    if (![entry isKindOfClass:%c(YTIMenuItemSupportedRenderers)]) return NO;
    YTIMenuItemSupportedRenderers *e = entry;
    if ([e respondsToSelector:@selector(elementRenderer)] && e.elementRenderer.elementData.length) return shouldDropMenuEntry(e.elementRenderer.elementData, 0);
    int icon = 0;
    if ([e respondsToSelector:@selector(menuServiceItemRenderer)] && e.menuServiceItemRenderer.hasIcon) icon = e.menuServiceItemRenderer.icon.iconType;
    else if ([e respondsToSelector:@selector(menuNavigationItemRenderer)] && e.menuNavigationItemRenderer.hasIcon) icon = e.menuNavigationItemRenderer.icon.iconType;
    return [e respondsToSelector:@selector(data)] && shouldDropMenuEntry([e data], icon);
}

static NSMutableArray *keptEntries(NSArray *entries, BOOL (^drop)(id entry)) {
    NSMutableArray *kept = [NSMutableArray new];
    for (id entry in entries) if (!drop(entry)) [kept addObject:entry];
    return kept;
}

// [unverified] class and selector. The renderers it receives are [header].
%hook YTMenuController
- (id)actionsForRenderers:(NSMutableArray *)renderers fromView:(id)view entry:(id)entry shouldLogItems:(BOOL)logItems firstResponder:(id)responder {
    if (![renderers isKindOfClass:NSArray.class]) return %orig;
    NSMutableArray *kept = keptEntries(renderers, ^BOOL(id e) { return shouldDropMenuRenderer(e); });
    return %orig(kept, view, entry, logItems, responder);
}
%end

static void pruneSheet(id command) {
    if (![command respondsToSelector:@selector(listOptionArray)]) return;
    NSMutableArray *options = [(ELMPBShowActionSheetCommand *)command listOptionArray];
    if (![options isKindOfClass:NSMutableArray.class] || !options.count) return;
    NSArray *kept = keptEntries(options, ^BOOL(id e) { return [e respondsToSelector:@selector(data)] && shouldDropMenuEntry([(GPBMessage *)e data], 0); });
    if (kept.count < options.count) [options setArray:kept];
}

// [unverified] selector; the classes and their option list are [header].
%hook ELMPBShowActionSheetCommand
- (void)executeWithCommandContext:(id)context handler:(id)handler {
    pruneSheet(self);
    %orig;
}
%end
%hook ELMPBUpdateActionSheetCommand
- (void)executeWithCommandContext:(id)context handler:(id)handler {
    pruneSheet(self);
    %orig;
}
%end
