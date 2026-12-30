#pragma once
#include <_base.h>
POYO_EXTERN int sysctlbyname(const char *, void *, size_t *, void *, size_t);
POYO_EXTERN int sysctl(int *, u_int, void *, size_t *, void *, size_t);
