#pragma once
#include <_base.h>
#define O_RDONLY 0
#define O_WRONLY 1
#define O_RDWR 2
#define O_CREAT 0x200
#define O_TRUNC 0x400
POYO_EXTERN int open(const char *, int, ...), fcntl(int, int, ...);
