#pragma once
#include <objc/NSObjCRuntime.h>
#include <assert.h>
#include <ctype.h>
#include <errno.h>
#include <locale.h>
#include <math.h>
#include <setjmp.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#define CF_ENUM NS_ENUM
#define CF_OPTIONS NS_OPTIONS
#define CF_EXPORT POYO_EXTERN
#define CF_BRIDGED_TYPE(T) __attribute__((objc_bridge(T)))
#define CF_CONSUMED __attribute__((cf_consumed))
#define CF_RETURNS_RETAINED __attribute__((cf_returns_retained))
#define CF_RETURNS_NOT_RETAINED __attribute__((cf_returns_not_retained))
#define CF_IMPLICIT_BRIDGING_ENABLED _Pragma("clang arc_cf_code_audited begin")
#define CF_IMPLICIT_BRIDGING_DISABLED _Pragma("clang arc_cf_code_audited end")
CF_IMPLICIT_BRIDGING_ENABLED
typedef const void *CF_BRIDGED_TYPE(id) CFTypeRef;
typedef const struct CF_BRIDGED_TYPE(NSString) __CFString *CFStringRef; typedef struct CF_BRIDGED_TYPE(NSMutableString) __CFString_m *CFMutableStringRef;
typedef const struct CF_BRIDGED_TYPE(NSArray) __CFArray *CFArrayRef; typedef const struct CF_BRIDGED_TYPE(NSDictionary) __CFDictionary *CFDictionaryRef; typedef struct CF_BRIDGED_TYPE(NSMutableDictionary) __CFDictionary_m *CFMutableDictionaryRef;
typedef const struct CF_BRIDGED_TYPE(NSData) __CFData *CFDataRef; typedef struct CF_BRIDGED_TYPE(NSMutableData) __CFData_m *CFMutableDataRef; typedef const struct CF_BRIDGED_TYPE(NSURL) __CFURL *CFURLRef; typedef const struct CF_BRIDGED_TYPE(NSNumber) __CFNumber *CFNumberRef; typedef const struct CF_BRIDGED_TYPE(NSNumber) __CFBoolean *CFBooleanRef; typedef struct CF_BRIDGED_TYPE(NSError) __CFError *CFErrorRef;
typedef const struct __CFAllocator *CFAllocatorRef; typedef struct __CFRunLoop *CFRunLoopRef; typedef CFStringRef CFRunLoopMode; typedef struct __CFNotificationCenter *CFNotificationCenterRef; typedef struct __CFBundle *CFBundleRef;
typedef long CFIndex; typedef unsigned long CFTypeID, CFOptionFlags, CFHashCode; typedef double CFTimeInterval, CFAbsoluteTime; typedef unsigned char Boolean; typedef uint32_t CFStringEncoding; typedef unsigned char UInt8; typedef int32_t SInt32, OSStatus; typedef uint32_t UInt32, FourCharCode, OSType; typedef unsigned short UniChar; typedef float Float32; typedef double Float64;
typedef struct { CFIndex location, length; } CFRange;
typedef NS_ENUM(CFIndex, CFComparisonResult) { kCFCompareLessThan = -1, kCFCompareEqualTo, kCFCompareGreaterThan };
typedef NS_OPTIONS(CFOptionFlags, CFStringCompareFlags) { kCFCompareCaseInsensitive = 1, kCFCompareBackwards = 4 };
enum { kCFStringEncodingUTF8 = 0x08000100 };
extern const CFAllocatorRef kCFAllocatorDefault; extern const CFBooleanRef kCFBooleanTrue, kCFBooleanFalse; extern const CFRunLoopMode kCFRunLoopDefaultMode, kCFRunLoopCommonModes;
extern CFTypeRef CFRetain(CFTypeRef); extern void CFRelease(CFTypeRef); extern CFTypeID CFGetTypeID(CFTypeRef), CFStringGetTypeID(void); extern CFAbsoluteTime CFAbsoluteTimeGetCurrent(void); extern Boolean CFEqual(CFTypeRef, CFTypeRef);
extern CFComparisonResult CFStringCompare(CFStringRef, CFStringRef, CFStringCompareFlags); extern CFIndex CFStringGetLength(CFStringRef), CFArrayGetCount(CFArrayRef), CFGetRetainCount(CFTypeRef);
extern CFBundleRef CFBundleGetMainBundle(void); extern CFStringRef CFBundleGetIdentifier(CFBundleRef);
extern CFRunLoopRef CFRunLoopGetMain(void); extern void CFRunLoopPerformBlock(CFRunLoopRef, CFTypeRef, void (^)(void)), CFRunLoopWakeUp(CFRunLoopRef);
typedef void (*CFNotificationCallback)(CFNotificationCenterRef, void *, CFStringRef, const void *, CFDictionaryRef);
typedef NS_ENUM(CFIndex, CFNotificationSuspensionBehavior) { CFNotificationSuspensionBehaviorDrop = 1, CFNotificationSuspensionBehaviorCoalesce, CFNotificationSuspensionBehaviorHold, CFNotificationSuspensionBehaviorDeliverImmediately };
extern CFNotificationCenterRef CFNotificationCenterGetDarwinNotifyCenter(void); extern void CFNotificationCenterAddObserver(CFNotificationCenterRef, const void *, CFNotificationCallback, CFStringRef, const void *, CFNotificationSuspensionBehavior), CFNotificationCenterPostNotification(CFNotificationCenterRef, CFStringRef, const void *, CFDictionaryRef, Boolean), CFNotificationCenterRemoveObserver(CFNotificationCenterRef, const void *, CFStringRef, const void *);
#define CFSTR(s) ((CFStringRef)__builtin___CFStringMakeConstantString("" s ""))
CF_IMPLICIT_BRIDGING_DISABLED
