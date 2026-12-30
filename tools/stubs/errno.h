#pragma once
extern int *__error(void);
#define errno (*__error())
#define ENOENT 2
#define EINTR 4
#define EAGAIN 35
