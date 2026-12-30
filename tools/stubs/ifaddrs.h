#pragma once
#include <sys/socket.h>
struct ifaddrs { struct ifaddrs *ifa_next; char *ifa_name; unsigned int ifa_flags; struct sockaddr *ifa_addr, *ifa_netmask, *ifa_dstaddr; void *ifa_data; };
OVL_EXTERN int getifaddrs(struct ifaddrs **); OVL_EXTERN void freeifaddrs(struct ifaddrs *);
