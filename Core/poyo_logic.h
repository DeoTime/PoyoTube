// Platform-independent logic for the web service modules. Plain C99 so it can be tested on any machine.
#ifndef POYO_LOGIC_H
#define POYO_LOGIC_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

// ---- Digests -------------------------------------------------------------
void poyo_sha256(const void *data, size_t len, uint8_t out[32]);
void poyo_sha512(const void *data, size_t len, uint8_t out[64]);
// First `chars` lowercase hex digits (1...64) of SHA-256(text). `out` needs chars + 1 bytes.
void poyo_hash_prefix(const char *text, int chars, char *out);
// The public name of a SponsorBlock user: the private ID hashed 5000 times. Lets statistics be read without sending the ID.
void poyo_public_id(const char *private_id, char out[65]);

// ---- Proof of work -------------------------------------------------------
// Finds a little-endian counter so that SHA-512(counter || challenge) starts with `difficulty` zero bits.
// Returns false if the difficulty is unreasonable or no answer exists in the search range.
bool poyo_solve_puzzle(const uint8_t challenge[16], int difficulty, uint8_t solution[4]);
int poyo_leading_zero_bits(const uint8_t *bytes, size_t len);

// ---- Segment scheduler ---------------------------------------------------
typedef enum {
    POYO_SEG_OFF = 0,
    POYO_SEG_MARK,   // drawn on the seek bar only
    POYO_SEG_BUTTON, // offers a skip button
    POYO_SEG_ONCE,   // skips by itself the first time, then behaves like BUTTON
    POYO_SEG_AUTO,   // always skips by itself
} poyo_seg_mode;

typedef struct {
    double start, end; // seconds
    int mode;          // poyo_seg_mode
    bool point;        // a single moment (highlight); only start is meaningful
    // Owned by the scheduler.
    bool spent;        // the one automatic skip has happened
    double shown_at;   // wall time the button appeared during this visit, or -1
} poyo_segment;

typedef struct {
    poyo_segment *seg;
    int count;
    bool auto_hide;
    double button_seconds;
    // private state
    bool started, landed, undo_armed, skip_point, undo_point;
    int button, tries;
    double highlight_until;
    double undo_from, undo_to, undo_deadline;
    double skip_from, skip_position, skip_to, skip_at; // most recent skip; skip_to < 0 if none
} poyo_sched;

typedef struct {
    double seek;            // where to seek now, or -1
    double range_start;     // with seek: everything from here to `seek` was skipped
    bool again;             // with seek: repeats a seek that had no effect, so nothing new was skipped
    int button;             // segment offered for skipping, or -1
    bool button_fresh;      // the button has not timed out yet
    int highlight;          // highlight still ahead, or -1
    bool highlight_fresh;
    double wake;            // wall seconds until something changes, or -1. Playback time must be re-read then.
} poyo_step;

void poyo_sched_init(poyo_sched *s, poyo_segment *seg, int count, bool auto_hide, double button_seconds);
// New segments or options for the same video: remembers recent skips, a pending undo, and that playback has begun.
void poyo_sched_replace(poyo_sched *s, poyo_segment *seg, int count, bool auto_hide, double button_seconds);
// t: media time, now: monotonic wall time. Do not call for ads or live streams.
poyo_step poyo_sched_step(poyo_sched *s, double t, double duration, double rate, double now);
// The user asked to skip segment i. Returns the time to seek to, or -1.
double poyo_sched_skip(poyo_sched *s, int i, double t, double duration, double now);
// Reverts the latest skip and keeps it from happening again until playback leaves that range. After a jump to the
// highlight nothing needs holding back, because that jump happens only once.
// Returns the time to seek to, or -1.
double poyo_sched_undo(poyo_sched *s, double now);

// Playing time that is left once every segment that is not OFF is removed. Overlaps count once.
double poyo_length_without(const poyo_segment *seg, int count, double duration);

// ---- Colours -------------------------------------------------------------
// Reads "#RRGGBB" or "#AARRGGBB"; the # may be missing. percent is the opacity, or -1 if the text has none.
bool poyo_parse_color(const char *text, uint32_t *rgb, int *percent);

// ---- Service checks ------------------------------------------------------
// Whether an answer from `last` is too old at `now`. last is negative if there is none. A clock that was set back counts as due.
bool poyo_check_due(double last, double now, double keep);

typedef enum { POYO_NET_GOOD = 0, POYO_NET_FAILED, POYO_NET_LIMITED } poyo_net_result; // limited: the service asked for a pause
typedef struct {
    int64_t requests, failed, limited;
    double last;                     // seconds the latest request took, whatever came of it
    double shortest, longest, total; // of good answers only: failing at once while offline is not a fast response
    poyo_net_result last_result;
} poyo_net_stats; // start with all zero
void poyo_net_note(poyo_net_stats *s, double seconds, poyo_net_result result);
int64_t poyo_net_good(const poyo_net_stats *s);
double poyo_net_average(const poyo_net_stats *s); // of good answers, 0 if there is none

// ---- Text ----------------------------------------------------------------
// "1:02", "1:02:03", with milliseconds "1:02.345". Returns out.
char *poyo_format_time(double seconds, bool millis, char *out, size_t cap);
// Accepts [h:]m:ss[.mmm] or plain seconds. Returns -1 if the text is not a time.
double poyo_parse_time(const char *text);
// Shortens a count the way the language does: 1234 -> "1.2K", "1,2 mil", "1234". Rounds down.
// lang is a BCP 47 tag such as "de" or "zh-Hant-TW"; decimal is the locale's decimal separator.
char *poyo_format_count(int64_t n, const char *lang, const char *decimal, char *out, size_t cap);

typedef struct { int64_t likes, dislikes, raw_likes, raw_dislikes; } poyo_votes; // raw values are -1 if unknown
// Adds a vote cast on this device: 1 like, -1 dislike, 0 none. A hidden like count stays hidden.
poyo_votes poyo_votes_with(poyo_votes v, int mine);
// Likes, scaled from the service's own sample when the uploader hides the public number.
int64_t poyo_estimated_likes(const poyo_votes *v);
double poyo_dislike_share(const poyo_votes *v); // 0...1

// ---- Thumbnails ----------------------------------------------------------
typedef struct {
    char id[16];
    int quality;          // index into the size table, 0 (smallest) ... 5
    int path_at, path_len; // "vi" or "vi_webp"
    int ext_at, end_at;    // extension start, and end of the URL without its query
} poyo_thumb;
// False for anything that is not a regular video's thumbnail (avatars, storyboards, Shorts, live previews).
bool poyo_thumb_parse(const char *url, poyo_thumb *out);
// Largest still frame size worth asking for. Fast mode stays with a size that nearly every video has.
int poyo_thumb_still_quality(int quality, bool fast);
// URL of a frame from the start (1), middle (2) or end (3). Drops the query string.
bool poyo_thumb_still(const char *url, const poyo_thumb *t, int which, int quality, char *out, size_t cap);
// Rewrites avatar and post image hosts that some networks block. False if the URL is not one of them.
bool poyo_swap_image_host(const char *url, char *out, size_t cap);

#ifdef __cplusplus
}
#endif
#endif
