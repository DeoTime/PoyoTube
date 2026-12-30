#pragma once
#include <_base.h>
typedef struct __sFILE FILE;
extern FILE *__stdinp, *__stdoutp, *__stderrp;
#define stdin __stdinp
#define stdout __stdoutp
#define stderr __stderrp
#define EOF (-1)
#define SEEK_SET 0
#define SEEK_CUR 1
#define SEEK_END 2
OVL_EXTERN int printf(const char *, ...) __attribute__((format(printf, 1, 2)));
OVL_EXTERN int fprintf(FILE *, const char *, ...) __attribute__((format(printf, 2, 3)));
OVL_EXTERN int snprintf(char *, size_t, const char *, ...) __attribute__((format(printf, 3, 4)));
OVL_EXTERN int vsnprintf(char *, size_t, const char *, va_list);
OVL_EXTERN int sscanf(const char *, const char *, ...) __attribute__((format(scanf, 2, 3)));
OVL_EXTERN int puts(const char *), fputs(const char *, FILE *), fclose(FILE *), fflush(FILE *), fseek(FILE *, long, int), remove(const char *), rename(const char *, const char *);
OVL_EXTERN FILE *fopen(const char *, const char *);
OVL_EXTERN size_t fread(void *, size_t, size_t, FILE *), fwrite(const void *, size_t, size_t, FILE *);
OVL_EXTERN long ftell(FILE *);
OVL_EXTERN char *fgets(char *, int, FILE *);
