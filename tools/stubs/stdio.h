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
POYO_EXTERN int printf(const char *, ...) __attribute__((format(printf, 1, 2)));
POYO_EXTERN int fprintf(FILE *, const char *, ...) __attribute__((format(printf, 2, 3)));
POYO_EXTERN int snprintf(char *, size_t, const char *, ...) __attribute__((format(printf, 3, 4)));
POYO_EXTERN int vsnprintf(char *, size_t, const char *, va_list);
POYO_EXTERN int sscanf(const char *, const char *, ...) __attribute__((format(scanf, 2, 3)));
POYO_EXTERN int puts(const char *), fputs(const char *, FILE *), fclose(FILE *), fflush(FILE *), fseek(FILE *, long, int), remove(const char *), rename(const char *, const char *);
POYO_EXTERN FILE *fopen(const char *, const char *);
POYO_EXTERN size_t fread(void *, size_t, size_t, FILE *), fwrite(const void *, size_t, size_t, FILE *);
POYO_EXTERN long ftell(FILE *);
POYO_EXTERN char *fgets(char *, int, FILE *);
