#pragma once
typedef void (*sig_t)(int);
#define SIGABRT 6
#define SIGSEGV 11
#define SIGTERM 15
extern sig_t signal(int, sig_t); extern int raise(int);
