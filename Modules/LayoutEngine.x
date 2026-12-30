// Turns server-driven content into POYOLayoutItem and removes what the rules reject.
//   Rows   are taken out of the section models before the collection view counts them, so no gap is left.
//   Parts  nested in a row or overlay stay in the node tree, which the framework patches by index, but take no space.
//   Menus  lose entries before the sheet is built.
// Content that is already on screen changes the next time it is loaded.
#import "LayoutItem.h"
#import <objc/message.h>
#import <objc/runtime.h>
#import <os/lock.h>
#import <string.h>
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

typedef struct { POYOSurface surface; BOOL panel; } Place;

static Place placeOf(UIViewController *controller) {
    Place p = {0, NO};
    p.surface = POYOSurfaceOfController(controller, &p.panel) ?: POYOCurrentSurface();
    return p;
}

BOOL POYOElementIsAd(id element) {
    YTIElementRenderer *renderer = element;
    return [renderer respondsToSelector:@selector(hasCompatibilityOptions)] && renderer.hasCompatibilityOptions
        && [renderer.compatibilityOptions respondsToSelector:@selector(hasAdLoggingData)] && renderer.compatibilityOptions.hasAdLoggingData;
}

static BOOL isAdEntry(id entry, YTIElementRenderer *renderer) {
    if ([entry isKindOfClass:%c(YTIItemSectionSupportedRenderers)]) {
        YTIItemSectionSupportedRenderers *e = entry;
        if (([e respondsToSelector:@selector(hasPromotedVideoRenderer)] && e.hasPromotedVideoRenderer)
            || ([e respondsToSelector:@selector(hasPromotedVideoInlineMutedRenderer)] && e.hasPromotedVideoInlineMutedRenderer)
            || ([e respondsToSelector:@selector(hasCompactPromotedVideoRenderer)] && e.hasCompactPromotedVideoRenderer)) return YES;
    }
    return POYOElementIsAd(renderer);
}

// Entries that carry no template, for which the app still has views of its own [21.51.1]. They get a name, so that rules
// can treat them like the others.
static NSString *nativeKind(id entry) {
    static NSString *const kinds[][2] = {
        {@"hasAlbumShelfRenderer", @"native_album_shelf.eml"}, {@"hasUniversalWatchCardRenderer", @"native_watch_card.eml"},
        {@"hasEmergencyOneboxRenderer", @"native_emergency_onebox.eml"}, {@"hasClarificationRenderer", @"native_clarification.eml"},
        {@"hasDonationShelfRenderer", @"native_donation_shelf.eml"},
    };
    for (size_t i = 0; i < sizeof kinds / sizeof *kinds; i++) {
        SEL has = NSSelectorFromString(kinds[i][0]);
        if ([entry respondsToSelector:has] && ((BOOL (*)(id, SEL))objc_msgSend)(entry, has)) return kinds[i][1];
    }
    return nil;
}

static BOOL shouldDropEntry(id entry, Place place) {
    static char kVerdict;
    YTIElementRenderer *renderer = [entry respondsToSelector:@selector(elementRenderer)] ? [entry elementRenderer] : nil;
    if (![renderer isKindOfClass:%c(YTIElementRenderer)] || ![renderer respondsToSelector:@selector(elementData)]) renderer = nil;
    NSData *data = renderer.elementData;
    BOOL ad = isAdEntry(entry, renderer);
    NSString *native = data.length || ad ? nil : nativeKind(entry);
    if (!data.length && !ad && !native) return NO;

    // Lists are refiltered on every refresh, so each entry remembers its verdict for this place and these settings.
    unsigned long long stamp = ((unsigned long long)POYOLayoutGeneration() << 24) | ((place.surface & 0xFFFF) << 2) | (place.panel ? 2 : 0);
    NSNumber *known = objc_getAssociatedObject(entry, &kVerdict);
    if (known && (known.unsignedLongLongValue & ~1ULL) == stamp) return known.unsignedLongLongValue & 1;

    if (native && [entry respondsToSelector:@selector(data)]) data = [(GPBMessage *)entry data];
    POYOLayoutItem *item = [[POYOLayoutItem alloc] initWithPayload:data];
    if (native) { item.identifier = native; item.path = native; }
    if (!item.identifier.length) { item.identifier = ad ? @"promoted_entry.eml" : @"unnamed.eml"; item.path = item.identifier; }
    item.scope = POYOScopeRow; item.isAd = ad; item.surface = place.surface; item.inPanel = place.panel;
    BOOL drop = POYOShouldHide(item);
    objc_setAssociatedObject(entry, &kVerdict, @(stamp | (drop ? 1 : 0)), OBJC_ASSOCIATION_RETAIN);
    return drop;
}

static char kShown; // set on a section once the app has built its view; its entries must then stay as they are

// Returns YES if entries were removed and none are left.
static BOOL pruneEntries(NSMutableArray *entries, Place place) {
    if (![entries isKindOfClass:NSMutableArray.class] || !entries.count) return NO;
    NSIndexSet *drop = [entries indexesOfObjectsPassingTest:^BOOL(id entry, NSUInteger i, BOOL *stop) { return shouldDropEntry(entry, place); }];
    if (!drop.count) return NO;
    [entries removeObjectsAtIndexes:drop];
    return !entries.count;
}

static id withoutWrapper(id section) {
    return [section isKindOfClass:%c(YTISectionListSupportedRenderers)] && [section respondsToSelector:@selector(itemSectionRenderer)]
        ? [(YTISectionListSupportedRenderers *)section itemSectionRenderer] : section;
}

static BOOL sectionBecameEmpty(id section, Place place) {
    if (nativeKind(section)) return !objc_getAssociatedObject(section, &kShown) && shouldDropEntry(section, place);
    section = withoutWrapper(section);
    if (!section || objc_getAssociatedObject(section, &kShown)) return NO;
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

static Ivar objectIvar(id owner, const char *name) {
    Ivar ivar = owner ? class_getInstanceVariable(object_getClass(owner), name) : NULL;
    const char *type = ivar ? ivar_getTypeEncoding(ivar) : NULL;
    return type && type[0] == '@' ? ivar : NULL;
}

// [21.51.1] The list belongs to the controller's data source. Older versions kept it in the controller itself.
static void pruneStoredSections(UIViewController *controller) {
    id owner = controller;
    Ivar list = objectIvar(owner, "_sectionRenderers");
    if (!list) {
        Ivar source = objectIvar(controller, "_sectionsDataSource");
        owner = source ? object_getIvar(controller, source) : nil;
        list = objectIvar(owner, "_contents");
    }
    if (!list) return;
    NSArray *stored = object_getIvar(owner, list);
    NSArray *kept = keptSections(stored, placeOf(controller));
    if (kept != stored) object_setIvarWithStrongDefault(owner, list, kept);
}

// [21.51.1] The display methods may call each other. Filtering a list again changes nothing, so each may do it.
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
- (void)displaySectionsAnimated:(BOOL)animated {
    pruneStoredSections((UIViewController *)self);
    %orig;
}
- (void)displaySectionsWithReloadingSectionControllerByRenderer:(id)renderer {
    pruneStoredSections((UIViewController *)self);
    %orig;
}
- (void)displaySectionsWithReloadingSectionControllerByRenderer:(id)renderer animated:(BOOL)animated {
    pruneStoredSections((UIViewController *)self);
    %orig;
}
// Catches sections that arrive some other way. The caller may match the result to its list by position, so only
// entries are removed here and never a whole section.
- (id)sectionControllersForSectionRenderers:(id)sections reloadingSectionControllerByRenderer:(id)reloading {
    NSArray *list = [sections isKindOfClass:NSArray.class] ? sections : nil;
    Place place = placeOf((UIViewController *)self);
    for (id section in list) sectionBecameEmpty(section, place);
    id controllers = %orig;
    for (id wrapped in list) {
        objc_setAssociatedObject(wrapped, &kShown, @YES, OBJC_ASSOCIATION_RETAIN);
        id section = withoutWrapper(wrapped);
        if (section) objc_setAssociatedObject(section, &kShown, @YES, OBJC_ASSOCIATION_RETAIN);
    }
    return controllers;
}
%end

#pragma mark Parts

// Properties are applied while the framework holds a lock. Going by the types in [21.51.1], nodes and components of
// one node context share it and it is recursive, so asking the node's own component is safe. An enclosing component
// can belong to another context, and a thread that updates it would take the two locks in the opposite order. So
// everything about the enclosing ones is written down when a component is given its owner, before its nodes are
// configured. Afterwards only these notes are read.
@interface POYOOrigin : NSObject { @public NSString *name; POYOOrigin *outer; }
@end
@implementation POYOOrigin
@end

static os_unfair_lock gOriginLock = OS_UNFAIR_LOCK_INIT; // never held while calling the app

static POYOOrigin *originOf(id component, BOOL create) {
    static char kOrigin;
    os_unfair_lock_lock(&gOriginLock);
    POYOOrigin *o = objc_getAssociatedObject(component, &kOrigin);
    if (!o && create) { o = [POYOOrigin new]; objc_setAssociatedObject(component, &kOrigin, o, OBJC_ASSOCIATION_RETAIN); }
    os_unfair_lock_unlock(&gOriginLock);
    return o;
}

// The app resolves a component's template late and again after an update, so an empty answer is not kept, and
// refresh asks once more.
static void learnName(ELMComponent *component, POYOOrigin *origin, BOOL refresh) {
    os_unfair_lock_lock(&gOriginLock);
    BOOL known = origin->name.length > 0;
    os_unfair_lock_unlock(&gOriginLock);
    if (known && !refresh) return;
    NSString *source = [component respondsToSelector:@selector(templateURI)] ? component.templateURI : nil;
    if (!([source isKindOfClass:NSString.class] && source.length)) source = [component respondsToSelector:@selector(key)] ? component.key : nil;
    NSString *name = [source isKindOfClass:NSString.class] ? POYOTemplateName(source) : nil;
    os_unfair_lock_lock(&gOriginLock);
    origin->name = name;
    os_unfair_lock_unlock(&gOriginLock);
}

// Notes the owners of a component, up to the first one whose own owner is known already.
static void noteOwners(ELMComponent *component) {
    ELMComponent *c = component;
    for (int depth = 0; c && depth < 24; depth++) {
        POYOOrigin *o = originOf(c, YES);
        if (c != component) learnName(c, o, NO);
        os_unfair_lock_lock(&gOriginLock);
        BOOL known = o->outer != nil;
        os_unfair_lock_unlock(&gOriginLock);
        if (known) return;
        ELMComponent *owner = [c respondsToSelector:@selector(owningComponent)] ? c.owningComponent : nil;
        if (!owner || owner == c) return;
        POYOOrigin *outer = originOf(owner, YES);
        os_unfair_lock_lock(&gOriginLock);
        o->outer = outer;
        os_unfair_lock_unlock(&gOriginLock);
        c = owner;
    }
}

// Own template name first, then every enclosing one.
static NSString *pathOf(ELMComponent *component) {
    POYOOrigin *origin = originOf(component, YES);
    learnName(component, origin, YES);
    noteOwners(component); // has nothing left to do where the hook below exists
    NSMutableArray *names = [NSMutableArray new];
    os_unfair_lock_lock(&gOriginLock);
    if (origin->name.length) {
        POYOOrigin *o = origin;
        for (int depth = 0; o && depth < 24; depth++, o = o->outer) if (o->name.length) [names addObject:o->name];
    }
    os_unfair_lock_unlock(&gOriginLock);
    return [names componentsJoinedByString:@">"];
}

// [21.51.1]
%hook ELMComponent
- (void)setOwningComponent:(id)owner retained:(BOOL)retained {
    %orig;
    // Without an owner this can be a component on its way out, which must not be given new notes.
    POYOOrigin *origin = originOf(self, owner != nil);
    if (!origin) return;
    os_unfair_lock_lock(&gOriginLock);
    origin->outer = nil;
    os_unfair_lock_unlock(&gOriginLock);
    if (owner) noteOwners((ELMComponent *)self);
}
%end

NSString *POYOTemplatePath(id controller) {
    id component = [controller respondsToSelector:@selector(owningComponent)] ? [controller owningComponent] : nil;
    return component ? pathOf(component) : nil;
}

@interface ELMNodeController (POYOLayout) // [21.51.1]
- (BOOL)isRoot;
- (BOOL)isCell;
@end

static BOOL isTemplateRoot(ELMNodeController *controller, ELMComponent *component) {
    // The parent of a cell's outermost node is outside the cell, so it is not asked.
    if ([controller respondsToSelector:@selector(isRoot)] && controller.isRoot) return YES;
    if ([controller respondsToSelector:@selector(isCell)] && controller.isCell) return YES;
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
    POYOSurface surface = POYOCurrentSurface();
    BOOL root = isTemplateRoot(controller, component);
    NSString *accessID = node.accessibilityIdentifier;
    NSString *key = [path stringByAppendingFormat:@"|%lu%d|%@", (unsigned long)surface, root, accessID ?: @""];
    NSUInteger generation = POYOLayoutGeneration();
    NSNumber *known = knownVerdict(key, generation);
    if (known) return known.boolValue;

    POYOLayoutItem *item = [[POYOLayoutItem alloc] initWithPayload:nil];
    item.scope = POYOScopePart; item.surface = surface; item.templateRoot = root; item.accessID = accessID;
    item.path = path; item.identifier = [path componentsSeparatedByString:@">"].firstObject ?: @"";
    __weak ELMNodeController *weakController = controller;
    item.lateText = ^NSString *{
        ELMNodeController *c = weakController;
        id element = [c respondsToSelector:@selector(element)] ? c.element : nil;
        id text = [element respondsToSelector:@selector(protoText)] ? [(ELMElement *)element protoText] : nil;
        return [text isKindOfClass:NSString.class] ? text : nil;
    };
    BOOL hide = POYOShouldHide(item);
    if (!item.usedEvidence) rememberVerdict(key, generation, hide);
    return hide;
}

typedef struct { ASDimension sides[9]; } Edges;
typedef struct { ASDimension sides[6]; CGFloat numbers[3]; Edges edges[3]; } Box;

@interface ASLayoutElementStyleYoga (POYOLayout) // [21.51.1]
@property (nonatomic) Edges padding, margin, border;
@end

// Stands for zero in the numbers and edges, so that a zero sent by the server later can be told from ours. It is large
// enough for the layout library to see a difference and disappears when positions are rounded to pixels.
static const CGFloat kNothing = 1.0 / 4096;

static BOOL hasEdges(const Edges *e) {
    for (int i = 0; i < 9; i++) if (e->sides[i].value != 0) return YES;
    return NO;
}
static BOOL isOurs(const Edges *e) {
    for (int i = 0; i < 9; i++) if (e->sides[i].unit != 1 || e->sides[i].value != kNothing) return NO;
    return YES;
}

static void moveBox(ASLayoutElementStyleYoga *style, Box *box, BOOL write) {
#define MOVE(getter, setter, slot) \
    if ([style respondsToSelector:@selector(getter)] && [style respondsToSelector:@selector(setter:)]) { if (write) style.getter = slot; else slot = style.getter; }
    MOVE(width, setWidth, box->sides[0]) MOVE(height, setHeight, box->sides[1])
    MOVE(minWidth, setMinWidth, box->sides[2]) MOVE(minHeight, setMinHeight, box->sides[3])
    MOVE(maxWidth, setMaxWidth, box->sides[4]) MOVE(maxHeight, setMaxHeight, box->sides[5])
    MOVE(flexGrow, setFlexGrow, box->numbers[0])
    MOVE(spacingBefore, setSpacingBefore, box->numbers[1]) MOVE(spacingAfter, setSpacingAfter, box->numbers[2])
    // Padding and border would keep a box of size zero open, and a margin is added outside it.
    MOVE(padding, setPadding, box->edges[0]) MOVE(margin, setMargin, box->edges[1]) MOVE(border, setBorder, box->edges[2])
#undef MOVE
}

// What the server wanted for a node that is collapsed at the moment.
@interface POYOCollapsedNode : NSObject { @public Box box; BOOL hidden; }
@end
@implementation POYOCollapsedNode
@end

// Nodes are reused for other content, and the framework then applies only the properties that differ. Without
// undoing our own changes, a button hidden for one Short could stay hidden for all that follow.
static void setCollapsed(ASDisplayNode *node, BOOL collapse) {
    static char kSaved;
    POYOCollapsedNode *saved = objc_getAssociatedObject(node, &kSaved);
    if (!saved && !collapse) return;
    ASLayoutElementStyleYoga *style = [node respondsToSelector:@selector(style)] ? node.style : nil;
    Box now = {0};
    moveBox(style, &now, NO);
    if (!saved) {
        saved = [POYOCollapsedNode new];
        saved->box = now; saved->hidden = node.hidden;
        objc_setAssociatedObject(node, &kSaved, saved, OBJC_ASSOCIATION_RETAIN);
    } else {
        // Whatever is no longer as we left it has been set by the server since.
        for (int i = 0; i < 6; i++) if (now.sides[i].unit != 1 || now.sides[i].value != 0) saved->box.sides[i] = now.sides[i];
        for (int i = 0; i < 3; i++) if (now.numbers[i] != kNothing) saved->box.numbers[i] = now.numbers[i];
        for (int i = 0; i < 3; i++) if (!isOurs(&now.edges[i])) saved->box.edges[i] = now.edges[i];
        if (!node.hidden) saved->hidden = NO;
    }
    if (collapse) {
        Box none = now; // what is zero already stays as it is
        for (int i = 0; i < 6; i++) none.sides[i] = (ASDimension){1, 0}; // points
        for (int i = 0; i < 3; i++) if (now.numbers[i] != 0) none.numbers[i] = kNothing;
        for (int i = 0; i < 3; i++) if (hasEdges(&now.edges[i])) for (int k = 0; k < 9; k++) none.edges[i].sides[k] = (ASDimension){1, kNothing};
        moveBox(style, &none, YES);
        node.hidden = YES; // also hides children and removes them from VoiceOver
    } else {
        moveBox(style, &saved->box, YES);
        node.hidden = saved->hidden;
        objc_setAssociatedObject(node, &kSaved, nil, OBJC_ASSOCIATION_RETAIN);
    }
}

// Asking the controller for its node would create a missing one, possibly from inside its own creation. So its
// variables are read instead [21.51.1]; without a node there is nothing to collapse yet.
static ASDisplayNode *existingNode(ELMNodeController *controller) {
    static Ivar strong, weak; static dispatch_once_t once;
    dispatch_once(&once, ^{ strong = objectIvar(controller, "_strongNode"); weak = objectIvar(controller, "_weakNode"); });
    if (!strong && !weak) return [controller respondsToSelector:@selector(node)] ? controller.node : nil;
    return (strong ? object_getIvar(controller, strong) : nil) ?: (weak ? object_getIvar(controller, weak) : nil);
}

static void settle(ELMNodeController *controller) {
    ASDisplayNode *node = existingNode(controller);
    if (node) setCollapsed(node, shouldCollapse(controller, node));
}

// [21.51.1] Runs after the server's own size has been applied to the node and before it is measured. Nothing that
// runs without the lock is certain to see every node before that. These methods may call each other, so only the
// outermost call for a controller does the work, once everything has been applied.
static _Thread_local const void *gApplying; // controller being configured on this thread; compared, never used
static const void *beginApplying(id controller) {
    const void *outer = gApplying;
    gApplying = (__bridge const void *)controller;
    return outer;
}
static void endApplying(id controller, const void *outer) {
    if (outer != (__bridge const void *)controller) settle(controller); // still marked, should our changes lead back here
    gApplying = outer;
}

%hook ELMNodeController
- (void)locked_applyPropertiesWithPreviousElement:(id)previous {
    const void *outer = beginApplying(self);
    %orig;
    endApplying(self, outer);
}
// The last two are C++ optional strings of 32 bytes each, passed by value. The arm64 calling convention passes any
// structure larger than 16 bytes as a pointer to the caller's copy, so the pointers are handed on untouched.
- (void)locked_applyPropertiesWithPreviousElement:(id)previous serializedPreviousProperties:(void *)before serializedProperties:(void *)after {
    const void *outer = beginApplying(self);
    %orig;
    endApplying(self, outer);
}
// Style sheets can change sizes again on their own.
- (void)applyCSSStyles {
    const void *outer = beginApplying(self);
    %orig;
    endApplying(self, outer);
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

// The app names the entries of the player's menu itself, for example menu_item_captions [21.51.1]. An entry's own name is
// looked for next to its template. One inside the template may belong to a submenu that the entry opens.
static NSString *menuName(NSData *entry, NSData *template) {
    static const char kPrefix[] = "menu_item_";
    if (![entry isKindOfClass:NSData.class] || !entry.length) return nil;
    const char *at = entry.bytes, *end = at + entry.length;
    const char *inner = template.length ? memmem(at, entry.length, template.bytes, template.length) : NULL;
    while ((at = memmem(at, (size_t)(end - at), kPrefix, sizeof kPrefix - 1))) {
        if (inner && at >= inner && at < inner + template.length) { at = inner + template.length; continue; }
        const char *p = at;
        while (p < end && ((*p >= 'a' && *p <= 'z') || *p == '_')) p++;
        return [[NSString alloc] initWithBytes:at length:(NSUInteger)(p - at) encoding:NSASCIIStringEncoding];
    }
    return nil;
}

// hint is an icon or entry name that the payload does not contain.
static BOOL shouldDropMenuEntry(NSData *payload, NSString *hint) {
    if (![payload isKindOfClass:NSData.class] || !payload.length) return NO;
    POYOLayoutItem *item = [[POYOLayoutItem alloc] initWithPayload:payload];
    if (!item.identifier.length) { item.identifier = @"native_menu_item.eml"; item.path = item.identifier; }
    item.scope = POYOScopeMenu; item.surface = POYOCurrentSurface(); item.asset = hint;
    return POYOShouldHide(item);
}

// Works for both kinds of native entry. Their fields are created at run time, so each one is asked for first.
static int iconOf(id renderer) {
    if (![renderer respondsToSelector:@selector(hasIcon)] || ![renderer respondsToSelector:@selector(icon)]) return 0;
    YTIMenuServiceItemRenderer *r = renderer;
    return r.hasIcon && [r.icon respondsToSelector:@selector(iconType)] ? r.icon.iconType : 0;
}

static BOOL shouldDropMenuRenderer(id entry) {
    if (![entry isKindOfClass:%c(YTIMenuItemSupportedRenderers)]) return NO;
    YTIMenuItemSupportedRenderers *e = entry;
    YTIElementRenderer *element = [e respondsToSelector:@selector(elementRenderer)] ? e.elementRenderer : nil;
    if ([element respondsToSelector:@selector(elementData)] && element.elementData.length)
        return shouldDropMenuEntry(element.elementData, [e respondsToSelector:@selector(data)] ? menuName([e data], element.elementData) : nil);
    int icon = [e respondsToSelector:@selector(menuServiceItemRenderer)] ? iconOf(e.menuServiceItemRenderer) : 0;
    if (!icon && [e respondsToSelector:@selector(menuNavigationItemRenderer)]) icon = iconOf(e.menuNavigationItemRenderer);
    return [e respondsToSelector:@selector(data)] && shouldDropMenuEntry([e data], assetForIcon(icon));
}

static NSMutableArray *keptEntries(NSArray *entries, BOOL (^drop)(id entry)) {
    NSMutableArray *kept = [NSMutableArray new];
    for (id entry in entries) if (!drop(entry)) [kept addObject:entry];
    return kept;
}

// [21.51.1] The fields of the renderers it receives are [header].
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
    NSArray *kept = keptEntries(options, ^BOOL(id e) { return [e respondsToSelector:@selector(data)] && shouldDropMenuEntry([(GPBMessage *)e data], nil); });
    if (kept.count < options.count) [options setArray:kept];
}

// [21.51.1] The option list is [header].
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
