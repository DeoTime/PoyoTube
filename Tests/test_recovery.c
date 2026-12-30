#include "poyo_recovery.h"
#include <math.h>
#include <stdio.h>

static int checks, failures;
#define CHECK(c) do { checks++; if (!(c)) { failures++; printf("%s:%d: %s\n", __FILE__, __LINE__, #c); } } while (0)

static void test_failure(void) {
    poyo_recovery s = {0};
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 50.3, 1396, 100) == POYO_RECOVERY_RELOAD);
    CHECK(s.waiting && s.retried && !s.finished && s.position == 50.3);
    // A duplicate report and the initial zero on a new item must not lose the original playhead.
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 0, 0, 100.2) == POYO_RECOVERY_IDLE);
    CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, 0, 0, 100.4) == POYO_RECOVERY_IDLE);
    CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, 0.1, 1396, 101) == POYO_RECOVERY_SEEK);
    CHECK(s.position == 50.3 && s.waiting);
    CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, 0.4, 1396, 101.3) == POYO_RECOVERY_IDLE);
    CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, 50.3, 1396, 101.5) == POYO_RECOVERY_IDLE);
    CHECK(s.waiting);
    CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, 51, 1396, 102) == POYO_RECOVERY_IDLE);
    CHECK(!s.waiting && !s.finished);
    CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, 61, 1396, 113) == POYO_RECOVERY_IDLE);
    // Once playback recovers, a later interruption gets its own position and seek.
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 101, 1396, 152) == POYO_RECOVERY_RELOAD);
    CHECK(s.position == 101 && s.waiting && !s.sought && !s.resumed);
    CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, 0.4, 1396, 152.5) == POYO_RECOVERY_SEEK);
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 0, 0, 154) == POYO_RECOVERY_OPEN);
    CHECK(s.position == 101 && s.finished);
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 101, 1396, 155) == POYO_RECOVERY_IDLE);
}

static void test_native_routes(void) {
    // The context initializer can exist even when the item has no reloadPlayerWithContext:.
    for (unsigned mask = 0; mask < 16; ++mask) {
        bool context = mask & 1, item = mask & 2, media = mask & 4, tap = mask & 8;
        poyo_retry_route route = poyo_recovery_route(context, item, media, tap);
        CHECK((route == POYO_RETRY_ITEM) == (context && item));
        CHECK((route == POYO_RETRY_MEDIA) == (context && !item && media));
        CHECK((route == POYO_RETRY_TAP) == (tap && !(context && (item || media))));
        CHECK((route == POYO_RETRY_NONE) == (!tap && !(context && (item || media))));
    }
    const double stops[][2] = {{25, 1200}, {48, 1200}, {46, 60}, {17, 1400}};
    for (int i = 0; i < 4; ++i) {
        for (int media = 0; media <= 1; ++media) {
            poyo_recovery s = {0};
            poyo_retry_route route = poyo_recovery_route(true, false, media, true);
            CHECK(route == (media ? POYO_RETRY_MEDIA : POYO_RETRY_TAP));
            CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, route != POYO_RETRY_NONE,
                                       stops[i][0], stops[i][1], 100) == POYO_RECOVERY_RELOAD);
            CHECK(s.position == stops[i][0] && s.waiting);
            CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, 0.2, stops[i][1], 101) == POYO_RECOVERY_SEEK);
            CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, stops[i][0] + 1, stops[i][1], 102) == POYO_RECOVERY_IDLE);
            CHECK(s.resumed && !s.waiting);
        }
    }
}

static void test_retry_limits(void) {
    poyo_recovery s = {0};
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 25, 1200, 100) == POYO_RECOVERY_RELOAD);
    CHECK(!poyo_recovery_can_retry(&s, 48, 113.5)); // no evidence of playback yet
    CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, 26, 1200, 103) == POYO_RECOVERY_IDLE);
    CHECK(!poyo_recovery_can_retry(&s, 48, 111.99)); // a large seek alone is not enough
    CHECK(!poyo_recovery_can_retry(&s, 26, 120)); // nor is elapsed time alone
    CHECK(poyo_recovery_can_retry(&s, 48, 113.5));
    poyo_recovery stalled = s;
    CHECK(poyo_recovery_failed(&stalled, POYO_RECOVERY_AUTO, true, 26, 1200, 120) == POYO_RECOVERY_OPEN);
    CHECK(!poyo_recovery_can_retry(&stalled, 60, 180));
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 48, 1200, 113.5) == POYO_RECOVERY_RELOAD);
    CHECK(s.waiting && !s.resumed && s.position == 48);
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 48, 1200, 114) == POYO_RECOVERY_IDLE);
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 48, 1200, 115) == POYO_RECOVERY_OPEN);
    CHECK(!poyo_recovery_can_retry(&s, 90, 150));
}

static void test_stall(void) {
    poyo_recovery s = {0};
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 50.3, 1396, 100) == POYO_RECOVERY_RELOAD);
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, false, 0, 0, 102) == POYO_RECOVERY_OPEN);
    CHECK(s.position == 50.3 && !s.waiting && s.finished);
    CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, 0, 0, 112) == POYO_RECOVERY_IDLE);
    for (int i = 0; i < 3; ++i) {
        s = (poyo_recovery){0};
        double t = i == 0 ? 50.3 : i == 1 ? 0.4 : NAN;
        CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 50.3, 1396, 100) == POYO_RECOVERY_RELOAD);
        CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, 50.3, 1396, 111.9) == POYO_RECOVERY_IDLE);
        CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, t, 1396, 112) == POYO_RECOVERY_OPEN);
        CHECK(!s.waiting && s.finished && s.position == 50.3);
        CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, t, 1396, 115) == POYO_RECOVERY_IDLE);
    }
    s = (poyo_recovery){0};
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 50.3, 1396, 100) == POYO_RECOVERY_RELOAD);
    CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, 51.4, 1396, 112) == POYO_RECOVERY_IDLE);
    CHECK(!s.waiting && !s.finished && !s.sought);
}

static void test_modes(void) {
    poyo_recovery s = {0};
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_OFF, true, 50.3, 1396, 100) == POYO_RECOVERY_IDLE);
    CHECK(!s.waiting && !s.retried && !s.finished);
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_BACKUP, true, 50.3, 1396, 100) == POYO_RECOVERY_OPEN);
    CHECK(s.position == 50.3 && !s.retried && s.finished);
    s = (poyo_recovery){0};
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, false, 50.3, 1396, 100) == POYO_RECOVERY_OPEN);
    CHECK(s.position == 50.3 && !s.retried && s.finished);
    s = (poyo_recovery){0};
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_NATIVE, false, 50.3, 1396, 100) == POYO_RECOVERY_IDLE);
    CHECK(!s.retried && s.finished);
    s = (poyo_recovery){0};
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_NATIVE, true, 50.3, 1396, 100) == POYO_RECOVERY_RELOAD);
    CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_NATIVE, 50.3, 1396, 112) == POYO_RECOVERY_IDLE);
    CHECK(!s.waiting && s.finished);
    s = (poyo_recovery){0};
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 50.3, 1396, 100) == POYO_RECOVERY_RELOAD);
    CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_OFF, 0.5, 1396, 102) == POYO_RECOVERY_IDLE);
    CHECK(!s.waiting && s.finished);
}

static void test_manual(void) {
    poyo_recovery s = {0};
    CHECK(poyo_recovery_manual(&s, 18.7) == 18.7);
    CHECK(poyo_recovery_manual(&s, NAN) == 0);
    CHECK(!s.finished && !s.retried);
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 50.3, 1396, 100) == POYO_RECOVERY_RELOAD);
    CHECK(poyo_recovery_manual(&s, 0.2) == 50.3);
    CHECK(!s.waiting);
    CHECK(poyo_recovery_tick(&s, POYO_RECOVERY_AUTO, 0, 0, 115) == POYO_RECOVERY_IDLE);
    // After returning and seeking back, the new time takes priority.
    CHECK(poyo_recovery_manual(&s, 1) == 1);
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 61, 1396, 120) == POYO_RECOVERY_OPEN);
    CHECK(s.position == 61);
}

static void test_input(void) {
    CHECK(poyo_recovery_video_id("a-_12uVvb0Z"));
    CHECK(!poyo_recovery_video_id(NULL));
    CHECK(!poyo_recovery_video_id(""));
    CHECK(!poyo_recovery_video_id("1234567890"));
    CHECK(!poyo_recovery_video_id("123456789012"));
    CHECK(!poyo_recovery_video_id("1234567890/"));
    CHECK(!poyo_recovery_video_id("1234567890?"));
    CHECK(!poyo_recovery_video_id("1234567890&"));
    poyo_recovery s = {0};
    double times[] = {-1, 0, 0.75, 1395, 1396, 2000, INFINITY, NAN};
    for (unsigned i = 0; i < sizeof(times) / sizeof(*times); ++i)
        CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, times[i], 1396, 90) == POYO_RECOVERY_IDLE);
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 50.3, 0, 100) == POYO_RECOVERY_IDLE);
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 50.3, NAN, 100) == POYO_RECOVERY_IDLE);
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 50.3, INFINITY, 100) == POYO_RECOVERY_IDLE);
    CHECK(poyo_recovery_failed(&s, POYO_RECOVERY_AUTO, true, 50.3, 1396, NAN) == POYO_RECOVERY_IDLE);
    CHECK(!s.waiting && !s.retried && !s.finished);
}

int main(void) {
    test_failure();
    test_native_routes();
    test_retry_limits();
    test_stall();
    test_modes();
    test_manual();
    test_input();
    printf("%d playback recovery checks, %d failed\n", checks, failures);
    return failures != 0;
}
