#pragma once
#include <objc/NSObjCRuntime.h>
@class NSString, NSMethodSignature, NSInvocation;
typedef struct _NSZone NSZone;
NS_ASSUME_NONNULL_BEGIN
@protocol NSObject
- (BOOL)isEqual:(nullable id)object;
@property (readonly) NSUInteger hash;
@property (readonly) Class superclass;
- (Class)class;
- (instancetype)self;
- (id)performSelector:(SEL)s;
- (id)performSelector:(SEL)s withObject:(id)o;
- (id)performSelector:(SEL)s withObject:(id)o withObject:(id)o2;
- (BOOL)isProxy;
- (BOOL)isKindOfClass:(Class)c;
- (BOOL)isMemberOfClass:(Class)c;
- (BOOL)conformsToProtocol:(Protocol *)p;
- (BOOL)respondsToSelector:(SEL)s;
@property (readonly, copy) NSString *description;
@optional
@property (readonly, copy) NSString *debugDescription;
@end
NS_ROOT_CLASS
@interface NSObject <NSObject> { Class isa; }
+ (void)load;
+ (void)initialize;
- (instancetype)init NS_DESIGNATED_INITIALIZER;
+ (instancetype)new;
+ (instancetype)alloc;
- (void)dealloc;
- (id)copy;
- (id)mutableCopy;
+ (BOOL)instancesRespondToSelector:(SEL)s;
+ (BOOL)conformsToProtocol:(Protocol *)p;
- (IMP)methodForSelector:(SEL)s;
+ (IMP)instanceMethodForSelector:(SEL)s;
- (void)doesNotRecognizeSelector:(SEL)s;
- (nullable id)forwardingTargetForSelector:(SEL)s;
- (void)forwardInvocation:(NSInvocation *)i;
- (NSMethodSignature *)methodSignatureForSelector:(SEL)s;
+ (NSMethodSignature *)instanceMethodSignatureForSelector:(SEL)s;
+ (BOOL)isSubclassOfClass:(Class)c;
+ (BOOL)resolveInstanceMethod:(SEL)s;
+ (NSUInteger)hash;
+ (Class)superclass;
+ (Class)class;
+ (NSString *)description;
+ (NSString *)debugDescription;
@end
NS_ASSUME_NONNULL_END
