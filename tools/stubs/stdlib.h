#pragma once
#include <_base.h>
#define EXIT_SUCCESS 0
#define EXIT_FAILURE 1
POYO_EXTERN void *malloc(size_t), *calloc(size_t, size_t), *realloc(void *, size_t), free(void *), abort(void) __attribute__((noreturn)), exit(int) __attribute__((noreturn));
POYO_EXTERN int abs(int), atoi(const char *), rand(void), atexit(void (*)(void));
POYO_EXTERN long labs(long), atol(const char *), strtol(const char *, char **, int);
POYO_EXTERN long long llabs(long long), strtoll(const char *, char **, int);
POYO_EXTERN unsigned long strtoul(const char *, char **, int);
POYO_EXTERN unsigned long long strtoull(const char *, char **, int);
POYO_EXTERN double atof(const char *), strtod(const char *, char **);
POYO_EXTERN char *getenv(const char *);
POYO_EXTERN int setenv(const char *, const char *, int);
POYO_EXTERN void qsort(void *, size_t, size_t, int (*)(const void *, const void *));
POYO_EXTERN uint32_t arc4random(void), arc4random_uniform(uint32_t);
POYO_EXTERN void arc4random_buf(void *, size_t);
