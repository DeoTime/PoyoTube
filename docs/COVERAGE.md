# Coverage

This compares PoyoTube with every setting ReVanced has for YouTube on Android (its source at GitLab mirror commit 015fe10). It was made by going through ReVanced's settings one by one and looking for the matching code here. The target is YouTube 21.51.1 on an iPad.

**Nothing here has run on an iPad yet.** "Confirmed" below means that the app contains the class and method the code attaches to. It does not mean that anyone has seen the feature work.

## Counts

| Status | Settings | Meaning |
|---|---|---|
| Confirmed hook | 214 | Present. The class and method exist in 21.51.1, or the feature only needs Apple's own functions or PoyoTube's own code. |
| Server name | 150 | Present and the filter it goes through has a confirmed hook. It finds its target by a component, icon or text name that YouTube's servers send, and only a device test can show whether an iPad gets that name. |
| Partly | 15 | Present with a limit, which the notes give. |
| Not applicable | 14 | Makes no sense on an iPad. The notes say why. |
| Missing | 0 | Not built. |
| **Total** | **393** | 382 current settings and 11 old ones that ReVanced only keeps to convert stored values. |

Of the 150 that depend on a server name, 112 use at least one name that occurs in the app's own files and 36 use only names that do not. The second group is more likely to do nothing: the names were learned from Android. The other 2 go by an address or an ID, not by a component name.

Every PoyoTube setting in these tables is read by code outside the place where it is declared. A name that never arrives makes a switch do nothing and has no other effect.

## Settings

ReVanced's names are shown without their `revanced_` prefix. PoyoTube stores its own under `poyotube.`.

### Video

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `advanced_video_quality_menu` | `quality_full_menu` | Confirmed hook | Opens PoyoTube's own full list instead of the short menu. |
| `disable_hdr_video` | `codec_disable_hdr` | Confirmed hook | Removes HDR versions from the list of streams. |
| `force_avc_codec` | `codec_force_h264` | Confirmed hook | H.264 usually ends at 1080p, so higher qualities disappear. |
| `force_original_audio` | `audio_original` | Confirmed hook |  |
| `hide_premium_video_quality` | `quality_hide_premium` | Confirmed hook |  |
| `video_quality_default_wifi` | `video_quality_wifi` | Confirmed hook | The two numbers that mark a choice as the user's own are a guess until a device test. |
| `video_quality_default_mobile` | `video_quality_cellular` | Confirmed hook | As above. Only matters on an iPad with mobile data. |
| `remember_video_quality_last_selected` | `video_quality_remember` | Confirmed hook |  |
| `shorts_quality_default_wifi` | `shorts_quality_wifi` | Confirmed hook | Same guess about the two numbers. |
| `shorts_quality_default_mobile` | `shorts_quality_cellular` | Confirmed hook | Same guess about the two numbers. |
| `remember_shorts_quality_last_selected` | `shorts_quality_remember` | Confirmed hook |  |
| `remember_video_quality_last_selected_toast` | `quality_remember_toast` | Confirmed hook |  |

### Speed

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `speed_tap_and_hold` | `hold_speed` | Confirmed hook | PoyoTube's own gesture on the player. |
| `remember_playback_speed_last_selected` | `speed_remember` | Confirmed hook |  |
| `remember_playback_speed_last_selected_toast` | `speed_remember_toast` | Confirmed hook |  |
| `playback_speed_default` | `speed_default` | Confirmed hook |  |
| `custom_speed_menu` | `speed_menu` | Confirmed hook | One setting chooses between a panel, a plain list and the app's own menu. |
| `restore_old_speed_menu` | `speed_menu` | Confirmed hook | The "list" choice. |
| `custom_playback_speeds` | `speed_list` | Confirmed hook | From 0.05 to 8 times. |

### Ads

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `hide_creator_store_shelf` | `layout.ads.creatorStore` | Server name | Name seen in the app. |
| `hide_end_screen_store_banner` | `overlay_hide_shop_cards` | Server name | The hook is confirmed. A shop card is recognised by the address of its picture, which the server picks. |
| `hide_fullscreen_ads` | `layout.ads.fullscreen` | Confirmed hook |  |
| `hide_player_popup_ads` | `layout.ads.panels` | Server name | The hook is confirmed. The panels are recognised by names from the server. Name seen in the app. |
| `hide_general_ads` | `layout.ads.general` | Server name | Also uses the app's own mark for ads, which is the more reliable half. Most of the listed names come from Android. Name seen in the app. |
| `hide_merchandise_banners` | `layout.ads.merchandise` | Server name | Name seen in the app. |
| `hide_paid_promotion_label` | `layout.ads.paidLabel` | Server name | Native in previews and the miniplayer, a server template in the main player. Name seen in the app. |
| `hide_self_sponsor_ads` | `layout.ads.sponsorCards` | Server name | Name not seen in the app. |
| `hide_shopping_links` | `layout.ads.shoppingLinks` | Server name | Name not seen in the app. |
| `hide_video_ads` | `layout.ads.video` | Confirmed hook | Also takes ads out of the sequence of Shorts. |
| `hide_view_products_banner` | `layout.ads.products` | Server name | Name seen in the app. |
| `hide_youtube_premium_promotions` | `layout.ads.premium` | Confirmed hook | Pop-ups. Seasonal banners in feeds depend on a server name as well. |

### Feed

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `hide_album_cards` | `layout.feed.albums` | Partly | Only the album cards that the app draws itself, which not everyone gets. |
| `hide_artist_cards` | `layout.feed.artistCards` | Server name | Name not seen in the app. |
| `hide_chips_shelf` | `layout.feed.chipShelf` | Server name | Name seen in the app. |
| `hide_community_posts` | `layout.feed.posts` | Server name | Posts stay on the channel's own page. Name not seen in the app. |
| `hide_compact_banner` | `layout.feed.banners` | Server name | Name not seen in the app. |
| `hide_doodles` | `layout.feed.doodles` | Confirmed hook |  |
| `hide_expandable_card` | `layout.feed.expandable` | Server name | Name seen in the app. |
| `hide_feed_flyout_menu` | `layout.menu.filter` | Confirmed hook |  |
| `hide_feed_flyout_menu_filter_strings` | `layout.menu.names` | Confirmed hook | Matches the visible text, so the names have to be in the app's language. |
| `hide_filter_bar_feed_in_feed` | `layout.chips.feed` | Confirmed hook |  |
| `hide_filter_bar_feed_in_history` | `layout.chips.history` | Server name | Name seen in the app. |
| `hide_filter_bar_feed_in_related_videos` | `layout.chips.related` | Server name | Name seen in the app. |
| `hide_filter_bar_feed_in_search` | `layout.chips.search` | Confirmed hook |  |
| `hide_floating_microphone_button` | `layout.search.microphone` | Confirmed hook |  |
| `hide_horizontal_shelves` | `layout.feed.shelves` | Server name | Name seen in the app. |
| `hide_image_shelf` | `layout.feed.images` | Server name | Name not seen in the app. |
| `hide_latest_posts` | `layout.feed.latestPosts` | Server name | Name not seen in the app. |
| `hide_latest_videos_button` | `layout.feed.newVideosPill` | Confirmed hook |  |
| `hide_mix_playlists` | `layout.feed.mixes` | Server name | Recognised by the start of the playlist ID inside the row. |
| `hide_movies_section` | `layout.feed.movies` | Server name | Name not seen in the app. |
| `hide_notify_me_button` | `layout.feed.notifyMe` | Server name | Name seen in the app. |
| `hide_playables` | `layout.feed.playables` | Server name | Name seen in the app. |
| `hide_show_more_button` | `layout.search.showMore` | Confirmed hook |  |
| `hide_subscribed_channels_bar` | `layout.feed.subscribedChannels` | Confirmed hook |  |
| `hide_surveys` | `layout.feed.surveys` | Confirmed hook | Surveys drawn as feed rows depend on server names as well. |
| `hide_ticket_shelf` | `layout.feed.tickets` | Server name | Name not seen in the app. |
| `hide_upload_time` | `layout.feed.uploadTime` | Server name | The text hook is confirmed. Which rows it applies to depends on row names. Name seen in the app. |
| `hide_video_recommendation_labels` | `layout.feed.labels` | Server name | Name seen in the app. |
| `hide_view_count` | `layout.feed.viewCount` | Server name | The text hook is confirmed. Which rows it applies to depends on row names. Name seen in the app. |
| `hide_web_search_results` | `layout.feed.webResults` | Server name | Name not seen in the app. |
| `hide_you_may_like_section` | `layout.search.ideas` | Confirmed hook |  |
| `hide_visual_spacer` | `layout.feed.spacers` | Server name | Name seen in the app. |

### Alternative thumbnails

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `alt_thumbnail_home` | `thumbnails.style.home` | Confirmed hook |  |
| `alt_thumbnail_subscription` | `thumbnails.style.subscriptions` | Confirmed hook |  |
| `alt_thumbnail_library` | `thumbnails.style.library` | Confirmed hook |  |
| `alt_thumbnail_player` | `thumbnails.style.player` | Confirmed hook |  |
| `alt_thumbnail_search` | `thumbnails.style.search` | Confirmed hook |  |
| `alt_thumbnail_dearrow_api_url` | `thumbnails.dearrow_server` | Confirmed hook |  |
| `alt_thumbnail_dearrow_connection_toast` | `thumbnails.error_notice` | Confirmed hook |  |
| `alt_thumbnail_stills_time` | `thumbnails.still_time` | Confirmed hook |  |
| `alt_thumbnail_stills_fast` | `thumbnails.stills_fast` | Confirmed hook |  |

### Hide keyword content

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `hide_keyword_content_home` | `layout.keywords.home` | Server name | Needs the names of video rows. Name seen in the app. |
| `hide_keyword_content_subscriptions` | `layout.keywords.subscriptions` | Server name | Needs the names of video rows. Name seen in the app. |
| `hide_keyword_content_search` | `layout.keywords.search` | Server name | Needs the names of video rows. Name seen in the app. |
| `hide_keyword_content_phrases` | `layout.keywords.phrases` | Server name | The list the three switches above use. Name seen in the app. |

### Channel page

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `hide_channel_tab` | `layout.channel.tabs.on` | Confirmed hook |  |
| `hide_channel_tab_filter_strings` | `layout.channel.tabs.names` | Confirmed hook | Matches the visible tab names. |
| `hide_community_button` | `layout.channel.community` | Server name | Name not seen in the app. |
| `hide_for_you_shelf` | `layout.channel.forYou` | Server name | Name not seen in the app. |
| `hide_join_button` | `layout.channel.join` | Server name | Name seen in the app. |
| `hide_links_preview` | `layout.channel.links` | Server name | Name seen in the app. |
| `hide_members_shelf` | `layout.channel.members` | Server name | Name seen in the app. |
| `hide_store_button` | `layout.channel.store` | Server name | Name not seen in the app. |
| `hide_subscribe_button_in_channel_page` | `layout.channel.subscribe` | Server name | Name seen in the app. |

### Player

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `copy_video_url` | `button_copy` | Confirmed hook |  |
| `copy_video_url_timestamp` | `button_copy_time` | Confirmed hook |  |
| `disable_auto_captions` | `player_no_auto_captions` | Confirmed hook |  |
| `disable_chapter_skip_double_tap` | `double_tap_no_chapters` | Confirmed hook |  |
| `disable_haptic_feedback_chapters` | - | Not applicable | An iPad has no vibration motor. |
| `disable_haptic_feedback_precise_seeking` | - | Not applicable | An iPad has no vibration motor. |
| `disable_haptic_feedback_seek_undo` | - | Not applicable | An iPad has no vibration motor. |
| `disable_haptic_feedback_tap_and_hold` | - | Not applicable | An iPad has no vibration motor. |
| `disable_haptic_feedback_zoom` | - | Not applicable | An iPad has no vibration motor. |
| `disable_player_popup_panels` | `player_no_auto_panels` | Confirmed hook | A panel that YouTube delivers already open is not caught. |
| `disable_fullscreen_ambient_mode` | `player_no_fullscreen_glow` | Confirmed hook |  |
| `disable_rolling_number_animations` | `player_no_rolling_numbers` | Confirmed hook |  |
| `exit_fullscreen` | `player_exit_fullscreen` | Confirmed hook | Goes by the shape of the window, not the way the iPad is held. |
| `hide_autoplay_button` | `overlay_hide_autoplay` | Confirmed hook |  |
| `hide_autoplay_preview` | `overlay_hide_autoplay_preview` | Confirmed hook |  |
| `hide_captions_button` | `overlay_hide_captions` | Confirmed hook |  |
| `hide_cast_button` | `overlay_hide_cast` | Confirmed hook |  |
| `hide_collapse_button` | `overlay_hide_collapse` | Confirmed hook |  |
| `hide_channel_bar` | `layout.player.channelBar` | Server name | Name seen in the app. |
| `hide_channel_watermark` | `overlay_hide_watermark` | Confirmed hook |  |
| `hide_crowdfunding_box` | `layout.player.fundraiser` | Server name | The app's own version of the box has a confirmed hook. Name not seen in the app. |
| `hide_emergency_box` | `layout.player.emergency` | Server name | Name not seen in the app. |
| `hide_end_screen_cards` | `overlay_hide_end_cards` | Confirmed hook |  |
| `end_screen_suggested_video` | `overlay_hide_next_preview`, `overlay_next_autoplay_keeps` | Confirmed hook |  |
| `hide_fullscreen_button` | `overlay_hide_fullscreen` | Confirmed hook |  |
| `hide_info_cards` | `overlay_hide_info_cards` | Confirmed hook |  |
| `hide_info_panels` | `layout.player.infoPanels` | Server name | Name not seen in the app. |
| `hide_join_membership_button` | `layout.player.join` | Server name | Name seen in the app. |
| `hide_live_chat_replay_button` | `layout.player.chatReplay` | Server name | Name not seen in the app. |
| `hide_medical_panels` | `layout.player.medical` | Server name | Name not seen in the app. |
| `hide_player_control_buttons_background` | `overlay_hide_button_glass` | Confirmed hook | Play, previous and next. |
| `hide_player_previous_next_buttons` | `overlay_hide_prev_next` | Confirmed hook |  |
| `hide_quick_actions` | `layout.player.quickActions` | Confirmed hook |  |
| `hide_related_videos_overlay` | `overlay_hide_related` | Confirmed hook |  |
| `hide_related_videos` | `layout.player.fullscreenRelated` | Server name | Name not seen in the app. |
| `hide_subscribers_community_guidelines` | `layout.player.membersNotice` | Server name | Name not seen in the app. |
| `hide_timed_reactions` | `layout.player.reactions` | Server name | The animation the app draws itself has a confirmed hook. Name seen in the app. |
| `hide_video_title` | `layout.player.title` | Confirmed hook |  |
| `open_videos_fullscreen_portrait` | `player_open_fullscreen` | Confirmed hook |  |
| `playback_speed_dialog_button` | `button_speed` | Confirmed hook |  |
| `video_quality_dialog_button` | `button_quality` | Confirmed hook |  |
| `player_overlay_opacity` | `overlay_opacity` | Confirmed hook |  |

### Miniplayer

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `miniplayer_type` | `miniplayer_style` | Partly | 21.51.1 has only one miniplayer, so the choice is that one or none. |
| `miniplayer_disable_drag_and_drop` | `miniplayer_no_drag` | Confirmed hook |  |
| `miniplayer_disable_horizontal_drag` | `miniplayer_no_horizontal_drag` | Confirmed hook |  |
| `miniplayer_disable_rounded_corners` | `miniplayer_square` | Confirmed hook |  |
| `miniplayer_double_tap_action` | `miniplayer_resize` | Confirmed hook | Covers pinching too. |
| `miniplayer_hide_overlay_buttons` | `miniplayer_hide_close`, `miniplayer_hide_play` | Confirmed hook |  |
| `miniplayer_hide_subtext` | `miniplayer_hide_subtext` | Confirmed hook | Text that arrives as one piece with the title stays. |
| `miniplayer_hide_rewind_forward` | `miniplayer_hide_next` | Partly | The iPad miniplayer has no rewind or forward buttons. This hides its next and replay button. |
| `miniplayer_width_dip` | `miniplayer_size` | Confirmed hook | Sets the starting size. |
| `miniplayer_opacity` | `miniplayer_opacity` | Partly | Changes only the circles behind the buttons. There is no larger overlay to fade. |

### External downloader

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `external_downloader` | `button_open` | Confirmed hook | Hands the link to another app. PoyoTube downloads nothing itself. |
| `external_downloader_action_button` | `button_open_replaces_download` | Confirmed hook |  |
| `external_downloader_name` | `button_open_scheme` | Confirmed hook | A URL scheme instead of an Android package name. |

### Comments

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `hide_comments_ai_chat_summary` | `layout.comments.chatSummary` | Server name | Name not seen in the app. |
| `hide_comments_ai_summary` | `layout.comments.summary` | Server name | Name seen in the app. |
| `hide_comments_by_members_header` | `layout.comments.members` | Server name | Name not seen in the app. |
| `hide_comments_channel_guidelines` | `layout.comments.channelRules` | Server name | Name not seen in the app. |
| `hide_comments_community_guidelines` | `layout.comments.communityRules` | Server name | Name seen in the app. |
| `hide_comments_create_a_short_button` | `layout.comments.createShort` | Server name | Name not seen in the app. |
| `hide_comments_preview_comment` | `layout.comments.preview` | Server name | Name seen in the app. |
| `hide_comments_emoji_and_timestamp_buttons` | `layout.comments.composerButtons` | Confirmed hook |  |
| `hide_comments_section` | `layout.comments.all` | Server name | Name seen in the app. |
| `hide_comments_section_in_home_feed` | `layout.comments.home` | Server name | Name seen in the app. |
| `hide_comments_thanks_button` | `layout.comments.thanks` | Server name | Name not seen in the app. |

### Description

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `hide_ai_generated_video_summary_section` | `layout.about.summary` | Server name | Name seen in the app. |
| `hide_ask_section` | `layout.about.ask` | Server name | Name not seen in the app. |
| `hide_attributes_section` | `layout.about.attributes` | Server name | Name seen in the app. |
| `hide_chapters_section` | `layout.about.chapters` | Server name | Name seen in the app. |
| `hide_course_progress_section` | `layout.about.courseProgress` | Server name | Name not seen in the app. |
| `hide_explore_section` | `layout.about.explore` | Server name | Name not seen in the app. |
| `hide_explore_course_section` | `layout.about.course` | Server name | Name not seen in the app. |
| `hide_explore_podcast_section` | `layout.about.podcast` | Server name | Name not seen in the app. |
| `hide_featured_places_section` | `layout.about.places` | Server name | Name seen in the app. |
| `hide_gaming_section` | `layout.about.games` | Server name | Name seen in the app. |
| `hide_how_this_was_made_section` | `layout.about.howMade` | Server name | Name not seen in the app. |
| `hide_hype_points` | `layout.about.hype` | Server name | Name seen in the app. |
| `hide_info_cards_section` | `layout.about.infoCards` | Server name | Name seen in the app. |
| `hide_featured_links_section` | `layout.about.featuredLinks` | Server name | Name seen in the app. |
| `hide_featured_videos_section` | `layout.about.featuredVideos` | Server name | Name seen in the app. |
| `hide_subscribe_button` | `layout.about.subscribe` | Server name | Name seen in the app. |
| `hide_key_concepts_section` | `layout.about.concepts` | Server name | Name seen in the app. |
| `hide_music_section` | `layout.about.music` | Server name | Name seen in the app. |
| `hide_transcript_section` | `layout.about.transcript` | Server name | Name not seen in the app. |
| `hide_quizzes_section` | `layout.about.quizzes` | Server name | Name not seen in the app. |

### Action buttons

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `disable_like_subscribe_glow` | `layout.actions.glow` | Server name | Name seen in the app. |
| `hide_ask_button` | `layout.actions.ask` | Server name | Name seen in the app. |
| `hide_clip_button` | `layout.actions.clip` | Server name | Name seen in the app. |
| `hide_comments_button` | `layout.actions.comments` | Server name | Name seen in the app. |
| `hide_download_button` | `layout.actions.download` | Server name | Name seen in the app. |
| `hide_hype_button` | `layout.actions.hype` | Server name | Name seen in the app. |
| `hide_like_dislike_button` | `layout.actions.like` | Server name | Name seen in the app. |
| `hide_promote_button` | `layout.actions.promote` | Server name | Name seen in the app. |
| `hide_remix_button` | `layout.actions.remix` | Server name | Name seen in the app. |
| `hide_report_button` | `layout.actions.report` | Server name | Name seen in the app. |
| `hide_save_button` | `layout.actions.save` | Server name | Name seen in the app. |
| `hide_share_button` | `layout.actions.share` | Server name | Name seen in the app. |
| `hide_shop_button` | `layout.actions.shop` | Server name | Name seen in the app. |
| `hide_stop_ads_button` | `layout.actions.stopAds` | Server name | Name seen in the app. |
| `hide_thanks_button` | `layout.actions.thanks` | Server name | Name seen in the app. |

### Player flyout menu items

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `hide_player_flyout_additional_settings` | `layout.flyout.more` | Server name | Name seen in the app. |
| `hide_player_flyout_ambient_mode` | `layout.flyout.ambient` | Server name | Name seen in the app. |
| `hide_player_flyout_audio_track` | `layout.flyout.audio` | Server name | Name seen in the app. |
| `hide_player_flyout_captions` | `layout.flyout.captions` | Server name | Name seen in the app. |
| `hide_player_flyout_help` | `layout.flyout.help` | Server name | Name seen in the app. |
| `hide_player_flyout_listen_with_youtube_music` | `layout.flyout.music` | Server name | Name seen in the app. |
| `hide_player_flyout_lock_screen` | `layout.flyout.lock` | Server name | Name seen in the app. |
| `hide_player_flyout_loop_video` | `layout.flyout.loop` | Server name | Name seen in the app. |
| `hide_player_flyout_sleep_timer` | `layout.flyout.sleep` | Server name | Name seen in the app. |
| `hide_player_flyout_speed` | `layout.flyout.speed` | Server name | Name seen in the app. |
| `hide_player_flyout_stable_volume` | `layout.flyout.volume` | Server name | Name seen in the app. |
| `hide_player_flyout_video_quality_footer` | `layout.flyout.qualityFooter` | Server name | Name seen in the app. |
| `hide_player_flyout_video_quality` | `layout.flyout.quality` | Server name | Name seen in the app. |
| `hide_player_flyout_watch_in_vr` | `layout.flyout.vr` | Server name | Name seen in the app. |

### General layout

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `restore_old_settings_menus` | `settings_flat` | Confirmed hook | One plain list. Pages YouTube has removed do not come back. |
| `change_form_factor` | `layout_override` | Partly | Phone and Tablet change the app itself. Car only asks the server for its car lists, and it may ignore that from an iPad. |
| `bypass_image_region_restrictions` | `thumbnails.swap_host` | Confirmed hook |  |
| `gradient_loading_screen` | `loading_gradient` | Confirmed hook |  |
| `splash_screen_animation_style` | `launch_animation`, `launch_grey` | Partly | Automatic, short, long or off, not Android's list of styles. Black and white uses a filter that Apple does not document. |
| `header_logo` | `header_logo`, `header_text`, `header_image` | Confirmed hook | ReVanced's own logos are not included. Any text or picture can be used instead. |
| `disable_sign_in_to_tv_popup` | `tv_no_sign_in_prompt` | Confirmed hook |  |
| `remove_viewer_discretion_dialog` | `player_skip_discretion` | Confirmed hook | Does not get around age limits. |
| `spoof_app_version` | `version_override_on` | Confirmed hook | Whether an older look comes back is up to the server. |
| `change_start_page` | `start_page` | Confirmed hook |  |
| `change_start_page_always` | `start_page_always` | Confirmed hook |  |
| `spoof_app_version_target` | `version_override` | Confirmed hook |  |

### Navigation buttons

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `hide_home_button` | `nav_hide_home` | Confirmed hook |  |
| `hide_create_button` | `nav_hide_create` | Confirmed hook |  |
| `hide_shorts_button` | `nav_hide_shorts` | Confirmed hook |  |
| `hide_subscriptions_button` | `nav_hide_subscriptions` | Confirmed hook |  |
| `hide_navigation_button_labels` | `nav_hide_labels` | Confirmed hook | VoiceOver still reads the names. |
| `narrow_navigation_buttons` | `nav_gather` | Partly | Works on the full-width bar only. No effect while the iPad shows the tabs at the side or in a floating bar. |
| `hide_notifications_button` | `nav_hide_notifications` | Confirmed hook |  |
| `switch_create_with_notifications_button` | `nav_create_to_notifications` | Confirmed hook |  |
| `navigation_bar_animations` | `nav_animate` | Confirmed hook | PoyoTube's own bounce, not YouTube's animated icons. |
| `disable_translucent_status_bar` | `topbar_solid` | Confirmed hook | iPadOS has no status bar background, so this makes the app's top bar solid. |
| `disable_translucent_navigation_bar_light` | `nav_opaque_light` | Confirmed hook |  |
| `disable_translucent_navigation_bar_dark` | `nav_opaque_dark` | Confirmed hook |  |

### Toolbar

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `hide_toolbar_create_button` | `topbar_hide_create` | Confirmed hook |  |
| `hide_toolbar_notification_button` | `topbar_hide_notifications` | Confirmed hook |  |
| `hide_toolbar_search_button` | `topbar_hide_search` | Confirmed hook |  |
| `wide_searchbar` | `topbar_wide_search` | Confirmed hook | Only in windows at least 600 points wide. |

### Shorts

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `disable_resuming_shorts_player` | `shorts_no_resume` | Confirmed hook |  |
| `shorts_disable_background_playback` | `shorts_no_background` | Confirmed hook |  |
| `shorts_player_type` | `shorts_player` | Confirmed hook | The Shorts tab itself does not change. |
| `hide_shorts_ai_button` | `layout.shorts.ai` | Server name | Name seen in the app. |
| `hide_shorts_auto_dubbed_label` | `layout.shorts.dubbed` | Server name | Name seen in the app. |
| `hide_shorts_channel` | `layout.shorts.channel` | Server name | Name seen in the app. |
| `hide_shorts_channel_bar` | `layout.shorts.channelBar` | Server name | Name seen in the app. |
| `hide_shorts_comments_button` | `layout.shorts.comments` | Server name | Name seen in the app. |
| `hide_shorts_dislike_button` | `layout.shorts.dislike` | Server name | Name seen in the app. |
| `hide_shorts_full_video_link_label` | `layout.shorts.fullVideo` | Server name | Name not seen in the app. |
| `hide_shorts_effect_button` | `layout.shorts.effect` | Server name | Name not seen in the app. |
| `hide_shorts_green_screen_button` | `layout.shorts.greenScreen` | Server name | Name not seen in the app. |
| `hide_shorts_new_posts_button` | `layout.shorts.newPosts` | Server name | Name seen in the app. |
| `hide_shorts_hashtag_button` | `layout.shorts.hashtag` | Server name | Name seen in the app. |
| `hide_shorts_history` | `layout.shorts.history` | Server name | Name seen in the app. |
| `hide_shorts_home` | `layout.shorts.home` | Server name | Name seen in the app. |
| `hide_shorts_info_panel` | `layout.shorts.infoPanel` | Server name | Name seen in the app. |
| `hide_shorts_join_button` | `layout.shorts.join` | Server name | Name seen in the app. |
| `hide_shorts_like_button` | `layout.shorts.like` | Server name | Name seen in the app. |
| `hide_shorts_like_fountain` | `layout.shorts.fountain` | Server name | Name seen in the app. |
| `hide_shorts_live_preview` | `layout.shorts.live` | Confirmed hook |  |
| `hide_shorts_location_label` | `layout.shorts.location` | Server name | Name seen in the app. |
| `hide_shorts_navigation_bar` | `layout.shorts.tabBar` | Confirmed hook | The Shorts tab keeps its bar. |
| `hide_shorts_paused_overlay_buttons` | `layout.shorts.paused` | Confirmed hook |  |
| `hide_shorts_preview_comment` | `layout.shorts.commentPreview` | Server name | Name seen in the app. |
| `hide_shorts_remix_button` | `layout.shorts.remix` | Server name | Name seen in the app. |
| `hide_shorts_save_sound_button` | `layout.shorts.saveMusic` | Server name | Name seen in the app. |
| `hide_shorts_search` | `layout.shorts.search` | Server name | Name seen in the app. |
| `hide_shorts_search_suggestions` | `layout.shorts.searches` | Server name | Name seen in the app. |
| `hide_shorts_share_button` | `layout.shorts.share` | Server name | Name seen in the app. |
| `hide_shorts_shop_button` | `layout.shorts.shop` | Server name | Name seen in the app. |
| `hide_shorts_sound_button` | `layout.shorts.sound` | Server name | Name seen in the app. |
| `hide_shorts_sound_metadata_label` | `layout.shorts.soundLabel` | Server name | Name seen in the app. |
| `hide_shorts_stickers` | `layout.shorts.stickers` | Confirmed hook |  |
| `hide_shorts_subscribe_button` | `layout.shorts.subscribe` | Server name | Name seen in the app. |
| `hide_shorts_subscriptions` | `layout.shorts.subscriptions` | Server name | Name seen in the app. |
| `hide_shorts_super_thanks_button` | `layout.shorts.superThanks` | Server name | Name seen in the app. |
| `hide_shorts_tagged_products` | `layout.shorts.products` | Server name | Name seen in the app. |
| `hide_shorts_upcoming_button` | `layout.shorts.upcoming` | Server name | Name seen in the app. |
| `hide_shorts_use_sound_button` | `layout.shorts.useSound` | Server name | Name seen in the app. |
| `hide_shorts_use_template_button` | `layout.shorts.template` | Server name | Name seen in the app. |
| `hide_shorts_video_description` | `layout.shorts.description` | Server name | Name seen in the app. |
| `hide_shorts_video_title` | `layout.shorts.title` | Server name | Name seen in the app. |
| `shorts_autoplay` | `shorts_autoplay` | Confirmed hook |  |
| `shorts_autoplay_background` | `shorts_autoplay_background` | Confirmed hook |  |

### Seekbar

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `disable_precise_seeking_gesture` | `player_no_fine_scrubber` | Confirmed hook |  |
| `hide_seekbar` | `overlay_hide_seekbar` | Confirmed hook |  |
| `hide_seekbar_thumbnail` | `thumbnail_hide_progress` | Confirmed hook | Thumbnails sent as templates depend on a server name as well. |
| `fullscreen_large_seekbar` | `player_large_bar` | Partly | Makes the iPad's own bar thicker. Android's large bar does not exist in the iPad app. |
| `hide_timestamp` | `overlay_hide_time` | Confirmed hook |  |
| `slide_to_seek` | `hold_slide_seek` | Confirmed hook |  |
| `tap_to_seek` | `tap_to_seek` | Confirmed hook |  |
| `seekbar_custom_color` | `seekbar_color_on` | Confirmed hook | Also changes other things drawn in the same red. |
| `seekbar_custom_color_primary` | `seekbar_color` | Confirmed hook |  |
| `seekbar_custom_color_accent` | `seekbar_color_end` | Confirmed hook |  |

### Miscellaneous

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `announcements` | `updates_check` | Partly | Tells about new PoyoTube versions only, and can install them when the copy came from your own signer. There is no news service. |
| `announcement_last_id` | `updates.seen` (stored value) | Confirmed hook | Bookkeeping, not a switch. |
| `loop_video` | `player_loop` | Confirmed hook |  |
| `loop_video_button` | `button_loop` | Confirmed hook |  |
| `pause_on_audio_interrupt` | `playback_pause_on_prompt` | Confirmed hook |  |
| `bypass_url_redirects` | `links_skip_redirect` | Confirmed hook |  |
| `external_browser` | `links_external` | Confirmed hook | Google sign-in stays in the app. |
| `spoof_device_dimensions` | `quality_above_screen` | Partly | Tells the player that the picture covers up to 4K, so Automatic can go above the screen's own resolution. It does not add qualities that YouTube does not offer for a video. |
| `spoof_video_streams_client_type` | - | Not applicable | Belongs to the Android replacement for video streams, see below. |
| `spoof_video_streams_av1` | - | Not applicable | Belongs to the Android replacement for video streams, see below. |

### Swipe controls

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `swipe_change_video` | `swipe_change_video` | Confirmed hook |  |
| `swipe_brightness` | `swipe_brightness` | Confirmed hook |  |
| `swipe_volume` | `swipe_volume` | Confirmed hook |  |
| `swipe_press_to_engage` | `swipe_press_first` | Confirmed hook |  |
| `swipe_haptic_feedback` | - | Not applicable | An iPad has no vibration motor. |
| `swipe_threshold` | `swipe_threshold` | Confirmed hook |  |
| `swipe_volume_sensitivity` | `swipe_volume_sensitivity` | Confirmed hook |  |
| `swipe_overlay_style` | `swipe_hud_style` | Confirmed hook |  |
| `swipe_text_overlay_size` | `swipe_hud_text_size` | Confirmed hook |  |
| `swipe_overlay_background_opacity` | `swipe_hud_opacity` | Confirmed hook |  |
| `swipe_overlay_progress_brightness_color` | `swipe_brightness_color` | Confirmed hook | Without its own transparency. |
| `swipe_overlay_progress_volume_color` | `swipe_volume_color` | Confirmed hook | Without its own transparency. |
| `swipe_overlay_timeout` | `swipe_hud_timeout` | Confirmed hook |  |
| `swipe_save_and_restore_brightness` | `swipe_brightness_restore` | Confirmed hook |  |
| `swipe_brightness_value` | `state.fullscreenBrightness` (stored value) | Confirmed hook | Bookkeeping, not a switch. |
| `swipe_lowest_value_enable_auto_brightness` | `swipe_brightness_auto` | Partly | Apps cannot turn on Auto-Brightness. The lowest position gives back the brightness the iPad had before. |

### ReturnYoutubeDislike

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `ryd_enabled` | `dislikes.enabled` | Server name | Text hooks and vote hooks are confirmed. The like button is found by its name. Name seen in the app. |
| `ryd_user_id` | `dislikes.user` (stored value) | Confirmed hook | Random ID, not a switch. |
| `ryd_shorts` | `dislikes.shorts` | Server name | Name seen in the app. |
| `ryd_dislike_percentage` | `dislikes.percent` | Server name | Name seen in the app. |
| `ryd_compact_layout` | `dislikes.compact` | Server name | Name seen in the app. |
| `ryd_estimated_like` | `dislikes.estimate_likes` | Server name | Name seen in the app. |
| `ryd_toast_on_connection_error` | `dislikes.error_notice` | Confirmed hook |  |

### SponsorBlock

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `sb_enabled` | `segments.enabled` | Confirmed hook |  |
| `sb_private_user_id_Do_Not_Share` | `segments.user` (stored value) | Confirmed hook | Shown and changed under Tools. Never part of an exported settings file. |
| `sb_create_new_segment_step` | `segments.step_ms` | Confirmed hook |  |
| `sb_voting_button` | `segments.vote_button` | Confirmed hook |  |
| `sb_create_new_segment` | `segments.create_button` | Confirmed hook |  |
| `sb_square_layout` | `segments.square` | Confirmed hook |  |
| `sb_compact_skip_button` | `segments.compact` | Confirmed hook |  |
| `sb_auto_hide_skip_button` | `segments.autohide` | Confirmed hook |  |
| `sb_auto_hide_skip_button_duration` | `segments.autohide_seconds` | Confirmed hook |  |
| `sb_toast_on_skip` | `segments.notice` | Confirmed hook |  |
| `sb_toast_on_skip_duration` | `segments.notice_seconds` | Confirmed hook |  |
| `sb_toast_on_connection_error` | `segments.error_notice` | Confirmed hook |  |
| `sb_track_skip_count` | `segments.report_views` | Confirmed hook |  |
| `sb_min_segment_duration` | `segments.min_length` | Confirmed hook |  |
| `sb_video_length_without_segments` | `segments.length_without` | Confirmed hook |  |
| `sb_api_url` | `segments.server` | Confirmed hook |  |
| `sb_user_is_vip` | `segments.moderator` (stored value) | Confirmed hook | Bookkeeping, not a switch. |
| `sb_local_time_saved_number_segments` | `segments.count` (stored value) | Confirmed hook | Shown under Tools. |
| `sb_local_time_saved_milliseconds` | `segments.seconds` (stored value) | Confirmed hook | Shown under Tools. |
| `sb_last_vip_check` | `segments.moderator` (stored value) | Confirmed hook | Kept together with the answer. |
| `sb_hide_export_warning` | - | Not applicable | Remembers that a warning was dismissed. PoyoTube always shows its note about the private ID, so there is nothing to remember. |
| `sb_seen_guidelines` | `segments.guidelines` (stored value) | Confirmed hook | Bookkeeping, not a switch. |
| `sb_unsubmitted` | built in | Confirmed hook | The kind used for a segment being made. It is fixed in ReVanced too. |
| `sb_unsubmitted_color` | built in | Confirmed hook | Fixed colour of that kind. |
| `sb_sponsor` | `segments.mode.sponsor` | Confirmed hook |  |
| `sb_sponsor_color` | `segments.color.sponsor` | Confirmed hook |  |
| `sb_selfpromo` | `segments.mode.selfpromo` | Confirmed hook |  |
| `sb_selfpromo_color` | `segments.color.selfpromo` | Confirmed hook |  |
| `sb_interaction` | `segments.mode.interaction` | Confirmed hook |  |
| `sb_interaction_color` | `segments.color.interaction` | Confirmed hook |  |
| `sb_highlight` | `segments.mode.poi_highlight` | Confirmed hook |  |
| `sb_highlight_color` | `segments.color.poi_highlight` | Confirmed hook |  |
| `sb_hook` | `segments.mode.hook` | Confirmed hook |  |
| `sb_hook_color` | `segments.color.hook` | Confirmed hook |  |
| `sb_intro` | `segments.mode.intro` | Confirmed hook |  |
| `sb_intro_color` | `segments.color.intro` | Confirmed hook |  |
| `sb_outro` | `segments.mode.outro` | Confirmed hook |  |
| `sb_outro_color` | `segments.color.outro` | Confirmed hook |  |
| `sb_preview` | `segments.mode.preview` | Confirmed hook |  |
| `sb_preview_color` | `segments.color.preview` | Confirmed hook |  |
| `sb_filler` | `segments.mode.filler` | Confirmed hook |  |
| `sb_filler_color` | `segments.color.filler` | Confirmed hook |  |
| `sb_music_offtopic` | `segments.mode.music_offtopic` | Confirmed hook |  |
| `sb_music_offtopic_color` | `segments.color.music_offtopic` | Confirmed hook |  |

### Custom filter

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `custom_filter` | `layout.custom.on` | Confirmed hook |  |
| `custom_filter_strings` | `layout.custom.rules` | Confirmed hook | Has its own, simpler way of writing rules. |

### Debugging

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `debug_protocolbuffer` | `debug_components` | Partly | Lists component names and their text, not the raw data. |
| `debug` | `debug_log` | Confirmed hook |  |
| `debug_stacktrace` | `debug_stack` | Confirmed hook |  |
| `debug_toast_on_error` | `debug_toast` | Confirmed hook |  |
| `disabled_feature_flags` | `flags_blocked` | Confirmed hook | The list is emptied by itself after two failed launches. |

### PoyoTube and app

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `check_environment_warnings_issued` | - | Not applicable | Counts warnings about how the Android app was patched. There is no such check here. |
| `language` | no setting | Partly | A row opens the iPadOS page where YouTube's language is chosen. PoyoTube's own pages are in English only. |
| `show_menu_icons` | `settings_icons` | Confirmed hook |  |
| `settings_disable_bold_icons` | `settings_bold_icons` | Confirmed hook | The other way round: bold is off until you want it. |
| `settings_search_history` | `settings_search_history` | Confirmed hook |  |
| `settings_search_entries` | `search.recent` (stored value) | Confirmed hook | The remembered searches. |
| `last_time_app_was_launched` | - | Not applicable | Only used by ReVanced's own Android start-up checks. |
| `gms_core_check_updates` | - | Not applicable | GmsCore replaces Google services on Android. The iPad app signs in without it. |
| `spoof_video_streams` | - | Not applicable | ReVanced changes stream clients on Android. PoyoTube uses [in-app playback recovery](#playback-recovery) on iPad. |
| `spoof_video_streams_stats_for_nerds` | - | Not applicable | Shows which replacement stream is used. There is none. |
| `sanitize_sharing_links` | `share_strip_tracking` | Confirmed hook |  |
| `replace_music_with_youtube` | `share_music_as_youtube` | Confirmed hook |  |
| `check_watch_history_domain_name` | `history_check` | Confirmed hook |  |
| `custom_branding_icon` | `tools/make_ipa.py --icon` | Partly | Chosen while packaging, not inside the app. |
| `custom_branding_name` | `tools/make_ipa.py --name` | Partly | Chosen while packaging, not inside the app. |

### Old values

| ReVanced setting | PoyoTube setting | Status | Notes |
|---|---|---|---|
| `seekbar_custom_color_value` | `seekbar_color` | Confirmed hook |  |
| `sb_sponsor_opacity` | `segments.opacity.sponsor` | Confirmed hook |  |
| `sb_selfpromo_opacity` | `segments.opacity.selfpromo` | Confirmed hook |  |
| `sb_interaction_opacity` | `segments.opacity.interaction` | Confirmed hook |  |
| `sb_highlight_opacity` | `segments.opacity.poi_highlight` | Confirmed hook |  |
| `sb_hook_opacity` | `segments.opacity.hook` | Confirmed hook |  |
| `sb_intro_opacity` | `segments.opacity.intro` | Confirmed hook |  |
| `sb_outro_opacity` | `segments.opacity.outro` | Confirmed hook |  |
| `sb_preview_opacity` | `segments.opacity.preview` | Confirmed hook |  |
| `sb_filler_opacity` | `segments.opacity.filler` | Confirmed hook |  |
| `sb_music_offtopic_opacity` | `segments.opacity.music_offtopic` | Confirmed hook |  |

## Patches without a setting

These are parts of ReVanced that have no switch in its settings, or that are chosen while patching. They are not in the counts above.

| ReVanced patch or option | PoyoTube | Status | Notes |
|---|---|---|---|
| Background playback | `playback_background`, `playback_pip`, `button_pip` | Confirmed hook | Includes Picture in Picture. |
| More lengths for double tap to seek | `double_tap_seconds` | Confirmed hook | |
| Theme: dark and light background colours | `theme_dark`, `theme_dark_color`, `theme_light`, `theme_light_color` | Confirmed hook | |
| Custom header logo | `header_image` | Confirmed hook | A picture chosen in the settings. |
| Custom branding: own icon and app name | `tools/make_ipa.py --icon`, `--name` | Partly | While packaging only. |
| Hide the Shorts widget | `tools/make_ipa.py --drop-extensions` | Partly | Removes every widget and the other extensions, not only the Shorts button. |
| Hide the Shorts app shortcut | `home_menu_hide_shorts` | Confirmed hook | Removes Shorts from the menu that opens when the app's icon is held. |
| Import and export of settings | Rows in PoyoTube's settings | Confirmed hook | PoyoTube's own code. |
| Export and clear the log | Diagnostics | Confirmed hook | PoyoTube's own code. |
| GmsCore support | - | Not applicable | Replaces Google services on Android. |
| Fixes for the back gesture, content provider, playback speed and scrolling | - | Not applicable | Repair faults of the patched Android app. |
| Checks of the patching environment and app version | - | Not applicable | About Android patching. Diagnostics shows the app version and which hooks were found. |
| Client and user agent spoofing | - | Not applicable | Part of the replacement for Android video streams. |
| Licence check and crash report removal | - | Not applicable | For Android libraries. |
| Shared groundwork: component filter, player state, video ID, navigation and image hooks | `LayoutEngine.x`, `LayoutSurface.x`, `PlayerCore.x`, `Thumbnails.x` | Confirmed hook | Written for the iPad app. No switch of its own. |

## Only in PoyoTube

- Order of the tabs (`nav_tab_order`).
- Player shortcuts for a hardware keyboard (`keys_on`, `keys_seek_seconds`), and Option-S to skip a segment.
- Removing the title box and the suggestions below a video (`layout.player.titleBox`, `layout.player.related`).
- Holding three fingers to open PoyoTube's settings (`shell_hold_to_open`).

## Playback recovery

In **Player → Playback recovery → When playback stops**, Automatic first tries to refresh the native player’s playback data or use YouTube’s own Tap to retry action. If neither is available, the retry fails again right away or playback stalls for 12 seconds, PoyoTube opens [YouTube’s embedded player](https://developers.google.com/youtube/player_parameters) over the watch page near the saved time. You can skip the native retry, use only the retry, or turn off automatic recovery.

Each interruption gets one native attempt. Another becomes available after playback resumes, the video advances at least 10 seconds beyond the cutoff and 12 seconds have passed since the attempt. **Diagnostics → Playback errors** records which action ran and why the backup opened. The native methods vary between YouTube versions, so a single “changed” line in the hook list can be normal.

The **Open backup player** button in the video controls also works before a cutoff. Tap Done to return to the watch page. The backup has its own YouTube controls and an isolated web session. Some videos require sign-in or disallow embedding. PoyoTube’s native player settings don’t apply inside the embed.

Automatic recovery is for ordinary on-screen videos that have started playing. It skips Shorts, ads, live streams, previews, casting and Picture in Picture. Changing videos cancels a pending retry. **Diagnostics → Playback errors** keeps the last 48 playback messages in memory until you clear them or quit. The update server does not receive them.

## Known problems and open questions

- **No device test.** Layout, timing and crashes can only be found on an iPad.
- **Names from Android.** Rows marked "Name not seen in the app" may do nothing. To find the right names, turn on the detailed log and "Log page contents", open the page and look in Diagnostics. A name found that way can be used at once in a rule of your own (`layout.custom.rules`).
- **Text filters depend on the language.** The menu filter and the channel tab filter compare visible text.
- **Feeds are read while they load.** If a feed freezes or scrolls badly, look at `Modules/LayoutEngine.x` first.
- **The version number in a copy you build yourself.** A release knows its own number. A copy built with plain `make package` calls itself 0.1.0, so every release looks new to it.
- **Older app versions.** Some hooks are for classes that 21.51.1 no longer has. They are skipped there. Other versions of the app have not been compared.
- **Outside services can fail.** Dislike counts, segments and DeArrow thumbnails come from community projects.
