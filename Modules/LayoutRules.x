// Settings and rules for feeds, channel pages, the area under the player and menus. Shorts are in LayoutShorts.x.
// Template, icon and accessibility names below are chosen by YouTube's servers. All of them are [unverified] on iPad:
// the headers describe classes, not server content. A name that is never sent makes its rule inert, nothing else.
#import "LayoutItem.h"

static NSString *gPage, *gSection;
static void section(NSString *page, NSString *title) { gPage = page; gSection = title; }
static POYOSetting *add(NSString *key, BOOL on, NSString *title, NSString *detail) { return POYOAddBool(key, on, gPage, gSection, title, detail); }

static NSArray<NSString *> *shelves(void) { return @[@"horizontal_video_shelf", @"horizontal_shelf", @"horizontal_tile_shelf"]; }

static void addAds(void) {
    section(POYOPageAds, @"Ads");
    NSString *key = @"layout.ads.general";
    add(key, YES, @"Remove ads in feeds", @"Sponsored entries in Home, search results and under videos.");
    POYOLayoutHide(key, POYOSurfaceAny, @[
        @"carousel_ad", @"_ad_with", @"_buttoned_layout", @"ads_video_with_context", @"banner_text_icon", @"brand_video_shelf",
        @"brand_video_singleton", @"brand_promo", @"carousel_footered_layout", @"carousel_headered_layout", @"compact_landscape_image_layout",
        @"composite_concurrent_carousel_layout", @"full_width_portrait_image_layout", @"full_width_square_image_carousel_layout",
        @"full_width_square_image_layout", @"hero_promo_image", @"image_button_group_layout", @"landscape_image_carousel_layout",
        @"landscape_image_wide_button_layout", @"primetime_promo", @"product_details", @"square_image_layout", @"text_search_ad",
        @"text_image_button_layout", @"text_image_no_button_layout", @"video_display_button_group_layout",
        @"video_display_carousel_button_group_layout", @"video_display_carousel_buttoned_short_dr_layout",
        @"video_display_full_buttoned_short_dr_layout", @"video_display_full_layout", @"watch_metadata_app_promo", @"shopping_timely_shelf"]);
    // Video ads reuse the ordinary video row. The app's own ad flags are [header]; the badge name is a fallback.
    POYOLayoutHideIf(key, POYOSurfaceAny, nil, ^BOOL(POYOLayoutItem *i) {
        return i.scope == POYOScopeRow && (i.isAd || [i mentions:@[@"feed_ad_metadata"]]);
    });

    add(@"layout.ads.paidLabel", YES, @"Remove sponsorship notice", @"The \u201CIncludes paid promotion\u201D notice over videos and Shorts.");
    POYOLayoutHide(@"layout.ads.paidLabel", POYOSurfaceAny, @[@"paid_content_overlay"]);
    POYOLayoutHideIf(@"layout.ads.paidLabel", POYOSurfaceAny, @[@"reel_player_disclosure", @"shorts_disclosures"], ^BOOL(POYOLayoutItem *i) {
        return [i isWithin:@[@"reel_channel_bar", @"reel_metapanel", @"reel_player_overlay"]];
    });

    add(@"layout.ads.premium", YES, @"Remove Premium offers", @"Banners and pop-ups that advertise YouTube Premium.");
    POYOLayoutHideIf(@"layout.ads.premium", POYOSurfaceAny, @[@"statement_banner"], ^BOOL(POYOLayoutItem *i) {
        return [i mentions:@[@"img/promos/growth/", @"SPunlimited"]]; // seasonal banners use the same template
    });

    section(POYOPageAds, @"Shopping");
    add(@"layout.ads.merchandise", YES, @"Remove merchandise", @"Product carousels under videos and on channel pages.");
    POYOLayoutHide(@"layout.ads.merchandise", POYOSurfaceAny, @[@"product_carousel", @"shopping_carousel"]);
    add(@"layout.ads.products", YES, @"Remove product links over the video", nil);
    POYOLayoutHide(@"layout.ads.products", POYOSurfaceAny, @[@"product_item", @"products_in_video", @"shopping_overlay"]);
    add(@"layout.ads.shoppingLinks", YES, @"Remove shopping links in descriptions", nil);
    POYOLayoutHide(@"layout.ads.shoppingLinks", POYOSurfaceAny, @[@"shopping_description_shelf"]);
    add(@"layout.ads.creatorStore", YES, @"Remove the creator\u2019s shop", @"The shelf of a creator's products under the player.");
    add(@"layout.ads.sponsorCards", YES, @"Remove creators' own sponsor cards", nil);
    POYOLayoutHide(@"layout.ads.sponsorCards", POYOSurfaceAny, @[@"cta_shelf_card"]);
}

// Albums are playlists whose ID starts with these letters.
static NSUInteger albumCount(POYOLayoutItem *item) {
    NSMutableSet *albums = [NSMutableSet new];
    NSCharacterSet *other = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_"].invertedSet;
    for (NSString *s in item.strings) {
        NSRange at = [s rangeOfString:@"OLAK5uy_"];
        if (at.location != NSNotFound) [albums addObject:[[s substringFromIndex:at.location] componentsSeparatedByCharactersInSet:other].firstObject];
    }
    return albums.count;
}

static void addFeed(void) {
    section(POYOPageFeed, @"Shelves");
    add(@"layout.feed.shelves", YES, @"Remove sideways shelves", @"Rows that scroll sideways in Home, Subscriptions and search, such as breaking news or topics.");
    add(@"layout.feed.playables", YES, @"Remove Playables", @"Mini games.");
    POYOLayoutHide(@"layout.feed.playables", POYOSurfaceAny, @[@"horizontal_gaming_shelf", @"mini_game_card"]);
    add(@"layout.feed.tickets", NO, @"Remove concert and event tickets", nil);
    // One template serves many shelves. A shelf with its own switch answers to that switch alone.
    NSDictionary<NSString *, NSArray *> *special = @{@"layout.feed.tickets": @[@"ticket_item"], @"layout.feed.playables": @[@"FEmini_app_destination"],
                                                     @"layout.ads.creatorStore": @[@"shopping_item_card"]};
    for (NSString *key in special) {
        NSArray *signs = special[key];
        POYOLayoutHideIf(key, POYOSurfaceAny, shelves(), ^BOOL(POYOLayoutItem *i) { return i.isOutermost && [i mentions:signs]; });
    }
    NSArray *allSigns = [special.allValues valueForKeyPath:@"@unionOfArrays.self"];
    POYOLayoutHideIf(@"layout.feed.shelves", POYOSurfaceHome | POYOSurfaceSubscriptions | POYOSurfaceSearch, shelves(), ^BOOL(POYOLayoutItem *i) {
        return i.isOutermost && !i.inPanel && ![i mentions:allSigns];
    });
    add(@"layout.feed.chipShelf", YES, @"Remove topic chip shelf", nil);
    POYOLayoutHide(@"layout.feed.chipShelf", POYOSurfaceAny, @[@"chips_shelf"]);
    add(@"layout.feed.images", YES, @"Remove image shelf in search", nil);
    POYOLayoutHide(@"layout.feed.images", POYOSurfaceAny, @[@"image_shelf"]);
    add(@"layout.feed.latestPosts", YES, @"Remove latest posts shelf", nil);
    POYOLayoutHide(@"layout.feed.latestPosts", POYOSurfaceAny, @[@"post_shelf"]);
    add(@"layout.feed.movies", YES, @"Remove films and TV", @"Films and programmes to rent or buy.");
    POYOLayoutHide(@"layout.feed.movies", POYOSurfaceAny, @[@"browsy_bar", @"compact_movie", @"compact_tvfilm_item", @"horizontal_movie_shelf", @"movie_and_show_upsell_card", @"offer_module_root"]);
    POYOLayoutHideIf(@"layout.feed.movies", POYOSurfaceAny, @[@"video_lockup_with_attachment"], ^BOOL(POYOLayoutItem *i) { return i.isOutermost && [i mentions:@[@"FEstorefront"]]; });
    add(@"layout.feed.subscribedChannels", NO, @"Remove channel strip in Subscriptions", nil);
    POYOLayoutHide(@"layout.feed.subscribedChannels", POYOSurfaceAny, @[@"subscriptions_channel_bar"]);

    section(POYOPageFeed, @"Entries");
    add(@"layout.feed.mixes", YES, @"Remove mixes", @"Endless playlists that YouTube builds around a video.");
    POYOLayoutHideIf(@"layout.feed.mixes", POYOSurfaceAny & ~POYOSurfaceLibrary, nil, ^BOOL(POYOLayoutItem *i) {
        if (i.scope != POYOScopeRow || i.inPanel || [i isNamed:shelves()] || [i isNamed:@[@"channel_profile", @"page_header"]]) return NO;
        return [i mentions:@[@"list=RD"]] && ![i mentions:@[@"cell_description_body"]]; // mix playlist IDs start with RD
    });
    add(@"layout.feed.posts", NO, @"Remove posts by channels", @"They stay visible on the channel's own page.");
    POYOLayoutHide(@"layout.feed.posts", POYOSurfaceAny & ~POYOSurfaceChannel, @[
        @"post_base_wrapper", @"text_post_root", @"images_post_root", @"images_post_slim", @"poll_post_root", @"videos_post_root",
        @"post_shelf_slim", @"videos_post_responsive_root", @"text_post_responsive_root", @"poll_post_responsive_root", @"shared_post_root"]);
    add(@"layout.feed.surveys", YES, @"Never ask for my opinion", nil);
    POYOLayoutHideIf(@"layout.feed.surveys", POYOSurfaceAny, @[@"in_feed_survey", @"slimline_survey", @"feed_nudge"], ^BOOL(POYOLayoutItem *i) { return YES; });
    add(@"layout.feed.notifyMe", YES, @"Remove \u201CNotify me\u201D button", @"Shown on upcoming videos.");
    POYOLayoutHideIf(@"layout.feed.notifyMe", POYOSurfaceAny, @[@"set_reminder_button"], ^BOOL(POYOLayoutItem *i) { return YES; });
    add(@"layout.feed.expandable", YES, @"Remove expandable details", @"The fold-out box below some videos in lists.");
    POYOLayoutHideIf(@"layout.feed.expandable", POYOSurfaceAny, @[@"inline_expander"], ^BOOL(POYOLayoutItem *i) { return YES; });
    add(@"layout.feed.labels", YES, @"Remove \u201CPeople also watched\u201D labels", nil);
    POYOLayoutHide(@"layout.feed.labels", POYOSurfaceAny, @[@"endorsement_header_footer"]);
    add(@"layout.feed.artistCards", NO, @"Remove artist profiles in search", nil);
    POYOLayoutHide(@"layout.feed.artistCards", POYOSurfaceAny, @[@"official_card"]);
    // Both kinds of result use the same native card. An artist's names several albums, an album's only itself [unverified].
    add(@"layout.feed.albums", NO, @"Remove album cards", @"Only the album cards that the app draws itself. YouTube does not send them to everyone.");
    POYOLayoutHideIf(@"layout.feed.albums", POYOSurfaceAny, @[@"native_album_shelf"], ^BOOL(POYOLayoutItem *i) { return YES; });
    POYOLayoutHideIf(@"layout.feed.albums", POYOSurfaceAny, @[@"native_watch_card"], ^BOOL(POYOLayoutItem *i) { return albumCount(i) == 1; });
    POYOLayoutHideIf(@"layout.feed.artistCards", POYOSurfaceSearch, @[@"native_watch_card"], ^BOOL(POYOLayoutItem *i) { return albumCount(i) > 1; });
    add(@"layout.feed.webResults", YES, @"Remove web results in search", nil);
    POYOLayoutHide(@"layout.feed.webResults", POYOSurfaceAny, @[@"web_link_panel", @"web_result_panel"]);
    add(@"layout.feed.banners", YES, @"Remove small banners", nil);
    POYOLayoutHide(@"layout.feed.banners", POYOSurfaceAny, @[@"compact_banner"]);
    add(@"layout.feed.spacers", YES, @"Remove spacers", @"Empty strips between sections.");
    POYOLayoutHide(@"layout.feed.spacers", POYOSurfaceAny, @[@"cell_divider"]);

    section(POYOPageFeed, @"Filter chips");
    NSArray *chips = @[@"chip_bar", @"chip_cloud"];
    add(@"layout.chips.feed", NO, @"Remove from Home and Subscriptions", nil);
    POYOLayoutHideIf(@"layout.chips.feed", POYOSurfaceHome | POYOSurfaceSubscriptions, chips, ^BOOL(POYOLayoutItem *i) { return i.isOutermost && !i.inPanel; });
    add(@"layout.chips.search", NO, @"Remove from search", nil);
    POYOLayoutHideIf(@"layout.chips.search", POYOSurfaceSearch, chips, ^BOOL(POYOLayoutItem *i) { return i.isOutermost; });
    add(@"layout.chips.related", NO, @"Remove from suggestions under a video", nil);
    // Comment sorting uses the same template, so only the list of suggestions is touched.
    POYOLayoutHideIf(@"layout.chips.related", POYOSurfaceWatch, chips, ^BOOL(POYOLayoutItem *i) { return i.scope == POYOScopeRow && !i.inPanel; });
    add(@"layout.chips.history", NO, @"Remove from History", nil);
    POYOLayoutHideIf(@"layout.chips.history", POYOSurfaceLibrary, chips, ^BOOL(POYOLayoutItem *i) { return i.isOutermost; });

    section(POYOPageFeed, @"Menu filter");
    add(@"layout.menu.filter", NO, @"Remove menu entries by name", @"Applies to the menus of videos in lists and to the player\u2019s menu.");
    POYOAddString(@"layout.menu.names", POYOKindString, @"", gPage, gSection, @"Entries to remove", @"One per line, written exactly as the menu shows them.").dependsOn = @"layout.menu.filter";
    POYOLayoutHideIf(@"layout.menu.filter", POYOSurfaceAny, nil, ^BOOL(POYOLayoutItem *i) {
        if (i.scope != POYOScopeMenu) return NO;
        for (NSString *name in POYOLines(@"layout.menu.names"))
            for (NSString *s in i.strings) if ([s caseInsensitiveCompare:name] == NSOrderedSame) return YES;
        return NO;
    });
}

static void addChannel(void) {
    section(POYOPageFeed, @"Channel pages");
    NSArray *header = @[@"channel_profile", @"page_header"];
    void (^button)(NSString *, NSArray *) = ^(NSString *key, NSArray *names) {
        POYOLayoutHideIf(key, POYOSurfaceAny, nil, ^BOOL(POYOLayoutItem *i) { return i.scope == POYOScopePart && [i isWithin:header] && [i isNamed:names]; });
    };
    add(@"layout.channel.community", YES, @"Remove Community button", nil);     button(@"layout.channel.community", @[@"community_button"]);
    add(@"layout.channel.store", YES, @"Remove Store button", nil);             button(@"layout.channel.store", @[@"header_store_button"]);
    add(@"layout.channel.join", NO, @"Remove Join button", nil);                button(@"layout.channel.join", @[@"sponsor_button"]);
    add(@"layout.channel.subscribe", NO, @"Remove Subscribe button", nil);      button(@"layout.channel.subscribe", @[@"subscribe_button"]);
    add(@"layout.channel.links", YES, @"Remove the first link in the header", nil);
    POYOLayoutHide(@"layout.channel.links", POYOSurfaceChannel | POYOSurfaceOther, @[@"attribution.eml"]);
    add(@"layout.channel.members", YES, @"Remove the wall of paying members", nil);
    POYOLayoutHide(@"layout.channel.members", POYOSurfaceAny, @[@"member_recognition_shelf"]);
    add(@"layout.channel.forYou", NO, @"Remove picks chosen \u201CFor you\u201D", nil);
    POYOLayoutHide(@"layout.channel.forYou", POYOSurfaceAny, @[@"mixed_content_shelf"]);
}

static void addPlayer(void) {
    section(POYOPagePlayer, @"Around the video");
    add(@"layout.player.channelBar", NO, @"Remove the channel row", @"The channel name and Subscribe button under the title.");
    POYOLayoutHide(@"layout.player.channelBar", POYOSurfaceAny, @[@"compact_channel_bar"]);
    add(@"layout.player.join", YES, @"Remove Join button", @"Has no effect while the whole channel bar is hidden.");
    POYOLayoutHideIf(@"layout.player.join", POYOSurfaceAny, @[@"button.eml"], ^BOOL(POYOLayoutItem *i) {
        return [i isWithin:@[@"compact_channel_bar"]] && ([i isNamed:@[@"sponsor_button"]] || [i mentions:@[@"sponsorships"]]);
    });
    // The player module owns the switches for these two; newer builds draw them as templates.
    POYOLayoutHide(@"overlay_hide_watermark", POYOSurfaceAny, @[@"featured_channel_watermark_overlay"]);
    POYOLayoutHide(@"overlay_hide_info_cards", POYOSurfaceAny, @[@"info_card_teaser_overlay"]);
    add(@"layout.player.title", NO, @"Remove title over the video", nil);
    POYOLayoutHide(@"layout.player.title", POYOSurfaceAny, @[@"player_overlay_video_heading"]);
    add(@"layout.player.titleBox", NO, @"Remove title below the video", @"The view count, the date and the way to the description are in the same box and go with it.");
    POYOLayoutHideIf(@"layout.player.titleBox", POYOSurfaceWatch, @[@"video_metadata.eml", @"video_metadata_inner.eml"], ^BOOL(POYOLayoutItem *i) {
        return i.scope == POYOScopeRow && !i.inPanel;
    });
    add(@"layout.player.related", NO, @"Remove suggestions below the video", @"Videos, playlists and Shorts listed under or beside the player.");
    NSArray *suggested = [POYOVideoRowNames() arrayByAddingObjectsFromArray:@[@"compact_playlist", @"lockup", @"shorts_shelf", @"inline_shorts", @"shorts_grid", @"shorts_video_cell"]];
    NSArray *chipRows = @[@"chip_bar", @"chip_cloud"];
    POYOLayoutHideIf(@"layout.player.related", POYOSurfaceWatch, nil, ^BOOL(POYOLayoutItem *i) {
        if (i.scope != POYOScopeRow || i.inPanel) return NO;
        return [i isNamed:suggested] || [i isNamed:chipRows] || ([i isNamed:shelves()] && [i mentions:suggested]);
    });
    add(@"layout.player.infoPanels", YES, @"Remove information panels", @"Notes about publishers and disputed topics.");
    POYOLayoutHide(@"layout.player.infoPanels", POYOSurfaceAny, @[@"publisher_transparency_panel", @"native_clarification"]);
    POYOLayoutHide(@"layout.player.infoPanels", POYOSurfaceAny & ~POYOSurfaceSearch, @[@"single_item_information_panel"]); // search uses it for ordinary answers
    add(@"layout.player.medical", YES, @"Remove health information", nil);
    POYOLayoutHide(@"layout.player.medical", POYOSurfaceAny, @[@"medical_panel"]);
    add(@"layout.player.emergency", YES, @"Remove crisis help boxes", @"Crisis and emergency contact information.");
    POYOLayoutHide(@"layout.player.emergency", POYOSurfaceAny, @[@"emergency_onebox"]);
    add(@"layout.player.fundraiser", NO, @"Remove fundraiser box", nil);
    POYOLayoutHide(@"layout.player.fundraiser", POYOSurfaceAny, @[@"donation_shelf"]);
    add(@"layout.player.chatReplay", NO, @"Remove access to the recorded chat", nil);
    POYOLayoutHide(@"layout.player.chatReplay", POYOSurfaceAny, @[@"live_chat_ep_entrypoint"]);
    add(@"layout.player.reactions", YES, @"Remove emoji reactions on the timeline", nil);
    POYOLayoutHide(@"layout.player.reactions", POYOSurfaceAny, @[@"emoji_control_panel", @"timed_reaction"]);
    add(@"layout.player.quickActions", NO, @"Remove actions in full screen", @"The row of buttons at the bottom of the full-screen player.");
    POYOLayoutHide(@"layout.player.quickActions", POYOSurfaceAny, @[@"quick_actions"]);
    add(@"layout.player.fullscreenRelated", NO, @"Remove related videos among those actions", nil);
    POYOLayoutHide(@"layout.player.fullscreenRelated", POYOSurfaceAny, @[@"fullscreen_related_videos"]);
    add(@"layout.player.membersNotice", YES, @"Remove guidelines for members", nil);
    POYOLayoutHide(@"layout.player.membersNotice", POYOSurfaceAny, @[@"sponsorships_comments_upsell"]);

    section(POYOPagePlayer, @"Comments");
    NSArray *preview = @[@"comments_entry_point_teaser", @"comments_entry_point_simplebox"];
    add(@"layout.comments.all", NO, @"Remove all comments", nil);
    add(@"layout.comments.home", NO, @"Remove comments under videos in Home", nil);
    NSArray *comments = @[@"video_metadata_carousel", @"_comments", @"comments_entry_point"];
    POYOLayoutHideIf(@"layout.comments.all", POYOSurfaceAny, comments, ^BOOL(POYOLayoutItem *i) { return ![i isNamed:@[@"sponsorships_comments"]] && !i.isProtected; });
    POYOLayoutHideIf(@"layout.comments.home", POYOSurfaceAny, comments, ^BOOL(POYOLayoutItem *i) { return !i.isOutermost && [i isWithin:@[@"video_lockup_with_attachment"]]; });
    add(@"layout.comments.preview", NO, @"Remove comment preview", @"Leaves the entry to the comments in place.");
    POYOLayoutHide(@"layout.comments.preview", POYOSurfaceAny, preview);
    POYOLayoutHideIf(@"layout.comments.preview", POYOSurfaceAny, @[@"carousel_item"], ^BOOL(POYOLayoutItem *i) { return [i isWithin:@[@"video_metadata_carousel"]]; });
    add(@"layout.comments.summary", NO, @"Remove AI summary of comments", nil);
    POYOLayoutHideIf(@"layout.comments.summary", POYOSurfaceWatch | POYOSurfaceShorts, @[@"chip_bar"], ^BOOL(POYOLayoutItem *i) { return [i mentions:@[@"yt_fill_spark_"]]; });
    add(@"layout.comments.chatSummary", NO, @"Remove AI summary of live chat", nil);
    POYOLayoutHide(@"layout.comments.chatSummary", POYOSurfaceAny, @[@"live_chat_summary_banner"]);
    add(@"layout.comments.channelRules", YES, @"Remove the channel\u2019s rules", nil);
    POYOLayoutHide(@"layout.comments.channelRules", POYOSurfaceAny, @[@"channel_guidelines_entry_banner"]);
    add(@"layout.comments.communityRules", YES, @"Remove YouTube\u2019s rules reminder", nil);
    POYOLayoutHide(@"layout.comments.communityRules", POYOSurfaceAny, @[@"community_guidelines"]);
    add(@"layout.comments.members", NO, @"Remove \u201CComments by members\u201D", nil);
    POYOLayoutHide(@"layout.comments.members", POYOSurfaceAny, @[@"sponsorships_comments_header", @"sponsorships_comments_footer"]);
    add(@"layout.comments.createShort", YES, @"Remove \u201CCreate a Short\u201D button", nil);
    POYOLayoutHide(@"layout.comments.createShort", POYOSurfaceAny, @[@"composer_short_creation_button"]);
    add(@"layout.comments.composerButtons", NO, @"Remove emoji and timestamp buttons", @"In the box for writing a comment.");
    POYOLayoutHideIf(@"layout.comments.composerButtons", POYOSurfaceAny, @[@"id.comment.emoji.button", @"emoji_button"], ^BOOL(POYOLayoutItem *i) {
        // The second name is a general one, so there it takes a composer around it.
        return i.scope == POYOScopePart && ([i.accessID isEqualToString:@"id.comment.emoji.button"] || [i isWithin:@[@"composer"]]);
    });
    add(@"layout.comments.thanks", YES, @"Remove Thanks button", nil);
    POYOLayoutHideIf(@"layout.comments.thanks", POYOSurfaceAny, @[@"super_thanks_button"], ^BOOL(POYOLayoutItem *i) { return ![i isWithin:@[@"video_action_bar"]] && !i.isProtected; });
}

static void addDescription(void) {
    section(POYOPagePlayer, @"Description");
    // Some of these templates are also used in the library and on playlist pages, where they must stay.
    POYOSurface player = POYOSurfaceWatch | POYOSurfaceShorts;
    void (^simple)(NSString *, BOOL, NSString *, NSArray *) = ^(NSString *key, BOOL on, NSString *title, NSArray *names) {
        add(key, on, title, nil);
        POYOLayoutHide(key, player, names);
    };
    simple(@"layout.about.summary", NO, @"Remove AI summary of the video", @[@"expandable_metadata", @"video_summary"]);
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
    for (NSString *key in cards) POYOLayoutHideIf(key, player, cards[key], ^BOOL(POYOLayoutItem *i) { return [i isWithin:@[@"infocards_section"]]; });

    void (^bySign)(NSString *, BOOL, NSString *, NSArray *, NSArray *) = ^(NSString *key, BOOL on, NSString *title, NSArray *names, NSArray *signs) {
        if (title) add(key, on, title, nil);
        POYOLayoutHideIf(key, player, names, ^BOOL(POYOLayoutItem *i) { return i.isOutermost && [i mentions:signs]; });
    };
    simple(@"layout.about.explore", YES, @"Remove course and podcast sections", @[@"playlist_section"]);
    bySign(@"layout.about.course", NO, @"Remove \u201CExplore this course\u201D only", @[@"playlist_section"], @[@"yt_outline_creator_academy", @"yt_outline_experimental_graduation_cap"]);
    bySign(@"layout.about.podcast", NO, @"Remove \u201CExplore the podcast\u201D only", @[@"playlist_section"], @[@"FEpodcasts_destination"]);
    bySign(@"layout.about.chapters", YES, @"Remove the chapter list", @[@"macro_markers_carousel"], @[@"chapters_horizontal_shelf", @"auto-chapters", @"description-chapters"]);
    bySign(@"layout.about.concepts", NO, @"Remove explained terms", @[@"macro_markers_carousel"], @[@"learning_concept_macro_markers_carousel_shelf", @"learning-concept"]);

    // These sections are plain sideways shelves, told apart by the icon in their heading.
    void (^shelf)(NSString *, NSString *, NSArray *) = ^(NSString *key, NSString *title, NSArray *signs) {
        if (title) add(key, NO, title, nil);
        POYOLayoutHideIf(key, player, shelves(), ^BOOL(POYOLayoutItem *i) {
            return i.isOutermost && (i.inPanel || i.scope == POYOScopePart) && [i mentions:signs];
        });
    };
    shelf(@"layout.about.places", @"Remove places shown in the video", @[@"yt_fill_star", @"yt_fill_experimental_star"]);
    shelf(@"layout.about.games", @"Remove games", @[@"yt_outline_gaming", @"yt_outline_experimental_gaming"]);
    shelf(@"layout.about.music", @"Remove songs used in the video", @[@"yt_outline_audio", @"yt_outline_experimental_audio"]);
    shelf(@"layout.about.quizzes", @"Remove quiz questions", @[@"post_base_wrapper_slim"]);
    shelf(@"layout.about.attributes", nil, @[@"cell_video_attribute"]);
}

static void addActions(void) {
    section(POYOPagePlayer, @"Buttons under the video");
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
        POYOLayoutHideIf(b[0], POYOSurfaceAny, nil, ^BOOL(POYOLayoutItem *i) {
            if (i.scope != POYOScopePart || ![i isWithin:bars]) return NO;
            return [i isNamed:names] || (icons.count && [i.identifier hasSuffix:@"button.eml"] && [i mentions:icons]);
        });
    }
    // With every button off, drop the bar itself so that its padding goes too.
    POYOLayoutHideIf(buttons[0][0], POYOSurfaceAny, bars, ^BOOL(POYOLayoutItem *i) {
        for (NSString *key in keys) if (!POYOBool(key)) return NO;
        return YES;
    });
    add(@"layout.actions.glow", NO, @"No glow on Like and Subscribe", @"Stops the animated outline when a creator asks for a like or subscription.");
    POYOLayoutHideIf(@"layout.actions.glow", POYOSurfaceAny, @[@"animated_button_border"], ^BOOL(POYOLayoutItem *i) { return [i isWithin:@[@"video_action_bar", @"compact_channel_bar"]]; });
}

static void addPlayerMenu(void) {
    section(POYOPagePlayer, @"Player menu");
    void (^entry)(NSString *, BOOL, NSString *, NSArray *) = ^(NSString *key, BOOL on, NSString *title, NSArray *signs) {
        add(key, on, title, nil);
        // An entry is known by its icon or by the name the app gives it, which starts with menu_item_ [21.51.1].
        // Menus reach us either as sheet entries or as rendered templates. Shorts keep their full menu.
        NSString *name = [signs.lastObject hasPrefix:@"menu_item_"] ? signs.lastObject : nil;
        POYOLayoutHideIf(key, POYOSurfaceWatch, nil, ^BOOL(POYOLayoutItem *i) {
            if (i.scope != POYOScopeMenu && ![i.identifier containsString:@"overflow_menu_item"]) return NO;
            // Its own name settles it: "More settings" may contain the names and icons of everything it opens.
            if (name && [i.asset hasPrefix:@"menu_item_"]) return [i.asset hasPrefix:name];
            return [i mentions:signs];
        });
    };
    entry(@"layout.flyout.captions", NO, @"Remove Captions", @[@"closed_caption_", @"yt_outline_experimental_closed_captions_", @"menu_item_captions"]);
    entry(@"layout.flyout.quality", NO, @"Remove Quality", @[@"yt_outline_adjust_", @"yt_outline_experimental_adjust_", @"menu_item_video_quality"]);
    entry(@"layout.flyout.speed", NO, @"Remove Playback speed", @[@"yt_outline_play_arrow_half_circle_", @"yt_outline_experimental_play_circle_half_dashed_", @"yt_outline_experimental_speedometer_", @"menu_item_playback_speed"]);
    entry(@"layout.flyout.audio", NO, @"Remove Audio track", @[@"yt_outline_person_radar_", @"yt_outline_experimental_person_radar_", @"menu_item_audio_track"]);
    entry(@"layout.flyout.loop", NO, @"Remove Loop video", @[@"yt_outline_arrow_repeat_1_", @"yt_outline_experimental_repeat1_", @"menu_item_single_video_playback_loop"]);
    entry(@"layout.flyout.sleep", NO, @"Remove Sleep timer", @[@"yt_outline_moon_z_", @"yt_outline_experimental_sleep_timer_", @"menu_item_sleep_timer"]);
    entry(@"layout.flyout.volume", NO, @"Remove Stable volume", @[@"volume_stable_", @"yt_outline_experimental_stable_volume_", @"menu_item_stable_volume"]);
    entry(@"layout.flyout.ambient", NO, @"Remove Ambient mode", @[@"yt_outline_screen_light_", @"yt_outline_experimental_ambient_mode_", @"menu_item_cinematic_lighting"]);
    entry(@"layout.flyout.lock", NO, @"Remove Lock screen", @[@"yt_outline_lock_", @"yt_outline_experimental_lock_", @"menu_item_lock_mode"]);
    entry(@"layout.flyout.vr", NO, @"Remove Watch in VR", @[@"yt_outline_vr_", @"yt_outline_experimental_vr_"]);
    entry(@"layout.flyout.music", NO, @"Remove Listen with YouTube Music", @[@"yt_outline_youtube_music_", @"yt_outline_experimental_youtube_music_"]);
    entry(@"layout.flyout.more", NO, @"Remove More settings", @[@"yt_outline_gear_", @"yt_outline_experimental_gear_", @"menu_item_additional_settings"]);
    entry(@"layout.flyout.help", YES, @"Remove Help and feedback", @[@"yt_outline_question_circle_", @"yt_outline_experimental_help_circle_"]);
    add(@"layout.flyout.qualityFooter", NO, @"Remove note below the quality list", nil);
    POYOLayoutHide(@"layout.flyout.qualityFooter", POYOSurfaceAny, @[@"quality_sheet_footer"]);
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
