#pragma once
#include <_base.h>
typedef struct { uint32_t numer, denom; } mach_timebase_info_data_t;
extern uint64_t mach_absolute_time(void), mach_continuous_time(void); extern kern_return_t mach_timebase_info(mach_timebase_info_data_t *);
