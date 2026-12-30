#pragma once
#include <sys/socket.h>
struct addrinfo { int ai_flags, ai_family, ai_socktype, ai_protocol; socklen_t ai_addrlen; char *ai_canonname; struct sockaddr *ai_addr; struct addrinfo *ai_next; };
#define AI_NUMERICHOST 4
#define NI_NUMERICHOST 2
#define NI_MAXHOST 1025
POYO_EXTERN int getaddrinfo(const char *, const char *, const struct addrinfo *, struct addrinfo **), getnameinfo(const struct sockaddr *, socklen_t, char *, socklen_t, char *, socklen_t, int); POYO_EXTERN void freeaddrinfo(struct addrinfo *); POYO_EXTERN const char *gai_strerror(int);
