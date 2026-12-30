#pragma once
#include <netinet/in.h>
POYO_EXTERN int inet_pton(int, const char *, void *); POYO_EXTERN const char *inet_ntop(int, const void *, char *, socklen_t);
