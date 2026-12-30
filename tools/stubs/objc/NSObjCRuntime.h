#pragma once
#include <objc/objc.h>
typedef long NSInteger; typedef unsigned long NSUInteger;
#define NSIntegerMax LONG_MAX
#define NSIntegerMin LONG_MIN
#define NSUIntegerMax ULONG_MAX
#define NS_ENUM(...) POYO_ENUM_PICK(__VA_ARGS__, POYO_ENUM2, POYO_ENUM1, )(__VA_ARGS__)
#define POYO_ENUM_PICK(_1, _2, N, ...) N
#define POYO_ENUM1(t) enum __attribute__((enum_extensibility(open))) : t
#define POYO_ENUM2(t, n) enum __attribute__((enum_extensibility(open))) n : t n; enum n : t
#define NS_CLOSED_ENUM(t, n) enum __attribute__((enum_extensibility(closed))) n : t n; enum n : t
#define NS_OPTIONS(t, n) enum __attribute__((flag_enum, enum_extensibility(open))) n : t n; enum __attribute__((flag_enum)) n : t
#define NS_ERROR_ENUM(d, n) NS_ENUM(NSInteger, n)
#define NS_DESIGNATED_INITIALIZER __attribute__((objc_designated_initializer))
#define NS_UNAVAILABLE __attribute__((unavailable))
#define NS_REQUIRES_SUPER __attribute__((objc_requires_super))
#define NS_REQUIRES_NIL_TERMINATION __attribute__((sentinel(0, 1)))
#define NS_RETURNS_RETAINED __attribute__((ns_returns_retained))
#define NS_RETURNS_NOT_RETAINED __attribute__((ns_returns_not_retained))
#define NS_RETURNS_INNER_POINTER __attribute__((objc_returns_inner_pointer))
#define NS_NOESCAPE __attribute__((noescape))
#define NS_FORMAT_FUNCTION(f, a) __attribute__((format(__NSString__, f, a)))
#define NS_FORMAT_ARGUMENT(a) __attribute__((format_arg(a)))
#define NS_STRING_ENUM
#define NS_EXTENSIBLE_STRING_ENUM
#define NS_TYPED_ENUM
#define NS_TYPED_EXTENSIBLE_ENUM
#define NS_SWIFT_NAME(...)
#define NS_REFINED_FOR_SWIFT
#define NS_ROOT_CLASS __attribute__((objc_root_class))
#define NS_INLINE static __inline__ __attribute__((always_inline))
#define NS_ASSUME_NONNULL_BEGIN _Pragma("clang assume_nonnull begin")
#define NS_ASSUME_NONNULL_END _Pragma("clang assume_nonnull end")
#define FOUNDATION_EXPORT POYO_EXTERN
#define FOUNDATION_EXTERN POYO_EXTERN
#define UIKIT_EXTERN POYO_EXTERN
