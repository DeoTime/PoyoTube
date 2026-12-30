#pragma once
#import <objc/NSObject.h>
@protocol OS_dispatch_object <NSObject> @end
@protocol OS_dispatch_queue <OS_dispatch_object> @end
@protocol OS_dispatch_group <OS_dispatch_object> @end
@protocol OS_dispatch_semaphore <OS_dispatch_object> @end
@protocol OS_dispatch_source <OS_dispatch_object> @end
@protocol OS_dispatch_queue_attr <OS_dispatch_object> @end
@protocol OS_dispatch_data <OS_dispatch_object> @end
typedef NSObject<OS_dispatch_object> *dispatch_object_t; typedef NSObject<OS_dispatch_queue> *dispatch_queue_t, *dispatch_queue_global_t, *dispatch_queue_main_t, *dispatch_queue_serial_t;
typedef NSObject<OS_dispatch_group> *dispatch_group_t; typedef NSObject<OS_dispatch_semaphore> *dispatch_semaphore_t; typedef NSObject<OS_dispatch_source> *dispatch_source_t; typedef NSObject<OS_dispatch_queue_attr> *dispatch_queue_attr_t; typedef NSObject<OS_dispatch_data> *dispatch_data_t;
typedef void (^dispatch_block_t)(void); typedef void (*dispatch_function_t)(void *_Nullable); typedef long dispatch_once_t; typedef uint64_t dispatch_time_t; typedef const struct dispatch_source_type_s *dispatch_source_type_t;
typedef enum : unsigned { QOS_CLASS_USER_INTERACTIVE = 0x21, QOS_CLASS_USER_INITIATED = 0x19, QOS_CLASS_DEFAULT = 0x15, QOS_CLASS_UTILITY = 0x11, QOS_CLASS_BACKGROUND = 0x09, QOS_CLASS_UNSPECIFIED = 0 } qos_class_t;
#define NSEC_PER_SEC 1000000000ull
#define NSEC_PER_MSEC 1000000ull
#define USEC_PER_SEC 1000000ull
#define NSEC_PER_USEC 1000ull
#define DISPATCH_TIME_NOW (0ull)
#define DISPATCH_TIME_FOREVER (~0ull)
#define DISPATCH_QUEUE_PRIORITY_HIGH 2
#define DISPATCH_QUEUE_PRIORITY_DEFAULT 0
#define DISPATCH_QUEUE_PRIORITY_LOW (-2)
#define DISPATCH_QUEUE_PRIORITY_BACKGROUND INT16_MIN
#define DISPATCH_QUEUE_SERIAL ((dispatch_queue_attr_t _Nullable)0)
#define DISPATCH_QUEUE_CONCURRENT (_dispatch_queue_attr_concurrent)
#define DISPATCH_SOURCE_TYPE_TIMER (&_dispatch_source_type_timer)
#define DISPATCH_TIMER_STRICT 1
NS_ASSUME_NONNULL_BEGIN
extern dispatch_queue_attr_t _dispatch_queue_attr_concurrent; extern const struct dispatch_source_type_s { long x; } _dispatch_source_type_timer;
dispatch_queue_main_t dispatch_get_main_queue(void); dispatch_queue_global_t dispatch_get_global_queue(intptr_t identifier, uintptr_t flags);
dispatch_queue_t dispatch_queue_create(const char *_Nullable label, dispatch_queue_attr_t _Nullable attr); dispatch_queue_attr_t dispatch_queue_attr_make_with_qos_class(dispatch_queue_attr_t _Nullable, qos_class_t, int);
const char *dispatch_queue_get_label(dispatch_queue_t _Nullable); void dispatch_queue_set_specific(dispatch_queue_t, const void *, void *_Nullable, dispatch_function_t _Nullable); void *_Nullable dispatch_get_specific(const void *);
void dispatch_async(dispatch_queue_t, dispatch_block_t); void dispatch_sync(dispatch_queue_t, NS_NOESCAPE dispatch_block_t); void dispatch_after(dispatch_time_t, dispatch_queue_t, dispatch_block_t);
void dispatch_once(dispatch_once_t *, NS_NOESCAPE dispatch_block_t); void dispatch_barrier_async(dispatch_queue_t, dispatch_block_t); void dispatch_barrier_sync(dispatch_queue_t, NS_NOESCAPE dispatch_block_t); void dispatch_apply(size_t, dispatch_queue_t _Nullable, NS_NOESCAPE void (^)(size_t));
dispatch_time_t dispatch_time(dispatch_time_t, int64_t); dispatch_time_t dispatch_walltime(const struct timespec *_Nullable, int64_t);
dispatch_group_t dispatch_group_create(void); void dispatch_group_enter(dispatch_group_t); void dispatch_group_leave(dispatch_group_t); void dispatch_group_async(dispatch_group_t, dispatch_queue_t, dispatch_block_t); void dispatch_group_notify(dispatch_group_t, dispatch_queue_t, dispatch_block_t); intptr_t dispatch_group_wait(dispatch_group_t, dispatch_time_t);
dispatch_semaphore_t dispatch_semaphore_create(intptr_t); intptr_t dispatch_semaphore_wait(dispatch_semaphore_t, dispatch_time_t); intptr_t dispatch_semaphore_signal(dispatch_semaphore_t);
dispatch_source_t dispatch_source_create(dispatch_source_type_t, uintptr_t, uintptr_t, dispatch_queue_t _Nullable); void dispatch_source_set_timer(dispatch_source_t, dispatch_time_t, uint64_t interval, uint64_t leeway); void dispatch_source_set_event_handler(dispatch_source_t, dispatch_block_t _Nullable); void dispatch_source_set_cancel_handler(dispatch_source_t, dispatch_block_t _Nullable); void dispatch_source_cancel(dispatch_source_t);
void dispatch_resume(dispatch_object_t); void dispatch_suspend(dispatch_object_t); void dispatch_activate(dispatch_object_t);
dispatch_block_t dispatch_block_create(unsigned long flags, dispatch_block_t); void dispatch_block_cancel(dispatch_block_t);
NS_ASSUME_NONNULL_END
