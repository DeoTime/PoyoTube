#pragma once
#include <_base.h>
struct tm { int tm_sec, tm_min, tm_hour, tm_mday, tm_mon, tm_year, tm_wday, tm_yday, tm_isdst; long tm_gmtoff; char *tm_zone; };
typedef enum { CLOCK_REALTIME = 0, CLOCK_MONOTONIC = 6, CLOCK_MONOTONIC_RAW = 4, CLOCK_UPTIME_RAW = 8 } clockid_t;
#define CLOCKS_PER_SEC 1000000UL
POYO_EXTERN time_t time(time_t *), mktime(struct tm *);
POYO_EXTERN struct tm *localtime_r(const time_t *, struct tm *), *gmtime_r(const time_t *, struct tm *);
POYO_EXTERN size_t strftime(char *, size_t, const char *, const struct tm *);
POYO_EXTERN int clock_gettime(clockid_t, struct timespec *), nanosleep(const struct timespec *, struct timespec *);
POYO_EXTERN uint64_t clock_gettime_nsec_np(clockid_t);
POYO_EXTERN clock_t clock(void);
