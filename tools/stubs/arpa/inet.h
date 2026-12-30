#pragma once
#include <netinet/in.h>
OVL_EXTERN int inet_pton(int, const char *, void *); OVL_EXTERN const char *inet_ntop(int, const void *, char *, socklen_t);
