#pragma once
#import <dispatch/dispatch.h>
NS_ASSUME_NONNULL_BEGIN
@protocol OS_nw_path_monitor <NSObject> @end
@protocol OS_nw_path <NSObject> @end
typedef NSObject<OS_nw_path_monitor> *nw_path_monitor_t; typedef NSObject<OS_nw_path> *nw_path_t;
typedef enum { nw_path_status_invalid, nw_path_status_satisfied, nw_path_status_unsatisfied, nw_path_status_satisfiable } nw_path_status_t; typedef enum { nw_interface_type_other, nw_interface_type_wifi, nw_interface_type_cellular, nw_interface_type_wired, nw_interface_type_loopback } nw_interface_type_t;
extern nw_path_monitor_t nw_path_monitor_create(void); extern void nw_path_monitor_set_queue(nw_path_monitor_t, dispatch_queue_t); extern void nw_path_monitor_set_update_handler(nw_path_monitor_t, void (^)(nw_path_t path)); extern void nw_path_monitor_start(nw_path_monitor_t); extern void nw_path_monitor_cancel(nw_path_monitor_t); extern nw_path_status_t nw_path_get_status(nw_path_t); extern bool nw_path_is_expensive(nw_path_t), nw_path_is_constrained(nw_path_t), nw_path_uses_interface_type(nw_path_t, nw_interface_type_t);
NS_ASSUME_NONNULL_END
