#pragma once
#include <_base.h>
typedef struct os_unfair_lock_s { uint32_t _os_unfair_lock_opaque; } os_unfair_lock, *os_unfair_lock_t;
#define OS_UNFAIR_LOCK_INIT ((os_unfair_lock){0})
OVL_EXTERN void os_unfair_lock_lock(os_unfair_lock_t), os_unfair_lock_unlock(os_unfair_lock_t); OVL_EXTERN bool os_unfair_lock_trylock(os_unfair_lock_t);
