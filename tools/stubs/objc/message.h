#pragma once
#include <objc/objc.h>
#include <objc/runtime.h>
struct objc_super { __unsafe_unretained id receiver; __unsafe_unretained Class super_class; };
#if OBJC_OLD_DISPATCH_PROTOTYPES
POYO_EXTERN id objc_msgSend(id, SEL, ...), objc_msgSendSuper(struct objc_super *, SEL, ...);
#else
POYO_EXTERN void objc_msgSend(void), objc_msgSendSuper(void), objc_msgSendSuper2(void);
#endif
