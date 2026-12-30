#pragma once
#include <_base.h>
#define EXIT_SUCCESS 0
#define EXIT_FAILURE 1
OVL_EXTERN void *malloc(size_t), *calloc(size_t, size_t), *realloc(void *, size_t), free(void *), abort(void) __attribute__((noreturn)), exit(int) __attribute__((noreturn));
OVL_EXTERN int abs(int), atoi(const char *), rand(void), atexit(void (*)(void));
OVL_EXTERN long labs(long), atol(const char *), strtol(const char *, char **, int);
OVL_EXTERN long long llabs(long long), strtoll(const char *, char **, int);
OVL_EXTERN unsigned long strtoul(const char *, char **, int);
OVL_EXTERN unsigned long long strtoull(const char *, char **, int);
OVL_EXTERN double atof(const char *), strtod(const char *, char **);
OVL_EXTERN char *getenv(const char *);
OVL_EXTERN int setenv(const char *, const char *, int);
OVL_EXTERN void qsort(void *, size_t, size_t, int (*)(const void *, const void *));
OVL_EXTERN uint32_t arc4random(void), arc4random_uniform(uint32_t);
OVL_EXTERN void arc4random_buf(void *, size_t);
