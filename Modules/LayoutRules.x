// Settings and rules for feeds, channel pages, the area under the player and menus. Shorts are in LayoutShorts.x.
// Template, icon and accessibility names below are chosen by YouTube's servers. All of them are [unverified] on iPad:
// the headers describe classes, not server content. A name that is never sent makes its rule inert, nothing else.
#import "LayoutItem.h"

static NSString *gPage, *gSection;
static void section(NSString *page, NSString *title) { gPage = page; gSection = title; }
static OVLSetting *add(NSString *key, BOOL on, NSString *title, NSString *detail) { return OVLAddBool(key, on, gPage, gSection, title, detail); }

static NSArray<NSString *> *shelves(void) { return @[@"horizontal_video_shelf", @"horizontal_shelf", @"horizontal_tile_shelf"]; }

static void addAds(void) {
    section(OVLPageAds, @"Ads");
    NSString *key = @"layout.ads.general";
    add(key, YES, @"Remove ads in feeds", @"Sponsored entries in Home, search results and under videos.");
    OVLLayoutHide(key, OVLSurfaceAny, @[
        @"carousel_ad", @"_ad_with", @"_buttoned_layout", @"ads_video_with_context", @"banner_text_icon", @"brand_video_shelf",
        @"brand_video_singleton", @"brand_promo", @"carousel_footered_layout", @"carousel_headered_layout", @"compact_landscape_image_layout",
        @"composite_concurrent_carousel_layout", @"full_width_portrait_image_layout", @"full_width_square_image_carousel_layout",
        @"full_width_square_image_layout", @"hero_promo_image", @"image_button_group_layout", @"landscape_image_carousel_layout",
        @"landscape_image_wide_button_layout", @"primetime_promo", @"product_details", @"square_image_layout", @"text_search_ad",
        @"text_image_button_layout", @"text_image_no_button_layout", @"video_display_button_group_layout",
        @"video_display_carousel_button_group_layout", @"video_display_carousel_buttoned_short_dr_layout",
        @"video_display_full_buttoned_short_dr_layout", @"video_display_full_layout", @"watch_metadata_app_promo", @"shopping_timely_shelf"]);
    // Video ads reuse the ordinary video row. The app's own ad flags are [header]; the badge name is a fallback.
    OVLLayoutHideIf(key, OVLSurfaceAny, nil, ^BOOL(OVLLayoutItem *i) {
        return i.scope == OVLScopeRow && (i.isAd || [i mentions:@[@"feed_ad_metadata"]]);
    });

    add(@"layout.ads.paidLabel", YES, @"Remove sponsorship notice", @"The \u201CIncludes paid promotion\u201D notice over videos and Shorts.");
    OVLLayoutHide(@"layout.ads.paidLabel", OVLSurfaceAny, @[@"paid_content_overlay"]);
    OVLLayoutHideIf(@"layout.ads.paidLabel", OVLSurfaceAny, @[@"reel_player_disclosure", @"shorts_disclosures"], ^BOOL(OVLLayoutItem *i) {
        return [i isWithin:@[@"reel_channel_bar", @"reel_metapanel", @"reel_player_overlay"]];
    });

    add(@"layout.ads.premium", YES, @"Remove Premium offers", @"Banners and pop-ups that advertise YouTube Premium.");
    OVLLayoutHideIf(@"layout.ads.premium", OVLSurfaceAny, @[@"statement_banner"], ^BOOL(OVLLayoutItem *i) {
        return [i mentions:@[@"img/promos/growth/", @"SPunlimited"]]; // seasonal banners use the same template
    });

    section(OVLPageAds, @"Shopping");
    add(@"layout.ads.merchandise", YES, @"Remove merchandise", @"Product carousels under videos and on channel pages.");
    OVLLayoutHide(@"layout.ads.merchandise", OVLSurfaceAny, @[@"product_carousel", @"shopping_carousel"]);
    add(@"layout.ads.products", YES, @"Remove product links over the video", nil);
    OVLLayoutHide(@"layout.ads.products", OVLSurfaceAny, @[@"product_item", @"products_in_video", @"shopping_overlay"]);
    add(@"layout.ads.shoppingLinks", YES, @"Remove shopping links in descriptions", nil);
    OVLLayoutHide(@"layout.ads.shoppingLinks", OVLSurfaceAny, @[@"shopping_description_shelf"]);
    add(@"layout.ads.creatorStore", YES, @"Remove the creator\u2019s shop", @"The shelf of a creator's products under the player.");
    add(@"layout.ads.sponsorCards", YES, @"Remove creators' own sponsor cards", nil);
    OVLLayoutHide(@"layout.ads.sponsorCards", OVLSurfaceAny, @[@"cta_shelf_card"]);
}

static void addFeed(void) {
    section(OVLPageFeed, @"Shelves");
    add(@"layout.feed.shelves", YES, @"Remove sideways shelves", @"Rows that scroll sideways in Home, Subscriptions and search, such as breaking news or topics.");
    add(@"layout.feed.playables", YES, @"Remove Playables", @"Mini games.");
    OVLLayoutHide(@"layout.feed.playables", OVLSurfaceAny, @[@"horizontal_gaming_shelf", @"mini_game_card"]);
    add(@"layout.feed.tickets", NO, @"Remove concert and event tickets", nil);
    // One template serves many shelves. A shelf with its own switch answers to that switch alone.
    NSDictionary<NSString *, NSArray *> *special = @{@"layout.feed.tickets": @[@"ticket_item"], @"layout.feed.playables": @[@"FEmini_app_destination"],
                                                     @"layout.ads.creatorStore": @[@"shopping_item_card_list"]};
    for (NSString *key in special) {
        NSArray *signs = special[key];
        OVLLayoutHideIf(key, OVLSurfaceAny, shelves(), ^BOOL(OVLLayoutItem *i) { return i.isOutermost && [i mentions:signs]; });
    }
    NSArray *allSigns = [special.allValues valueForKeyPath:@"@unionOfArrays.self"];
    OVLLayoutHideIf(@"layout.feed.shelves", OVLSurfaceHome | OVLSurfaceSubscriptions | OVLSurfaceSearch, shelves(), ^BOOL(OVLLayoutItem *i) {
        return i.isOutermost && !i.inPanel && ![i mentions:allSigns];
    });
    add(@"layout.feed.chipShelf", YES, @"Remove topic chip shelf", nil);
    OVLLayoutHide(@"layout.feed.chipShelf", OVLSurfaceAny, @[@"chips_shelf"]);
    add(@"layout.feed.images", YES, @"Remove image shelf in search", nil);
    OVLLayoutHide(@"layout.feed.images", OVLSurfaceAny, @[@"image_shelf"]);
    add(@"layout.feed.latestPosts", YES, @"Remove latest posts shelf", nil);
    OVLLayoutHide(@"layout.feed.latestPosts", OVLSurfaceAny, @[@"post_shelf"]);
    add(@"layout.feed.movies", YES, @"Remove films and TV", @"Films and programmes to rent or buy.");
    OVLLayoutHide(@"layout.feed.movies", OVLSurfaceAny, @[@"browsy_bar", @"compact_movie", @"compact_tvfilm_item", @"horizontal_movie_shelf", @"movie_and_show_upsell_card", @"offer_module_root"]);
    OVLLayoutHideIf(@"layout.feed.movies", OVLSurfaceAny, @[@"video_lockup_with_attachment"], ^BOOL(OVLLayoutItem *i) { return i.isOutermost && [i mentions:@[@"FEstorefront"]]; });
    add(@"layout.feed.subscribedChannels", NO, @"Remove channel strip in Subscriptions", nil);
    OVLLayoutHide(@"layout.feed.subscribedChannels", OVLSurfaceAny, @[@"subscriptions_channel_bar"]);

    section(OVLPageFeed, @"Entries");
    add(@"layout.feed.mixes", YES, @"Remove mixes", @"Endless playlists that YouTube builds around a video.");
    OVLLayoutHideIf(@"layout.feed.mixes", OVLSurfaceAny & ~OVLSurfaceLibrary, nil, ^BOOL(OVLLayoutItem *i) {
        if (i.scope != OVLScopeRow || i.inPanel || [i isNamed:shelves()] || [i isNamed:@[@"channel_profile", @"page_header"]]) return NO;
        return [i mentions:@[@"list=RD"]] && ![i mentions:@[@"cell_description_body"]]; // mix playlist IDs start with RD
    });
    add(@"layout.feed.posts", NO, @"Remove posts by channels", @"They stay visible on the channel's own page.");
    OVLLayoutHide(@"layout.feed.posts", OVLSurfaceAny & ~OVLSurfaceChannel, @[
        @"post_base_wrapper", @"text_post_root", @"images_post_root", @"images_post_slim", @"poll_post_root", @"videos_post_root",
        @"post_shelf_slim", @"videos_post_responsive_root", @"text_post_responsive_root", @"poll_post_responsive_root", @"shared_post_root"]);
    add(@"layout.feed.surveys", YES, @"Never ask for my opinion", nil);
    OVLLayoutHideIf(@"layout.feed.surveys", OVLSurfaceAny, @[@"in_feed_survey", @"slimline_survey", @"feed_nudge"], ^BOOL(OVLLayoutItem *i) { return YES; });
    add(@"layout.feed.notifyMe", YES, @"Remove \u201CNotify me\u201D button", @"Shown on upcoming videos.");
    OVLLayoutHideIf(@"layout.feed.notifyMe", OVLSurfaceAny, @[@"set_reminder_button"], ^BOOL(OVLLayoutItem *i) { return YES; });
    add(@"layout.feed.expandable", YES, @"Remove expandable details", @"The fold-out box below some videos in lists.");
    OVLLayoutHideIf(@"layout.feed.expandable", OVLSurfaceAny, @[@"inline_expander"], ^BOOL(OVLLayoutItem *i) { return YES; });
    add(@"layout.feed.labels", YES, @"Remove \u201CPeople also watched\u201D labels", nil);
    OVLLayoutHide(@"layout.feed.labels", OVLSurfaceAny, @[@"endorsement_header_footer"]);
    add(@"layout.feed.artistCards", NO, @"Remove artist profiles in search", nil);
    OVLLayoutHide(@"layout.feed.artistCards", OVLSurfaceAny, @[@"official_card"]);
    add(@"layout.feed.webResults", YES, @"Remove web results in search", nil);
    OVLLayoutHide(@"layout.feed.webResults", OVLSurfaceAny, @[@"web_link_panel", @"web_result_panel"]);
    add(@"layout.feed.banners", YES, @"Remove small banners", nil);
    OVLLayoutHide(@"layout.feed.banners", OVLSurfaceAny, @[@"compact_banner"]);
    add(@"layout.feed.spacers", YES, @"Remove spacers", @"Empty strips between sections.");
    OVLLayoutHide(@"layout.feed.spacers", OVLSurfaceAny, @[@"cell_divider"]);

    section(OVLPageFeed, @"Filter chips");
    NSArray *chips = @[@"chip_bar", @"chip_cloud"];
    add(@"layout.chips.feed", NO, @"Remove from Home and Subscriptions", nil);
    OVLLayoutHideIf(@"layout.chips.feed", OVLSurfaceHome | OVLSurfaceSubscriptions, chips, ^BOOL(OVLLayoutItem *i) { return i.isOutermost && !i.inPanel; });
    add(@"layout.chips.search", NO, @"Remove from search", nil);
    OVLLayoutHideIf(@"layout.chips.search", OVLSurfaceSearch, chips, ^BOOL(OVLLayoutItem *i) { return i.isOutermost; });
    add(@"layout.chips.related", NO, @"Remove from suggestions under a video", nil);
    // Comment sorting uses the same template, so only the list of suggestions is touched.
    OVLLayoutHideIf(@"layout.chips.related", OVLSurfaceWatch, chips, ^BOOL(OVLLayoutItem *i) { return i.scope == OVLScopeRow && !i.inPanel; });
    add(@"layout.chips.history", NO, @"Remove from History", nil);
    OVLLayoutHideIf(@"layout.chips.history", OVLSurfaceLibrary, chips, ^BOOL(OVLLayoutItem *i) { return i.isOutermost; });

    section(OVLPageFeed, @"Menu filter");
    add(@"layout.menu.filter", NO, @"Remove menu entries by name", @"Applies to the menus of videos in lists and to the player\u2019s menu.");
    OVLAddString(@"layout.menu.names", OVLKindString, @"", gPage, gSection, @"Entries to remove", @"One per line, written exactly as the menu shows them.").dependsOn = @"layout.menu.filter";
    OVLLayoutHideIf(@"layout.menu.filter", OVLSurfaceAny, nil, ^BOOL(OVLLayoutItem *i) {
        if (i.scope != OVLScopeMenu) return NO;
        for (NSString *name in OVLLines(@"layout.menu.names"))
            for (NSString *s in i.strings) if ([s caseInsensitiveCompare:name] == NSOrderedSame) return YES;
        return NO;
    });
}

static void addChannel(void) {
    section(OVLPageFeed, @"Channel pages");
    NSArray *header = @[@"channel_profile", @"page_header"];
    void (^button)(NSString *, NSArray *) = ^(NSString *key, NSArray *names) {
        OVLLayoutHideIf(key, OVLSurfaceAny, nil, ^BOOL(OVLLayoutItem *i) { return i.scope == OVLScopePart && [i isWithin:header] && [i isNamed:names]; });
    };
    add(@"layout.channel.community", YES, @"Remove Community button", nil);     button(@"layout.channel.community", @[@"community_button"]);
    add(@"layout.channel.store", YES, @"Remove Store button", nil);             button(@"layout.channel.store", @[@"header_store_button"]);
    add(@"layout.channel.join", NO, @"Remove Join button", nil);                button(@"layout.channel.join", @[@"sponsor_button"]);
    add(@"layout.channel.subscribe", NO, @"Remove Subscribe button", nil);      button(@"layout.channel.subscribe", @[@"subscribe_button"]);
    add(@"layout.channel.links", YES, @"Remove the first link in the header", nil);
    OVLLayoutHide(@"layout.channel.links", OVLSurfaceChannel | OVLSurfaceOther, @[@"attribution.eml"]);
    add(@"layout.channel.members", YES, @"Remove the wall of paying members", nil);
    OVLLayoutHide(@"layout.channel.members", OVLSurfaceAny, @[@"member_recognition_shelf"]);
    add(@"layout.channel.forYou", NO, @"Remove picks chosen \u201CFor you\u201D", nil);
    OVLLayoutHide(@"layout.channel.forYou", OVLSurfaceAny, @[@"mixed_content_shelf"]);
}

static void addPlayer(void) {
    section(OVLPagePlayer, @"Around the video");
    add(@"layout.player.channelBar", NO, @"Remove the channel row", @"The channel name and Subscribe button under the title.");
    OVLLayoutHide(@"layout.player.channelBar", OVLSurfaceAny, @[@"compact_channel_bar"]);
    add(@"layout.player.join", YES, @"Remove Join button", @"Has no effect while the whole channel bar is hidden.");
    OVLLayoutHideIf(@"layout.player.join", OVLSurfaceAny, @[@"button.eml"], ^BOOL(OVLLayoutItem *i) {
        return [i isWithin:@[@"compact_channel_bar"]] && ([i isNamed:@[@"sponsor_button"]] || [i mentions:@[@"sponsorships"]]);
    });
    // The player module owns the switches for these two; newer builds draw them as templates.
    OVLLayoutHide(@"overlay_hide_watermark", OVLSurfaceAny, @[@"featured_channel_watermark_overlay"]);
    OVLLayoutHide(@"overlay_hide_info_cards", OVLSurfaceAny, @[@"info_card_teaser_overlay"]);
    add(@"layout.player.title", NO, @"Remove title over the video", nil);
    OVLLayoutHide(@"layout.player.title", OVLSurfaceAny, @[@"player_overlay_video_heading"]);
    add(@"layout.player.infoPanels", YES, @"Remove information panels", @"Notes about publishers and disputed topics.");
    OVLLayoutHide(@"layout.player.infoPanels", OVLSurfaceAny, @[@"publisher_transparency_panel"]);
    OVLLayoutHide(@"layout.player.infoPanels", OVLSurfaceAny & ~OVLSurfaceSearch, @[@"single_item_information_panel"]); // search uses it for ordinary answers
    add(@"layout.player.medical", YES, @"Remove health information", nil);
    OVLLayoutHide(@"layout.player.medical", OVLSurfaceAny, @[@"medical_panel"]);
    add(@"layout.player.emergency", YES, @"Remove crisis help boxes", @"Crisis and emergency contact information.");
    OVLLayoutHide(@"layout.player.emergency", OVLSurfaceAny, @[@"emergency_onebox"]);
    add(@"layout.player.fundraiser", NO, @"Remove fundraiser box", nil);
    OVLLayoutHide(@"layout.player.fundraiser", OVLSurfaceAny, @[@"donation_shelf"]);
    add(@"layout.player.chatReplay", NO, @"Remove access to the recorded chat", nil);
    OVLLayoutHide(@"layout.player.chatReplay", OVLSurfaceAny, @[@"live_chat_ep_entrypoint"]);
    add(@"layout.player.reactions", YES, @"Remove emoji reactions on the timeline", nil);
    OVLLayoutHide(@"layout.player.reactions", OVLSurfaceAny, @[@"emoji_control_panel", @"timed_reaction"]);
    add(@"layout.player.quickActions", NO, @"Remove actions in full screen", @"The row of buttons at the bottom of the full-screen player.");
    OVLLayoutHide(@"layout.player.quickActions", OVLSurfaceAny, @[@"quick_actions"]);
    add(@"layout.player.fullscreenRelated", NO, @"Remove related videos among those actions", nil);
    OVLLayoutHide(@"layout.player.fullscreenRelated", OVLSurfaceAny, @[@"fullscreen_related_videos"]);
    add(@"layout.player.membersNotice", YES, @"Remove guidelines for members", nil);
    OVLLayoutHide(@"layout.player.membersNotice", OVLSurfaceAny, @[@"sponsorships_comments_upsell"]);

    section(OVLPagePlayer, @"Comments");
    NSArray *preview = @[@"comments_entry_point_teaser", @"comments_entry_point_simplebox"];
    add(@"layout.comments.all", NO, @"Remove all comments", nil);
    add(@"layout.comments.home", NO, @"Remove comments under videos in Home", nil);
    NSArray *comments = @[@"video_metadata_carousel", @"_comments", @"comments_entry_point"];
    OVLLayoutHideIf(@"layout.comments.all", OVLSurfaceAny, comments, ^BOOL(OVLLayoutItem *i) { return ![i isNamed:@[@"sponsorships_comments"]] && !i.isProtected; });
    OVLLayoutHideIf(@"layout.comments.home", OVLSurfaceAny, comments, ^BOOL(OVLLayoutItem *i) { return !i.isOutermost && [i isWithin:@[@"video_lockup_with_attachment"]]; });
    add(@"layout.comments.preview", NO, @"Remove comment preview", @"Leaves the entry to the comments in place.");
    OVLLayoutHide(@"layout.comments.preview", OVLSurfaceAny, preview);
    OVLLayoutHideIf(@"layout.comments.preview", OVLSurfaceAny, @[@"carousel_item"], ^BOOL(OVLLayoutItem *i) { return [i isWithin:@[@"video_metadata_carousel"]]; });
    add(@"layout.comments.summary", NO, @"Remove AI summary of comments", nil);
    OVLLayoutHideIf(@"layout.comments.summary", OVLSurfaceWatch | OVLSurfaceShorts, @[@"chip_bar"], ^BOOL(OVLLayoutItem *i) { return [i mentions:@[@"yt_fill_spark_"]]; });
    add(@"layout.comments.chatSummary", NO, @"Remove AI summary of live chat", nil);
    OVLLayoutHide(@"layout.comments.chatSummary", OVLSurfaceAny, @[@"live_chat_summary_banner"]);
    add(@"layout.comments.channelRules", YES, @"Remove the channel\u2019s rules", nil);
    OVLLayoutHide(@"layout.comments.channelRules", OVLSurfaceAny, @[@"channel_guidelines_entry_banner"]);
    add(@"layout.comments.communityRules", YES, @"Remove YouTube\u2019s rules reminder", nil);
    OVLLayoutHide(@"layout.comments.communityRules", OVLSurfaceAny, @[@"community_guidelines"]);
    add(@"layout.comments.members", NO, @"Remove \u201CComments by members\u201D", nil);
    OVLLayoutHide(@"layout.comments.members", OVLSurfaceAny, @[@"sponsorships_comments_header", @"sponsorships_comments_footer"]);
    add(@"layout.comments.createShort", YES, @"Remove \u201CCreate a Short\u201D button", nil);
    OVLLayoutHide(@"layout.comments.createShort", OVLSurfaceAny, @[@"composer_short_creation_button"]);
    add(@"layout.comments.thanks", YES, @"Remove Thanks button", nil);
    OVLLayoutHideIf(@"layout.comments.thanks", OVLSurfaceAny, @[@"super_thanks_button"], ^BOOL(OVLLayoutItem *i) { return ![i isWithin:@[@"video_action_bar"]] && !i.isProtected; });
}

static void addDescription(void) {
    section(OVLPagePlayer, @"Description");
    // Some of these templates are also used in the library and on playlist pages, where they must stay.
    OVLSurface player = OVLSurfaceWatch | OVLSurfaceShorts;
    void (^simple)(NSString *, BOOL, NSString *, NSArray *) = ^(NSString *key, BOOL on, NSString *title, NSArray *names) {
        add(key, on, title, nil);
        OVLLayoutHide(key, player, names);
    };
    simple(@"layout.about.summary", NO, @"Remove AI summary of the video", @[@"cell_expandable_metadata"]);
    simple(@"layout.about.ask", NO, @"Remove Ask", @[@"youchat_entrypoint"]);
    simple(@"layout.about.attributes", NO, @"Remove mentioned people, places and works", @[@"video_attributes_section"]);
    simple(@"layout.about.courseProgress", NO, @"Remove progress in a course", @[@"course_progress"]);
    simple(@"layout.about.howMade", NO, @"Remove \u201CHow this was made\u201D", @[@"how_this_was_made_section"]);
    simple(@"layout.about.hype", NO, @"Remove Hype points", @[@"hype_points_factoid"]);
    simple(@"layout.about.transcript", YES, @"Remove access to the transcript", @[@"transcript_section"]);
    simple(@"layout.about.infoCards", YES, @"Remove info cards section", @[@"infocards_section"]);
    NSDictionary<NSString *, NSArray *> *cards = @{@"layout.about.featuredLinks": @[@"media_lockup"], @"layout.about.featuredVideos": @[@"structured_description_video_lockup"],
                                                   @"layout.about.subscribe": @[@"subscribe_button"]};
    NSString *note = @"Only matters while the info cards section is shown.";
    add(@"layout.about.featuredLinks", NO, @"Remove links picked by the creator", note);
    add(@"layout.about.featuredVideos", NO, @"Remove videos picked by the creator", note);
    add(@"layout.about.subscribe", NO, @"Remove Subscribe button", note);
    for (NSString *key in cards) OVLLayoutHideIf(key, player, cards[key], ^BOOL(OVLLayoutItem *i) { return [i isWithin:@[@"infocards_section"]]; });

    void (^bySign)(NSString *, BOOL, NSString *, NSArray *, NSArray *) = ^(NSString *key, BOOL on, NSString *title, NSArray *names, NSArray *signs) {
        if (title) add(key, on, title, nil);
        OVLLayoutHideIf(key, player, names, ^BOOL(OVLLayoutItem *i) { return i.isOutermost && [i mentions:signs]; });
    };
    simple(@"layout.about.explore", YES, @"Remove course and podcast sections", @[@"playlist_section"]);
    bySign(@"layout.about.course", NO, @"Remove \u201CExplore this course\u201D only", @[@"playlist_section"], @[@"yt_outline_creator_academy", @"yt_outline_experimental_graduation_cap"]);
    bySign(@"layout.about.podcast", NO, @"Remove \u201CExplore the podcast\u201D only", @[@"playlist_section"], @[@"FEpodcasts_destination"]);
    bySign(@"layout.about.chapters", YES, @"Remove the chapter list", @[@"macro_markers_carousel"], @[@"chapters_horizontal_shelf", @"auto-chapters", @"description-chapters"]);
    bySign(@"layout.about.concepts", NO, @"Remove explained terms", @[@"macro_markers_carousel"], @[@"learning_concept_macro_markers_carousel_shelf", @"learning-concept"]);

    // These sections are plain sideways shelves, told apart by the icon in their heading.
    void (^shelf)(NSString *, NSString *, NSArray *) = ^(NSString *key, NSString *title, NSArray *signs) {
        if (title) add(key, NO, title, nil);
        OVLLayoutHideIf(key, player, shelves(), ^BOOL(OVLLayoutItem *i) {
            return i.isOutermost && (i.inPanel || i.scope == OVLScopePart) && [i mentions:signs];
        });
    };
    shelf(@"layout.about.places", @"Remove places shown in the video", @[@"yt_fill_star", @"yt_fill_experimental_star"]);
    shelf(@"layout.about.games", @"Remove games", @[@"yt_outline_gaming", @"yt_outline_experimental_gaming"]);
    shelf(@"layout.about.music", @"Remove songs used in the video", @[@"yt_outline_audio", @"yt_outline_experimental_audio"]);
    shelf(@"layout.about.quizzes", @"Remove quiz questions", @[@"post_base_wrapper_slim"]);
    shelf(@"layout.about.attributes", nil, @[@"cell_video_attribute"]);
}

static void addActions(void) {
    section(OVLPagePlayer, @"Buttons under the video");
    NSArray *bars = @[@"video_action_bar"]; // also matches the compact variant
    // key, title, on by default, template or accessibility names, icons
    NSArray<NSArray *> *buttons = @[
        @[@"layout.actions.like", @"Remove Like and Dislike", @NO, @[@"segmented_like_dislike_button", @"id.video.like.button", @"id.video.dislike.button"], @[]],
        @[@"layout.actions.share", @"Remove Share", @NO, @[@"id.video.share.button"], @[@"yt_outline_share"]],
        @[@"layout.actions.remix", @"Remove Remix", @NO, @[@"id.video.remix.button"], @[@"yt_outline_youtube_shorts_plus"]],
        @[@"layout.actions.download", @"Remove Download", @NO, @[@"download_button", @"id.ui.add_to.offline.button"], @[]],
        @[@"layout.actions.save", @"Remove Save", @NO, @[@"save_to_playlist_button", @"id.video.add_to.button"], @[]],
        @[@"layout.actions.clip", @"Remove Clip", @NO, @[@"clip_button"], @[@"yt_outline_scissors"]],
        @[@"layout.actions.thanks", @"Remove Thanks", @YES, @[@"super_thanks_button"], @[@"yt_outline_dollar_sign_heart"]],
        @[@"layout.actions.ask", @"Remove Ask", @NO, @[], @[@"yt_fill_spark"]],
        @[@"layout.actions.comments", @"Remove Comments", @NO, @[], @[@"yt_outline_message_bubble_right"]],
        @[@"layout.actions.hype", @"Remove Hype", @NO, @[], @[@"yt_outline_star_shooting"]],
        @[@"layout.actions.promote", @"Remove Promote", @NO, @[], @[@"yt_outline_megaphone"]],
        @[@"layout.actions.report", @"Remove Report", @NO, @[@"id.video.report.button"], @[@"yt_outline_flag"]],
        @[@"layout.actions.shop", @"Remove Shop", @YES, @[], @[@"yt_outline_bag"]],
        @[@"layout.actions.stopAds", @"Remove Stop ads", @YES, @[], @[@"yt_outline_slash_circle_left"]],
    ];
    NSMutableArray *keys = [NSMutableArray new];
    for (NSArray *b in buttons) {
        NSArray *names = b[3], *icons = b[4];
        [keys addObject:b[0]];
        add(b[0], [b[2] boolValue], b[1], nil);
        OVLLayoutHideIf(b[0], OVLSurfaceAny, nil, ^BOOL(OVLLayoutItem *i) {
            if (i.scope != OVLScopePart || ![i isWithin:bars]) return NO;
            return [i isNamed:names] || (icons.count && [i.identifier hasSuffix:@"button.eml"] && [i mentions:icons]);
        });
    }
    // With every button off, drop the bar itself so that its padding goes too.
    OVLLayoutHideIf(buttons[0][0], OVLSurfaceAny, bars, ^BOOL(OVLLayoutItem *i) {
        for (NSString *key in keys) if (!OVLBool(key)) return NO;
        return YES;
    });
    add(@"layout.actions.glow", NO, @"No glow on Like and Subscribe", @"Stops the animated outline when a creator asks for a like or subscription.");
    OVLLayoutHideIf(@"layout.actions.glow", OVLSurfaceAny, @[@"animated_button_border"], ^BOOL(OVLLayoutItem *i) { return [i isWithin:@[@"video_action_bar", @"compact_channel_bar"]]; });
}

static void addPlayerMenu(void) {
    section(OVLPagePlayer, @"Player menu");
    void (^entry)(NSString *, BOOL, NSString *, NSArray *) = ^(NSString *key, BOOL on, NSString *title, NSArray *icons) {
        add(key, on, title, nil);
        // Menus reach us either as sheet entries or as rendered templates. Shorts keep their full menu.
        OVLLayoutHideIf(key, OVLSurfaceWatch, nil, ^BOOL(OVLLayoutItem *i) {
            return (i.scope == OVLScopeMenu || [i.identifier containsString:@"overflow_menu_item"]) && [i mentions:icons];
        });
    };
    entry(@"layout.flyout.captions", NO, @"Remove Captions", @[@"closed_caption_", @"yt_outline_experimental_closed_captions_"]);
    entry(@"layout.flyout.quality", NO, @"Remove Quality", @[@"yt_outline_adjust_", @"yt_outline_experimental_adjust_"]);
    entry(@"layout.flyout.speed", NO, @"Remove Playback speed", @[@"yt_outline_play_arrow_half_circle_", @"yt_outline_experimental_play_circle_half_dashed_"]);
    entry(@"layout.flyout.audio", NO, @"Remove Audio track", @[@"yt_outline_person_radar_", @"yt_outline_experimental_person_radar_"]);
    entry(@"layout.flyout.loop", NO, @"Remove Loop video", @[@"yt_outline_arrow_repeat_1_", @"yt_outline_experimental_repeat1_"]);
    entry(@"layout.flyout.sleep", NO, @"Remove Sleep timer", @[@"yt_outline_moon_z_", @"yt_outline_experimental_sleep_timer_"]);
    entry(@"layout.flyout.volume", NO, @"Remove Stable volume", @[@"volume_stable_", @"yt_outline_experimental_stable_volume_"]);
    entry(@"layout.flyout.ambient", NO, @"Remove Ambient mode", @[@"yt_outline_screen_light_", @"yt_outline_experimental_ambient_mode_"]);
    entry(@"layout.flyout.lock", NO, @"Remove Lock screen", @[@"yt_outline_lock_", @"yt_outline_experimental_lock_"]);
    entry(@"layout.flyout.vr", NO, @"Remove Watch in VR", @[@"yt_outline_vr_", @"yt_outline_experimental_vr_"]);
    entry(@"layout.flyout.music", NO, @"Remove Listen with YouTube Music", @[@"yt_outline_youtube_music_", @"yt_outline_experimental_youtube_music_"]);
    entry(@"layout.flyout.more", NO, @"Remove More settings", @[@"yt_outline_gear_", @"yt_outline_experimental_gear_"]);
    entry(@"layout.flyout.help", YES, @"Remove Help and feedback", @[@"yt_outline_question_circle_", @"yt_outline_experimental_help_circle_"]);
    add(@"layout.flyout.qualityFooter", NO, @"Remove note below the quality list", nil);
    OVLLayoutHide(@"layout.flyout.qualityFooter", OVLSurfaceAny, @[@"quality_sheet_footer"]);
}

%ctor {
    addAds();
    addFeed();
    addChannel();
    addPlayer();
    addDescription();
    addActions();
    addPlayerMenu();
}
