#pragma once
typedef struct dl_info { const char *dli_fname; void *dli_fbase; const char *dli_sname; void *dli_saddr; } Dl_info;
#define RTLD_LAZY 1
#define RTLD_NOW 2
#define RTLD_NOLOAD 0x10
#define RTLD_DEFAULT ((void *)-2)
extern void *dlopen(const char *, int), *dlsym(void *, const char *); extern int dlclose(void *), dladdr(const void *, Dl_info *); extern char *dlerror(void);
