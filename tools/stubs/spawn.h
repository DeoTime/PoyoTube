#pragma once
#include <_base.h>
typedef void *posix_spawnattr_t, *posix_spawn_file_actions_t;
POYO_EXTERN int posix_spawn(pid_t *, const char *, const posix_spawn_file_actions_t *, const posix_spawnattr_t *, char *const[], char *const[]);
