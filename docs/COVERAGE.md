# Feature coverage

Compared with the behaviour of ReVanced's YouTube patches (GitLab mirror, commit 015fe10). **Nothing here has run on an iPad yet.**

- **Class in public headers**: the hooked class and method appear in YouTubeHeader. The effect is still untested.
- **Unconfirmed**: depends on a method or component name that the headers do not confirm. If it is wrong, the switch does nothing.

## Layout and filters

| Feature | Settings | Status |
|---|---|---|
| Component filter engine (litho filter): rows | - | Class in public headers |
| Component filter engine: nested components | - | Class in public headers |
| Component filter engine: menus and action sheets | - | Unconfirmed |
| Navigation state / player type (current surface) | - | Unconfirmed |
| custom_filter, custom_filter_strings (own simpler syntax: name, or name + content) | `layout.custom.on`, `layout.custom.rules` | Class in public headers |
| hide_general_ads | `layout.ads.general` | Class in public headers |
| hide_video_ads (includes Shorts ads) | `layout.ads.video` | Unconfirmed |
| hide_fullscreen_ads | `layout.ads.fullscreen` | Unconfirmed |
| hide_player_popup_ads | `layout.ads.panels` | Class in public headers |
| hide_youtube_premium_promotions | `layout.ads.premium` | Unconfirmed |
| hide_paid_promotion_label | `layout.ads.paidLabel` | Unconfirmed |
| hide_merchandise_banners | `layout.ads.merchandise` | Unconfirmed |
| hide_view_products_banner | `layout.ads.products` | Unconfirmed |
| hide_shopping_links | `layout.ads.shoppingLinks` | Unconfirmed |
| hide_creator_store_shelf | `layout.ads.creatorStore` | Unconfirmed |
| hide_self_sponsor_ads | `layout.ads.sponsorCards` | Unconfirmed |
| hide_horizontal_shelves | `layout.feed.shelves` | Unconfirmed |
| hide_playables | `layout.feed.playables` | Unconfirmed |
| hide_ticket_shelf | `layout.feed.tickets` | Unconfirmed |
| hide_chips_shelf | `layout.feed.chipShelf` | Unconfirmed |
| hide_image_shelf | `layout.feed.images` | Unconfirmed |
| hide_latest_posts | `layout.feed.latestPosts` | Unconfirmed |
| hide_movies_section | `layout.feed.movies` | Unconfirmed |
| hide_subscribed_channels_bar | `layout.feed.subscribedChannels` | Unconfirmed |
| hide_mix_playlists | `layout.feed.mixes` | Unconfirmed |
| hide_community_posts | `layout.feed.posts` | Unconfirmed |
| hide_surveys | `layout.feed.surveys` | Unconfirmed |
| hide_notify_me_button | `layout.feed.notifyMe` | Unconfirmed |
| hide_expandable_card | `layout.feed.expandable` | Unconfirmed |
| hide_video_recommendation_labels | `layout.feed.labels` | Unconfirmed |
| hide_artist_cards | `layout.feed.artistCards` | Unconfirmed |
| hide_web_search_results | `layout.feed.webResults` | Unconfirmed |
| hide_compact_banner | `layout.feed.banners` | Unconfirmed |
| hide_visual_spacer | `layout.feed.spacers` | Unconfirmed |
| hide_view_count, hide_upload_time | `layout.feed.viewCount`, `layout.feed.uploadTime` | Class in public headers |
| hide_filter_bar_feed_in_feed, _in_search | `layout.chips.feed`, `layout.chips.search` | Unconfirmed |
| hide_filter_bar_feed_in_related_videos, _in_history | `layout.chips.related`, `layout.chips.history` | Unconfirmed |
| hide_feed_flyout_menu, hide_feed_flyout_menu_filter_strings | `layout.menu.filter`, `layout.menu.names` | Unconfirmed |
| hide_keyword_content_home, _subscriptions, _search, _phrases (whole-word quotes, too-broad detection) | `layout.keywords.home`, `layout.keywords.subscriptions`, `layout.keywords.search`, `layout.keywords.phrases` | Unconfirmed |
| Channel page: hide_community_button, hide_store_button, hide_join_button, hide_subscribe_button_in_channel_page, hide_links_preview, hide_members_shelf, hide_for_you_shelf | `layout.channel.community`, `layout.channel.store`, `layout.channel.join`, `layout.channel.subscribe`, `layout.channel.links`, `layout.channel.members`, `layout.channel.forYou` | Unconfirmed |
| hide_channel_bar, hide_join_membership_button | `layout.player.channelBar`, `layout.player.join` | Unconfirmed |
| hide_channel_watermark, hide_info_cards (template form only) | `overlay_hide_watermark`, `overlay_hide_info_cards` | Unconfirmed |
| hide_video_title | `layout.player.title` | Unconfirmed |
| hide_info_panels, hide_medical_panels, hide_emergency_box, hide_crowdfunding_box | `layout.player.infoPanels`, `layout.player.medical`, `layout.player.emergency`, `layout.player.fundraiser` | Unconfirmed |
| hide_live_chat_replay_button, hide_timed_reactions, hide_subscribers_community_guidelines | `layout.player.chatReplay`, `layout.player.reactions`, `layout.player.membersNotice` | Unconfirmed |
| hide_quick_actions | `layout.player.quickActions` | Class in public headers |
| hide_related_videos (in quick actions) | `layout.player.fullscreenRelated` | Unconfirmed |
| Comments: hide_comments_section, _section_in_home_feed, _preview_comment, _ai_summary, _ai_chat_summary, _channel_guidelines, _community_guidelines, _by_members_header, _create_a_short_button, _thanks_button | `layout.comments.all`, `layout.comments.home`, `layout.comments.preview`, `layout.comments.summary`, `layout.comments.chatSummary`, `layout.comments.channelRules`, `layout.comments.communityRules`, `layout.comments.members`, `layout.comments.createShort`, `layout.comments.thanks` | Unconfirmed |
| Description: ai_generated_video_summary, ask, attributes, course_progress, how_this_was_made, hype_points, transcript, info_cards_section, featured_links, featured_videos, subscribe_button | `layout.about.summary`, `layout.about.ask`, `layout.about.attributes`, `layout.about.courseProgress`, `layout.about.howMade`, `layout.about.hype`, `layout.about.transcript`, `layout.about.infoCards`, `layout.about.featuredLinks`, `layout.about.featuredVideos`, `layout.about.subscribe` | Unconfirmed |
| Description: explore, explore_course, explore_podcast, chapters, key_concepts, featured_places, gaming, music, quizzes | `layout.about.explore`, `layout.about.course`, `layout.about.podcast`, `layout.about.chapters`, `layout.about.concepts`, `layout.about.places`, `layout.about.games`, `layout.about.music`, `layout.about.quizzes` | Unconfirmed |
| Video action buttons: like_dislike, share, remix, download, save, clip, thanks, ask, comments, hype, promote, report, shop, stop_ads | `layout.actions.like`, `layout.actions.share`, `layout.actions.remix`, `layout.actions.download`, `layout.actions.save`, `layout.actions.clip`, `layout.actions.thanks`, `layout.actions.ask`, `layout.actions.comments`, `layout.actions.hype`, `layout.actions.promote`, `layout.actions.report`, `layout.actions.shop`, `layout.actions.stopAds` | Unconfirmed |
| disable_like_subscribe_glow | `layout.actions.glow` | Unconfirmed |
| Player flyout: captions, video_quality, speed, audio_track, loop_video, sleep_timer, stable_volume, ambient_mode, lock_screen, watch_in_vr, listen_with_youtube_music, additional_settings, help, video_quality_footer | `layout.flyout.captions`, `layout.flyout.quality`, `layout.flyout.speed`, `layout.flyout.audio`, `layout.flyout.loop`, `layout.flyout.sleep`, `layout.flyout.volume`, `layout.flyout.ambient`, `layout.flyout.lock`, `layout.flyout.vr`, `layout.flyout.music`, `layout.flyout.more`, `layout.flyout.help`, `layout.flyout.qualityFooter` | Unconfirmed |
| Shorts in lists: hide_shorts_home, _subscriptions, _search, _history, _video_description, _channel | `layout.shorts.home`, `layout.shorts.subscriptions`, `layout.shorts.search`, `layout.shorts.history`, `layout.shorts.description`, `layout.shorts.channel` | Unconfirmed |
| Shorts player buttons: like, dislike, comments, share, remix, sound, subscribe, join | `layout.shorts.like`, `layout.shorts.dislike`, `layout.shorts.comments`, `layout.shorts.share`, `layout.shorts.remix`, `layout.shorts.sound`, `layout.shorts.subscribe`, `layout.shorts.join` | Unconfirmed |
| Shorts player labels: channel_bar, video_title, full_video_link_label, info_panel, auto_dubbed_label, sound_metadata_label, ai_button, stickers, like_fountain, paused_overlay_buttons, live_preview | `layout.shorts.channelBar`, `layout.shorts.title`, `layout.shorts.fullVideo`, `layout.shorts.infoPanel`, `layout.shorts.dubbed`, `layout.shorts.soundLabel`, `layout.shorts.ai`, `layout.shorts.stickers`, `layout.shorts.fountain`, `layout.shorts.paused`, `layout.shorts.live` | Unconfirmed |
| Shorts suggestions: preview_comment, shop, tagged_products, location_label, save_sound, search_suggestions, super_thanks, use_template, upcoming, effect, green_screen, new_posts, hashtag, use_sound | `layout.shorts.commentPreview`, `layout.shorts.shop`, `layout.shorts.products`, `layout.shorts.location`, `layout.shorts.saveMusic`, `layout.shorts.searches`, `layout.shorts.superThanks`, `layout.shorts.template`, `layout.shorts.upcoming`, `layout.shorts.effect`, `layout.shorts.greenScreen`, `layout.shorts.newPosts`, `layout.shorts.hashtag`, `layout.shorts.useSound` | Unconfirmed |

### Left out

| Feature | Reason |
|---|---|
| hide_channel_tab, hide_channel_tab_filter_strings | No class or model for channel page tabs in the headers, and no hook I could name with confidence. |
| hide_album_cards | The reference hides a native Android view. No template name or iOS class is known. |
| hide_doodles | The reference swaps an Android drawable. No matching hook in the headers. |
| hide_floating_microphone_button | Android-only floating button; no iPad equivalent found. |
| hide_latest_videos_button | Native Android view with no template name and no iOS class in the headers. |
| hide_show_more_button | Native Android expander in search results; no iOS equivalent found. |
| hide_you_may_like_section | Search suggestion models and controllers are not in the headers. |
| hide_end_screen_store_banner | It needs the list of end screen elements, for which there is no known iOS hook. The Player module's end card switch hides the whole end screen. |
| hide_comments_emoji_and_timestamp_buttons | The reference identifies them only by an Android container nesting pattern, so there is no name to match on iPad. |
| hide_shorts_navigation_bar | No confirmed way to remove the tab bar and give its space to the Shorts player. Hiding it alone would leave an empty strip. |
| Shorts action buttons by position | Newer Android builds send no names, so the reference removes these buttons by index. That order is not known on iPad and could remove the wrong button. Names, accessibility identifiers and icons are used instead. |
| Creator store shelf without a recognisable sign | The reference hides any unrecognised sideways shelf while the player is open. Here only shelves that carry the store sign are hidden, so that unrelated shelves stay. |
| Audio track button in the player (always hidden by the reference) | The reference has no setting for it, and removing it silently would be surprising. A custom rule can do it. |
| Android-only plumbing and video stream / client spoofing, including the operating system name change used against ads | Out of scope by the task. |

### Known problems

- Nothing has run on an iPad. Almost every rule depends on template, icon or accessibility names chosen by YouTube's servers. The names mostly come from the Android reference, and none is confirmed on iPadOS. A wrong name makes its switch do nothing.
- Possible deadlock: locked_applyPropertiesWithPreviousElement: probably runs while the controller's lock is held, and the engine calls owningComponent, element and node from inside it. That is safe if the lock is recursive, as I believe Texture's is, but the headers do not confirm it. Test this first on a device.
- Collapsed parts may leave small gaps, because the headers expose no margin property to reset.
- Nested parts and menus use one shared surface value that follows the most recent window. With two windows open in Split View or Stage Manager they can be judged for the wrong page. Feed rows use their own controller and are not affected.
- Shorts nested in other shelves on the watch page stay visible unless both the Home and Description switches are on.
- Description shelves (places, games, music, quizzes) are recognised by icon only. A suggestion shelf under the video with the same icon would also be hidden if that switch is on. All of these are off by default.
- Changed settings affect content loaded or reconfigured afterwards, not what is already on screen. Full-screen action buttons that are already hidden return only when their view is recreated.
- While keyword filtering is paused for a minute, rows judged in that time keep the 'show' verdict until the list is reloaded.
- Partial list updates (YTISectionListMutationOperations) have no known handler to hook. Rows inserted that way are filtered only if the app then calls displaySections or displaySectionsWithReloadingSectionControllerByRenderer:.

## Player

| Feature | Settings | Status |
|---|---|---|
| VideoInformation / VideoIdPatch / PlayerTypeHook (video ID, time, duration, ad, Short) | - | Class in public headers |
| PlayerTypeHook fullscreen state | - | Class in public headers |
| PlayerControlsPatch / PlayerControlsVisibilityHook (OVLOverlayShown and button row host) | - | Class in public headers |
| revanced_video_quality_default_wifi / _mobile | `video_quality_wifi`, `video_quality_cellular` | Class in public headers |
| revanced_shorts_quality_default_wifi / _mobile | `shorts_quality_wifi`, `shorts_quality_cellular` | Class in public headers |
| revanced_remember_video_quality_last_selected, revanced_remember_shorts_quality_last_selected, revanced_remember_video_quality_last_selected_toast | `video_quality_remember`, `shorts_quality_remember`, `quality_remember_toast` | Class in public headers |
| revanced_advanced_video_quality_menu | `quality_full_menu` | Class in public headers |
| revanced_hide_premium_video_quality | `quality_hide_premium` | Class in public headers |
| revanced_video_quality_dialog_button | `button_quality` | Class in public headers |
| revanced_custom_speed_menu, revanced_restore_old_speed_menu | `speed_menu` | Class in public headers |
| revanced_custom_playback_speeds | `speed_list` | Unconfirmed |
| revanced_playback_speed_default | `speed_default` | Class in public headers |
| revanced_remember_playback_speed_last_selected and _toast | `speed_remember`, `speed_remember_toast` | Class in public headers |
| revanced_playback_speed_dialog_button | `button_speed` | Class in public headers |
| revanced_speed_tap_and_hold | `hold_speed` | Class in public headers |
| revanced_disable_hdr_video | `codec_disable_hdr` | Class in public headers |
| revanced_force_avc_codec | `codec_force_h264` | Class in public headers |
| revanced_force_original_audio | `audio_original` | Class in public headers |
| revanced_disable_auto_captions | `player_no_auto_captions` | Unconfirmed |
| Background playback patch (always on in the reference) | `playback_background` | Class in public headers |
| Picture in Picture (part of the background playback patch), plus an iPad button | `playback_pip`, `button_pip` | Class in public headers |
| revanced_shorts_disable_background_playback | `shorts_no_background` | Class in public headers |
| revanced_pause_on_audio_interrupt | `playback_pause_on_prompt` | No app hook needed |
| revanced_loop_video | `player_loop` | Class in public headers |
| revanced_loop_video_button | `button_loop` | Class in public headers |
| revanced_tap_to_seek | `tap_to_seek` | Class in public headers |
| revanced_slide_to_seek | `hold_slide_seek` | Class in public headers |
| Add more double tap to seek length options | `double_tap_seconds` | Class in public headers |
| revanced_disable_chapter_skip_double_tap | `double_tap_no_chapters` | Unconfirmed |
| revanced_swipe_brightness, revanced_swipe_save_and_restore_brightness | `swipe_brightness`, `swipe_brightness_restore` | Class in public headers |
| revanced_swipe_volume, revanced_swipe_volume_sensitivity | `swipe_volume`, `swipe_volume_sensitivity` | Class in public headers |
| revanced_swipe_press_to_engage, revanced_swipe_threshold | `swipe_press_first`, `swipe_threshold` | Class in public headers |
| revanced_swipe_overlay_style, _text_overlay_size, _overlay_background_opacity, _overlay_timeout, _progress_brightness_color, _progress_volume_color | `swipe_hud_style`, `swipe_hud_text_size`, `swipe_hud_opacity`, `swipe_hud_timeout`, `swipe_brightness_color`, `swipe_volume_color` | No app hook needed |
| revanced_exit_fullscreen | `player_exit_fullscreen` | Class in public headers |
| revanced_open_videos_fullscreen_portrait | `player_open_fullscreen` | Class in public headers |
| revanced_disable_fullscreen_ambient_mode | `player_no_fullscreen_glow` | Unconfirmed |
| revanced_disable_rolling_number_animations | `player_no_rolling_numbers` | Class in public headers |
| revanced_hide_autoplay_button | `overlay_hide_autoplay` | Unconfirmed |
| revanced_hide_captions_button | `overlay_hide_captions` | Unconfirmed |
| revanced_hide_cast_button | `overlay_hide_cast` | Unconfirmed |
| revanced_hide_collapse_button | `overlay_hide_collapse` | Unconfirmed |
| revanced_hide_player_previous_next_buttons | `overlay_hide_prev_next` | Unconfirmed |
| revanced_hide_fullscreen_button | `overlay_hide_fullscreen` | Class in public headers |
| revanced_hide_timestamp | `overlay_hide_time` | Class in public headers |
| revanced_hide_seekbar | `overlay_hide_seekbar` | Class in public headers |
| revanced_player_overlay_opacity | `overlay_opacity` | Unconfirmed |
| revanced_hide_end_screen_cards | `overlay_hide_end_cards` | Unconfirmed |
| revanced_hide_info_cards | `overlay_hide_info_cards` | Unconfirmed |
| revanced_hide_autoplay_preview and revanced_end_screen_suggested_video (one setting here) | `overlay_hide_next_preview` | Unconfirmed |
| revanced_hide_related_videos_overlay | `overlay_hide_related` | Unconfirmed |
| revanced_hide_channel_watermark | `overlay_hide_watermark` | Unconfirmed |
| revanced_copy_video_url, revanced_copy_video_url_timestamp | `button_copy`, `button_copy_time` | Class in public headers |
| revanced_external_downloader, revanced_external_downloader_name (as hand-off only) | `button_open`, `button_open_scheme` | Class in public headers |
| revanced_miniplayer_type | `miniplayer_style` | Unconfirmed |
| revanced_remove_viewer_discretion_dialog | `player_skip_discretion` | Unconfirmed |
| revanced_shorts_player_type | `shorts_player` | Class in public headers |
| revanced_shorts_autoplay, revanced_shorts_autoplay_background | `shorts_autoplay`, `shorts_autoplay_background` | Unconfirmed |

### Left out

| Feature | Reason |
|---|---|
| revanced_disable_precise_seeking_gesture | The headers contain no class or selector for the fine-scrubbing gesture, and I know of none I could name with confidence. |
| revanced_disable_player_popup_panels | The headers do not separate a panel that opens by itself from one the user tapped. Blocking all panels would break comments and chat. LayoutNative.x blocks only panels with ads. |
| revanced_disable_haptic_feedback_* and revanced_swipe_haptic_feedback | iPads have no vibration motor, so the switches would do nothing. |
| revanced_miniplayer_disable_drag_and_drop, _disable_horizontal_drag, _disable_rounded_corners, _double_tap_action, _hide_overlay_buttons, _hide_subtext, _hide_rewind_forward, _width_dip, _opacity | The headers expose nothing for these details. Only the overall style (default, floating, bar, none) is offered, and it is unverified. |
| revanced_hide_player_control_buttons_background | No evidence of how the iOS app draws that background. |
| revanced_swipe_change_video and revanced_fullscreen_large_seekbar | Android layout flags with no known iOS counterpart. |
| revanced_swipe_lowest_value_enable_auto_brightness | iPadOS gives apps no way to turn on auto-brightness. The system level is restored when fullscreen ends instead. |
| Volume key handling in swipe controls | Apps cannot intercept the volume buttons through public API. |
| revanced_hide_seekbar_thumbnail | Drawn by feed components, not the player. No identifier for it is known. |
| revanced_external_downloader_action_button | A downloader is out of scope. The 'Open in another app' overlay button covers handing a video over. |
| revanced_disable_sign_in_to_tv_popup | Not a player feature, and a text search of the Layout and Shell modules found nothing covering it. No hook is known from the headers. |
| Fix playback speed while playing | Works around an Android player bug, with no sign that it exists on iOS. |
| revanced_spoof_video_streams*, client spoofing, GmsCore and other Android plumbing | Out of scope for the project. |

### Known problems

- Nothing was tested on a device or against the real YouTube app. Settings that rely on [unverified] hooks silently do nothing if the installed version lacks those methods.
- Loop, leaving fullscreen at the end and Shorts autoplay act slightly before the end: about one tick normally, up to 1.5 s in the worst case.
- Choosing 'Automatic' quality passes nil to setVideoFormatConstraint:. That this means automatic, and that 3 and 2 are the right values for a specific quality, is assumed.
- The H.264, HDR and original-audio filters act on the client's stream list. Server-driven stream selection may override them, and HLS playback is not filtered.
- Speeds outside 0.25-2 depend on a private _rate ivar on MLHAMQueuePlayer.
- The hold, double-tap and swipe gestures assume the app uses standard UIKit recognisers, or for double tap a class with DoubleTap in its name. With other custom recognisers, both gestures could fire.
- My custom double tap adds one jump per double tap. It does not keep adding up on a third or fourth tap.
- Swipe controls do not respond to trackpad or mouse-wheel scrolling, only to touch and click-drag.
- Swipe display colours default to #FFFFFF instead of the reference's 75% white, because the settings screen (ShellSettings.m) only accepts six-digit colours.
- Overlay controls that are hidden need an app restart to reappear.

## Community services

| Feature | Settings | Status |
|---|---|---|
| sb_enabled (hash-prefix lookup and skip scheduler) | `segments.enabled` | Class in public headers |
| sb_sponsor, sb_selfpromo, sb_interaction, sb_highlight, sb_hook, sb_intro, sb_outro, sb_preview, sb_filler, sb_music_offtopic (behaviour) | `segments.mode.sponsor`, `segments.mode.selfpromo`, `segments.mode.interaction`, `segments.mode.poi_highlight`, `segments.mode.hook`, `segments.mode.intro`, `segments.mode.outro`, `segments.mode.preview`, `segments.mode.filler`, `segments.mode.music_offtopic` | No app hook needed |
| sb_*_color (all ten categories) and seek bar marks | `segments.color.sponsor`, `segments.color.selfpromo`, `segments.color.interaction`, `segments.color.poi_highlight`, `segments.color.hook`, `segments.color.intro`, `segments.color.outro`, `segments.color.preview`, `segments.color.filler`, `segments.color.music_offtopic` | Class in public headers |
| sb_unsubmitted, sb_unsubmitted_color | - | No app hook needed |
| sb_auto_hide_skip_button, sb_auto_hide_skip_button_duration (skip and highlight buttons) | `segments.autohide`, `segments.autohide_seconds` | Class in public headers |
| sb_compact_skip_button | `segments.compact` | No app hook needed |
| sb_square_layout | `segments.square` | No app hook needed |
| sb_toast_on_skip, sb_toast_on_skip_duration (undo) | `segments.notice`, `segments.notice_seconds` | No app hook needed |
| sb_toast_on_connection_error | `segments.error_notice` | No app hook needed |
| sb_track_skip_count | `segments.report_views` | No app hook needed |
| sb_min_segment_duration | `segments.min_length` | No app hook needed |
| sb_video_length_without_segments | `segments.length_without` | Class in public headers |
| sb_api_url | `segments.server` | No app hook needed |
| sb_voting_button | `segments.vote_button` | No app hook needed |
| sb_create_new_segment, sb_create_new_segment_step, sb_seen_guidelines | `segments.create_button`, `segments.step_ms` | No app hook needed |
| sb_private_user_id, sb_local_time_saved_number_segments, sb_local_time_saved_milliseconds, account statistics, user name, JSON import and export, about links | - | No app hook needed |
| iPad addition: Option+S skips the offered segment | - | Class in public headers |
| revanced_ryd_enabled (regular videos) | `dislikes.enabled` | Class in public headers |
| RYD vote sync, anonymous registration with proof of work (revanced_ryd_user_id) | `dislikes.enabled` | Class in public headers |
| RYD vote sync, second path | `dislikes.enabled` | Unconfirmed |
| revanced_ryd_shorts | `dislikes.shorts` | Class in public headers |
| revanced_ryd_dislike_percentage | `dislikes.percent` | No app hook needed |
| revanced_ryd_compact_layout | `dislikes.compact` | No app hook needed |
| revanced_ryd_estimated_like | `dislikes.estimate_likes` | No app hook needed |
| revanced_ryd_toast_on_connection_error | `dislikes.error_notice` | No app hook needed |
| revanced_alt_thumbnail_home, _subscription, _library, _player, _search | `thumbnails.style.home`, `thumbnails.style.subscriptions`, `thumbnails.style.library`, `thumbnails.style.player`, `thumbnails.style.search` | Class in public headers |
| revanced_alt_thumbnail_dearrow_api_url | `thumbnails.dearrow_server` | Class in public headers |
| revanced_alt_thumbnail_dearrow_connection_toast | `thumbnails.error_notice` | No app hook needed |
| revanced_alt_thumbnail_stills_time | `thumbnails.still_time` | Class in public headers |
| revanced_alt_thumbnail_stills_fast | `thumbnails.stills_fast` | Class in public headers |
| revanced_bypass_image_region_restrictions | `thumbnails.swap_host` | Class in public headers |

### Left out

| Feature | Reason |
|---|---|
| sb_user_is_vip, sb_last_vip_check | Only changes local wording for moderators; the service decides the rights. The locked-segment note is shown to everybody. |
| sb_hide_export_warning | Not needed: the private ID is never part of Overlook's own settings export, and the tools screen says when copied text contains it. |
| sb_*_opacity (deprecated settings) | Migration of the other app's old values. Opacity can be typed as #AARRGGBB and is now also read from a SponsorBlock import. |
| Return YouTube Dislike API statistics | Developer diagnostics with no user function. |
| Submitting a highlight | The creation flow submits skip segments only. Existing highlights are shown and can be voted on. |
| 'Hidden by owner' text when estimated likes are off | The app's own Like label stays in place, followed by the dislike count. |
| Separator artwork in the Like button | Depends on Android text layout. Counts are plain text here, and the compact option only narrows the spacing. |
| Android text layout, Litho and Cronet workarounds | Android-only plumbing. |
| GmsCore, content provider, back gesture, device dimensions, environment check, branding icons, stream and client spoofing | Out of scope by the task rules. |

### Known problems

- Nothing here has been tried in the real YouTube app. All hook behaviour is unproven until it runs on a device.
- Dislikes on regular videos depend on component and accessibility names that the headers cannot confirm. If they differ, no count appears.
- It is unknown whether YTRollingNumberView draws text such as '12K \| 345' properly.
- Fast still frames can stay blank for live streams and premieres, because that mode skips the check by design. The setting now says so.
- With the DeArrow styles, thumbnails already on screen are not replaced if the service fails during the five minutes after a successful check.
- Native thumbnails may show the original the first time, because the hooked getter must answer immediately.
- The newest (modular) seek bar does not name its player, so marks could still appear on another player's bar of that class. Its marks also use the full bar width and would be slightly off if the track is inset.
- A like or dislike tapped while signed out can still be sent to the dislike service as a vote.
- If a segment fetch fails, it is not retried until the next video or a settings change.
- An invalid SponsorBlock address silently falls back to the default; the settings screen does not say so.
- The Tools button depends on hooking OVLPageController in ShellSettings.m and on its page title. If either changes, the button disappears; long press on the vote and create buttons (off by default) or on a visible skip button still opens the tools.

## App shell

| Feature | Settings | Status |
|---|---|---|
| SettingsPatch: settings entry in the app's settings | - | Unconfirmed |
| Fallback way into settings (iPad extra) | `shell_hold_to_open` | No app hook needed |
| settings/*: preference screens, search, colour picker, dependencies, restart notice | - | No app hook needed |
| ImportExportPreference and reset | - | No app hook needed |
| revanced_debug_export_logs_to_clipboard, revanced_debug_logs_clear_buffer, LogBufferManager | - | No app hook needed |
| revanced_hide_home_button | `nav_hide_home` | Unconfirmed |
| revanced_hide_shorts_button | `nav_hide_shorts` | Unconfirmed |
| revanced_hide_create_button | `nav_hide_create` | Unconfirmed |
| revanced_hide_subscriptions_button | `nav_hide_subscriptions` | Unconfirmed |
| revanced_hide_notifications_button | `nav_hide_notifications` | Unconfirmed |
| revanced_switch_create_with_notifications_button | `nav_create_to_notifications` | Unconfirmed |
| Tab reordering (requested; not in the reference) | `nav_tab_order` | Unconfirmed |
| revanced_hide_navigation_button_labels | `nav_hide_labels` | Class in public headers |
| revanced_narrow_navigation_buttons | `nav_gather` | Unconfirmed |
| revanced_disable_translucent_navigation_bar_light | `nav_opaque_light` | Unconfirmed |
| revanced_disable_translucent_navigation_bar_dark | `nav_opaque_dark` | Unconfirmed |
| revanced_hide_toolbar_create_button | `topbar_hide_create` | Unconfirmed |
| revanced_hide_toolbar_notification_button | `topbar_hide_notifications` | Unconfirmed |
| revanced_hide_toolbar_search_button | `topbar_hide_search` | Unconfirmed |
| revanced_wide_searchbar | `topbar_wide_search` | Unconfirmed |
| revanced_change_start_page | `start_page` | Unconfirmed |
| revanced_disable_resuming_shorts_player | `shorts_no_resume` | Unconfirmed |
| ThemePatch: dark theme background colour | `theme_dark`, `theme_dark_color` | Class in public headers |
| ThemePatch: light theme background colour | `theme_light`, `theme_light_color` | Class in public headers |
| revanced_seekbar_custom_color | `seekbar_color_on` | Class in public headers |
| revanced_seekbar_custom_color_primary | `seekbar_color` | Class in public headers |
| revanced_seekbar_custom_color_accent | `seekbar_color_end` | Class in public headers |
| revanced_header_logo | `header_logo`, `header_text` | Unconfirmed |
| revanced_splash_screen_animation_style (disable only) | `launch_animation` | Unconfirmed |
| revanced_change_form_factor | `layout_override` | Class in public headers |
| revanced_spoof_app_version | `version_override_on` | Class in public headers |
| revanced_spoof_app_version_target | `version_override` | Class in public headers |
| revanced_external_browser | `links_external` | No app hook needed |
| revanced_bypass_url_redirects | `links_skip_redirect` | Class in public headers |
| revanced_sanitize_sharing_links | `share_strip_tracking` | Unconfirmed |
| revanced_replace_music_with_youtube | `share_music_as_youtube` | Unconfirmed |
| revanced_check_watch_history_domain_name | `history_check` | No app hook needed |
| Hardware keyboard shortcuts: seek, speed, full screen (iPad extra) | `keys_on`, `keys_seek_seconds` | Class in public headers |
| Hardware keyboard shortcuts: play/pause and captions (iPad extra) | `keys_on` | Unconfirmed |

### Left out

| Feature | Reason |
|---|---|
| revanced_disable_sign_in_to_tv_popup | Requested, but no header names the class or method that shows this prompt. No setting is registered. |
| revanced_navigation_bar_animations | Android feature flag with no known iOS counterpart. |
| revanced_disable_translucent_status_bar | The iPadOS status bar has no background of its own. |
| revanced_change_start_page_always | Relies on rewriting every Android page request. Here the start page opens once per launch. |
| revanced_change_form_factor: automotive, wearable, unknown | Android device types with no iOS layout. |
| revanced_header_logo: regular, premium, ReVanced, custom image | Third-party logos are excluded, and no iOS call for choosing regular or Premium is known. App's own, plain text and hidden are offered. |
| revanced_gradient_loading_screen | Android feature flag with no known iOS counterpart. |
| revanced_splash_screen_animation_style: colour, black and white and frame-rate variants; splash colours | Android animation resources. The iOS launch screen is drawn by the system before a tweak loads. Turning the animation off is offered through an unverified flag. |
| revanced_restore_old_settings_menus | Android feature flag with no known iOS counterpart. |
| revanced_show_menu_icons, revanced_settings_disable_bold_icons, revanced_settings_search_history | Cosmetic or convenience options for the reference's own settings screen, not needed in this one. |
| revanced_language | iPadOS has a per-app language setting, and Overlook has English text only. |
| revanced_debug, revanced_debug_stacktrace, revanced_debug_toast_on_error, revanced_debug_protocolbuffer, revanced_disabled_feature_flags | Overlook's messages are always in the system log and shown in Diagnostics. The rest are Android internals or numbered Android flags. |
| revanced_announcements | Shows messages from the reference project's server. |
| revanced_bypass_image_region_restrictions | Not missing: it is now registered in Modules/Thumbnails.x. |
| GmsCore, content provider, back gesture, device dimensions, environment check, custom branding icons, stream and client spoofing | Declared out of scope. |

### Known problems

- Nothing has been run. Most tab, top bar, start page and settings-entry behaviour rests on unverified hooks, so check the Diagnostics page first on a real iPad.
- The start page is skipped for links and shortcuts only when they arrive in the app launch options. If this YouTube version uses scenes, those options may be empty and a link could be followed by the start page. The check for an already open video covers only video links.
- iPad side rail: the headers have no side rail class. Tabs are filtered in the server response and the bottom bar only, so a rail fed from other data would not change.
- Keep tabs together moves tab frames after the bar's layout. If YouTube lays tabs out in a nested view or with constraints, the change may be undone.
- Light background: pure white server-driven areas are matched by colour alone, so some white elements in dark mode may also take the custom light colour.
- Play/pause is judged by whether the playback clock moved in the last 0.8 s. If the app only reports time slowly, K may do the wrong thing.
- Shift with comma or full stop for speed may not match on every keyboard layout. Untested.
- Share cleaning does not cover UIActivityItemProvider objects, links written with UIPasteboard setItems:, or links handed straight to another app.
- The external browser option covers SFSafariViewController only. A private in-app web view would not be redirected.
- The logo is found by identifier or class name containing 'logo'. If neither matches, the logo options do nothing.
- Which old designs the reported version 20.02.3 brings back is unknown.
