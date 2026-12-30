#pragma once
#include <_base.h>
#include <Availability.h>
typedef struct objc_class *Class;
struct objc_object { Class isa; };
typedef struct objc_object *id;
typedef struct objc_selector *SEL;
#if OBJC_OLD_DISPATCH_PROTOTYPES
typedef id (*IMP)(id, SEL, ...);
#else
typedef void (*IMP)(void);
#endif
typedef bool BOOL;
#define YES __objc_yes
#define NO __objc_no
#define Nil ((void *)0)
#ifndef nil
#define nil ((void *)0)
#endif
POYO_EXTERN const char *sel_getName(SEL); POYO_EXTERN SEL sel_registerName(const char *); POYO_EXTERN const char *object_getClassName(id);
