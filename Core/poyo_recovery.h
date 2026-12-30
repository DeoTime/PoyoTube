// One session per visible, regular video. All times are in seconds.
#pragma once
#include <stdbool.h>

typedef enum {
    POYO_RECOVERY_OFF, POYO_RECOVERY_NATIVE, POYO_RECOVERY_BACKUP, POYO_RECOVERY_AUTO
} poyo_recovery_mode;
typedef enum {
    POYO_RECOVERY_IDLE, POYO_RECOVERY_RELOAD, POYO_RECOVERY_SEEK, POYO_RECOVERY_OPEN
} poyo_recovery_action;
typedef enum {
    POYO_RETRY_NONE, POYO_RETRY_ITEM, POYO_RETRY_MEDIA, POYO_RETRY_TAP
} poyo_retry_route;

typedef struct {
    double position, started;
    bool retried, waiting, sought, resumed, finished;
} poyo_recovery;

#define POYO_RECOVERY_TIMEOUT 12
#define POYO_RECOVERY_PROGRESS 10

bool poyo_recovery_video_id(const char *id);
poyo_retry_route poyo_recovery_route(bool context, bool item, bool media, bool tap);
bool poyo_recovery_can_retry(const poyo_recovery *s, double position, double now);
double poyo_recovery_manual(poyo_recovery *s, double position);
poyo_recovery_action poyo_recovery_failed(poyo_recovery *s, poyo_recovery_mode mode, bool can_reload,
                                          double position, double duration, double now);
poyo_recovery_action poyo_recovery_tick(poyo_recovery *s, poyo_recovery_mode mode,
                                        double position, double duration, double now);
