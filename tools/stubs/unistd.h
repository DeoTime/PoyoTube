#pragma once
#include <_base.h>
POYO_EXTERN int close(int), access(const char *, int), unlink(const char *), usleep(unsigned), isatty(int);
POYO_EXTERN ssize_t read(int, void *, size_t), write(int, const void *, size_t);
POYO_EXTERN pid_t getpid(void); POYO_EXTERN uid_t getuid(void); POYO_EXTERN unsigned sleep(unsigned);
#define F_OK 0
#define R_OK 4
#define W_OK 2
