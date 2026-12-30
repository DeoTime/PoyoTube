#pragma once
#import <CoreFoundation/CoreFoundation.h>
#import <objc/NSObject.h>
#import <dispatch/dispatch.h>
#import <CoreGraphics/CGGeometry.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <time.h>
#include <unistd.h>
NS_ASSUME_NONNULL_BEGIN
@class NSArray<ObjectType>, NSMutableArray<ObjectType>, NSDictionary<KeyType, ObjectType>, NSSet<ObjectType>, NSEnumerator<ObjectType>, NSOrderedSet<ObjectType>;
@class NSString, NSData, NSDate, NSError, NSURL, NSNumber, NSCoder, NSLocale, NSIndexSet, NSCharacterSet, NSPredicate, NSSortDescriptor, NSTimeZone, NSOperationQueue, NSURLRequest, NSURLResponse, NSCalendar, NSProgress, NSAttributedString, NSURLCache, NSHTTPCookieStorage, NSURLCredential, NSURLAuthenticationChallenge, NSRunLoop, NSUUID, NSDateComponents, NSItemProvider;

typedef double NSTimeInterval; typedef unsigned short unichar;
#define NS_BLOCKS_AVAILABLE 1
#define NSFoundationVersionNumber_iOS_9_x_Max 1299
#ifndef MIN
#define MIN(A, B) ({ __typeof__(A) __a = (A); __typeof__(B) __b = (B); __a < __b ? __a : __b; })
#define MAX(A, B) ({ __typeof__(A) __a = (A); __typeof__(B) __b = (B); __a < __b ? __b : __a; })
#define ABS(A) ({ __typeof__(A) __a = (A); __a < 0 ? -__a : __a; })
#endif
typedef NS_CLOSED_ENUM(NSInteger, NSComparisonResult) { NSOrderedAscending = -1L, NSOrderedSame, NSOrderedDescending };
typedef NSComparisonResult (^NSComparator)(id a, id b);
typedef NS_OPTIONS(NSUInteger, NSEnumerationOptions) { NSEnumerationConcurrent = 1, NSEnumerationReverse = 2 };
typedef NS_OPTIONS(NSUInteger, NSSortOptions) { NSSortConcurrent = 1, NSSortStable = 16 };
typedef NS_ENUM(NSInteger, NSQualityOfService) { NSQualityOfServiceUserInteractive = 0x21, NSQualityOfServiceUserInitiated = 0x19, NSQualityOfServiceUtility = 0x11, NSQualityOfServiceBackground = 0x09, NSQualityOfServiceDefault = -1 };
static const NSInteger NSNotFound = NSIntegerMax;
typedef struct _NSRange { NSUInteger location, length; } NSRange; typedef NSRange *NSRangePointer;
NS_INLINE NSRange NSMakeRange(NSUInteger l, NSUInteger n) { NSRange r = {l, n}; return r; }
NS_INLINE NSUInteger NSMaxRange(NSRange r) { return r.location + r.length; }
NS_INLINE BOOL NSLocationInRange(NSUInteger l, NSRange r) { return l >= r.location && l - r.location < r.length; }
NS_INLINE BOOL NSEqualRanges(NSRange a, NSRange b) { return a.location == b.location && a.length == b.length; }
FOUNDATION_EXPORT NSRange NSIntersectionRange(NSRange, NSRange), NSUnionRange(NSRange, NSRange), NSRangeFromString(NSString *);
FOUNDATION_EXPORT NSString *NSStringFromRange(NSRange), *NSStringFromSelector(SEL), *NSStringFromClass(Class), *NSStringFromProtocol(Protocol *);
FOUNDATION_EXPORT SEL NSSelectorFromString(NSString *);
FOUNDATION_EXPORT Class _Nullable NSClassFromString(NSString *);
FOUNDATION_EXPORT Protocol *_Nullable NSProtocolFromString(NSString *);
FOUNDATION_EXPORT const char *NSGetSizeAndAlignment(const char *, NSUInteger *_Nullable, NSUInteger *_Nullable);
FOUNDATION_EXPORT void NSLog(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
FOUNDATION_EXPORT void NSLogv(NSString *format, va_list args) NS_FORMAT_FUNCTION(1, 0);
#define NSAssert(c, d, ...) do { if (!(c)) NSLog(d, ##__VA_ARGS__); } while (0)
#define NSCAssert(c, d, ...) NSAssert(c, d, ##__VA_ARGS__)
#define NSParameterAssert(c) NSAssert(c, @"%s", #c)
NS_INLINE CF_RETURNS_RETAINED CFTypeRef _Nullable CFBridgingRetain(id _Nullable x) { return (__bridge_retained CFTypeRef)x; }
NS_INLINE id _Nullable CFBridgingRelease(CFTypeRef CF_CONSUMED _Nullable x) { return (__bridge_transfer id)x; }

@protocol NSCopying
- (id)copyWithZone:(nullable NSZone *)zone;
@end
@protocol NSMutableCopying
- (id)mutableCopyWithZone:(nullable NSZone *)zone;
@end
@protocol NSCoding
- (void)encodeWithCoder:(NSCoder *)coder;
- (nullable instancetype)initWithCoder:(NSCoder *)coder;
@end
@protocol NSSecureCoding <NSCoding>
@required
@property (class, readonly) BOOL supportsSecureCoding;
@end
@protocol NSDiscardableContent @end
@protocol NSLocking
- (void)lock;
- (void)unlock;
@end
typedef struct { unsigned long state; id __unsafe_unretained _Nullable *_Nullable itemsPtr; unsigned long *_Nullable mutationsPtr; unsigned long extra[5]; } NSFastEnumerationState;
@protocol NSFastEnumeration
- (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)state objects:(id __unsafe_unretained _Nullable [_Nonnull])buffer count:(NSUInteger)len;
@end

@interface NSCoder : NSObject
@property (readonly) BOOL requiresSecureCoding, allowsKeyedCoding;
- (void)encodeObject:(nullable id)o forKey:(NSString *)k;
- (void)encodeBool:(BOOL)v forKey:(NSString *)k;
- (void)encodeInteger:(NSInteger)v forKey:(NSString *)k;
- (void)encodeDouble:(double)v forKey:(NSString *)k;
- (BOOL)containsValueForKey:(NSString *)k;
- (nullable id)decodeObjectForKey:(NSString *)k;
- (nullable id)decodeObjectOfClass:(Class)c forKey:(NSString *)k;
- (nullable id)decodeObjectOfClasses:(nullable NSSet<Class> *)c forKey:(NSString *)k;
- (BOOL)decodeBoolForKey:(NSString *)k;
- (NSInteger)decodeIntegerForKey:(NSString *)k;
- (double)decodeDoubleForKey:(NSString *)k;
@end

@interface NSObject (NSPerform)
- (void)performSelector:(SEL)s withObject:(nullable id)o afterDelay:(NSTimeInterval)d;
- (void)performSelector:(SEL)s withObject:(nullable id)o afterDelay:(NSTimeInterval)d inModes:(NSArray<NSString *> *)m;
- (void)performSelectorOnMainThread:(SEL)s withObject:(nullable id)o waitUntilDone:(BOOL)w;
- (void)performSelectorInBackground:(SEL)s withObject:(nullable id)o;
+ (void)cancelPreviousPerformRequestsWithTarget:(id)t;
+ (void)cancelPreviousPerformRequestsWithTarget:(id)t selector:(SEL)s object:(nullable id)o;
@end
typedef NS_OPTIONS(NSUInteger, NSKeyValueObservingOptions) { NSKeyValueObservingOptionNew = 1, NSKeyValueObservingOptionOld = 2, NSKeyValueObservingOptionInitial = 4, NSKeyValueObservingOptionPrior = 8 };
typedef NSString *NSKeyValueChangeKey;
FOUNDATION_EXPORT NSKeyValueChangeKey const NSKeyValueChangeKindKey, NSKeyValueChangeNewKey, NSKeyValueChangeOldKey;
@interface NSObject (NSKVC)
- (nullable id)valueForKey:(NSString *)k;
- (void)setValue:(nullable id)v forKey:(NSString *)k;
- (nullable id)valueForKeyPath:(NSString *)k;
- (void)setValue:(nullable id)v forKeyPath:(NSString *)k;
- (nullable id)valueForUndefinedKey:(NSString *)k;
- (void)setValue:(nullable id)v forUndefinedKey:(NSString *)k;
- (NSDictionary<NSString *, id> *)dictionaryWithValuesForKeys:(NSArray<NSString *> *)keys;
- (void)willChangeValueForKey:(NSString *)k;
- (void)didChangeValueForKey:(NSString *)k;
- (void)addObserver:(NSObject *)o forKeyPath:(NSString *)k options:(NSKeyValueObservingOptions)opt context:(nullable void *)c;
- (void)removeObserver:(NSObject *)o forKeyPath:(NSString *)k context:(nullable void *)c;
- (void)removeObserver:(NSObject *)o forKeyPath:(NSString *)k;
- (void)observeValueForKeyPath:(nullable NSString *)k ofObject:(nullable id)o change:(nullable NSDictionary<NSKeyValueChangeKey, id> *)change context:(nullable void *)c;
@end

@interface NSValue : NSObject <NSCopying, NSSecureCoding>
@property (readonly) const char *objCType NS_RETURNS_INNER_POINTER;
@property (nullable, readonly) id nonretainedObjectValue;
@property (nullable, readonly) void *pointerValue;
@property (readonly) NSRange rangeValue;
- (void)getValue:(void *)v size:(NSUInteger)size;
- (void)getValue:(void *)v;
- (BOOL)isEqualToValue:(NSValue *)v;
+ (NSValue *)valueWithBytes:(const void *)v objCType:(const char *)t;
+ (NSValue *)valueWithNonretainedObject:(nullable id)o;
+ (NSValue *)valueWithPointer:(nullable const void *)p;
+ (NSValue *)valueWithRange:(NSRange)r;
@end
@interface NSNumber : NSValue
@property (readonly) char charValue; @property (readonly) unsigned char unsignedCharValue; @property (readonly) short shortValue; @property (readonly) unsigned short unsignedShortValue;
@property (readonly) int intValue; @property (readonly) unsigned int unsignedIntValue; @property (readonly) long longValue; @property (readonly) unsigned long unsignedLongValue;
@property (readonly) long long longLongValue; @property (readonly) unsigned long long unsignedLongLongValue; @property (readonly) float floatValue; @property (readonly) double doubleValue;
@property (readonly) BOOL boolValue; @property (readonly) NSInteger integerValue; @property (readonly) NSUInteger unsignedIntegerValue; @property (readonly, copy) NSString *stringValue;
- (NSComparisonResult)compare:(NSNumber *)o;
- (BOOL)isEqualToNumber:(NSNumber *)n;
- (NSString *)descriptionWithLocale:(nullable id)l;
+ (NSNumber *)numberWithChar:(char)v; + (NSNumber *)numberWithUnsignedChar:(unsigned char)v; + (NSNumber *)numberWithShort:(short)v; + (NSNumber *)numberWithUnsignedShort:(unsigned short)v;
+ (NSNumber *)numberWithInt:(int)v; + (NSNumber *)numberWithUnsignedInt:(unsigned int)v; + (NSNumber *)numberWithLong:(long)v; + (NSNumber *)numberWithUnsignedLong:(unsigned long)v;
+ (NSNumber *)numberWithLongLong:(long long)v; + (NSNumber *)numberWithUnsignedLongLong:(unsigned long long)v; + (NSNumber *)numberWithFloat:(float)v; + (NSNumber *)numberWithDouble:(double)v;
+ (NSNumber *)numberWithBool:(BOOL)v; + (NSNumber *)numberWithInteger:(NSInteger)v; + (NSNumber *)numberWithUnsignedInteger:(NSUInteger)v;
@end
@interface NSDecimalNumber : NSNumber
+ (NSDecimalNumber *)decimalNumberWithString:(nullable NSString *)s;
@end
@interface NSNull : NSObject <NSCopying, NSSecureCoding>
+ (NSNull *)null;
@end

typedef NS_OPTIONS(NSUInteger, NSStringCompareOptions) { NSCaseInsensitiveSearch = 1, NSLiteralSearch = 2, NSBackwardsSearch = 4, NSAnchoredSearch = 8, NSNumericSearch = 64, NSDiacriticInsensitiveSearch = 128, NSWidthInsensitiveSearch = 256, NSForcedOrderingSearch = 512, NSRegularExpressionSearch = 1024 };
typedef NSUInteger NSStringEncoding;
enum { NSASCIIStringEncoding = 1, NSUTF8StringEncoding = 4, NSISOLatin1StringEncoding = 5, NSUnicodeStringEncoding = 10, NSUTF16StringEncoding = 10, NSUTF16LittleEndianStringEncoding = 0x94000100, NSUTF32StringEncoding = 0x8c000100 };
typedef NS_OPTIONS(NSUInteger, NSStringEnumerationOptions) { NSStringEnumerationByLines = 0, NSStringEnumerationByParagraphs = 1, NSStringEnumerationByComposedCharacterSequences = 2, NSStringEnumerationByWords = 3, NSStringEnumerationBySentences = 4, NSStringEnumerationReverse = 256, NSStringEnumerationSubstringNotRequired = 512, NSStringEnumerationLocalized = 1024 };
typedef NSString *NSStringTransform;
FOUNDATION_EXPORT NSStringTransform const NSStringTransformStripDiacritics, NSStringTransformToLatin, NSStringTransformFullwidthToHalfwidth;
@interface NSString : NSObject <NSCopying, NSMutableCopying, NSSecureCoding>
@property (readonly) NSUInteger length;
- (unichar)characterAtIndex:(NSUInteger)i;
- (instancetype)init NS_DESIGNATED_INITIALIZER;
- (nullable instancetype)initWithCoder:(NSCoder *)coder NS_DESIGNATED_INITIALIZER;
- (NSString *)substringFromIndex:(NSUInteger)i;
- (NSString *)substringToIndex:(NSUInteger)i;
- (NSString *)substringWithRange:(NSRange)r;
- (void)getCharacters:(unichar *)b range:(NSRange)r;
- (NSComparisonResult)compare:(NSString *)s;
- (NSComparisonResult)compare:(NSString *)s options:(NSStringCompareOptions)o;
- (NSComparisonResult)compare:(NSString *)s options:(NSStringCompareOptions)o range:(NSRange)r;
- (NSComparisonResult)compare:(NSString *)s options:(NSStringCompareOptions)o range:(NSRange)r locale:(nullable id)l;
- (NSComparisonResult)caseInsensitiveCompare:(NSString *)s;
- (NSComparisonResult)localizedCompare:(NSString *)s;
- (NSComparisonResult)localizedCaseInsensitiveCompare:(NSString *)s;
- (NSComparisonResult)localizedStandardCompare:(NSString *)s;
- (BOOL)isEqualToString:(NSString *)s;
- (BOOL)hasPrefix:(NSString *)s;
- (BOOL)hasSuffix:(NSString *)s;
- (NSString *)commonPrefixWithString:(NSString *)s options:(NSStringCompareOptions)o;
- (BOOL)containsString:(NSString *)s;
- (BOOL)localizedCaseInsensitiveContainsString:(NSString *)s;
- (BOOL)localizedStandardContainsString:(NSString *)s;
- (NSRange)rangeOfString:(NSString *)s;
- (NSRange)rangeOfString:(NSString *)s options:(NSStringCompareOptions)o;
- (NSRange)rangeOfString:(NSString *)s options:(NSStringCompareOptions)o range:(NSRange)r;
- (NSRange)rangeOfString:(NSString *)s options:(NSStringCompareOptions)o range:(NSRange)r locale:(nullable NSLocale *)l;
- (NSRange)rangeOfCharacterFromSet:(NSCharacterSet *)s;
- (NSRange)rangeOfCharacterFromSet:(NSCharacterSet *)s options:(NSStringCompareOptions)o;
- (NSRange)rangeOfCharacterFromSet:(NSCharacterSet *)s options:(NSStringCompareOptions)o range:(NSRange)r;
- (NSRange)rangeOfComposedCharacterSequenceAtIndex:(NSUInteger)i;
- (NSRange)rangeOfComposedCharacterSequencesForRange:(NSRange)r;
- (NSString *)stringByAppendingString:(NSString *)s;
- (NSString *)stringByAppendingFormat:(NSString *)f, ... NS_FORMAT_FUNCTION(1, 2);
@property (readonly) double doubleValue; @property (readonly) float floatValue; @property (readonly) int intValue; @property (readonly) NSInteger integerValue; @property (readonly) long long longLongValue; @property (readonly) BOOL boolValue;
@property (readonly, copy) NSString *uppercaseString, *lowercaseString, *capitalizedString, *localizedUppercaseString, *localizedLowercaseString, *localizedCapitalizedString;
- (NSString *)lowercaseStringWithLocale:(nullable NSLocale *)l;
- (NSString *)uppercaseStringWithLocale:(nullable NSLocale *)l;
- (void)enumerateSubstringsInRange:(NSRange)r options:(NSStringEnumerationOptions)o usingBlock:(void (NS_NOESCAPE ^)(NSString *_Nullable sub, NSRange r, NSRange enclosing, BOOL *stop))b;
- (void)enumerateLinesUsingBlock:(void (NS_NOESCAPE ^)(NSString *line, BOOL *stop))b;
@property (nullable, readonly) const char *UTF8String NS_RETURNS_INNER_POINTER;
- (nullable NSData *)dataUsingEncoding:(NSStringEncoding)e;
- (nullable NSData *)dataUsingEncoding:(NSStringEncoding)e allowLossyConversion:(BOOL)l;
- (nullable const char *)cStringUsingEncoding:(NSStringEncoding)e NS_RETURNS_INNER_POINTER;
- (BOOL)getCString:(char *)b maxLength:(NSUInteger)m encoding:(NSStringEncoding)e;
- (NSUInteger)lengthOfBytesUsingEncoding:(NSStringEncoding)e;
- (NSArray<NSString *> *)componentsSeparatedByString:(NSString *)s;
- (NSArray<NSString *> *)componentsSeparatedByCharactersInSet:(NSCharacterSet *)s;
- (NSString *)stringByTrimmingCharactersInSet:(NSCharacterSet *)s;
- (NSString *)stringByPaddingToLength:(NSUInteger)n withString:(NSString *)s startingAtIndex:(NSUInteger)i;
- (NSString *)stringByFoldingWithOptions:(NSStringCompareOptions)o locale:(nullable NSLocale *)l;
- (NSString *)stringByReplacingOccurrencesOfString:(NSString *)t withString:(NSString *)r;
- (NSString *)stringByReplacingOccurrencesOfString:(NSString *)t withString:(NSString *)r options:(NSStringCompareOptions)o range:(NSRange)range;
- (NSString *)stringByReplacingCharactersInRange:(NSRange)r withString:(NSString *)s;
- (nullable NSString *)stringByApplyingTransform:(NSStringTransform)t reverse:(BOOL)r;
- (BOOL)writeToFile:(NSString *)p atomically:(BOOL)a encoding:(NSStringEncoding)e error:(NSError **)err;
- (BOOL)writeToURL:(NSURL *)u atomically:(BOOL)a encoding:(NSStringEncoding)e error:(NSError **)err;
- (nullable instancetype)initWithUTF8String:(const char *)s;
- (instancetype)initWithString:(NSString *)s;
- (instancetype)initWithFormat:(NSString *)f, ... NS_FORMAT_FUNCTION(1, 2);
- (instancetype)initWithFormat:(NSString *)f arguments:(va_list)a NS_FORMAT_FUNCTION(1, 0);
- (nullable instancetype)initWithData:(NSData *)d encoding:(NSStringEncoding)e;
- (nullable instancetype)initWithBytes:(const void *)b length:(NSUInteger)n encoding:(NSStringEncoding)e;
- (instancetype)initWithCharacters:(const unichar *)c length:(NSUInteger)n;
- (nullable instancetype)initWithContentsOfFile:(NSString *)p encoding:(NSStringEncoding)e error:(NSError **)err;
- (nullable instancetype)initWithContentsOfURL:(NSURL *)u encoding:(NSStringEncoding)e error:(NSError **)err;
+ (instancetype)string;
+ (instancetype)stringWithString:(NSString *)s;
+ (instancetype)stringWithCharacters:(const unichar *)c length:(NSUInteger)n;
+ (nullable instancetype)stringWithUTF8String:(const char *)s;
+ (nullable instancetype)stringWithCString:(const char *)s encoding:(NSStringEncoding)e;
+ (instancetype)stringWithFormat:(NSString *)f, ... NS_FORMAT_FUNCTION(1, 2);
+ (instancetype)localizedStringWithFormat:(NSString *)f, ... NS_FORMAT_FUNCTION(1, 2);
+ (nullable instancetype)stringWithContentsOfFile:(NSString *)p encoding:(NSStringEncoding)e error:(NSError **)err;
+ (nullable instancetype)stringWithContentsOfURL:(NSURL *)u encoding:(NSStringEncoding)e error:(NSError **)err;
// Paths and URL encoding
@property (readonly, copy) NSArray<NSString *> *pathComponents;
@property (readonly, copy) NSString *lastPathComponent, *stringByDeletingLastPathComponent, *pathExtension, *stringByDeletingPathExtension, *stringByExpandingTildeInPath, *stringByStandardizingPath, *stringByResolvingSymlinksInPath;
@property (getter=isAbsolutePath, readonly) BOOL absolutePath;
@property (readonly) const char *fileSystemRepresentation NS_RETURNS_INNER_POINTER;
- (NSString *)stringByAppendingPathComponent:(NSString *)s;
- (nullable NSString *)stringByAppendingPathExtension:(NSString *)s;
- (nullable NSString *)stringByAddingPercentEncodingWithAllowedCharacters:(NSCharacterSet *)s;
@property (nullable, readonly, copy) NSString *stringByRemovingPercentEncoding;
+ (NSString *)pathWithComponents:(NSArray<NSString *> *)c;
@end
@interface NSMutableString : NSString
- (void)replaceCharactersInRange:(NSRange)r withString:(NSString *)s;
- (void)insertString:(NSString *)s atIndex:(NSUInteger)i;
- (void)deleteCharactersInRange:(NSRange)r;
- (void)appendString:(NSString *)s;
- (void)appendFormat:(NSString *)f, ... NS_FORMAT_FUNCTION(1, 2);
- (void)setString:(NSString *)s;
- (NSUInteger)replaceOccurrencesOfString:(NSString *)t withString:(NSString *)r options:(NSStringCompareOptions)o range:(NSRange)range;
- (instancetype)initWithCapacity:(NSUInteger)n;
+ (instancetype)stringWithCapacity:(NSUInteger)n;
@end
@interface NSSimpleCString : NSString @end
@interface NSConstantString : NSSimpleCString @end
@interface NSCharacterSet : NSObject <NSCopying, NSMutableCopying, NSSecureCoding>
@property (readonly, class, copy) NSCharacterSet *controlCharacterSet, *whitespaceCharacterSet, *whitespaceAndNewlineCharacterSet, *newlineCharacterSet, *decimalDigitCharacterSet, *letterCharacterSet, *lowercaseLetterCharacterSet, *uppercaseLetterCharacterSet, *alphanumericCharacterSet, *punctuationCharacterSet, *symbolCharacterSet, *illegalCharacterSet;
@property (class, readonly, copy) NSCharacterSet *URLUserAllowedCharacterSet, *URLHostAllowedCharacterSet, *URLPathAllowedCharacterSet, *URLQueryAllowedCharacterSet, *URLFragmentAllowedCharacterSet;
+ (NSCharacterSet *)characterSetWithRange:(NSRange)r;
+ (NSCharacterSet *)characterSetWithCharactersInString:(NSString *)s;
- (BOOL)characterIsMember:(unichar)c;
- (BOOL)longCharacterIsMember:(UInt32)c;
@property (readonly, copy) NSCharacterSet *invertedSet;
@end
@interface NSMutableCharacterSet : NSCharacterSet
+ (NSMutableCharacterSet *)characterSetWithRange:(NSRange)r; + (NSMutableCharacterSet *)characterSetWithCharactersInString:(NSString *)s; + (NSMutableCharacterSet *)controlCharacterSet; + (NSMutableCharacterSet *)whitespaceCharacterSet; + (NSMutableCharacterSet *)whitespaceAndNewlineCharacterSet; + (NSMutableCharacterSet *)decimalDigitCharacterSet; + (NSMutableCharacterSet *)letterCharacterSet; + (NSMutableCharacterSet *)alphanumericCharacterSet; + (NSMutableCharacterSet *)punctuationCharacterSet; + (NSMutableCharacterSet *)newlineCharacterSet; - (void)removeCharactersInRange:(NSRange)r; - (void)formIntersectionWithCharacterSet:(NSCharacterSet *)s;
- (void)addCharactersInRange:(NSRange)r; - (void)addCharactersInString:(NSString *)s; - (void)removeCharactersInString:(NSString *)s; - (void)formUnionWithCharacterSet:(NSCharacterSet *)s; - (void)invert;
@end

@interface NSEnumerator<ObjectType> : NSObject <NSFastEnumeration>
- (nullable ObjectType)nextObject;
@property (readonly, copy) NSArray<ObjectType> *allObjects;
@end
@interface NSArray<__covariant ObjectType> : NSObject <NSCopying, NSMutableCopying, NSSecureCoding, NSFastEnumeration>
@property (readonly) NSUInteger count;
- (ObjectType)objectAtIndex:(NSUInteger)i;
- (ObjectType)objectAtIndexedSubscript:(NSUInteger)i;
@property (nullable, nonatomic, readonly) ObjectType firstObject, lastObject;
- (instancetype)init NS_DESIGNATED_INITIALIZER;
- (instancetype)initWithObjects:(const ObjectType _Nonnull [_Nullable])o count:(NSUInteger)c NS_DESIGNATED_INITIALIZER;
- (nullable instancetype)initWithCoder:(NSCoder *)coder NS_DESIGNATED_INITIALIZER;
- (NSArray<ObjectType> *)arrayByAddingObject:(ObjectType)o;
- (NSArray<ObjectType> *)arrayByAddingObjectsFromArray:(NSArray<ObjectType> *)a;
- (NSString *)componentsJoinedByString:(NSString *)s;
- (BOOL)containsObject:(ObjectType)o;
- (nullable ObjectType)firstObjectCommonWithArray:(NSArray<ObjectType> *)a;
- (NSUInteger)indexOfObject:(ObjectType)o;
- (NSUInteger)indexOfObject:(ObjectType)o inRange:(NSRange)r;
- (NSUInteger)indexOfObjectIdenticalTo:(ObjectType)o;
- (BOOL)isEqualToArray:(NSArray<ObjectType> *)a;
- (NSEnumerator<ObjectType> *)objectEnumerator;
- (NSEnumerator<ObjectType> *)reverseObjectEnumerator;
- (NSArray<ObjectType> *)subarrayWithRange:(NSRange)r;
- (NSArray<ObjectType> *)objectsAtIndexes:(NSIndexSet *)i;
- (void)makeObjectsPerformSelector:(SEL)s;
- (void)makeObjectsPerformSelector:(SEL)s withObject:(nullable id)o;
- (void)enumerateObjectsUsingBlock:(void (NS_NOESCAPE ^)(ObjectType obj, NSUInteger idx, BOOL *stop))b;
- (void)enumerateObjectsWithOptions:(NSEnumerationOptions)o usingBlock:(void (NS_NOESCAPE ^)(ObjectType obj, NSUInteger idx, BOOL *stop))b;
- (NSUInteger)indexOfObjectPassingTest:(BOOL (NS_NOESCAPE ^)(ObjectType obj, NSUInteger idx, BOOL *stop))b;
- (NSUInteger)indexOfObjectWithOptions:(NSEnumerationOptions)o passingTest:(BOOL (NS_NOESCAPE ^)(ObjectType obj, NSUInteger idx, BOOL *stop))b;
- (NSIndexSet *)indexesOfObjectsPassingTest:(BOOL (NS_NOESCAPE ^)(ObjectType obj, NSUInteger idx, BOOL *stop))b;
- (NSArray<ObjectType> *)sortedArrayUsingSelector:(SEL)s;
- (NSArray<ObjectType> *)sortedArrayUsingComparator:(NSComparisonResult (NS_NOESCAPE ^)(ObjectType a, ObjectType b))c;
- (NSArray<ObjectType> *)sortedArrayWithOptions:(NSSortOptions)o usingComparator:(NSComparisonResult (NS_NOESCAPE ^)(ObjectType a, ObjectType b))c;
- (NSArray<ObjectType> *)sortedArrayUsingDescriptors:(NSArray<NSSortDescriptor *> *)d;
- (NSArray<ObjectType> *)filteredArrayUsingPredicate:(NSPredicate *)p;
- (NSUInteger)indexOfObject:(ObjectType)o inSortedRange:(NSRange)r options:(NSUInteger)opts usingComparator:(NSComparisonResult (NS_NOESCAPE ^)(ObjectType a, ObjectType b))c;
- (BOOL)writeToURL:(NSURL *)u error:(NSError **)e;
- (BOOL)writeToFile:(NSString *)p atomically:(BOOL)a;
+ (instancetype)array;
+ (instancetype)arrayWithObject:(ObjectType)o;
+ (instancetype)arrayWithObjects:(const ObjectType _Nonnull [_Nonnull])o count:(NSUInteger)c;
+ (instancetype)arrayWithObjects:(ObjectType)first, ... NS_REQUIRES_NIL_TERMINATION;
+ (instancetype)arrayWithArray:(NSArray<ObjectType> *)a;
- (instancetype)initWithArray:(NSArray<ObjectType> *)a;
- (instancetype)initWithArray:(NSArray<ObjectType> *)a copyItems:(BOOL)c;
- (instancetype)initWithObjects:(ObjectType)first, ... NS_REQUIRES_NIL_TERMINATION;
+ (nullable NSArray<ObjectType> *)arrayWithContentsOfURL:(NSURL *)u error:(NSError **)e;
+ (nullable NSArray<ObjectType> *)arrayWithContentsOfFile:(NSString *)p;
@end
enum { NSBinarySearchingFirstEqual = 256, NSBinarySearchingLastEqual = 512, NSBinarySearchingInsertionIndex = 1024 };
@interface NSMutableArray<ObjectType> : NSArray<ObjectType>
- (void)addObject:(ObjectType)o;
- (void)insertObject:(ObjectType)o atIndex:(NSUInteger)i;
- (void)removeLastObject;
- (void)removeObjectAtIndex:(NSUInteger)i;
- (void)replaceObjectAtIndex:(NSUInteger)i withObject:(ObjectType)o;
- (void)setObject:(ObjectType)o atIndexedSubscript:(NSUInteger)i;
- (instancetype)init NS_DESIGNATED_INITIALIZER;
- (instancetype)initWithCapacity:(NSUInteger)n NS_DESIGNATED_INITIALIZER;
- (nullable instancetype)initWithCoder:(NSCoder *)coder NS_DESIGNATED_INITIALIZER;
+ (instancetype)arrayWithCapacity:(NSUInteger)n;
- (void)addObjectsFromArray:(NSArray<ObjectType> *)a;
- (void)exchangeObjectAtIndex:(NSUInteger)i withObjectAtIndex:(NSUInteger)j;
- (void)removeAllObjects;
- (void)removeObject:(ObjectType)o;
- (void)removeObjectIdenticalTo:(ObjectType)o;
- (void)removeObjectsInArray:(NSArray<ObjectType> *)a;
- (void)removeObjectsInRange:(NSRange)r;
- (void)removeObjectsAtIndexes:(NSIndexSet *)i;
- (void)insertObjects:(NSArray<ObjectType> *)a atIndexes:(NSIndexSet *)i;
- (void)setArray:(NSArray<ObjectType> *)a;
- (void)filterUsingPredicate:(NSPredicate *)p;
- (void)sortUsingSelector:(SEL)s;
- (void)sortUsingComparator:(NSComparisonResult (NS_NOESCAPE ^)(ObjectType a, ObjectType b))c;
- (void)sortWithOptions:(NSSortOptions)o usingComparator:(NSComparisonResult (NS_NOESCAPE ^)(ObjectType a, ObjectType b))c;
- (void)sortUsingDescriptors:(NSArray<NSSortDescriptor *> *)d;
@end
@interface NSDictionary<__covariant KeyType, __covariant ObjectType> : NSObject <NSCopying, NSMutableCopying, NSSecureCoding, NSFastEnumeration>
@property (readonly) NSUInteger count;
- (nullable ObjectType)objectForKey:(KeyType)k;
- (nullable ObjectType)objectForKeyedSubscript:(KeyType)k;
- (NSEnumerator<KeyType> *)keyEnumerator;
- (NSEnumerator<ObjectType> *)objectEnumerator;
- (instancetype)init NS_DESIGNATED_INITIALIZER;
- (instancetype)initWithObjects:(const ObjectType _Nonnull [_Nullable])o forKeys:(const KeyType <NSCopying> _Nonnull [_Nullable])k count:(NSUInteger)c NS_DESIGNATED_INITIALIZER;
- (nullable instancetype)initWithCoder:(NSCoder *)coder NS_DESIGNATED_INITIALIZER;
@property (readonly, copy) NSArray<KeyType> *allKeys;
@property (readonly, copy) NSArray<ObjectType> *allValues;
- (NSArray<KeyType> *)allKeysForObject:(ObjectType)o;
- (BOOL)isEqualToDictionary:(NSDictionary<KeyType, ObjectType> *)d;
- (NSArray<ObjectType> *)objectsForKeys:(NSArray<KeyType> *)k notFoundMarker:(ObjectType)m;
- (void)enumerateKeysAndObjectsUsingBlock:(void (NS_NOESCAPE ^)(KeyType key, ObjectType obj, BOOL *stop))b;
- (void)enumerateKeysAndObjectsWithOptions:(NSEnumerationOptions)o usingBlock:(void (NS_NOESCAPE ^)(KeyType key, ObjectType obj, BOOL *stop))b;
- (NSArray<KeyType> *)keysSortedByValueUsingSelector:(SEL)s;
- (NSArray<KeyType> *)keysSortedByValueUsingComparator:(NSComparisonResult (NS_NOESCAPE ^)(ObjectType a, ObjectType b))c;
- (NSSet<KeyType> *)keysOfEntriesPassingTest:(BOOL (NS_NOESCAPE ^)(KeyType key, ObjectType obj, BOOL *stop))p;
- (BOOL)writeToURL:(NSURL *)u error:(NSError **)e;
- (BOOL)writeToFile:(NSString *)p atomically:(BOOL)a;
+ (instancetype)dictionary;
+ (instancetype)dictionaryWithObject:(ObjectType)o forKey:(KeyType <NSCopying>)k;
+ (instancetype)dictionaryWithObjects:(const ObjectType _Nonnull [_Nullable])o forKeys:(const KeyType <NSCopying> _Nonnull [_Nullable])k count:(NSUInteger)c;
+ (instancetype)dictionaryWithObjectsAndKeys:(id)first, ... NS_REQUIRES_NIL_TERMINATION;
+ (instancetype)dictionaryWithDictionary:(NSDictionary<KeyType, ObjectType> *)d;
+ (instancetype)dictionaryWithObjects:(NSArray<ObjectType> *)o forKeys:(NSArray<KeyType <NSCopying>> *)k;
- (instancetype)initWithDictionary:(NSDictionary<KeyType, ObjectType> *)d;
- (instancetype)initWithObjects:(NSArray<ObjectType> *)o forKeys:(NSArray<KeyType <NSCopying>> *)k;
+ (nullable NSDictionary<NSString *, ObjectType> *)dictionaryWithContentsOfURL:(NSURL *)u error:(NSError **)e;
+ (nullable NSDictionary<KeyType, ObjectType> *)dictionaryWithContentsOfFile:(NSString *)p;
@end
@interface NSMutableDictionary<KeyType, ObjectType> : NSDictionary<KeyType, ObjectType>
- (void)removeObjectForKey:(KeyType)k;
- (void)setObject:(ObjectType)o forKey:(KeyType <NSCopying>)k;
- (void)setObject:(nullable ObjectType)o forKeyedSubscript:(KeyType <NSCopying>)k;
- (instancetype)init NS_DESIGNATED_INITIALIZER;
- (instancetype)initWithCapacity:(NSUInteger)n NS_DESIGNATED_INITIALIZER;
- (nullable instancetype)initWithCoder:(NSCoder *)coder NS_DESIGNATED_INITIALIZER;
+ (instancetype)dictionaryWithCapacity:(NSUInteger)n;
- (void)addEntriesFromDictionary:(NSDictionary<KeyType, ObjectType> *)d;
- (void)removeAllObjects;
- (void)removeObjectsForKeys:(NSArray<KeyType> *)k;
- (void)setDictionary:(NSDictionary<KeyType, ObjectType> *)d;
@end
@interface NSSet<__covariant ObjectType> : NSObject <NSCopying, NSMutableCopying, NSSecureCoding, NSFastEnumeration>
@property (readonly) NSUInteger count;
- (nullable ObjectType)member:(ObjectType)o;
- (NSEnumerator<ObjectType> *)objectEnumerator;
- (instancetype)init NS_DESIGNATED_INITIALIZER;
- (nullable instancetype)initWithCoder:(NSCoder *)coder NS_DESIGNATED_INITIALIZER;
@property (readonly, copy) NSArray<ObjectType> *allObjects;
- (nullable ObjectType)anyObject;
- (BOOL)containsObject:(ObjectType)o;
- (BOOL)intersectsSet:(NSSet<ObjectType> *)s;
- (BOOL)isEqualToSet:(NSSet<ObjectType> *)s;
- (BOOL)isSubsetOfSet:(NSSet<ObjectType> *)s;
- (NSSet<ObjectType> *)setByAddingObject:(ObjectType)o;
- (NSSet<ObjectType> *)setByAddingObjectsFromSet:(NSSet<ObjectType> *)s;
- (NSSet<ObjectType> *)setByAddingObjectsFromArray:(NSArray<ObjectType> *)a;
- (void)enumerateObjectsUsingBlock:(void (NS_NOESCAPE ^)(ObjectType obj, BOOL *stop))b;
- (NSSet<ObjectType> *)objectsPassingTest:(BOOL (NS_NOESCAPE ^)(ObjectType obj, BOOL *stop))b;
- (NSSet<ObjectType> *)filteredSetUsingPredicate:(NSPredicate *)p;
- (NSArray<ObjectType> *)sortedArrayUsingDescriptors:(NSArray<NSSortDescriptor *> *)d;
+ (instancetype)set;
+ (instancetype)setWithObject:(ObjectType)o;
+ (instancetype)setWithObjects:(ObjectType)first, ... NS_REQUIRES_NIL_TERMINATION;
+ (instancetype)setWithSet:(NSSet<ObjectType> *)s;
+ (instancetype)setWithArray:(NSArray<ObjectType> *)a;
- (instancetype)initWithArray:(NSArray<ObjectType> *)a;
- (instancetype)initWithSet:(NSSet<ObjectType> *)s;
- (instancetype)initWithObjects:(ObjectType)first, ... NS_REQUIRES_NIL_TERMINATION;
@end
@interface NSMutableSet<ObjectType> : NSSet<ObjectType>
- (void)addObject:(ObjectType)o; - (void)removeObject:(ObjectType)o; - (void)removeAllObjects;
- (void)addObjectsFromArray:(NSArray<ObjectType> *)a; - (void)unionSet:(NSSet<ObjectType> *)s; - (void)minusSet:(NSSet<ObjectType> *)s; - (void)intersectSet:(NSSet<ObjectType> *)s; - (void)setSet:(NSSet<ObjectType> *)s;
- (instancetype)initWithCapacity:(NSUInteger)n;
+ (instancetype)setWithCapacity:(NSUInteger)n;
@end
@interface NSCountedSet<ObjectType> : NSMutableSet<ObjectType>
- (NSUInteger)countForObject:(ObjectType)o;
@end
@interface NSOrderedSet<__covariant ObjectType> : NSObject <NSCopying, NSMutableCopying, NSSecureCoding, NSFastEnumeration>
@property (readonly) NSUInteger count;
@property (nullable, nonatomic, readonly) ObjectType firstObject, lastObject;
@property (readonly, strong) NSArray<ObjectType> *array;
@property (readonly, strong) NSSet<ObjectType> *set;
- (ObjectType)objectAtIndex:(NSUInteger)i; - (ObjectType)objectAtIndexedSubscript:(NSUInteger)i; - (NSUInteger)indexOfObject:(ObjectType)o; - (BOOL)containsObject:(ObjectType)o;
- (void)enumerateObjectsUsingBlock:(void (NS_NOESCAPE ^)(ObjectType obj, NSUInteger idx, BOOL *stop))b;
+ (instancetype)orderedSet; + (instancetype)orderedSetWithArray:(NSArray<ObjectType> *)a; + (instancetype)orderedSetWithObjects:(ObjectType)first, ... NS_REQUIRES_NIL_TERMINATION; - (instancetype)initWithArray:(NSArray<ObjectType> *)a;
@end
@interface NSMutableOrderedSet<ObjectType> : NSOrderedSet<ObjectType>
- (void)addObject:(ObjectType)o; - (void)addObjectsFromArray:(NSArray<ObjectType> *)a; - (void)insertObject:(ObjectType)o atIndex:(NSUInteger)i; - (void)removeObject:(ObjectType)o; - (void)removeObjectAtIndex:(NSUInteger)i; - (void)removeAllObjects; - (void)intersectSet:(NSSet<ObjectType> *)s; - (void)minusSet:(NSSet<ObjectType> *)s; - (void)unionSet:(NSSet<ObjectType> *)s; - (void)intersectOrderedSet:(NSOrderedSet<ObjectType> *)s; - (void)minusOrderedSet:(NSOrderedSet<ObjectType> *)s; - (void)unionOrderedSet:(NSOrderedSet<ObjectType> *)s; - (void)removeObjectsInArray:(NSArray<ObjectType> *)a; - (void)moveObjectsAtIndexes:(NSIndexSet *)x toIndex:(NSUInteger)i; - (void)replaceObjectAtIndex:(NSUInteger)i withObject:(ObjectType)o; - (void)sortUsingComparator:(NSComparisonResult (NS_NOESCAPE ^)(ObjectType a, ObjectType b))c;
@end
@interface NSIndexSet : NSObject <NSCopying, NSMutableCopying, NSSecureCoding>
@property (readonly) NSUInteger count, firstIndex, lastIndex;
+ (instancetype)indexSet; + (instancetype)indexSetWithIndex:(NSUInteger)i; + (instancetype)indexSetWithIndexesInRange:(NSRange)r;
- (instancetype)initWithIndex:(NSUInteger)i; - (instancetype)initWithIndexesInRange:(NSRange)r;
- (BOOL)containsIndex:(NSUInteger)i; - (NSUInteger)indexGreaterThanIndex:(NSUInteger)i;
- (void)enumerateIndexesUsingBlock:(void (NS_NOESCAPE ^)(NSUInteger idx, BOOL *stop))b;
@end
@interface NSMutableIndexSet : NSIndexSet
- (void)addIndex:(NSUInteger)i; - (void)removeIndex:(NSUInteger)i; - (void)removeAllIndexes; - (void)addIndexesInRange:(NSRange)r;
@end
@interface NSIndexPath : NSObject <NSCopying, NSSecureCoding>
@property (readonly) NSUInteger length;
+ (instancetype)indexPathWithIndex:(NSUInteger)i;
- (NSUInteger)indexAtPosition:(NSUInteger)p;
- (NSComparisonResult)compare:(NSIndexPath *)o;
@end
@interface NSCache<KeyType, ObjectType> : NSObject
@property (copy) NSString *name;
@property NSUInteger totalCostLimit, countLimit;
- (nullable ObjectType)objectForKey:(KeyType)k; - (void)setObject:(ObjectType)o forKey:(KeyType)k; - (void)setObject:(ObjectType)o forKey:(KeyType)k cost:(NSUInteger)c; - (void)removeObjectForKey:(KeyType)k; - (void)removeAllObjects;
@end
typedef NS_OPTIONS(NSUInteger, NSPointerFunctionsOptions) { NSPointerFunctionsStrongMemory = 0, NSPointerFunctionsOpaqueMemory = 2, NSPointerFunctionsWeakMemory = 5, NSPointerFunctionsObjectPersonality = 0, NSPointerFunctionsOpaquePersonality = 256, NSPointerFunctionsObjectPointerPersonality = 512, NSPointerFunctionsCopyIn = 65536 };
typedef NSPointerFunctionsOptions NSMapTableOptions, NSHashTableOptions;
static const NSPointerFunctionsOptions NSMapTableStrongMemory = NSPointerFunctionsStrongMemory, NSMapTableWeakMemory = NSPointerFunctionsWeakMemory, NSMapTableObjectPointerPersonality = NSPointerFunctionsObjectPointerPersonality, NSHashTableWeakMemory = NSPointerFunctionsWeakMemory;
@interface NSMapTable<KeyType, ObjectType> : NSObject <NSCopying, NSFastEnumeration>
@property (readonly) NSUInteger count;
+ (NSMapTable<KeyType, ObjectType> *)mapTableWithKeyOptions:(NSPointerFunctionsOptions)k valueOptions:(NSPointerFunctionsOptions)v;
+ (NSMapTable<KeyType, ObjectType> *)strongToStrongObjectsMapTable; + (NSMapTable<KeyType, ObjectType> *)weakToStrongObjectsMapTable; + (NSMapTable<KeyType, ObjectType> *)strongToWeakObjectsMapTable; + (NSMapTable<KeyType, ObjectType> *)weakToWeakObjectsMapTable;
- (nullable ObjectType)objectForKey:(nullable KeyType)k; - (void)setObject:(nullable ObjectType)o forKey:(nullable KeyType)k; - (void)removeObjectForKey:(nullable KeyType)k; - (void)removeAllObjects;
- (NSEnumerator<KeyType> *)keyEnumerator; - (nullable NSEnumerator<ObjectType> *)objectEnumerator; - (NSDictionary<KeyType, ObjectType> *)dictionaryRepresentation;
@end
@interface NSHashTable<ObjectType> : NSObject <NSCopying, NSFastEnumeration>
@property (readonly) NSUInteger count;
@property (readonly, copy) NSArray<ObjectType> *allObjects;
@property (nullable, nonatomic, readonly) ObjectType anyObject;
+ (NSHashTable<ObjectType> *)weakObjectsHashTable; + (NSHashTable<ObjectType> *)hashTableWithOptions:(NSPointerFunctionsOptions)o;
- (void)addObject:(nullable ObjectType)o; - (void)removeObject:(nullable ObjectType)o; - (void)removeAllObjects; - (BOOL)containsObject:(nullable ObjectType)o; - (nullable ObjectType)member:(nullable ObjectType)o;
@end

typedef NS_OPTIONS(NSUInteger, NSDataWritingOptions) { NSDataWritingAtomic = 1, NSDataWritingWithoutOverwriting = 2 };
typedef NS_OPTIONS(NSUInteger, NSDataReadingOptions) { NSDataReadingMappedIfSafe = 1, NSDataReadingUncached = 2 };
typedef NS_OPTIONS(NSUInteger, NSDataBase64EncodingOptions) { NSDataBase64Encoding64CharacterLineLength = 1 };
typedef NS_OPTIONS(NSUInteger, NSDataBase64DecodingOptions) { NSDataBase64DecodingIgnoreUnknownCharacters = 1 };
typedef NS_OPTIONS(NSUInteger, NSDataSearchOptions) { NSDataSearchBackwards = 1, NSDataSearchAnchored = 2 };
@interface NSData : NSObject <NSCopying, NSMutableCopying, NSSecureCoding>
@property (readonly) NSUInteger length;
@property (readonly) const void *bytes NS_RETURNS_INNER_POINTER;
- (void)getBytes:(void *)b length:(NSUInteger)n; - (void)getBytes:(void *)b range:(NSRange)r; - (BOOL)isEqualToData:(NSData *)d; - (NSData *)subdataWithRange:(NSRange)r; - (NSRange)rangeOfData:(NSData *)d options:(NSDataSearchOptions)o range:(NSRange)r;
- (BOOL)writeToFile:(NSString *)p atomically:(BOOL)a; - (BOOL)writeToURL:(NSURL *)u atomically:(BOOL)a;
- (BOOL)writeToFile:(NSString *)p options:(NSDataWritingOptions)o error:(NSError **)e; - (BOOL)writeToURL:(NSURL *)u options:(NSDataWritingOptions)o error:(NSError **)e;
+ (instancetype)data; + (instancetype)dataWithBytes:(nullable const void *)b length:(NSUInteger)n; + (instancetype)dataWithBytesNoCopy:(void *)b length:(NSUInteger)n freeWhenDone:(BOOL)f; + (instancetype)dataWithData:(NSData *)d;
+ (nullable instancetype)dataWithContentsOfFile:(NSString *)p; + (nullable instancetype)dataWithContentsOfURL:(NSURL *)u;
+ (nullable instancetype)dataWithContentsOfFile:(NSString *)p options:(NSDataReadingOptions)o error:(NSError **)e; + (nullable instancetype)dataWithContentsOfURL:(NSURL *)u options:(NSDataReadingOptions)o error:(NSError **)e;
- (instancetype)initWithBytes:(nullable const void *)b length:(NSUInteger)n; - (nullable instancetype)initWithContentsOfFile:(NSString *)p; - (nullable instancetype)initWithContentsOfURL:(NSURL *)u;
- (nullable instancetype)initWithBase64EncodedString:(NSString *)s options:(NSDataBase64DecodingOptions)o; - (NSString *)base64EncodedStringWithOptions:(NSDataBase64EncodingOptions)o;
@end
@interface NSMutableData : NSData
@property (readonly) void *mutableBytes NS_RETURNS_INNER_POINTER;
@property NSUInteger length;
- (void)appendBytes:(const void *)b length:(NSUInteger)n; - (void)appendData:(NSData *)d; - (void)increaseLengthBy:(NSUInteger)n; - (void)replaceBytesInRange:(NSRange)r withBytes:(const void *)b;
+ (nullable instancetype)dataWithCapacity:(NSUInteger)n; + (nullable instancetype)dataWithLength:(NSUInteger)n; - (nullable instancetype)initWithLength:(NSUInteger)n;
@end

@interface NSDate : NSObject <NSCopying, NSSecureCoding>
@property (readonly) NSTimeInterval timeIntervalSinceReferenceDate, timeIntervalSinceNow, timeIntervalSince1970;
@property (class, readonly) NSTimeInterval timeIntervalSinceReferenceDate;
@property (class, readonly, copy) NSDate *now, *distantFuture, *distantPast;
- (NSTimeInterval)timeIntervalSinceDate:(NSDate *)d; - (instancetype)dateByAddingTimeInterval:(NSTimeInterval)t; - (NSDate *)earlierDate:(NSDate *)d; - (NSDate *)laterDate:(NSDate *)d; - (NSComparisonResult)compare:(NSDate *)d; - (BOOL)isEqualToDate:(NSDate *)d;
+ (instancetype)date; + (instancetype)dateWithTimeIntervalSinceNow:(NSTimeInterval)t; + (instancetype)dateWithTimeIntervalSince1970:(NSTimeInterval)t; + (instancetype)dateWithTimeIntervalSinceReferenceDate:(NSTimeInterval)t; + (instancetype)dateWithTimeInterval:(NSTimeInterval)t sinceDate:(NSDate *)d;
@end
@interface NSLocale : NSObject <NSCopying, NSSecureCoding>
@property (class, readonly, copy) NSLocale *currentLocale, *autoupdatingCurrentLocale, *systemLocale;
@property (class, readonly, copy) NSArray<NSString *> *preferredLanguages, *availableLocaleIdentifiers, *ISOLanguageCodes;
@property (readonly, copy) NSString *localeIdentifier, *languageCode;
@property (nullable, readonly, copy) NSString *countryCode, *scriptCode;
@property (readonly, copy) NSString *decimalSeparator, *groupingSeparator;
@property (readonly) BOOL usesMetricSystem;
+ (instancetype)localeWithLocaleIdentifier:(NSString *)i; - (instancetype)initWithLocaleIdentifier:(NSString *)i; - (nullable NSString *)localizedStringForLanguageCode:(NSString *)c; - (nullable NSString *)localizedStringForLocaleIdentifier:(NSString *)c; - (nullable NSString *)localizedStringForCountryCode:(NSString *)c;
@end
@interface NSTimeZone : NSObject <NSCopying, NSSecureCoding>
@property (class, readonly, copy) NSTimeZone *systemTimeZone, *localTimeZone; @property (class, copy) NSTimeZone *defaultTimeZone; @property (readonly, copy) NSString *name; @property (readonly) NSInteger secondsFromGMT;
+ (nullable instancetype)timeZoneWithName:(NSString *)n; + (nullable instancetype)timeZoneWithAbbreviation:(NSString *)n; + (instancetype)timeZoneForSecondsFromGMT:(NSInteger)s;
@end
typedef NS_OPTIONS(NSUInteger, NSCalendarUnit) { NSCalendarUnitEra = 2, NSCalendarUnitYear = 4, NSCalendarUnitMonth = 8, NSCalendarUnitDay = 16, NSCalendarUnitHour = 32, NSCalendarUnitMinute = 64, NSCalendarUnitSecond = 128, NSCalendarUnitWeekday = 512, NSCalendarUnitWeekOfMonth = 4096, NSCalendarUnitWeekOfYear = 8192, NSCalendarUnitNanosecond = 32768 };
@interface NSDateComponents : NSObject <NSCopying, NSSecureCoding>
@property NSInteger era, year, month, day, hour, minute, second, nanosecond, weekday, weekOfMonth, weekOfYear;
@end
@interface NSCalendar : NSObject <NSCopying, NSSecureCoding>
@property (class, readonly, copy) NSCalendar *currentCalendar; @property (copy) NSTimeZone *timeZone; @property (nullable, copy) NSLocale *locale;
+ (nullable NSCalendar *)calendarWithIdentifier:(NSString *)i;
- (NSDateComponents *)components:(NSCalendarUnit)u fromDate:(NSDate *)d; - (NSDateComponents *)components:(NSCalendarUnit)u fromDate:(NSDate *)a toDate:(NSDate *)b options:(NSUInteger)o; - (NSInteger)component:(NSCalendarUnit)u fromDate:(NSDate *)d;
- (nullable NSDate *)dateFromComponents:(NSDateComponents *)c; - (nullable NSDate *)dateByAddingUnit:(NSCalendarUnit)u value:(NSInteger)v toDate:(NSDate *)d options:(NSUInteger)o; - (NSDate *)startOfDayForDate:(NSDate *)d; - (BOOL)isDateInToday:(NSDate *)d; - (BOOL)isDate:(NSDate *)a inSameDayAsDate:(NSDate *)b;
@end
@interface NSFormatter : NSObject <NSCopying, NSCoding>
- (nullable NSString *)stringForObjectValue:(nullable id)o;
@end
typedef NS_ENUM(NSUInteger, NSDateFormatterStyle) { NSDateFormatterNoStyle, NSDateFormatterShortStyle, NSDateFormatterMediumStyle, NSDateFormatterLongStyle, NSDateFormatterFullStyle };
@interface NSDateFormatter : NSFormatter
@property (null_resettable, copy) NSString *dateFormat; @property NSDateFormatterStyle dateStyle, timeStyle; @property (null_resettable, copy) NSLocale *locale; @property (null_resettable, copy) NSTimeZone *timeZone; @property BOOL doesRelativeDateFormatting, lenient;
- (NSString *)stringFromDate:(NSDate *)d; - (nullable NSDate *)dateFromString:(NSString *)s; - (void)setLocalizedDateFormatFromTemplate:(NSString *)t;
+ (NSString *)localizedStringFromDate:(NSDate *)d dateStyle:(NSDateFormatterStyle)a timeStyle:(NSDateFormatterStyle)b; + (nullable NSString *)dateFormatFromTemplate:(NSString *)t options:(NSUInteger)o locale:(nullable NSLocale *)l;
@end
@interface NSISO8601DateFormatter : NSFormatter
- (NSString *)stringFromDate:(NSDate *)d; - (nullable NSDate *)dateFromString:(NSString *)s;
@end
typedef NS_ENUM(NSInteger, NSRelativeDateTimeFormatterUnitsStyle) { NSRelativeDateTimeFormatterUnitsStyleFull, NSRelativeDateTimeFormatterUnitsStyleSpellOut, NSRelativeDateTimeFormatterUnitsStyleShort, NSRelativeDateTimeFormatterUnitsStyleAbbreviated };
@interface NSRelativeDateTimeFormatter : NSFormatter
@property NSRelativeDateTimeFormatterUnitsStyle unitsStyle; - (NSString *)localizedStringForDate:(NSDate *)d relativeToDate:(NSDate *)r; - (NSString *)localizedStringFromTimeInterval:(NSTimeInterval)t;
@end
typedef NS_ENUM(NSInteger, NSDateComponentsFormatterUnitsStyle) { NSDateComponentsFormatterUnitsStylePositional, NSDateComponentsFormatterUnitsStyleAbbreviated, NSDateComponentsFormatterUnitsStyleShort, NSDateComponentsFormatterUnitsStyleFull, NSDateComponentsFormatterUnitsStyleSpellOut, NSDateComponentsFormatterUnitsStyleBrief };
typedef NS_OPTIONS(NSUInteger, NSDateComponentsFormatterZeroFormattingBehavior) { NSDateComponentsFormatterZeroFormattingBehaviorNone = 0, NSDateComponentsFormatterZeroFormattingBehaviorDefault = 1, NSDateComponentsFormatterZeroFormattingBehaviorDropLeading = 2, NSDateComponentsFormatterZeroFormattingBehaviorDropMiddle = 4, NSDateComponentsFormatterZeroFormattingBehaviorDropTrailing = 8, NSDateComponentsFormatterZeroFormattingBehaviorDropAll = 14, NSDateComponentsFormatterZeroFormattingBehaviorPad = 65536 };
@interface NSDateComponentsFormatter : NSFormatter
@property NSDateComponentsFormatterUnitsStyle unitsStyle; @property NSCalendarUnit allowedUnits; @property NSDateComponentsFormatterZeroFormattingBehavior zeroFormattingBehavior; @property NSInteger maximumUnitCount;
- (nullable NSString *)stringFromTimeInterval:(NSTimeInterval)t; - (nullable NSString *)stringFromDateComponents:(NSDateComponents *)c;
@end
typedef NS_ENUM(NSUInteger, NSNumberFormatterStyle) { NSNumberFormatterNoStyle, NSNumberFormatterDecimalStyle, NSNumberFormatterCurrencyStyle, NSNumberFormatterPercentStyle, NSNumberFormatterScientificStyle, NSNumberFormatterSpellOutStyle };
typedef NS_ENUM(NSUInteger, NSNumberFormatterRoundingMode) { NSNumberFormatterRoundCeiling, NSNumberFormatterRoundFloor, NSNumberFormatterRoundDown, NSNumberFormatterRoundUp, NSNumberFormatterRoundHalfEven, NSNumberFormatterRoundHalfDown, NSNumberFormatterRoundHalfUp };
@interface NSNumberFormatter : NSFormatter
@property NSNumberFormatterStyle numberStyle; @property (null_resettable, copy) NSLocale *locale; @property NSUInteger minimumFractionDigits, maximumFractionDigits, minimumIntegerDigits, maximumSignificantDigits; @property BOOL usesGroupingSeparator, usesSignificantDigits; @property NSNumberFormatterRoundingMode roundingMode; @property (nullable, copy) NSNumber *minimum, *maximum; @property (null_resettable, copy) NSString *decimalSeparator, *positiveFormat, *positiveSuffix;
- (nullable NSString *)stringFromNumber:(NSNumber *)n; - (nullable NSNumber *)numberFromString:(NSString *)s;
+ (NSString *)localizedStringFromNumber:(NSNumber *)n numberStyle:(NSNumberFormatterStyle)s;
@end
typedef NS_ENUM(NSInteger, NSByteCountFormatterCountStyle) { NSByteCountFormatterCountStyleFile, NSByteCountFormatterCountStyleMemory, NSByteCountFormatterCountStyleDecimal, NSByteCountFormatterCountStyleBinary };
@interface NSByteCountFormatter : NSFormatter
+ (NSString *)stringFromByteCount:(long long)c countStyle:(NSByteCountFormatterCountStyle)s; - (NSString *)stringFromByteCount:(long long)c;
@end

typedef NSString *NSErrorDomain, *NSErrorUserInfoKey, *NSExceptionName;
FOUNDATION_EXPORT NSErrorDomain const NSCocoaErrorDomain, NSURLErrorDomain, NSPOSIXErrorDomain, NSOSStatusErrorDomain;
FOUNDATION_EXPORT NSErrorUserInfoKey const NSLocalizedDescriptionKey, NSLocalizedFailureReasonErrorKey, NSLocalizedRecoverySuggestionErrorKey, NSUnderlyingErrorKey, NSURLErrorFailingURLErrorKey;
@interface NSError : NSObject <NSCopying, NSSecureCoding>
@property (readonly, copy) NSErrorDomain domain; @property (readonly) NSInteger code; @property (readonly, copy) NSDictionary<NSErrorUserInfoKey, id> *userInfo; @property (readonly, copy) NSString *localizedDescription; @property (nullable, readonly, copy) NSString *localizedFailureReason;
- (instancetype)initWithDomain:(NSErrorDomain)d code:(NSInteger)c userInfo:(nullable NSDictionary<NSErrorUserInfoKey, id> *)u; + (instancetype)errorWithDomain:(NSErrorDomain)d code:(NSInteger)c userInfo:(nullable NSDictionary<NSErrorUserInfoKey, id> *)u;
@end
FOUNDATION_EXPORT NSExceptionName const NSGenericException, NSRangeException, NSInvalidArgumentException, NSInternalInconsistencyException;
@interface NSException : NSObject <NSCopying, NSSecureCoding>
@property (readonly, copy) NSExceptionName name; @property (nullable, readonly, copy) NSString *reason; @property (nullable, readonly, copy) NSDictionary *userInfo; @property (readonly, copy) NSArray<NSString *> *callStackSymbols;
+ (NSException *)exceptionWithName:(NSExceptionName)n reason:(nullable NSString *)r userInfo:(nullable NSDictionary *)u; - (void)raise; + (void)raise:(NSExceptionName)n format:(NSString *)f, ... NS_FORMAT_FUNCTION(2, 3);
@end

typedef NSString *NSURLResourceKey;
FOUNDATION_EXPORT NSURLResourceKey const NSURLIsDirectoryKey, NSURLFileSizeKey, NSURLContentModificationDateKey, NSURLIsExcludedFromBackupKey, NSURLNameKey, NSURLCreationDateKey;
@interface NSURL : NSObject <NSSecureCoding, NSCopying>
- (nullable instancetype)initWithString:(NSString *)s; - (nullable instancetype)initWithString:(NSString *)s relativeToURL:(nullable NSURL *)u; - (instancetype)initFileURLWithPath:(NSString *)p; - (instancetype)initFileURLWithPath:(NSString *)p isDirectory:(BOOL)d;
+ (nullable instancetype)URLWithString:(NSString *)s; + (nullable instancetype)URLWithString:(NSString *)s relativeToURL:(nullable NSURL *)u; + (nullable instancetype)URLWithString:(NSString *)s encodingInvalidCharacters:(BOOL)e API_AVAILABLE(ios(17.0)); + (NSURL *)fileURLWithPath:(NSString *)p; + (NSURL *)fileURLWithPath:(NSString *)p isDirectory:(BOOL)d;
@property (nullable, readonly, copy) NSString *absoluteString, *scheme, *host, *user, *password, *path, *fragment, *query, *relativePath, *relativeString, *resourceSpecifier, *lastPathComponent, *pathExtension;
@property (nullable, readonly, copy) NSNumber *port; @property (nullable, readonly, copy) NSURL *baseURL, *absoluteURL, *standardizedURL, *URLByDeletingLastPathComponent, *URLByDeletingPathExtension, *URLByStandardizingPath, *URLByResolvingSymlinksInPath; @property (nullable, readonly, copy) NSArray<NSString *> *pathComponents;
@property (readonly, getter=isFileURL) BOOL fileURL; @property (readonly) BOOL hasDirectoryPath; @property (readonly) const char *fileSystemRepresentation NS_RETURNS_INNER_POINTER;
- (nullable NSURL *)URLByAppendingPathComponent:(NSString *)s; - (nullable NSURL *)URLByAppendingPathComponent:(NSString *)s isDirectory:(BOOL)d; - (nullable NSURL *)URLByAppendingPathExtension:(NSString *)s;
- (BOOL)getResourceValue:(out id _Nullable *_Nonnull)v forKey:(NSURLResourceKey)k error:(NSError **)e; - (BOOL)setResourceValue:(nullable id)v forKey:(NSURLResourceKey)k error:(NSError **)e; - (nullable NSDictionary<NSURLResourceKey, id> *)resourceValuesForKeys:(NSArray<NSURLResourceKey> *)k error:(NSError **)e; - (BOOL)checkResourceIsReachableAndReturnError:(NSError **)e;
- (BOOL)startAccessingSecurityScopedResource; - (void)stopAccessingSecurityScopedResource;
@end
@interface NSURLQueryItem : NSObject <NSSecureCoding, NSCopying>
@property (readonly) NSString *name; @property (nullable, readonly) NSString *value; + (instancetype)queryItemWithName:(NSString *)n value:(nullable NSString *)v; - (instancetype)initWithName:(NSString *)n value:(nullable NSString *)v;
@end
@interface NSURLComponents : NSObject <NSCopying>
@property (nullable, copy) NSString *scheme, *user, *password, *host, *path, *query, *fragment, *percentEncodedQuery, *percentEncodedPath, *percentEncodedHost; @property (nullable, copy) NSNumber *port; @property (nullable, copy) NSArray<NSURLQueryItem *> *queryItems, *percentEncodedQueryItems; @property (nullable, readonly, copy) NSURL *URL; @property (nullable, readonly, copy) NSString *string;
- (instancetype)init; - (nullable instancetype)initWithURL:(NSURL *)u resolvingAgainstBaseURL:(BOOL)r; + (nullable instancetype)componentsWithURL:(NSURL *)u resolvingAgainstBaseURL:(BOOL)r; - (nullable instancetype)initWithString:(NSString *)s; + (nullable instancetype)componentsWithString:(NSString *)s;
- (nullable NSURL *)URLRelativeToURL:(nullable NSURL *)u;
@end
typedef NS_ENUM(NSUInteger, NSURLRequestCachePolicy) { NSURLRequestUseProtocolCachePolicy = 0, NSURLRequestReloadIgnoringLocalCacheData = 1, NSURLRequestReloadIgnoringCacheData = 1, NSURLRequestReturnCacheDataElseLoad = 2, NSURLRequestReturnCacheDataDontLoad = 3, NSURLRequestReloadIgnoringLocalAndRemoteCacheData = 4, NSURLRequestReloadRevalidatingCacheData = 5 };
@interface NSURLRequest : NSObject <NSSecureCoding, NSCopying, NSMutableCopying>
@property (nullable, readonly, copy) NSURL *URL, *mainDocumentURL; @property (readonly) NSURLRequestCachePolicy cachePolicy; @property (readonly) NSTimeInterval timeoutInterval; @property (nullable, readonly, copy) NSString *HTTPMethod; @property (nullable, readonly, copy) NSDictionary<NSString *, NSString *> *allHTTPHeaderFields; @property (nullable, readonly, copy) NSData *HTTPBody;
+ (instancetype)requestWithURL:(NSURL *)u; + (instancetype)requestWithURL:(NSURL *)u cachePolicy:(NSURLRequestCachePolicy)c timeoutInterval:(NSTimeInterval)t; - (instancetype)initWithURL:(NSURL *)u; - (instancetype)initWithURL:(NSURL *)u cachePolicy:(NSURLRequestCachePolicy)c timeoutInterval:(NSTimeInterval)t; - (nullable NSString *)valueForHTTPHeaderField:(NSString *)f;
@end
@interface NSMutableURLRequest : NSURLRequest
@property (nullable, copy) NSURL *URL, *mainDocumentURL; @property NSURLRequestCachePolicy cachePolicy; @property NSTimeInterval timeoutInterval; @property (copy) NSString *HTTPMethod; @property (nullable, copy) NSDictionary<NSString *, NSString *> *allHTTPHeaderFields; @property (nullable, copy) NSData *HTTPBody; @property BOOL HTTPShouldHandleCookies, allowsCellularAccess, allowsConstrainedNetworkAccess, allowsExpensiveNetworkAccess;
- (void)setValue:(nullable NSString *)v forHTTPHeaderField:(NSString *)f; - (void)addValue:(NSString *)v forHTTPHeaderField:(NSString *)f;
@end
@interface NSURLResponse : NSObject <NSSecureCoding, NSCopying>
@property (nullable, readonly, copy) NSURL *URL; @property (nullable, readonly, copy) NSString *MIMEType, *textEncodingName, *suggestedFilename; @property (readonly) long long expectedContentLength;
@end
@interface NSHTTPURLResponse : NSURLResponse
@property (readonly) NSInteger statusCode; @property (readonly, copy) NSDictionary *allHeaderFields; - (nullable NSString *)valueForHTTPHeaderField:(NSString *)f; - (nullable instancetype)initWithURL:(NSURL *)u statusCode:(NSInteger)c HTTPVersion:(nullable NSString *)v headerFields:(nullable NSDictionary<NSString *, NSString *> *)h; + (NSString *)localizedStringForStatusCode:(NSInteger)c;
@end
enum : NSInteger { NSURLErrorUnknown = -1, NSURLErrorCancelled = -999, NSURLErrorBadURL = -1000, NSURLErrorTimedOut = -1001, NSURLErrorCannotFindHost = -1003, NSURLErrorCannotConnectToHost = -1004, NSURLErrorNetworkConnectionLost = -1005, NSURLErrorNotConnectedToInternet = -1009, NSURLErrorBadServerResponse = -1011, NSURLErrorCannotParseResponse = -1017 };
@interface NSCachedURLResponse : NSObject <NSSecureCoding, NSCopying>
@property (readonly, copy) NSURLResponse *response; @property (readonly, copy) NSData *data; - (instancetype)initWithResponse:(NSURLResponse *)r data:(NSData *)d;
@end
@interface NSURLCredentialStorage : NSObject @property (class, readonly, strong) NSURLCredentialStorage *sharedCredentialStorage; @end
@interface NSHTTPCookie : NSObject @property (readonly, copy) NSString *name, *value, *domain; @end
@interface NSHTTPCookieStorage : NSObject @property (class, readonly, strong) NSHTTPCookieStorage *sharedHTTPCookieStorage; @property (nullable, readonly, copy) NSArray<NSHTTPCookie *> *cookies; @end
@interface NSURLCache : NSObject
@property (class, strong) NSURLCache *sharedURLCache; - (instancetype)initWithMemoryCapacity:(NSUInteger)m diskCapacity:(NSUInteger)d diskPath:(nullable NSString *)p; - (instancetype)initWithMemoryCapacity:(NSUInteger)m diskCapacity:(NSUInteger)d directoryURL:(nullable NSURL *)p; - (nullable NSCachedURLResponse *)cachedResponseForRequest:(NSURLRequest *)r; - (void)storeCachedResponse:(NSCachedURLResponse *)c forRequest:(NSURLRequest *)r; - (void)removeAllCachedResponses;
@end
typedef NS_ENUM(NSInteger, NSURLSessionTaskState) { NSURLSessionTaskStateRunning, NSURLSessionTaskStateSuspended, NSURLSessionTaskStateCanceling, NSURLSessionTaskStateCompleted };
typedef NS_ENUM(NSInteger, NSURLSessionResponseDisposition) { NSURLSessionResponseCancel, NSURLSessionResponseAllow, NSURLSessionResponseBecomeDownload, NSURLSessionResponseBecomeStream };
@interface NSURLSessionTask : NSObject <NSCopying>
@property (readonly) NSUInteger taskIdentifier; @property (nullable, readonly, copy) NSURLRequest *originalRequest, *currentRequest; @property (nullable, readonly, copy) NSURLResponse *response; @property (nullable, readonly, copy) NSError *error; @property (readonly) NSURLSessionTaskState state; @property float priority; @property (nullable, copy) NSString *taskDescription; @property (readonly) int64_t countOfBytesReceived, countOfBytesExpectedToReceive; @property (readonly, strong) NSProgress *progress;
- (void)cancel; - (void)suspend; - (void)resume;
@end
FOUNDATION_EXPORT const float NSURLSessionTaskPriorityDefault, NSURLSessionTaskPriorityLow, NSURLSessionTaskPriorityHigh;
@interface NSURLSessionDataTask : NSURLSessionTask @end
@interface NSURLSessionUploadTask : NSURLSessionDataTask @end
@interface NSURLSessionDownloadTask : NSURLSessionTask @end
@interface NSURLSessionConfiguration : NSObject <NSCopying>
@property (class, readonly, strong) NSURLSessionConfiguration *defaultSessionConfiguration, *ephemeralSessionConfiguration;
@property NSURLRequestCachePolicy requestCachePolicy; @property NSTimeInterval timeoutIntervalForRequest, timeoutIntervalForResource; @property BOOL allowsCellularAccess, waitsForConnectivity, HTTPShouldSetCookies, HTTPShouldUsePipelining; @property (nullable, copy) NSDictionary *HTTPAdditionalHeaders; @property NSInteger HTTPMaximumConnectionsPerHost; @property (nullable, retain) NSURLCache *URLCache; @property (nullable, retain) NSURLCredentialStorage *URLCredentialStorage; @property (nullable, retain) NSHTTPCookieStorage *HTTPCookieStorage; @property (nullable, copy) NSArray<Class> *protocolClasses;
+ (NSURLSessionConfiguration *)backgroundSessionConfigurationWithIdentifier:(NSString *)i;
@end
@class NSURLSession;
@protocol NSURLSessionDelegate <NSObject> @optional
- (void)URLSession:(NSURLSession *)s didBecomeInvalidWithError:(nullable NSError *)e;
@end
@protocol NSURLSessionTaskDelegate <NSURLSessionDelegate> @optional
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionTask *)t didCompleteWithError:(nullable NSError *)e; - (void)URLSession:(NSURLSession *)s task:(NSURLSessionTask *)t willPerformHTTPRedirection:(NSHTTPURLResponse *)r newRequest:(NSURLRequest *)q completionHandler:(void (^)(NSURLRequest *_Nullable))h;
@end
@protocol NSURLSessionDataDelegate <NSURLSessionTaskDelegate> @optional
- (void)URLSession:(NSURLSession *)s dataTask:(NSURLSessionDataTask *)t didReceiveResponse:(NSURLResponse *)r completionHandler:(void (^)(NSURLSessionResponseDisposition))h; - (void)URLSession:(NSURLSession *)s dataTask:(NSURLSessionDataTask *)t didReceiveData:(NSData *)d;
@end
@interface NSURLSession : NSObject
@property (class, readonly, strong) NSURLSession *sharedSession; @property (readonly, retain) NSOperationQueue *delegateQueue; @property (nullable, readonly, retain) id<NSURLSessionDelegate> delegate; @property (readonly, copy) NSURLSessionConfiguration *configuration;
+ (NSURLSession *)sessionWithConfiguration:(NSURLSessionConfiguration *)c; + (NSURLSession *)sessionWithConfiguration:(NSURLSessionConfiguration *)c delegate:(nullable id<NSURLSessionDelegate>)d delegateQueue:(nullable NSOperationQueue *)q;
- (void)finishTasksAndInvalidate; - (void)invalidateAndCancel; - (void)getAllTasksWithCompletionHandler:(void (^)(NSArray<__kindof NSURLSessionTask *> *tasks))h;
- (NSURLSessionDataTask *)dataTaskWithRequest:(NSURLRequest *)r; - (NSURLSessionDataTask *)dataTaskWithURL:(NSURL *)u; - (NSURLSessionDownloadTask *)downloadTaskWithURL:(NSURL *)u;
- (NSURLSessionDataTask *)dataTaskWithRequest:(NSURLRequest *)r completionHandler:(void (^)(NSData *_Nullable data, NSURLResponse *_Nullable response, NSError *_Nullable error))h; - (NSURLSessionDataTask *)dataTaskWithURL:(NSURL *)u completionHandler:(void (^)(NSData *_Nullable data, NSURLResponse *_Nullable response, NSError *_Nullable error))h;
- (NSURLSessionUploadTask *)uploadTaskWithRequest:(NSURLRequest *)r fromData:(nullable NSData *)d completionHandler:(void (^)(NSData *_Nullable data, NSURLResponse *_Nullable response, NSError *_Nullable error))h; - (NSURLSessionDownloadTask *)downloadTaskWithURL:(NSURL *)u completionHandler:(void (^)(NSURL *_Nullable location, NSURLResponse *_Nullable response, NSError *_Nullable error))h; - (NSURLSessionDownloadTask *)downloadTaskWithRequest:(NSURLRequest *)u completionHandler:(void (^)(NSURL *_Nullable location, NSURLResponse *_Nullable response, NSError *_Nullable error))h;
@end
@class NSURLProtocol;
@protocol NSURLProtocolClient <NSObject>
- (void)URLProtocol:(NSURLProtocol *)p didReceiveResponse:(NSURLResponse *)r cacheStoragePolicy:(NSUInteger)c; - (void)URLProtocol:(NSURLProtocol *)p didLoadData:(NSData *)d; - (void)URLProtocolDidFinishLoading:(NSURLProtocol *)p; - (void)URLProtocol:(NSURLProtocol *)p didFailWithError:(NSError *)e;
@end
@interface NSURLProtocol : NSObject
@property (nullable, readonly, retain) id<NSURLProtocolClient> client; @property (readonly, copy) NSURLRequest *request; + (BOOL)registerClass:(Class)c; + (void)unregisterClass:(Class)c; + (BOOL)canInitWithRequest:(NSURLRequest *)r; + (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)r; - (void)startLoading; - (void)stopLoading; + (nullable id)propertyForKey:(NSString *)k inRequest:(NSURLRequest *)r; + (void)setProperty:(id)v forKey:(NSString *)k inRequest:(NSMutableURLRequest *)r;
@end

typedef NS_ENUM(NSUInteger, NSSearchPathDirectory) { NSLibraryDirectory = 5, NSDocumentDirectory = 9, NSCachesDirectory = 13, NSApplicationSupportDirectory = 14 };
typedef NS_OPTIONS(NSUInteger, NSSearchPathDomainMask) { NSUserDomainMask = 1, NSAllDomainsMask = 0x0ffff };
typedef NSString *NSFileAttributeKey;
FOUNDATION_EXPORT NSFileAttributeKey const NSFileSize, NSFileModificationDate, NSFileCreationDate, NSFileType, NSFileProtectionKey;
FOUNDATION_EXPORT NSString *NSTemporaryDirectory(void), *NSHomeDirectory(void); FOUNDATION_EXPORT NSArray<NSString *> *NSSearchPathForDirectoriesInDomains(NSSearchPathDirectory, NSSearchPathDomainMask, BOOL);
@interface NSDirectoryEnumerator<ObjectType> : NSEnumerator<ObjectType>
@property (nullable, readonly, copy) NSDictionary<NSFileAttributeKey, id> *fileAttributes;
@end
typedef NS_OPTIONS(NSUInteger, NSDirectoryEnumerationOptions) { NSDirectoryEnumerationSkipsSubdirectoryDescendants = 1, NSDirectoryEnumerationSkipsPackageDescendants = 2, NSDirectoryEnumerationSkipsHiddenFiles = 4 };
@interface NSFileManager : NSObject
@property (class, readonly, strong) NSFileManager *defaultManager; @property (readonly, copy) NSString *currentDirectoryPath; @property (readonly, copy) NSURL *temporaryDirectory;
- (NSArray<NSURL *> *)URLsForDirectory:(NSSearchPathDirectory)d inDomains:(NSSearchPathDomainMask)m; - (nullable NSURL *)URLForDirectory:(NSSearchPathDirectory)d inDomain:(NSSearchPathDomainMask)m appropriateForURL:(nullable NSURL *)u create:(BOOL)c error:(NSError **)e; - (nullable NSURL *)containerURLForSecurityApplicationGroupIdentifier:(NSString *)g;
- (BOOL)fileExistsAtPath:(NSString *)p; - (BOOL)fileExistsAtPath:(NSString *)p isDirectory:(nullable BOOL *)d; - (BOOL)isReadableFileAtPath:(NSString *)p; - (BOOL)isWritableFileAtPath:(NSString *)p; - (nullable NSData *)contentsAtPath:(NSString *)p; - (BOOL)createFileAtPath:(NSString *)p contents:(nullable NSData *)d attributes:(nullable NSDictionary<NSFileAttributeKey, id> *)a;
- (BOOL)createDirectoryAtPath:(NSString *)p withIntermediateDirectories:(BOOL)i attributes:(nullable NSDictionary<NSFileAttributeKey, id> *)a error:(NSError **)e; - (BOOL)createDirectoryAtURL:(NSURL *)p withIntermediateDirectories:(BOOL)i attributes:(nullable NSDictionary<NSFileAttributeKey, id> *)a error:(NSError **)e;
- (nullable NSArray<NSString *> *)contentsOfDirectoryAtPath:(NSString *)p error:(NSError **)e; - (nullable NSArray<NSURL *> *)contentsOfDirectoryAtURL:(NSURL *)u includingPropertiesForKeys:(nullable NSArray<NSURLResourceKey> *)k options:(NSDirectoryEnumerationOptions)o error:(NSError **)e; - (nullable NSDirectoryEnumerator<NSString *> *)enumeratorAtPath:(NSString *)p;
- (nullable NSDictionary<NSFileAttributeKey, id> *)attributesOfItemAtPath:(NSString *)p error:(NSError **)e; - (BOOL)setAttributes:(NSDictionary<NSFileAttributeKey, id> *)a ofItemAtPath:(NSString *)p error:(NSError **)e;
- (BOOL)copyItemAtPath:(NSString *)a toPath:(NSString *)b error:(NSError **)e; - (BOOL)moveItemAtPath:(NSString *)a toPath:(NSString *)b error:(NSError **)e; - (BOOL)removeItemAtPath:(NSString *)a error:(NSError **)e; - (BOOL)copyItemAtURL:(NSURL *)a toURL:(NSURL *)b error:(NSError **)e; - (BOOL)moveItemAtURL:(NSURL *)a toURL:(NSURL *)b error:(NSError **)e; - (BOOL)removeItemAtURL:(NSURL *)a error:(NSError **)e;
@end
@interface NSFileHandle : NSObject
+ (nullable instancetype)fileHandleForReadingAtPath:(NSString *)p; + (nullable instancetype)fileHandleForWritingAtPath:(NSString *)p; - (nullable NSData *)readDataUpToLength:(NSUInteger)n error:(NSError **)e; - (nullable NSData *)readDataToEndOfFileAndReturnError:(NSError **)e; - (BOOL)writeData:(NSData *)d error:(NSError **)e; - (BOOL)seekToEndReturningOffset:(nullable unsigned long long *)o error:(NSError **)e; - (BOOL)closeAndReturnError:(NSError **)e;
@end
@interface NSBundle : NSObject
@property (class, readonly, strong) NSBundle *mainBundle; @property (class, readonly, copy) NSArray<NSBundle *> *allBundles, *allFrameworks; @property (readonly, copy) NSString *bundlePath; @property (readonly, copy) NSURL *bundleURL; @property (nullable, readonly, copy) NSString *bundleIdentifier, *resourcePath, *executablePath; @property (nullable, readonly, copy) NSURL *appStoreReceiptURL, *resourceURL, *executableURL; @property (nullable, readonly, copy) NSDictionary<NSString *, id> *infoDictionary, *localizedInfoDictionary; @property (nullable, readonly) Class principalClass; @property (readonly, copy) NSArray<NSString *> *preferredLocalizations, *localizations; @property (readonly, getter=isLoaded) BOOL loaded;
+ (nullable instancetype)bundleWithPath:(NSString *)p; + (nullable instancetype)bundleWithURL:(NSURL *)p; + (NSBundle *)bundleForClass:(Class)c; + (nullable NSBundle *)bundleWithIdentifier:(NSString *)i; - (BOOL)load; - (nullable instancetype)initWithPath:(NSString *)p;
- (nullable NSString *)pathForResource:(nullable NSString *)n ofType:(nullable NSString *)t; - (nullable NSURL *)URLForResource:(nullable NSString *)n withExtension:(nullable NSString *)t; - (NSString *)localizedStringForKey:(NSString *)k value:(nullable NSString *)v table:(nullable NSString *)t; - (nullable id)objectForInfoDictionaryKey:(NSString *)k;
@end
#define NSLocalizedString(key, comment) [NSBundle.mainBundle localizedStringForKey:(key) value:@"" table:nil]
FOUNDATION_EXPORT NSString *const NSRegistrationDomain;
@interface NSUserDefaults : NSObject
@property (class, readonly, strong) NSUserDefaults *standardUserDefaults; - (instancetype)init; - (nullable instancetype)initWithSuiteName:(nullable NSString *)s;
- (nullable id)objectForKey:(NSString *)k; - (void)setObject:(nullable id)o forKey:(NSString *)k; - (void)removeObjectForKey:(NSString *)k; - (nullable NSString *)stringForKey:(NSString *)k; - (nullable NSArray *)arrayForKey:(NSString *)k; - (nullable NSDictionary<NSString *, id> *)dictionaryForKey:(NSString *)k; - (nullable NSData *)dataForKey:(NSString *)k; - (nullable NSArray<NSString *> *)stringArrayForKey:(NSString *)k; - (NSInteger)integerForKey:(NSString *)k; - (float)floatForKey:(NSString *)k; - (double)doubleForKey:(NSString *)k; - (BOOL)boolForKey:(NSString *)k; - (nullable NSURL *)URLForKey:(NSString *)k;
- (void)setInteger:(NSInteger)v forKey:(NSString *)k; - (void)setFloat:(float)v forKey:(NSString *)k; - (void)setDouble:(double)v forKey:(NSString *)k; - (void)setBool:(BOOL)v forKey:(NSString *)k; - (void)setURL:(nullable NSURL *)v forKey:(NSString *)k;
- (void)registerDefaults:(NSDictionary<NSString *, id> *)d; - (NSDictionary<NSString *, id> *)dictionaryRepresentation; - (BOOL)synchronize; - (nullable NSDictionary<NSString *, id> *)persistentDomainForName:(NSString *)n; - (void)setPersistentDomain:(NSDictionary<NSString *, id> *)d forName:(NSString *)n; - (void)removePersistentDomainForName:(NSString *)n;
@end
FOUNDATION_EXPORT NSString *const NSUserDefaultsDidChangeNotification;
typedef NSString *NSNotificationName;
@interface NSNotification : NSObject <NSCopying, NSCoding>
@property (readonly, copy) NSNotificationName name; @property (nullable, readonly, retain) id object; @property (nullable, readonly, copy) NSDictionary *userInfo; + (instancetype)notificationWithName:(NSNotificationName)n object:(nullable id)o; + (instancetype)notificationWithName:(NSNotificationName)n object:(nullable id)o userInfo:(nullable NSDictionary *)u;
@end
@interface NSNotificationCenter : NSObject
@property (class, readonly, strong) NSNotificationCenter *defaultCenter;
- (void)addObserver:(id)o selector:(SEL)s name:(nullable NSNotificationName)n object:(nullable id)obj; - (void)postNotification:(NSNotification *)n; - (void)postNotificationName:(NSNotificationName)n object:(nullable id)o; - (void)postNotificationName:(NSNotificationName)n object:(nullable id)o userInfo:(nullable NSDictionary *)u; - (void)removeObserver:(id)o; - (void)removeObserver:(id)o name:(nullable NSNotificationName)n object:(nullable id)obj;
- (id<NSObject>)addObserverForName:(nullable NSNotificationName)n object:(nullable id)o queue:(nullable NSOperationQueue *)q usingBlock:(void (^)(NSNotification *note))b;
@end

typedef struct { NSInteger majorVersion, minorVersion, patchVersion; } NSOperatingSystemVersion;
@interface NSProcessInfo : NSObject
@property (class, readonly, strong) NSProcessInfo *processInfo; @property (readonly, copy) NSString *processName, *operatingSystemVersionString, *globallyUniqueString; @property (readonly) NSOperatingSystemVersion operatingSystemVersion; @property (readonly) NSTimeInterval systemUptime; @property (readonly, copy) NSArray<NSString *> *arguments; @property (readonly, copy) NSDictionary<NSString *, NSString *> *environment; @property (readonly, getter=isLowPowerModeEnabled) BOOL lowPowerModeEnabled; @property (readonly) int processIdentifier; @property (readonly) unsigned long long physicalMemory; @property (readonly, getter=isiOSAppOnMac) BOOL iOSAppOnMac;
- (BOOL)isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion)v; - (id<NSObject>)beginActivityWithOptions:(uint64_t)o reason:(NSString *)r; - (void)endActivity:(id<NSObject>)a;
@end
typedef NSString *NSRunLoopMode; FOUNDATION_EXPORT NSRunLoopMode const NSDefaultRunLoopMode, NSRunLoopCommonModes;
@interface NSTimer : NSObject
@property (readonly, getter=isValid) BOOL valid; @property (nullable, readonly, retain) id userInfo; @property (copy) NSDate *fireDate; @property (readonly) NSTimeInterval timeInterval; @property NSTimeInterval tolerance;
+ (NSTimer *)timerWithTimeInterval:(NSTimeInterval)t repeats:(BOOL)r block:(void (^)(NSTimer *timer))b; + (NSTimer *)scheduledTimerWithTimeInterval:(NSTimeInterval)t repeats:(BOOL)r block:(void (^)(NSTimer *timer))b; + (NSTimer *)timerWithTimeInterval:(NSTimeInterval)t target:(id)o selector:(SEL)s userInfo:(nullable id)u repeats:(BOOL)r; + (NSTimer *)scheduledTimerWithTimeInterval:(NSTimeInterval)t target:(id)o selector:(SEL)s userInfo:(nullable id)u repeats:(BOOL)r; - (void)fire; - (void)invalidate;
@end
@interface NSRunLoop : NSObject
@property (class, readonly, strong) NSRunLoop *currentRunLoop, *mainRunLoop; - (void)addTimer:(NSTimer *)t forMode:(NSRunLoopMode)m; - (BOOL)runMode:(NSRunLoopMode)m beforeDate:(NSDate *)d; - (void)performBlock:(void (^)(void))b;
@end
@interface NSThread : NSObject
@property (class, readonly, strong) NSThread *currentThread, *mainThread; @property (class, readonly) BOOL isMainThread; @property (readonly) BOOL isMainThread; @property (class, readonly, copy) NSArray<NSString *> *callStackSymbols; @property (nullable, copy) NSString *name; @property (readonly, retain) NSMutableDictionary *threadDictionary; + (void)sleepForTimeInterval:(NSTimeInterval)t; + (void)detachNewThreadWithBlock:(void (^)(void))b;
@end
@interface NSLock : NSObject <NSLocking>
@property (nullable, copy) NSString *name; - (BOOL)tryLock; - (BOOL)lockBeforeDate:(NSDate *)d;
@end
@interface NSRecursiveLock : NSObject <NSLocking>
@property (nullable, copy) NSString *name; - (BOOL)tryLock;
@end
@interface NSCondition : NSObject <NSLocking>
- (void)wait; - (BOOL)waitUntilDate:(NSDate *)d; - (void)signal; - (void)broadcast;
@end
@interface NSOperation : NSObject
@property (readonly, getter=isCancelled) BOOL cancelled; @property (readonly, getter=isExecuting) BOOL executing; @property (readonly, getter=isFinished) BOOL finished; @property (nullable, copy) void (^completionBlock)(void); @property NSQualityOfService qualityOfService; @property (nullable, copy) NSString *name; - (void)start; - (void)main; - (void)cancel; - (void)addDependency:(NSOperation *)o; - (void)waitUntilFinished;
@end
@interface NSBlockOperation : NSOperation
+ (instancetype)blockOperationWithBlock:(void (^)(void))b; - (void)addExecutionBlock:(void (^)(void))b;
@end
@interface NSOperationQueue : NSObject
@property (class, readonly, strong) NSOperationQueue *mainQueue; @property (class, readonly, strong, nullable) NSOperationQueue *currentQueue; @property NSInteger maxConcurrentOperationCount; @property NSQualityOfService qualityOfService; @property (nullable, copy) NSString *name; @property (getter=isSuspended) BOOL suspended; @property (readonly) NSUInteger operationCount; @property (nullable, assign) dispatch_queue_t underlyingQueue; - (void)addOperation:(NSOperation *)o; - (void)addOperationWithBlock:(void (^)(void))b; - (void)cancelAllOperations; - (void)waitUntilAllOperationsAreFinished;
@end

@interface NSUUID : NSObject <NSCopying, NSSecureCoding>
+ (instancetype)UUID; - (instancetype)init; - (nullable instancetype)initWithUUIDString:(NSString *)s; @property (readonly, copy) NSString *UUIDString;
@end
typedef NS_OPTIONS(NSUInteger, NSRegularExpressionOptions) { NSRegularExpressionCaseInsensitive = 1, NSRegularExpressionAllowCommentsAndWhitespace = 2, NSRegularExpressionIgnoreMetacharacters = 4, NSRegularExpressionDotMatchesLineSeparators = 8, NSRegularExpressionAnchorsMatchLines = 16, NSRegularExpressionUseUnixLineSeparators = 32, NSRegularExpressionUseUnicodeWordBoundaries = 64 };
typedef NS_OPTIONS(NSUInteger, NSMatchingOptions) { NSMatchingReportProgress = 1, NSMatchingReportCompletion = 2, NSMatchingAnchored = 4, NSMatchingWithTransparentBounds = 8, NSMatchingWithoutAnchoringBounds = 16 };
typedef NS_OPTIONS(NSUInteger, NSMatchingFlags) { NSMatchingProgress = 1, NSMatchingCompleted = 2, NSMatchingHitEnd = 4 };
typedef uint64_t NSTextCheckingTypes; typedef NS_OPTIONS(uint64_t, NSTextCheckingType) { NSTextCheckingTypeDate = 8, NSTextCheckingTypeLink = 32, NSTextCheckingTypeRegularExpression = 1024 };
@interface NSTextCheckingResult : NSObject <NSCopying, NSSecureCoding>
@property (readonly) NSTextCheckingType resultType; @property (readonly) NSRange range; @property (readonly) NSUInteger numberOfRanges; @property (nullable, readonly, copy) NSURL *URL; - (NSRange)rangeAtIndex:(NSUInteger)i; - (NSRange)rangeWithName:(NSString *)n;
@end
@interface NSRegularExpression : NSObject <NSCopying, NSSecureCoding>
@property (readonly, copy) NSString *pattern; @property (readonly) NSUInteger numberOfCaptureGroups; + (nullable NSRegularExpression *)regularExpressionWithPattern:(NSString *)p options:(NSRegularExpressionOptions)o error:(NSError **)e; - (nullable instancetype)initWithPattern:(NSString *)p options:(NSRegularExpressionOptions)o error:(NSError **)e; + (NSString *)escapedPatternForString:(NSString *)s; + (NSString *)escapedTemplateForString:(NSString *)s;
- (void)enumerateMatchesInString:(NSString *)s options:(NSMatchingOptions)o range:(NSRange)r usingBlock:(void (NS_NOESCAPE ^)(NSTextCheckingResult *_Nullable m, NSMatchingFlags f, BOOL *stop))b; - (NSArray<NSTextCheckingResult *> *)matchesInString:(NSString *)s options:(NSMatchingOptions)o range:(NSRange)r; - (NSUInteger)numberOfMatchesInString:(NSString *)s options:(NSMatchingOptions)o range:(NSRange)r; - (nullable NSTextCheckingResult *)firstMatchInString:(NSString *)s options:(NSMatchingOptions)o range:(NSRange)r; - (NSRange)rangeOfFirstMatchInString:(NSString *)s options:(NSMatchingOptions)o range:(NSRange)r; - (NSString *)stringByReplacingMatchesInString:(NSString *)s options:(NSMatchingOptions)o range:(NSRange)r withTemplate:(NSString *)t;
@end
@interface NSDataDetector : NSRegularExpression
+ (nullable NSDataDetector *)dataDetectorWithTypes:(NSTextCheckingTypes)t error:(NSError **)e;
@end
@interface NSPredicate : NSObject <NSSecureCoding, NSCopying>
+ (NSPredicate *)predicateWithFormat:(NSString *)f, ...; + (NSPredicate *)predicateWithBlock:(BOOL (^)(id _Nullable o, NSDictionary<NSString *, id> *_Nullable b))b; - (BOOL)evaluateWithObject:(nullable id)o;
@end
@interface NSSortDescriptor : NSObject <NSSecureCoding, NSCopying>
+ (instancetype)sortDescriptorWithKey:(nullable NSString *)k ascending:(BOOL)a; + (instancetype)sortDescriptorWithKey:(nullable NSString *)k ascending:(BOOL)a selector:(nullable SEL)s; + (instancetype)sortDescriptorWithKey:(nullable NSString *)k ascending:(BOOL)a comparator:(NSComparator)c;
@end
@interface NSScanner : NSObject <NSCopying>
@property (readonly, copy) NSString *string; @property NSUInteger scanLocation; @property (nullable, copy) NSCharacterSet *charactersToBeSkipped; @property (getter=isAtEnd, readonly) BOOL atEnd; @property BOOL caseSensitive; - (instancetype)initWithString:(NSString *)s; + (instancetype)scannerWithString:(NSString *)s; - (BOOL)scanInt:(nullable int *)r; - (BOOL)scanInteger:(nullable NSInteger *)r; - (BOOL)scanDouble:(nullable double *)r; - (BOOL)scanHexInt:(nullable unsigned *)r; - (BOOL)scanHexLongLong:(nullable unsigned long long *)r; - (BOOL)scanString:(NSString *)s intoString:(NSString *_Nullable *_Nullable)r; - (BOOL)scanUpToString:(NSString *)s intoString:(NSString *_Nullable *_Nullable)r; - (BOOL)scanCharactersFromSet:(NSCharacterSet *)s intoString:(NSString *_Nullable *_Nullable)r; - (BOOL)scanUpToCharactersFromSet:(NSCharacterSet *)s intoString:(NSString *_Nullable *_Nullable)r;
@end
typedef NS_OPTIONS(NSUInteger, NSJSONReadingOptions) { NSJSONReadingMutableContainers = 1, NSJSONReadingMutableLeaves = 2, NSJSONReadingFragmentsAllowed = 4, NSJSONReadingAllowFragments = 4 };
typedef NS_OPTIONS(NSUInteger, NSJSONWritingOptions) { NSJSONWritingPrettyPrinted = 1, NSJSONWritingSortedKeys = 2, NSJSONWritingFragmentsAllowed = 4, NSJSONWritingWithoutEscapingSlashes = 8 };
@interface NSJSONSerialization : NSObject
+ (BOOL)isValidJSONObject:(id)o; + (nullable NSData *)dataWithJSONObject:(id)o options:(NSJSONWritingOptions)opt error:(NSError **)e; + (nullable id)JSONObjectWithData:(NSData *)d options:(NSJSONReadingOptions)opt error:(NSError **)e;
@end
typedef NS_ENUM(NSUInteger, NSPropertyListFormat) { NSPropertyListOpenStepFormat = 1, NSPropertyListXMLFormat_v1_0 = 100, NSPropertyListBinaryFormat_v1_0 = 200 };
@interface NSPropertyListSerialization : NSObject
+ (nullable NSData *)dataWithPropertyList:(id)p format:(NSPropertyListFormat)f options:(NSUInteger)o error:(NSError **)e; + (nullable id)propertyListWithData:(NSData *)d options:(NSUInteger)o format:(nullable NSPropertyListFormat *)f error:(NSError **)e;
@end
@interface NSKeyedArchiver : NSCoder
+ (nullable NSData *)archivedDataWithRootObject:(id)o requiringSecureCoding:(BOOL)s error:(NSError **)e;
@end
@interface NSKeyedUnarchiver : NSCoder
+ (nullable id)unarchivedObjectOfClass:(Class)c fromData:(NSData *)d error:(NSError **)e; + (nullable id)unarchivedObjectOfClasses:(NSSet<Class> *)c fromData:(NSData *)d error:(NSError **)e;
@end
@interface NSMethodSignature : NSObject
@property (readonly) NSUInteger numberOfArguments, methodReturnLength; @property (readonly) const char *methodReturnType NS_RETURNS_INNER_POINTER; + (nullable NSMethodSignature *)signatureWithObjCTypes:(const char *)t; - (const char *)getArgumentTypeAtIndex:(NSUInteger)i NS_RETURNS_INNER_POINTER;
@end
@interface NSInvocation : NSObject
@property (readonly, retain) NSMethodSignature *methodSignature; @property (nullable, assign) id target; @property SEL selector; @property (readonly) BOOL argumentsRetained; + (NSInvocation *)invocationWithMethodSignature:(NSMethodSignature *)s; - (void)retainArguments; - (void)getReturnValue:(void *)r; - (void)setReturnValue:(void *)r; - (void)getArgument:(void *)a atIndex:(NSInteger)i; - (void)setArgument:(void *)a atIndex:(NSInteger)i; - (void)invoke; - (void)invokeWithTarget:(id)t;
@end
NS_ROOT_CLASS @interface NSProxy <NSObject> { Class isa; }
+ (id)alloc; + (Class)class; - (void)forwardInvocation:(NSInvocation *)i; - (nullable NSMethodSignature *)methodSignatureForSelector:(SEL)s; - (void)dealloc; @property (readonly, copy) NSString *description;
@end
@interface NSProgress : NSObject
@property int64_t totalUnitCount, completedUnitCount; @property (readonly) double fractionCompleted; + (NSProgress *)progressWithTotalUnitCount:(int64_t)n; - (void)cancel;
@end
@interface NSUndoManager : NSObject
@property (readonly) BOOL canUndo, canRedo; - (void)undo; - (void)redo; - (void)registerUndoWithTarget:(id)t selector:(SEL)s object:(nullable id)o; - (void)removeAllActions;
@end
@interface NSUserActivity : NSObject
- (instancetype)initWithActivityType:(NSString *)t; @property (readonly, copy) NSString *activityType; @property (nullable, copy) NSString *title; @property (nullable, copy) NSDictionary *userInfo; @property (nullable, copy) NSURL *webpageURL; - (void)becomeCurrent; - (void)invalidate;
@end
@protocol NSItemProviderReading <NSObject> @end
@protocol NSItemProviderWriting <NSObject> @end
@interface NSItemProvider : NSObject <NSCopying>
@property (nullable, copy) NSString *suggestedName; @property (readonly, copy) NSArray<NSString *> *registeredTypeIdentifiers; - (instancetype)init; - (instancetype)initWithObject:(id<NSItemProviderWriting>)o; - (nullable instancetype)initWithContentsOfURL:(NSURL *)u; - (BOOL)canLoadObjectOfClass:(Class<NSItemProviderReading>)c; - (NSProgress *)loadObjectOfClass:(Class<NSItemProviderReading>)c completionHandler:(void (^)(__kindof id<NSItemProviderReading> _Nullable o, NSError *_Nullable e))h;
@end
@interface NSURL (NSItemProvider) <NSItemProviderReading, NSItemProviderWriting> @end
@interface NSString (NSItemProvider) <NSItemProviderReading, NSItemProviderWriting> @end
typedef NSString *NSAttributedStringKey; typedef NS_OPTIONS(NSUInteger, NSAttributedStringEnumerationOptions) { NSAttributedStringEnumerationReverse = 2, NSAttributedStringEnumerationLongestEffectiveRangeNotRequired = 1048576 };
@interface NSAttributedString : NSObject <NSCopying, NSMutableCopying, NSSecureCoding>
@property (readonly, copy) NSString *string; @property (readonly) NSUInteger length; - (instancetype)initWithString:(NSString *)s; - (instancetype)initWithString:(NSString *)s attributes:(nullable NSDictionary<NSAttributedStringKey, id> *)a; - (instancetype)initWithAttributedString:(NSAttributedString *)s;
- (NSDictionary<NSAttributedStringKey, id> *)attributesAtIndex:(NSUInteger)i effectiveRange:(nullable NSRangePointer)r; - (nullable id)attribute:(NSAttributedStringKey)k atIndex:(NSUInteger)i effectiveRange:(nullable NSRangePointer)r; - (NSAttributedString *)attributedSubstringFromRange:(NSRange)r; - (BOOL)isEqualToAttributedString:(NSAttributedString *)s;
- (void)enumerateAttributesInRange:(NSRange)r options:(NSAttributedStringEnumerationOptions)o usingBlock:(void (NS_NOESCAPE ^)(NSDictionary<NSAttributedStringKey, id> *a, NSRange r, BOOL *stop))b; - (void)enumerateAttribute:(NSAttributedStringKey)k inRange:(NSRange)r options:(NSAttributedStringEnumerationOptions)o usingBlock:(void (NS_NOESCAPE ^)(id _Nullable v, NSRange r, BOOL *stop))b;
@end
@interface NSMutableAttributedString : NSAttributedString
@property (readonly, retain) NSMutableString *mutableString; - (void)replaceCharactersInRange:(NSRange)r withString:(NSString *)s; - (void)setAttributes:(nullable NSDictionary<NSAttributedStringKey, id> *)a range:(NSRange)r; - (void)addAttribute:(NSAttributedStringKey)k value:(id)v range:(NSRange)r; - (void)addAttributes:(NSDictionary<NSAttributedStringKey, id> *)a range:(NSRange)r; - (void)removeAttribute:(NSAttributedStringKey)k range:(NSRange)r; - (void)replaceCharactersInRange:(NSRange)r withAttributedString:(NSAttributedString *)s; - (void)insertAttributedString:(NSAttributedString *)s atIndex:(NSUInteger)i; - (void)appendAttributedString:(NSAttributedString *)s; - (void)deleteCharactersInRange:(NSRange)r; - (void)setAttributedString:(NSAttributedString *)s; - (void)beginEditing; - (void)endEditing;
@end
@class NSXMLParser;
@protocol NSXMLParserDelegate <NSObject> @optional
- (void)parser:(NSXMLParser *)p didStartElement:(NSString *)e namespaceURI:(nullable NSString *)n qualifiedName:(nullable NSString *)q attributes:(NSDictionary<NSString *, NSString *> *)a; - (void)parser:(NSXMLParser *)p didEndElement:(NSString *)e namespaceURI:(nullable NSString *)n qualifiedName:(nullable NSString *)q; - (void)parser:(NSXMLParser *)p foundCharacters:(NSString *)s;
@end
@interface NSXMLParser : NSObject
- (instancetype)initWithData:(NSData *)d; @property (nullable, assign) id<NSXMLParserDelegate> delegate; - (BOOL)parse; - (void)abortParsing;
@end
NS_ASSUME_NONNULL_END
