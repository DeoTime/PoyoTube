#pragma once
#include <TargetConditionals.h>
#define __IPHONE_15_0 150000
#define __IPHONE_16_0 160000
#define __IPHONE_17_0 170000
#define __IPHONE_18_0 180000
#define __IPHONE_26_0 260000
#define __IPHONE_OS_VERSION_MIN_REQUIRED __ENVIRONMENT_IPHONE_OS_VERSION_MIN_REQUIRED__
#define __IPHONE_OS_VERSION_MAX_ALLOWED 180000
// The callers write API_AVAILABLE(ios(16.0), macos(13.0)); only ios is kept.
#define __OVL_AV_ios(v) __attribute__((availability(ios, introduced=v)))
#define __OVL_AV_macos(v)
#define __OVL_AV_tvos(v)
#define __OVL_AV_watchos(v)
#define __OVL_AV_visionos(v)
#define __OVL_AV_macCatalyst(v)
#define __OVL_AV1(a) __OVL_AV_##a
#define __OVL_AV2(a, ...) __OVL_AV_##a __OVL_AV1(__VA_ARGS__)
#define __OVL_PICK(_1, _2, _3, _4, N, ...) N
#define API_AVAILABLE(...) __OVL_PICK(__VA_ARGS__, , , __OVL_AV2, __OVL_AV1, )(__VA_ARGS__)
#define API_UNAVAILABLE(...)
#define API_DEPRECATED(...)
#define API_DEPRECATED_WITH_REPLACEMENT(...)
#define __OSX_AVAILABLE_STARTING(...)
#define NS_AVAILABLE_IOS(v)
#define NS_CLASS_AVAILABLE_IOS(v)
#define NS_DEPRECATED_IOS(...)
#define UIKIT_AVAILABLE_IOS_ONLY(v) API_AVAILABLE(ios(v))
