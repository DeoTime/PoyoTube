#pragma once
#include <_base.h>
typedef struct _opaque_pthread_t *pthread_t; typedef struct { long s; char o[56]; } pthread_mutex_t, pthread_rwlock_t; typedef unsigned long pthread_key_t; typedef struct { long s; char o[8]; } pthread_once_t;
#define PTHREAD_MUTEX_INITIALIZER {0x32AAABA7, {0}}
#define PTHREAD_RWLOCK_INITIALIZER {0x2DA8B3B4, {0}}
POYO_EXTERN int pthread_mutex_init(pthread_mutex_t *, const void *), pthread_mutex_lock(pthread_mutex_t *), pthread_mutex_unlock(pthread_mutex_t *), pthread_mutex_trylock(pthread_mutex_t *), pthread_main_np(void);
POYO_EXTERN int pthread_rwlock_rdlock(pthread_rwlock_t *), pthread_rwlock_wrlock(pthread_rwlock_t *), pthread_rwlock_unlock(pthread_rwlock_t *);
POYO_EXTERN pthread_t pthread_self(void);
