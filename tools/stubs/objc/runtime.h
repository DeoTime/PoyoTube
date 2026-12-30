#pragma once
#include <objc/NSObjCRuntime.h>
typedef struct objc_method *Method; typedef struct objc_ivar *Ivar; typedef struct objc_category *Category; typedef struct objc_property *objc_property_t;
struct objc_method_description { SEL name; char *types; };
typedef struct { const char *name, *value; } objc_property_attribute_t;
@class Protocol;

typedef enum : uintptr_t { OBJC_ASSOCIATION_ASSIGN = 0, OBJC_ASSOCIATION_RETAIN_NONATOMIC = 1, OBJC_ASSOCIATION_COPY_NONATOMIC = 3, OBJC_ASSOCIATION_RETAIN = 01401, OBJC_ASSOCIATION_COPY = 01403 } objc_AssociationPolicy;

OVL_EXTERN id object_getIvar(id, Ivar), objc_getAssociatedObject(id, const void *), class_createInstance(Class, size_t);
OVL_EXTERN void object_setIvar(id, Ivar, id), object_setIvarWithStrongDefault(id, Ivar, id), objc_setAssociatedObject(id, const void *, id, objc_AssociationPolicy), objc_removeAssociatedObjects(id);
OVL_EXTERN Class object_getClass(id), object_setClass(id, Class), objc_getClass(const char *), objc_getMetaClass(const char *), objc_lookUpClass(const char *), class_getSuperclass(Class), objc_allocateClassPair(Class, const char *, size_t);
OVL_EXTERN Class *objc_copyClassList(unsigned *);
OVL_EXTERN int objc_getClassList(Class *, int);
OVL_EXTERN void objc_registerClassPair(Class), objc_disposeClassPair(Class);
OVL_EXTERN const char *class_getName(Class), *class_getImageName(Class), *method_getTypeEncoding(Method), *ivar_getName(Ivar), *ivar_getTypeEncoding(Ivar), *property_getName(objc_property_t), *property_getAttributes(objc_property_t), *protocol_getName(Protocol *);
OVL_EXTERN BOOL object_isClass(id), class_isMetaClass(Class), class_respondsToSelector(Class, SEL), class_conformsToProtocol(Class, Protocol *), class_addMethod(Class, SEL, IMP, const char *), class_addIvar(Class, const char *, size_t, uint8_t, const char *), class_addProtocol(Class, Protocol *), sel_isEqual(SEL, SEL);
OVL_EXTERN size_t class_getInstanceSize(Class);
OVL_EXTERN Method class_getInstanceMethod(Class, SEL), class_getClassMethod(Class, SEL), *class_copyMethodList(Class, unsigned *);
OVL_EXTERN Ivar class_getInstanceVariable(Class, const char *), class_getClassVariable(Class, const char *), *class_copyIvarList(Class, unsigned *);
OVL_EXTERN objc_property_t class_getProperty(Class, const char *), *class_copyPropertyList(Class, unsigned *);
OVL_EXTERN void method_getReturnType(Method, char *, size_t), method_getArgumentType(Method, unsigned, char *, size_t);
OVL_EXTERN char *property_copyAttributeValue(objc_property_t, const char *), *method_copyReturnType(Method), *method_copyArgumentType(Method, unsigned);
OVL_EXTERN IMP class_getMethodImplementation(Class, SEL), class_replaceMethod(Class, SEL, IMP, const char *), method_getImplementation(Method), method_setImplementation(Method, IMP), imp_implementationWithBlock(id);
OVL_EXTERN BOOL imp_removeBlock(IMP);
OVL_EXTERN id imp_getBlock(IMP);
OVL_EXTERN SEL method_getName(Method);
OVL_EXTERN unsigned method_getNumberOfArguments(Method);
OVL_EXTERN void method_exchangeImplementations(Method, Method);
OVL_EXTERN ptrdiff_t ivar_getOffset(Ivar);
OVL_EXTERN Protocol *objc_getProtocol(const char *);
OVL_EXTERN struct objc_method_description protocol_getMethodDescription(Protocol *, SEL, BOOL, BOOL);
OVL_EXTERN const char **objc_copyImageNames(unsigned *), **objc_copyClassNamesForImage(const char *, unsigned *);
