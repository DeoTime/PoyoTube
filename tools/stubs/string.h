#pragma once
#include <_base.h>
POYO_EXTERN void *memcpy(void *, const void *, size_t), *memmove(void *, const void *, size_t), *memset(void *, int, size_t), *memchr(const void *, int, size_t), *memmem(const void *, size_t, const void *, size_t);
POYO_EXTERN int memcmp(const void *, const void *, size_t), strcmp(const char *, const char *), strncmp(const char *, const char *, size_t), strcasecmp(const char *, const char *), strncasecmp(const char *, const char *, size_t);
POYO_EXTERN size_t strlen(const char *), strnlen(const char *, size_t), strspn(const char *, const char *), strcspn(const char *, const char *), strlcpy(char *, const char *, size_t), strlcat(char *, const char *, size_t);
POYO_EXTERN char *strchr(const char *, int), *strrchr(const char *, int), *strstr(const char *, const char *), *strcpy(char *, const char *), *strncpy(char *, const char *, size_t), *strcat(char *, const char *), *strdup(const char *), *strndup(const char *, size_t), *strtok_r(char *, const char *, char **), *strsep(char **, const char *), *strerror(int);
POYO_EXTERN void bzero(void *, size_t);
