#pragma once
#include <_base.h>
OVL_EXTERN int sysctlbyname(const char *, void *, size_t *, void *, size_t);
OVL_EXTERN int sysctl(int *, u_int, void *, size_t *, void *, size_t);
