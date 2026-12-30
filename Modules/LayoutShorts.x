// Shorts in lists, and the pieces laid over the Shorts player.
// As in LayoutRules.x, names of templates and icons come from the server and are [unverified] on iPad.
#import "LayoutItem.h"

static NSString *const kHome = @"layout.shorts.home", *const kDescription = @"layout.shorts.description",
    *const kStickers = @"layout.shorts.stickers", *const kPaused = @"layout.shorts.paused";

static void hideInLists(NSString *key, POYOSurface surfaces, BOOL inPanel) {
    BOOL (^here)(POYOLayoutItem *) = ^BOOL(POYOLayoutItem *i) {
        if (i.scope != POYOScopePart) return i.inPanel == inPanel;
        // The row was already judged by the controller that owns it, so only what is nested in it is left. Nested
        // pieces do not tell whether they sit in the description or among suggestions; act if both are unwanted.
        return !i.isOutermost && !inPanel && (!(i.surface & POYOSurfaceWatch) || (POYOBool(kHome) && POYOBool(kDescription)));
    };
    POYOLayoutHideIf(key, surfaces, @[@"shorts_shelf", @"inline_shorts", @"shorts_grid", @"shorts_video_cell", @"shorts_lockup"], here);
    // A plain sideways shelf with nothing but Shorts in it. Removing only its cards would leave the heading.
    POYOLayoutHideIf(key, surfaces, @[@"horizontal_shelf", @"horizontal_video_shelf", @"horizontal_tile_shelf"], ^BOOL(POYOLayoutItem *i) {
        return i.scope == POYOScopeRow && here(i) && [i mentions:@[@"shorts_lockup", @"shorts_video_cell"]]
            && ![i mentions:[POYOVideoRowNames() arrayByAddingObject:@"video_lockup"]];
    });
    POYOLayoutHideIf(key, surfaces, @[@"shelf_header"], ^BOOL(POYOLayoutItem *i) { return here(i) && i.isOutermost && [i mentions:@[@"Shorts"]]; });
    // On iPad a Short can also arrive as an ordinary video row. Only Shorts use the first frame as their picture.
    POYOLayoutHideIf(key, surfaces, @[@"compact_video", @"video_lockup_with_attachment", @"video_card"], ^BOOL(POYOLayoutItem *i) {
        return here(i) && i.templateRoot && [i mentions:@[@"/frame0.jpg"]];
    });
}

// [21.51.1] What the app draws itself in the Shorts player. A call without a sticker clears the last one, so it always goes through.
%hook YTReelContentView
- (void)setInteractiveStickerWithRenderer:(id)renderer { if (!renderer || !POYOBool(kStickers)) %orig; }
- (BOOL)shouldShowPausedState { return POYOBool(kPaused) ? NO : %orig; }
%end
%hook YTShortsContentPresenterView
- (void)setInteractiveStickerWithRenderer:(id)renderer { if (!renderer || !POYOBool(kStickers)) %orig; }
%end

%ctor {
    NSString *page = POYOPageShorts, *lists = @"In lists", *player = @"While watching a Short", *suggestions = @"Suggestions over a Short";

    POYOAddBool(kHome, NO, page, lists, @"Remove from Home", @"Also applies to suggestions under a video.");
    hideInLists(kHome, POYOSurfaceHome | POYOSurfaceWatch | POYOSurfaceOther, NO);
    POYOAddBool(@"layout.shorts.subscriptions", NO, page, lists, @"Remove from Subscriptions", nil);
    hideInLists(@"layout.shorts.subscriptions", POYOSurfaceSubscriptions, NO);
    POYOAddBool(@"layout.shorts.search", NO, page, lists, @"Remove from search", nil);
    hideInLists(@"layout.shorts.search", POYOSurfaceSearch, NO);
    POYOAddBool(@"layout.shorts.history", NO, page, lists, @"Remove from History", nil);
    hideInLists(@"layout.shorts.history", POYOSurfaceLibrary, NO);
    POYOAddBool(kDescription, NO, page, lists, @"Remove from video descriptions", nil);
    hideInLists(kDescription, POYOSurfaceAny, YES);
    POYOAddBool(@"layout.shorts.channel", NO, page, lists, @"Remove from channel pages", nil);
    POYOLayoutHideIf(@"layout.shorts.channel", POYOSurfaceAny, @[@"shorts_pivot_item"], ^BOOL(POYOLayoutItem *i) { return YES; });
    hideInLists(@"layout.shorts.channel", POYOSurfaceChannel, NO);

    void (^piece)(NSString *, BOOL, NSString *, NSArray *) = ^(NSString *key, BOOL on, NSString *title, NSArray *names) {
        POYOAddBool(key, on, page, player, title, nil);
        POYOLayoutHideIf(key, POYOSurfaceAny, names, ^BOOL(POYOLayoutItem *i) { return YES; });
    };
    // The same names are used outside the Shorts player.
    NSArray *info = @[@"reel_channel_bar", @"reel_metapanel", @"reel_player_overlay"];
    void (^infoPiece)(NSString *, BOOL, NSString *, NSArray *) = ^(NSString *key, BOOL on, NSString *title, NSArray *names) {
        POYOAddBool(key, on, page, player, title, nil);
        POYOLayoutHideIf(key, POYOSurfaceAny, names, ^BOOL(POYOLayoutItem *i) { return [i isWithin:info]; });
    };
    piece(@"layout.shorts.like", NO, @"Remove Like", @[@"shorts_like_button", @"reel_like_button", @"reel_like_toggled_button"]);
    piece(@"layout.shorts.dislike", NO, @"Remove Dislike", @[@"shorts_dislike_button", @"reel_dislike_button", @"reel_dislike_toggled_button"]);
    void (^action)(NSString *, NSString *, NSArray *) = ^(NSString *key, NSString *title, NSArray *signs) {
        POYOAddBool(key, NO, page, player, title, nil);
        POYOLayoutHideIf(key, POYOSurfaceAny, nil, ^BOOL(POYOLayoutItem *i) {
            if (i.scope != POYOScopePart || ![i isWithin:@[@"shorts_action_bar", @"reel_action_bar", @"reels_player_overlay_layout"]]) return NO;
            return [i isNamed:signs] || ([i.identifier hasSuffix:@"button.eml"] && [i mentions:signs]);
        });
    };
    // [21.51.1] The app draws these three as reel_action_button or reel_action_bar_button with one of the ic_ icons. The
    // other names are from other versions.
    action(@"layout.shorts.comments", @"Remove Comments", @[@"ic_shorts_comment_", @"reel_comment_button", @"youtube_shorts_comment_outline"]);
    action(@"layout.shorts.share", @"Remove Share", @[@"ic_shorts_share_", @"reel_share_button", @"youtube_shorts_share_outline"]);
    action(@"layout.shorts.remix", @"Remove Remix", @[@"ic_shorts_remix_", @"reel_remix_button", @"youtube_shorts_remix_outline"]);
    piece(@"layout.shorts.sound", NO, @"Remove the round sound cover", @[@"reel_pivot_button"]);
    infoPiece(@"layout.shorts.subscribe", YES, @"Remove Subscribe", @[@"subscribe_button"]);
    infoPiece(@"layout.shorts.join", YES, @"Remove Join", @[@"sponsor_button"]);
    piece(@"layout.shorts.channelBar", NO, @"Remove the channel row", @[@"reel_channel_bar"]);
    piece(@"layout.shorts.title", NO, @"Remove the title", @[@"shorts_video_title_item"]);
    piece(@"layout.shorts.fullVideo", NO, @"Remove link to the full video", @[@"reel_multi_format_link"]);
    piece(@"layout.shorts.infoPanel", YES, @"Remove information panel", @[@"shorts_info_panel_overview"]);
    infoPiece(@"layout.shorts.dubbed", NO, @"Remove the dubbing notice", @[@"badge.eml"]);
    piece(@"layout.shorts.soundLabel", NO, @"Remove sound label", @[@"reel_sound_metadata"]);
    POYOAddBool(@"layout.shorts.ai", NO, page, player, @"Remove AI label", nil);
    void (^carousel)(NSString *, NSArray *) = ^(NSString *key, NSArray *signs) {
        POYOLayoutHideIf(key, POYOSurfaceAny, @[@"reel_carousel"], ^BOOL(POYOLayoutItem *i) { return [i mentions:signs]; });
    };
    carousel(@"layout.shorts.ai", @[@"yt_outline_info_circle", @"yt_outline_experimental_info_circle"]);
    carousel(@"layout.shorts.soundLabel", @[@"yt_outline_audio", @"yt_outline_experimental_audio"]);
    piece(kStickers, YES, @"Remove interactive stickers", @[@"stickers_layer"]);
    piece(@"layout.shorts.fountain", YES, @"No animation after liking", @[@"like_fountain"]);
    piece(kPaused, NO, @"Remove buttons shown while paused", @[@"shorts_paused_state"]);
    // LayoutNative.x also takes these out of the sequence of Shorts.
    piece(@"layout.shorts.live", NO, @"Remove live previews", @[@"live_preview_page_vm"]);

    // One template carries every suggestion; its icon says which one it is.
    NSMutableArray *keys = [NSMutableArray new];
    void (^suggestion)(NSString *, BOOL, NSString *, NSArray *) = ^(NSString *key, BOOL on, NSString *title, NSArray *signs) {
        [keys addObject:key];
        POYOAddBool(key, on, page, suggestions, title, nil);
        POYOLayoutHideIf(key, POYOSurfaceAny, @[@"suggested_action"], ^BOOL(POYOLayoutItem *i) { return [i mentions:signs]; });
    };
    suggestion(@"layout.shorts.commentPreview", YES, @"Remove comment preview", @[@"shorts-comments-panel"]);
    POYOLayoutHideIf(@"layout.shorts.commentPreview", POYOSurfaceAny, @[@"participation_bar"], ^BOOL(POYOLayoutItem *i) { return YES; });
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
    POYOLayoutHideIf(@"layout.shorts.shop", POYOSurfaceAny, @[@"suggested_action"], ^BOOL(POYOLayoutItem *i) {
        for (NSString *key in every) if (!POYOBool(key)) return NO;
        return YES;
    });

    POYOAddBool(@"layout.shorts.useSound", YES, page, suggestions, @"Remove \u201CUse this sound\u201D", nil);
    void (^creation)(NSString *, NSArray *, NSArray *) = ^(NSString *key, NSArray *names, NSArray *signs) {
        POYOLayoutHideIf(key, POYOSurfaceAny, @[@"button.eml"], ^BOOL(POYOLayoutItem *i) { return [i isWithin:names] && [i mentions:signs]; });
    };
    creation(@"layout.shorts.useSound", @[@"floating_action_button", @"reel_metapanel"], @[@"yt_outline_camera_"]);
    creation(@"layout.shorts.template", @[@"reel_metapanel"], @[@"yt_outline_template_add_"]);
    %init;
}
