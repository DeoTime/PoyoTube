// Minimal stand-in for compile checks: declarations only.
#pragma once
#import <Foundation/Foundation.h>
#ifdef __cplusplus
extern "C" {
#endif
#ifndef POYO_STUB_OSSTATUS
#define POYO_STUB_OSSTATUS
typedef int OSStatus;
#endif
enum { errSecSuccess = 0, errSecDuplicateItem = -25299, errSecItemNotFound = -25300 };
extern const CFStringRef kSecClass, kSecClassGenericPassword, kSecAttrService, kSecAttrAccount, kSecAttrAccessGroup,
    kSecAttrAccessible, kSecAttrAccessibleAfterFirstUnlock, kSecReturnAttributes, kSecReturnData, kSecValueData, kSecMatchLimit, kSecMatchLimitOne;
OSStatus SecItemCopyMatching(CFDictionaryRef query, CFTypeRef *result);
OSStatus SecItemAdd(CFDictionaryRef attributes, CFTypeRef *result);
OSStatus SecItemDelete(CFDictionaryRef query);
#ifdef __cplusplus
}
#endif
