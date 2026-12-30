// cc -std=c99 -Wall -Wextra -ICore Tests/test_logic.c Core/poyo_logic.c -lm -o test_logic && ./test_logic
#include "poyo_logic.h"
#include <math.h>
#include <stdio.h>
#include <string.h>

static int checks, failures;
#define CHECK(c) do { checks++; if (!(c)) { failures++; printf("%s:%d: %s\n", __FILE__, __LINE__, #c); } } while (0)
#define NEAR(a, b) CHECK(fabs((a) - (b)) < 1e-6)
#define SAME(a, b) do { const char *x_ = (a); checks++; if (strcmp(x_, (b))) { failures++; printf("%s:%d: got \"%s\", want \"%s\"\n", __FILE__, __LINE__, x_, (b)); } } while (0)

static const char *hex(const uint8_t *b, int n) {
    static char s[129];
    for (int i = 0; i < n; i++) snprintf(s + 2 * i, 3, "%02x", b[i]);
    return s;
}

static void digests(void) {
    uint8_t d[64];
    poyo_sha256("abc", 3, d);
    SAME(hex(d, 32), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
    poyo_sha256("", 0, d);
    SAME(hex(d, 32), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855");
    poyo_sha256("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq", 56, d); // padding needs a second block
    SAME(hex(d, 32), "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1");
    poyo_sha512("abc", 3, d);
    SAME(hex(d, 64), "ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f");
    char long_text[1000];
    memset(long_text, 'a', sizeof long_text);
    uint8_t a[64], b[64];
    poyo_sha512(long_text, 128, a); poyo_sha512(long_text, 127, b);
    CHECK(memcmp(a, b, 64) != 0);
    char p[65];
    poyo_hash_prefix("abc", 4, p); SAME(p, "ba78");
    poyo_hash_prefix("abc", 5, p); SAME(p, "ba781");
    poyo_public_id("abc", p); SAME(p, "fbdd04766859ad8e6a673cb031173e3704cbfdf588304d83e9949d00185fe5f0");
}

static void puzzle(void) {
    uint8_t zero[3] = {0, 0x10, 0xff};
    CHECK(poyo_leading_zero_bits(zero, 3) == 11);
    CHECK(poyo_leading_zero_bits((const uint8_t *)"\x80", 1) == 0);
    uint8_t c[16], s[4], msg[20], d[64];
    for (int seed = 0; seed < 5; seed++) {
        for (int i = 0; i < 16; i++) c[i] = (uint8_t)(i * 31 + seed);
        CHECK(poyo_solve_puzzle(c, 12, s));
        memcpy(msg, s, 4); memcpy(msg + 4, c, 16);
        poyo_sha512(msg, 20, d);
        CHECK(poyo_leading_zero_bits(d, 64) >= 12);
    }
    CHECK(!poyo_solve_puzzle(c, 60, s));
    CHECK(!poyo_solve_puzzle(c, -1, s));
}

#define SEG(a, b, m) {.start = a, .end = b, .mode = m}
#define POI(a, m) {.start = a, .end = a, .mode = m, .point = true}
#define N(x) ((int)(sizeof x / sizeof *x))
static poyo_step at(poyo_sched *s, double t, double now) { return poyo_sched_step(s, t, 600, 1, now); }

static void skipping(void) {
    poyo_segment g[] = {SEG(10, 20, POYO_SEG_AUTO)};
    poyo_sched s;
    poyo_sched_init(&s, g, 1, true, 4);
    poyo_step r = at(&s, 9, 0);
    CHECK(r.seek < 0); NEAR(r.wake, 1);
    r = at(&s, 9.97, 1); NEAR(r.seek, 20);                 // timer fired a touch early
    r = at(&s, 10.1, 1.1); CHECK(r.seek < 0 && r.button < 0); // seek still pending
    r = at(&s, 19.6, 1.3); CHECK(r.seek < 0 && r.button < 0); // landed on a key frame before the end
    r = at(&s, 20.2, 2); CHECK(r.seek < 0);
    r = at(&s, 12, 5); NEAR(r.seek, 20);                    // user went back into it
    at(&s, 20, 5.2);
    r = at(&s, 11, 5.4); NEAR(r.seek, 20);                  // and again at once, after landing

    // Playback faster than normal only changes the wall time.
    poyo_sched_init(&s, g, 1, true, 4);
    r = poyo_sched_step(&s, 6, 600, 2, 0); NEAR(r.wake, 2);

    // A seek that never works is given up, and a button is offered.
    poyo_sched_init(&s, g, 1, true, 4);
    int seeks = 0;
    for (int i = 0; i < 40; i++) { r = at(&s, 11 + i * 0.2, i * 0.2); seeks += r.seek >= 0; }
    CHECK(seeks == 3); CHECK(r.button == 0);

    // The same for a segment that skips only once and for the user's own skip. Repeats are marked as such.
    for (int manual = 0; manual < 2; manual++) {
        poyo_segment o[] = {SEG(10, 20, manual ? POYO_SEG_BUTTON : POYO_SEG_ONCE)};
        poyo_sched_init(&s, o, 1, true, 4);
        if (manual) NEAR(poyo_sched_skip(&s, 0, 11, 600, 0), 20); else { r = at(&s, 11, 0); NEAR(r.seek, 20); CHECK(!r.again); }
        CHECK(at(&s, 11, 0.5).seek < 0);
        r = at(&s, 11, 1.1); NEAR(r.seek, 20); CHECK(r.again);
        r = at(&s, 11, 2.2); CHECK(r.again);
        r = at(&s, 11, 3.3); CHECK(r.seek < 0 && r.button == 0);
        // Leaving and coming back later must not revive the old request.
        poyo_sched_init(&s, o, 1, true, 4);
        if (manual) poyo_sched_skip(&s, 0, 11, 600, 0); else at(&s, 11, 0);
        CHECK(at(&s, 5, 0.3).seek < 0);
        r = at(&s, 12, 9); CHECK(r.seek < 0 && r.button == 0);
    }
}

// Settings changed, or segments loaded again, in the middle of things.
static void replacing(void) {
    poyo_segment g[] = {SEG(10, 20, POYO_SEG_AUTO)}, h[] = {SEG(10, 20, POYO_SEG_AUTO), POI(100, POYO_SEG_AUTO)};
    poyo_sched s;
    poyo_sched_init(&s, g, 1, true, 4);
    NEAR(at(&s, 10, 0).seek, 20);
    poyo_sched_replace(&s, h, 2, true, 4);
    CHECK(at(&s, 10.1, 0.2).seek < 0);                      // the seek is still pending
    CHECK(at(&s, 19.6, 0.5).seek < 0);                      // landed early: not skipped twice, no late highlight jump
    NEAR(poyo_sched_undo(&s, 1), 10);
    poyo_sched_replace(&s, g, 1, true, 4);
    CHECK(at(&s, 10, 1.2).seek < 0);                        // the undo survives too
}

static void once(void) {
    poyo_segment g[] = {SEG(10, 20, POYO_SEG_ONCE), SEG(12, 14, POYO_SEG_ONCE)};
    poyo_sched s;
    poyo_sched_init(&s, g, 2, true, 4);
    NEAR(at(&s, 10, 0).seek, 20);
    CHECK(g[0].spent && g[1].spent);
    at(&s, 20, 0.2);
    poyo_step r = at(&s, 11, 5); CHECK(r.seek < 0 && r.button == 0 && r.button_fresh);
    r = at(&s, 12.5, 6.5); CHECK(r.button == 1);            // nested one is offered inside
    r = at(&s, 15, 9.1); CHECK(r.button == 0 && !r.button_fresh); // outer button timed out meanwhile
    r = at(&s, 5, 10); CHECK(r.button < 0);
    r = at(&s, 11, 16); CHECK(r.button == 0 && r.button_fresh);   // a new visit shows it again
}

static void overlapping(void) {
    poyo_segment g[] = {SEG(2, 12, POYO_SEG_AUTO), SEG(8, 15, POYO_SEG_AUTO), SEG(15, 18, POYO_SEG_AUTO), SEG(18.5, 19, POYO_SEG_AUTO), SEG(17, 30, POYO_SEG_BUTTON)};
    poyo_sched s;
    poyo_sched_init(&s, g, N(g), true, 4);
    poyo_step r = at(&s, 2, 0);
    NEAR(r.seek, 18); NEAR(r.range_start, 2);               // one seek for the three that touch
    r = at(&s, 18, 0.2); CHECK(r.seek < 0 && r.button == 4);
    r = at(&s, 18.5, 0.7); NEAR(r.seek, 19);

    // Undo returns to where playback was and does not skip again inside the range.
    poyo_sched_init(&s, g, N(g), true, 4);
    at(&s, 3, 0); at(&s, 18, 0.2);
    NEAR(poyo_sched_undo(&s, 1), 3);
    r = at(&s, 18.1, 1.05); CHECK(r.seek < 0);              // undo seek pending
    r = at(&s, 1.2, 1.3); CHECK(r.seek < 0);                // landed early
    r = at(&s, 3, 2); CHECK(r.seek < 0 && r.button == 0);
    r = at(&s, 13, 12); CHECK(r.seek < 0 && r.button == 1);
    r = at(&s, 18.2, 17); CHECK(r.seek < 0);
    r = at(&s, 18.6, 18); NEAR(r.seek, 19);                 // outside of it, as usual
    r = at(&s, 19, 18.2);
    r = at(&s, 5, 30); NEAR(r.seek, 18);                    // later visit skips again
    CHECK(poyo_sched_undo(&s, 31) >= 0 && poyo_sched_undo(&s, 31) < 0);
}

static void edges(void) {
    // Starts at zero.
    poyo_segment a[] = {SEG(0, 5, POYO_SEG_AUTO)};
    poyo_sched s;
    poyo_sched_init(&s, a, 1, true, 4);
    NEAR(at(&s, 0, 0).seek, 5);
    // Runs past the end: go to the end once, and stay quiet if the player stops just short of it.
    poyo_segment b[] = {SEG(590, 605, POYO_SEG_AUTO)};
    poyo_sched_init(&s, b, 1, true, 4);
    NEAR(at(&s, 590, 0).seek, 600);
    for (int i = 1; i < 20; i++) CHECK(at(&s, 599.7, i).seek < 0);
    NEAR(at(&s, 592, 30).seek, 600);                        // replayed
    // Not for this video at all.
    poyo_segment c[] = {SEG(700, 710, POYO_SEG_AUTO), SEG(5, 5, POYO_SEG_AUTO), SEG(9, 8, POYO_SEG_AUTO)};
    poyo_sched_init(&s, c, 3, true, 4);
    for (int t = 0; t <= 600; t += 5) CHECK(at(&s, t, t).seek < 0);
    // Junk input.
    CHECK(poyo_sched_step(&s, NAN, 600, 1, 0).seek < 0);
    CHECK(poyo_sched_step(&s, 5, 0, 1, 0).seek < 0);
    poyo_sched_init(&s, NULL, 0, true, 4);
    CHECK(at(&s, 5, 0).button < 0);
    // Marks never act.
    poyo_segment d[] = {SEG(10, 20, POYO_SEG_MARK), SEG(30, 40, POYO_SEG_OFF)};
    poyo_sched_init(&s, d, 2, true, 4);
    CHECK(at(&s, 15, 0).button < 0 && at(&s, 35, 1).button < 0 && at(&s, 15, 2).wake < 0);
}

static void buttons(void) {
    poyo_segment g[] = {SEG(10, 20, POYO_SEG_BUTTON), SEG(20, 24, POYO_SEG_AUTO)};
    poyo_sched s;
    poyo_sched_init(&s, g, 2, true, 4);
    poyo_step r = at(&s, 10, 0); CHECK(r.button == 0 && r.button_fresh); NEAR(r.wake, 4);
    r = at(&s, 14.1, 4.1); CHECK(r.button == 0 && !r.button_fresh);
    NEAR(poyo_sched_skip(&s, 0, 14.1, 600, 4.2), 24);        // runs on into an automatic one
    r = at(&s, 14.2, 4.3); CHECK(r.button < 0 && r.seek < 0);
    r = at(&s, 23.8, 4.5); CHECK(r.button < 0 && r.seek < 0);
    CHECK(poyo_sched_skip(&s, 7, 0, 600, 5) < 0);
    CHECK(poyo_sched_skip(&s, 0, 25, 600, 5) < 0);

    poyo_sched_init(&s, g, 1, true, 4);
    CHECK(at(&s, 19.5, 0).button < 0);                      // too late to be useful
    poyo_sched_init(&s, g, 1, false, 4);
    at(&s, 11, 0);
    CHECK(at(&s, 19.5, 100).button_fresh);                  // stays when auto hide is off
}

static void highlights(void) {
    poyo_segment g[] = {POI(100, POYO_SEG_BUTTON), SEG(0, 3, POYO_SEG_BUTTON)};
    poyo_sched s;
    poyo_sched_init(&s, g, 2, true, 4);
    poyo_step r = at(&s, 50, 0); CHECK(r.highlight == 0 && r.highlight_fresh);
    r = at(&s, 55, 5); CHECK(r.highlight == 0 && !r.highlight_fresh);
    NEAR(poyo_sched_skip(&s, 0, 55, 600, 5), 100);
    r = at(&s, 101, 6); CHECK(r.highlight < 0);
    r = at(&s, 1, 7); CHECK(r.highlight == 0 && r.highlight_fresh && r.button == 1);

    poyo_segment h[] = {POI(100, POYO_SEG_AUTO), SEG(0, 3, POYO_SEG_AUTO)};
    poyo_sched_init(&s, h, 2, true, 4);
    r = at(&s, 0, 0); NEAR(r.seek, 100); NEAR(r.range_start, 0);
    at(&s, 100, 0.2);
    NEAR(poyo_sched_undo(&s, 1), 0);
    CHECK(at(&s, 100.1, 1.1).seek < 0);                     // undo seek pending
    r = at(&s, 0.1, 1.2); NEAR(r.seek, 3); CHECK(!r.again); // undoing the jump leaves ordinary segments alone
    r = at(&s, 3, 1.4); CHECK(r.seek < 0 && r.highlight == 0);
    poyo_segment k[] = {POI(100, POYO_SEG_AUTO)};
    poyo_sched_init(&s, k, 1, true, 4);
    at(&s, 200, 0);
    CHECK(at(&s, 10, 5).seek < 0);                          // opened after it: never jump later
}

// Plays random segment sets and checks that nothing automatic is watched and that seeking always moves forward.
static unsigned rng = 1;
static double rnd(double max) { rng = rng * 1103515245u + 12345u; return (rng >> 16 & 0x7fff) / 32768.0 * max; }
static void simulation(void) {
    for (int run = 0; run < 400; run++) {
        poyo_segment g[8];
        int n = 1 + (int)rnd(8);
        for (int i = 0; i < n; i++) {
            double a = rnd(110);
            poyo_segment one = SEG(a, a + 0.5 + rnd(20), run % 2 ? POYO_SEG_AUTO : 1 + (int)rnd(4));
            g[i] = one;
        }
        poyo_sched s;
        poyo_sched_init(&s, g, n, true, 4);
        double t = 0, now = 0, rate = 0.5 + rnd(2), watched = 0, tick = 0.05 + rnd(0.2);
        int seeks = 0;
        while (t < 120 && now < 400) {
            poyo_step r = poyo_sched_step(&s, t, 120, rate, now);
            CHECK(r.seek < 0 || (r.seek > t && r.seek <= 120));
            double before = t;
            if (r.seek >= 0) { t = r.seek; seeks++; now += 0.05; continue; }
            double dt = r.wake > 0 && r.wake < tick ? r.wake : tick;
            t += dt * rate; now += dt;
            for (int i = 0; i < n; i++) if (g[i].mode == POYO_SEG_AUTO && before > g[i].start + 0.2 && before < g[i].end - 0.01) { watched += t - before; break; }
        }
        CHECK(watched < 0.01); CHECK(seeks <= n); CHECK(now < 400);
        if (run % 2) CHECK(poyo_length_without(g, n, 120) <= 120);
    }
}

static void lengths(void) {
    poyo_segment g[] = {SEG(50, 60, POYO_SEG_MARK), SEG(10, 30, POYO_SEG_AUTO), SEG(15, 20, POYO_SEG_AUTO), SEG(25, 40, POYO_SEG_BUTTON),
                       SEG(70, 80, POYO_SEG_OFF), POI(90, POYO_SEG_AUTO), SEG(95, 200, POYO_SEG_AUTO)};
    NEAR(poyo_length_without(g, N(g), 100), 100 - 30 - 10 - 5);
    NEAR(poyo_length_without(g, 0, 100), 100);
}

static void text(void) {
    char b[64];
    SAME(poyo_format_time(62, false, b, sizeof b), "1:02");
    SAME(poyo_format_time(3723.4567, true, b, sizeof b), "1:02:03.457");
    SAME(poyo_format_time(59.9999, true, b, sizeof b), "1:00.000");
    SAME(poyo_format_time(-4, false, b, sizeof b), "0:00");
    SAME(poyo_format_time(100 * 3600, false, b, sizeof b), "100:00:00");
    NEAR(poyo_parse_time("1:02:03.457"), 3723.457);
    NEAR(poyo_parse_time(" 1:02,5 "), 62.5);
    NEAR(poyo_parse_time("95"), 95);
    NEAR(poyo_parse_time("90:00"), 5400);
    const char *bad[] = {"", "abc", "1:", ":5", "1:75", "1:2:3:4", "1:02.", "1:02x", "-3", NULL};
    for (int i = 0; i < N(bad); i++) CHECK(poyo_parse_time(bad[i]) < 0);

    SAME(poyo_format_count(0, "en", ".", b, sizeof b), "0");
    SAME(poyo_format_count(999, "en-US", ".", b, sizeof b), "999");
    SAME(poyo_format_count(1000, "en", ".", b, sizeof b), "1K");
    SAME(poyo_format_count(1299, "en", ".", b, sizeof b), "1.2K");
    SAME(poyo_format_count(12999, "en", ".", b, sizeof b), "12K");
    SAME(poyo_format_count(999999, "en", ".", b, sizeof b), "999K");
    SAME(poyo_format_count(1250000000, NULL, NULL, b, sizeof b), "1.2B");
    SAME(poyo_format_count(1234, "de-DE", ",", b, sizeof b), "1234");
    SAME(poyo_format_count(1234567, "de-DE", ",", b, sizeof b), "1,2\xC2\xA0Mio.");
    SAME(poyo_format_count(12345, "ja", ".", b, sizeof b), "1.2万");
    SAME(poyo_format_count(9999, "ja_JP", ".", b, sizeof b), "9999");
    SAME(poyo_format_count(12345, "zh-Hant-TW", ".", b, sizeof b), "1.2萬");
    SAME(poyo_format_count(12345, "zh-HK", ".", b, sizeof b), "1.2萬");
    SAME(poyo_format_count(12345, "zh-Hans-CN", ".", b, sizeof b), "1.2万");
    SAME(poyo_format_count(1500, "ko-KR", ".", b, sizeof b), "1.5천");
    SAME(poyo_format_count(250000, "hi-IN", ".", b, sizeof b), "2.5\xC2\xA0लाख");
    SAME(poyo_format_count(1500, "fil", ".", b, sizeof b), "1.5K"); // must not match "fi" or similar
    SAME(poyo_format_count(-5, "en", ".", b, sizeof b), "0");
    char tiny[4];
    SAME(poyo_format_count(123456, "en", ".", tiny, sizeof tiny), "123");
}

static void votes(void) {
    poyo_votes v = {400, 100, 40, 10};
    CHECK(poyo_estimated_likes(&v) == 400); NEAR(poyo_dislike_share(&v), 0.2);
    poyo_votes hidden = {0, 100, 40, 10};
    CHECK(poyo_estimated_likes(&hidden) == 400); NEAR(poyo_dislike_share(&hidden), 0.2);
    poyo_votes w = poyo_votes_with(v, 1); CHECK(w.likes == 401 && w.dislikes == 100);
    w = poyo_votes_with(v, -1); CHECK(w.likes == 400 && w.dislikes == 101);
    w = poyo_votes_with(v, 0); CHECK(w.likes == 400 && w.dislikes == 100);
    w = poyo_votes_with(hidden, 1); CHECK(w.likes == 0 && poyo_estimated_likes(&w) == 410); // one like must not become the whole count
    poyo_votes unknown = {0, 0, -1, -1};
    w = poyo_votes_with(unknown, 1); CHECK(poyo_estimated_likes(&w) == 0);
    CHECK(poyo_estimated_likes(&unknown) == 0); NEAR(poyo_dislike_share(&unknown), 0);
}

static void thumbnails(void) {
    poyo_thumb t;
    char b[256];
    const char *u = "https://i9.ytimg.com/vi_webp/dQw4w9WgXcQ/hq720_custom_2.webp?sqp=abc&rs=x.y";
    CHECK(poyo_thumb_parse(u, &t)); SAME(t.id, "dQw4w9WgXcQ"); CHECK(t.quality == 4);
    CHECK(u[t.end_at] == '?');                               // where the tracking values begin
    CHECK(poyo_thumb_still(u, &t, 2, poyo_thumb_still_quality(t.quality, false), b, sizeof b));
    SAME(b, "https://i.ytimg.com/vi_webp/dQw4w9WgXcQ/hq720_2.webp");
    CHECK(poyo_thumb_still(u, &t, 3, poyo_thumb_still_quality(t.quality, true), b, sizeof b));
    SAME(b, "https://i.ytimg.com/vi_webp/dQw4w9WgXcQ/sd3.webp");
    CHECK(!poyo_thumb_still(u, &t, 2, 4, b, 20));
    CHECK(!poyo_thumb_still(u, &t, 4, 4, b, sizeof b));
    CHECK(poyo_thumb_parse("https://i.ytimg.com/vi/dQw4w9WgXcQ/default.jpg", &t) && t.quality == 0);
    CHECK(poyo_thumb_still_quality(0, true) == 0 && poyo_thumb_still_quality(3, false) == 4 && poyo_thumb_still_quality(5, false) == 5 && poyo_thumb_still_quality(5, true) == 3);
    const char *no[] = {NULL, "", "https://i.ytimg.com/vi/dQw4w9WgXcQ/hq720_2.jpg", "https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault_live.jpg",
        "https://i.ytimg.com/vi/dQw4w9WgXcQ/oar2.jpg", "https://i.ytimg.com/sb/dQw4w9WgXcQ/storyboard3_L2/M0.jpg", "https://i.ytimg.com/vi/short/hq720.jpg",
        "https://yt3.ggpht.com/vi/dQw4w9WgXcQ/hq720.jpg", "http://i.ytimg.com/vi/dQw4w9WgXcQ/hq720.jpg", "https://i.ytimg.com/vi/dQw4w9WgXcQ/hq720",
        "https://evil.example/.ytimg.com/vi/dQw4w9WgXcQ/hq720.jpg", "https://i.ytimg.com/vi/dQw4w9WgXcQ/hq720.", "https://i.ytimg.com", "https://x/"};
    for (int i = 0; i < N(no); i++) CHECK(!poyo_thumb_parse(no[i], &t));

    CHECK(poyo_swap_image_host("https://yt3.ggpht.com/abc=s88", b, sizeof b)); SAME(b, "https://yt4.ggpht.com/abc=s88");
    CHECK(poyo_swap_image_host("https://play-lh.googleusercontent.com/a/b", b, sizeof b)); SAME(b, "https://yt4.ggpht.com/a/b");
    CHECK(!poyo_swap_image_host("https://yt4.ggpht.com/abc", b, sizeof b));
    CHECK(!poyo_swap_image_host("https://yt3.ggpht.com.example/abc", b, sizeof b));
    CHECK(!poyo_swap_image_host("https://i.ytimg.com/vi/a/b.jpg", b, sizeof b));
    CHECK(!poyo_swap_image_host("https://yt3.ggpht.com/abc", b, 10));
}

static void colors(void) {
    uint32_t c = 0;
    int p = 0;
    CHECK(poyo_parse_color("#00D400", &c, &p) && c == 0x00d400 && p == -1);
    CHECK(poyo_parse_color("ff1684", &c, &p) && c == 0xff1684 && p == -1);
    CHECK(poyo_parse_color("#CC0202ed", &c, &p) && c == 0x0202ed && p == 80);
    CHECK(poyo_parse_color("#00FFFFFF", &c, &p) && c == 0xffffff && p == 0);
    CHECK(poyo_parse_color("#FFFFFFFF", &c, &p) && c == 0xffffff && p == 100);
    for (int want = 0; want <= 100; want++) { // every step survives the way through a byte
        char text[16];
        snprintf(text, sizeof text, "#%02X123456", (want * 255 + 50) / 100);
        CHECK(poyo_parse_color(text, &c, &p) && c == 0x123456 && p == want);
    }
    const char *no[] = {NULL, "", "#", "#12345", "#1234567", "#123456789", "##123456", "#12345G", "0x1234", "#12 456", "-123456"};
    for (int i = 0; i < N(no); i++) CHECK(!poyo_parse_color(no[i], &c, &p));
}

static void service_checks(void) {
    const double day = 86400;
    CHECK(poyo_check_due(-1, 1e9, 3 * day));
    CHECK(poyo_check_due(NAN, 1e9, 3 * day));
    CHECK(!poyo_check_due(1e9, 1e9, 3 * day));
    CHECK(!poyo_check_due(1e9, 1e9 + 3 * day - 1, 3 * day));
    CHECK(poyo_check_due(1e9, 1e9 + 3 * day, 3 * day));
    CHECK(poyo_check_due(1e9, 1e9 - 60, 3 * day)); // clock set back

    poyo_net_stats s = {0};
    NEAR(poyo_net_average(&s), 0);
    poyo_net_note(&s, 0.001, POYO_NET_FAILED); // offline: no response, so no response time
    CHECK(s.requests == 1 && s.failed == 1 && !poyo_net_good(&s)); NEAR(s.last, 0.001); NEAR(s.longest, 0); NEAR(poyo_net_average(&s), 0);
    s = (poyo_net_stats){0};
    poyo_net_note(&s, 0.001, POYO_NET_FAILED);
    poyo_net_note(&s, 0.4, POYO_NET_GOOD);
    CHECK(s.requests == 2 && s.failed == 1 && poyo_net_good(&s) == 1); NEAR(s.shortest, 0.4); NEAR(s.longest, 0.4);
    poyo_net_note(&s, 6, POYO_NET_FAILED);
    poyo_net_note(&s, 0.2, POYO_NET_LIMITED);
    CHECK(s.requests == 4 && s.failed == 2 && s.limited == 1 && s.last_result == POYO_NET_LIMITED);
    NEAR(s.shortest, 0.4); NEAR(s.longest, 0.4); NEAR(s.last, 0.2); NEAR(poyo_net_average(&s), 0.4);
    poyo_net_note(&s, -5, POYO_NET_GOOD);
    NEAR(s.shortest, 0); NEAR(s.total, 0.4); NEAR(poyo_net_average(&s), 0.2); CHECK(s.last_result == POYO_NET_GOOD);
    poyo_net_note(&s, NAN, POYO_NET_GOOD);
    NEAR(s.total, 0.4); NEAR(s.last, 0);
}

int main(void) {
    digests(); puzzle(); skipping(); replacing(); once(); overlapping(); edges(); buttons(); highlights(); simulation(); lengths(); text(); votes(); thumbnails(); colors(); service_checks();
    printf("%d checks, %d failed\n", checks, failures);
    return failures != 0;
}
