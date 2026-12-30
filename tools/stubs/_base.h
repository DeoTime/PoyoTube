// Declarations only, written from the public API for tools/check.sh. Not an SDK: nothing here can be linked or shipped.
#pragma once
#include <sys/cdefs.h>
#include <stddef.h>
#include <stdint.h>
#include <stdarg.h>
#include <stdbool.h>
#include <limits.h>
#include <float.h>
#ifdef __cplusplus
#define POYO_EXTERN extern "C"
#else
#define POYO_EXTERN extern
#endif
typedef long ssize_t; typedef long long off_t; typedef int pid_t; typedef unsigned uid_t, gid_t, mode_t; typedef int32_t dev_t;
typedef unsigned char u_char; typedef unsigned int u_int; typedef unsigned long u_long, vm_size_t; typedef int kern_return_t;
typedef unsigned int mach_port_t;
typedef long time_t; typedef int suseconds_t; typedef unsigned long clock_t;
struct timespec { time_t tv_sec; long tv_nsec; };
struct timeval { time_t tv_sec; suseconds_t tv_usec; };
