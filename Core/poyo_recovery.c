#include "poyo_recovery.h"
#include <math.h>

bool poyo_recovery_video_id(const char *id) {
    if (!id) return false;
    for (int i = 0; i < 11; ++i) {
        char c = id[i];
        if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
              (c >= '0' && c <= '9') || c == '-' || c == '_')) return false;
    }
    return id[11] == 0;
}

poyo_retry_route poyo_recovery_route(bool context, bool item, bool media, bool tap) {
    if (context && item) return POYO_RETRY_ITEM;
    if (context && media) return POYO_RETRY_MEDIA;
    return tap ? POYO_RETRY_TAP : POYO_RETRY_NONE;
}

bool poyo_recovery_can_retry(const poyo_recovery *s, double position, double now) {
    if (s->finished || s->waiting || !isfinite(position) || !isfinite(now)) return false;
    // One attempt per interruption. Both clocks must advance before a later stop can retry again.
    return !s->retried || (s->resumed && now - s->started >= POYO_RECOVERY_TIMEOUT &&
                           position - s->position >= POYO_RECOVERY_PROGRESS);
}

static poyo_recovery_action finish(poyo_recovery *s, poyo_recovery_mode mode) {
    s->finished = true;
    s->waiting = false;
    return mode == POYO_RECOVERY_AUTO || mode == POYO_RECOVERY_BACKUP ? POYO_RECOVERY_OPEN : POYO_RECOVERY_IDLE;
}

double poyo_recovery_manual(poyo_recovery *s, double position) {
    // A tap during the reload should keep the original time and cancel any delayed automatic handoff.
    if (!isfinite(position) || position < 0) position = 0;
    if (s->waiting && position < 3 && position < s->position) position = s->position;
    s->waiting = false;
    return position;
}

poyo_recovery_action poyo_recovery_failed(poyo_recovery *s, poyo_recovery_mode mode, bool can_reload,
                                          double position, double duration, double now) {
    if (s->finished || mode == POYO_RECOVERY_OFF || !isfinite(now)) return POYO_RECOVERY_IDLE;
    if (s->waiting) {
        // The same failure can arrive more than once. Never replace the saved position with the reload's zero.
        if (now - s->started < 1) return POYO_RECOVERY_IDLE;
        return finish(s, mode);
    }
    // Let YouTube handle startup failures, end of playback and items without a known duration.
    if (!isfinite(position) || !isfinite(duration) || position < 1 || duration - position <= 1)
        return POYO_RECOVERY_IDLE;
    bool retry = can_reload && mode != POYO_RECOVERY_BACKUP && poyo_recovery_can_retry(s, position, now);
    s->position = position;
    if (!retry) return finish(s, mode);
    s->retried = s->waiting = true;
    s->resumed = s->sought = false;
    s->started = now;
    return POYO_RECOVERY_RELOAD;
}

poyo_recovery_action poyo_recovery_tick(poyo_recovery *s, poyo_recovery_mode mode,
                                        double position, double duration, double now) {
    if (!s->waiting || !isfinite(now)) return POYO_RECOVERY_IDLE;
    if (mode == POYO_RECOVERY_OFF) return finish(s, mode);
    if (isfinite(position) && isfinite(duration) && duration > s->position) {
        if (position > s->position + 0.5) {
            s->waiting = false;
            s->resumed = true;
            return POYO_RECOVERY_IDLE;
        }
        // Some versions keep the position. Only seek after a fresh item actually starts near zero.
        if (!s->sought && now - s->started < POYO_RECOVERY_TIMEOUT &&
            position > 0 && position < 3 && s->position - position > 1) {
            s->sought = true;
            return POYO_RECOVERY_SEEK;
        }
    }
    return now - s->started >= POYO_RECOVERY_TIMEOUT ? finish(s, mode) : POYO_RECOVERY_IDLE;
}
