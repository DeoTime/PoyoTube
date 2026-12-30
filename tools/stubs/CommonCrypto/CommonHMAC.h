#pragma once
#include <stdint.h>
#include <stddef.h>
enum { kCCHmacAlgSHA1, kCCHmacAlgMD5, kCCHmacAlgSHA256, kCCHmacAlgSHA384, kCCHmacAlgSHA512 }; typedef uint32_t CCHmacAlgorithm;
extern void CCHmac(CCHmacAlgorithm, const void *key, size_t keyLength, const void *data, size_t dataLength, void *macOut);
