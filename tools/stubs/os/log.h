#pragma once
#import <objc/NSObject.h>
@protocol OS_os_log <NSObject> @end
typedef NSObject<OS_os_log> *os_log_t;
typedef enum : uint8_t { OS_LOG_TYPE_DEFAULT = 0, OS_LOG_TYPE_INFO = 1, OS_LOG_TYPE_DEBUG = 2, OS_LOG_TYPE_ERROR = 16, OS_LOG_TYPE_FAULT = 17 } os_log_type_t;
extern os_log_t _Nonnull os_log_create(const char *_Nonnull subsystem, const char *_Nonnull category);
extern os_log_t _Nonnull _os_log_default_(void);
extern bool os_log_type_enabled(os_log_t _Nonnull, os_log_type_t);
extern void _poyo_os_log(os_log_t _Nonnull, os_log_type_t, const char *_Nonnull fmt, ...) __attribute__((format(os_log, 3, 4)));
#define OS_LOG_DEFAULT _os_log_default_()
#define os_log_with_type(l, t, ...) _poyo_os_log(l, t, __VA_ARGS__)
#define os_log(l, ...) _poyo_os_log(l, OS_LOG_TYPE_DEFAULT, __VA_ARGS__)
#define os_log_info(l, ...) _poyo_os_log(l, OS_LOG_TYPE_INFO, __VA_ARGS__)
#define os_log_debug(l, ...) _poyo_os_log(l, OS_LOG_TYPE_DEBUG, __VA_ARGS__)
#define os_log_error(l, ...) _poyo_os_log(l, OS_LOG_TYPE_ERROR, __VA_ARGS__)
#define os_log_fault(l, ...) _poyo_os_log(l, OS_LOG_TYPE_FAULT, __VA_ARGS__)
