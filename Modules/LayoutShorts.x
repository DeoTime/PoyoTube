// Shorts in lists, and the pieces laid over the Shorts player.
// As in LayoutRules.x, names of templates and icons come from the server and are [unverified] on iPad.
#import "LayoutItem.h"

static NSString *const kHome = @"layout.shorts.home", *const kDescription = @"layout.shorts.description";

static void hideInLists(NSString *key, OVLSurface surfaces, BOOL inPanel) {
    BOOL (^here)(OVLLayoutItem *) = ^BOOL(OVLLayoutItem *i) {
        if (i.scope != OVLScopePart) return i.inPanel == inPanel;
        // The row was already judged by the controller that owns it, so only what is nested in it is left. Nested
        // pieces do not tell whether they sit in the description or among suggestions; act if both are unwanted.
        return !i.isOutermost && !inPanel && (!(i.surface & OVLSurfaceWatch) || (OVLBool(kHome) && OVLBool(kDescription)));
    };
    OVLLayoutHideIf(key, surfaces, @[@"shorts_shelf", @"inline_shorts", @"shorts_grid", @"shorts_video_cell"], here);
    OVLLayoutHideIf(key, surfaces, @[@"shelf_header"], ^BOOL(OVLLayoutItem *i) { return here(i) && i.isOutermost && [i mentions:@[@"Shorts"]]; });
    // On iPad a Short can also arrive as an ordinary video row. Only Shorts use the first frame as their picture.
    OVLLayoutHideIf(key, surfaces, @[@"compact_video", @"video_lockup_with_attachment", @"video_card"], ^BOOL(OVLLayoutItem *i) {
        return here(i) && i.templateRoot && [i mentions:@[@"/frame0.jpg"]];
    });
}

%ctor {
    NSString *page = OVLPageShorts, *lists = @"In lists", *player = @"While watching a Short", *suggestions = @"Suggestions over a Short";

    OVLAddBool(kHome, NO, page, lists, @"Remove from Home", @"Also applies to suggestions under a video.");
    hideInLists(kHome, OVLSurfaceHome | OVLSurfaceWatch | OVLSurfaceOther, NO);
    OVLAddBool(@"layout.shorts.subscriptions", NO, page, lists, @"Remove from Subscriptions", nil);
    hideInLists(@"layout.shorts.subscriptions", OVLSurfaceSubscriptions, NO);
    OVLAddBool(@"layout.shorts.search", NO, page, lists, @"Remove from search", nil);
    hideInLists(@"layout.shorts.search", OVLSurfaceSearch, NO);
    OVLAddBool(@"layout.shorts.history", NO, page, lists, @"Remove from History", nil);
    hideInLists(@"layout.shorts.history", OVLSurfaceLibrary, NO);
    OVLAddBool(kDescription, NO, page, lists, @"Remove from video descriptions", nil);
    hideInLists(kDescription, OVLSurfaceAny, YES);
    OVLAddBool(@"layout.shorts.channel", NO, page, lists, @"Remove from channel pages", nil);
    OVLLayoutHideIf(@"layout.shorts.channel", OVLSurfaceAny, @[@"shorts_pivot_item"], ^BOOL(OVLLayoutItem *i) { return YES; });
    hideInLists(@"layout.shorts.channel", OVLSurfaceChannel, NO);

    void (^piece)(NSString *, BOOL, NSString *, NSArray *) = ^(NSString *key, BOOL on, NSString *title, NSArray *names) {
        OVLAddBool(key, on, page, player, title, nil);
        OVLLayoutHideIf(key, OVLSurfaceAny, names, ^BOOL(OVLLayoutItem *i) { return YES; });
    };
    // The same names are used outside the Shorts player.
    NSArray *info = @[@"reel_channel_bar", @"reel_metapanel", @"reel_player_overlay"];
    void (^infoPiece)(NSString *, BOOL, NSString *, NSArray *) = ^(NSString *key, BOOL on, NSString *title, NSArray *names) {
        OVLAddBool(key, on, page, player, title, nil);
        OVLLayoutHideIf(key, OVLSurfaceAny, names, ^BOOL(OVLLayoutItem *i) { return [i isWithin:info]; });
    };
    piece(@"layout.shorts.like", NO, @"Remove Like", @[@"shorts_like_button", @"reel_like_button", @"reel_like_toggled_button"]);
    piece(@"layout.shorts.dislike", NO, @"Remove Dislike", @[@"shorts_dislike_button", @"reel_dislike_button", @"reel_dislike_toggled_button"]);
    void (^action)(NSString *, NSString *, NSArray *) = ^(NSString *key, NSString *title, NSArray *signs) {
        OVLAddBool(key, NO, page, player, title, nil);
        OVLLayoutHideIf(key, OVLSurfaceAny, nil, ^BOOL(OVLLayoutItem *i) {
            if (i.scope != OVLScopePart || ![i isWithin:@[@"shorts_action_bar", @"reel_action_bar", @"reels_player_overlay_layout"]]) return NO;
            return [i isNamed:signs] || ([i.identifier hasSuffix:@"button.eml"] && [i mentions:signs]);
        });
    };
    action(@"layout.shorts.comments", @"Remove Comments", @[@"reel_comment_button", @"youtube_shorts_comment_outline"]);
    action(@"layout.shorts.share", @"Remove Share", @[@"reel_share_button", @"youtube_shorts_share_outline"]);
    action(@"layout.shorts.remix", @"Remove Remix", @[@"reel_remix_button", @"youtube_shorts_remix_outline"]);
    piece(@"layout.shorts.sound", NO, @"Remove the round sound cover", @[@"reel_pivot_button"]);
    infoPiece(@"layout.shorts.subscribe", YES, @"Remove Subscribe", @[@"subscribe_button"]);
    infoPiece(@"layout.shorts.join", YES, @"Remove Join", @[@"sponsor_button"]);
    piece(@"layout.shorts.channelBar", NO, @"Remove the channel row", @[@"reel_channel_bar"]);
    piece(@"layout.shorts.title", NO, @"Remove the title", @[@"shorts_video_title_item"]);
    piece(@"layout.shorts.fullVideo", NO, @"Remove link to the full video", @[@"reel_multi_format_link"]);
    piece(@"layout.shorts.infoPanel", YES, @"Remove information panel", @[@"shorts_info_panel_overview"]);
    infoPiece(@"layout.shorts.dubbed", NO, @"Remove the dubbing notice", @[@"badge.eml"]);
    piece(@"layout.shorts.soundLabel", NO, @"Remove sound label", @[@"reel_sound_metadata"]);
    OVLAddBool(@"layout.shorts.ai", NO, page, player, @"Remove AI label", nil);
    void (^carousel)(NSString *, NSArray *) = ^(NSString *key, NSArray *signs) {
        OVLLayoutHideIf(key, OVLSurfaceAny, @[@"reel_carousel"], ^BOOL(OVLLayoutItem *i) { return [i mentions:signs]; });
    };
    carousel(@"layout.shorts.ai", @[@"yt_outline_info_circle", @"yt_outline_experimental_info_circle"]);
    carousel(@"layout.shorts.soundLabel", @[@"yt_outline_audio", @"yt_outline_experimental_audio"]);
    piece(@"layout.shorts.stickers", YES, @"Remove interactive stickers", @[@"stickers_layer"]);
    piece(@"layout.shorts.fountain", YES, @"No animation after liking", @[@"like_fountain"]);
    piece(@"layout.shorts.paused", NO, @"Remove buttons shown while paused", @[@"shorts_paused_state"]);
    piece(@"layout.shorts.live", NO, @"Remove live previews", @[@"live_preview_page_vm"]);

    // One template carries every suggestion; its icon says which one it is.
    NSMutableArray *keys = [NSMutableArray new];
    void (^suggestion)(NSString *, BOOL, NSString *, NSArray *) = ^(NSString *key, BOOL on, NSString *title, NSArray *signs) {
        [keys addObject:key];
        OVLAddBool(key, on, page, suggestions, title, nil);
        OVLLayoutHideIf(key, OVLSurfaceAny, @[@"suggested_action"], ^BOOL(OVLLayoutItem *i) { return [i mentions:signs]; });
    };
    suggestion(@"layout.shorts.commentPreview", YES, @"Remove comment preview", @[@"shorts-comments-panel"]);
    OVLLayoutHideIf(@"layout.shorts.commentPreview", OVLSurfaceAny, @[@"participation_bar"], ^BOOL(OVLLayoutItem *i) { return YES; });
    suggestion(@"layout.shorts.shop", YES, @"Remove Shop", @[@"yt_outline_bag_", @"yt_outline_experimental_bag_"]);
    suggestion(@"layout.shorts.products", YES, @"Remove products in the video", @[@"PAproduct_list"]);
    suggestion(@"layout.shorts.location", NO, @"Remove location", @[@"yt_outline_location_point_", @"yt_outline_experimental_location_point_"]);
    suggestion(@"layout.shorts.saveMusic", YES, @"Remove Save music", @[@"yt_outline_bookmark_", @"yt_outline_list_add_", @"yt_outline_experimental_list_add_"]);
    suggestion(@"layout.shorts.searches", YES, @"Remove suggested searches", @[@"yt_outline_search_", @"yt_outline_experimental_search_"]);
    suggestion(@"layout.shorts.superThanks", YES, @"Remove Super Thanks", @[@"yt_outline_dollar_sign_heart_", @"yt_outline_experimental_dollar_sign_heart_"]);
    suggestion(@"layout.shorts.template", YES, @"Remove \u201CUse this template\u201D", @[@"yt_outline_template_add_", @"yt_outline_experimental_template_add_"]);
    suggestion(@"layout.shorts.upcoming", YES, @"Remove upcoming events", @[@"yt_outline_bell_", @"yt_outline_experimental_bell_"]);
    suggestion(@"layout.shorts.effect", YES, @"Remove effects", @[@"/arcade/effects/icons/"]);
    suggestion(@"layout.shorts.greenScreen", YES, @"Remove Green screen", @[@"greenscreen_temp"]);
    suggestion(@"layout.shorts.newPosts", YES, @"Remove new posts", @[@"yt_outline_box_pencil", @"yt_outline_experimental_box_pencil"]);
    suggestion(@"layout.shorts.hashtag", YES, @"Remove hashtags", @[@"yt_outline_hashtag_", @"yt_outline_experimental_hashtag_"]);
    // Someone who turned all of them off does not want kinds that are added later either.
    NSArray *every = [keys copy];
    OVLLayoutHideIf(@"layout.shorts.shop", OVLSurfaceAny, @[@"suggested_action"], ^BOOL(OVLLayoutItem *i) {
        for (NSString *key in every) if (!OVLBool(key)) return NO;
        return YES;
    });

    OVLAddBool(@"layout.shorts.useSound", YES, page, suggestions, @"Remove \u201CUse this sound\u201D", nil);
    void (^creation)(NSString *, NSArray *, NSArray *) = ^(NSString *key, NSArray *names, NSArray *signs) {
        OVLLayoutHideIf(key, OVLSurfaceAny, @[@"button.eml"], ^BOOL(OVLLayoutItem *i) { return [i isWithin:names] && [i mentions:signs]; });
    };
    creation(@"layout.shorts.useSound", @[@"floating_action_button", @"reel_metapanel"], @[@"yt_outline_camera_"]);
    creation(@"layout.shorts.template", @[@"reel_metapanel"], @[@"yt_outline_template_add_"]);
}
