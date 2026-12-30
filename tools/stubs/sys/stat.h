#pragma once
#include <_base.h>
struct stat { dev_t st_dev; mode_t st_mode; uint16_t st_nlink; uint64_t st_ino; uid_t st_uid; gid_t st_gid; struct timespec st_mtimespec; off_t st_size; };
POYO_EXTERN int stat(const char *, struct stat *);
POYO_EXTERN int mkdir(const char *, mode_t);
