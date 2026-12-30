#pragma once
#include <stdint.h>
typedef uint32_t CC_LONG;
#define CC_MD5_DIGEST_LENGTH 16
#define CC_SHA1_DIGEST_LENGTH 20
#define CC_SHA256_DIGEST_LENGTH 32
#define CC_SHA512_DIGEST_LENGTH 64
typedef struct { uint32_t count[2], hash[8], wbuf[16]; } CC_SHA256_CTX;
extern unsigned char *CC_MD5(const void *data, CC_LONG len, unsigned char *md), *CC_SHA1(const void *, CC_LONG, unsigned char *), *CC_SHA256(const void *, CC_LONG, unsigned char *), *CC_SHA512(const void *, CC_LONG, unsigned char *);
extern int CC_SHA256_Init(CC_SHA256_CTX *), CC_SHA256_Update(CC_SHA256_CTX *, const void *, CC_LONG), CC_SHA256_Final(unsigned char *, CC_SHA256_CTX *);
