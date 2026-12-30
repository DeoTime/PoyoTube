#pragma once
#include <_base.h>
typedef uint8_t sa_family_t; typedef uint32_t socklen_t;
struct sockaddr { uint8_t sa_len; sa_family_t sa_family; char sa_data[14]; };
struct sockaddr_storage { uint8_t ss_len; sa_family_t ss_family; char pad[126]; };
#define AF_UNSPEC 0
#define AF_INET 2
#define AF_INET6 30
#define SOCK_STREAM 1
#define SOCK_DGRAM 2
POYO_EXTERN int socket(int, int, int), connect(int, const struct sockaddr *, socklen_t);
