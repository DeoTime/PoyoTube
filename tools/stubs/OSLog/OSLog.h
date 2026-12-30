#pragma once
#import <Foundation/Foundation.h>
#import <os/log.h>
NS_ASSUME_NONNULL_BEGIN
typedef NS_ENUM(NSInteger, OSLogStoreScope) { OSLogStoreCurrentProcessIdentifier = 1 }; typedef NS_OPTIONS(NSUInteger, OSLogEnumeratorOptions) { OSLogEnumeratorReverse = 1 }; typedef NS_ENUM(NSInteger, OSLogEntryLogLevel) { OSLogEntryLogLevelUndefined, OSLogEntryLogLevelDebug, OSLogEntryLogLevelInfo, OSLogEntryLogLevelNotice, OSLogEntryLogLevelError, OSLogEntryLogLevelFault };
@interface OSLogEntry : NSObject <NSSecureCoding> @property (nonatomic, readonly, copy) NSString *composedMessage; @property (nonatomic, readonly, copy) NSDate *date; @end
@protocol OSLogEntryFromProcess <NSObject> @property (nonatomic, readonly, copy) NSString *process, *sender; @property (nonatomic, readonly) pid_t processIdentifier; @end
@protocol OSLogEntryWithPayload <NSObject> @property (nonatomic, readonly, copy) NSString *subsystem, *category, *formatString; @end
@interface OSLogEntryLog : OSLogEntry <OSLogEntryFromProcess, OSLogEntryWithPayload> @property (nonatomic, readonly) OSLogEntryLogLevel level; @end
@interface OSLogEnumerator<ObjectType> : NSEnumerator<ObjectType> @end
@interface OSLogPosition : NSObject @end
@interface OSLogStore : NSObject + (nullable instancetype)storeWithScope:(OSLogStoreScope)s error:(NSError **)e; - (nullable OSLogEnumerator<OSLogEntry *> *)entriesEnumeratorWithOptions:(OSLogEnumeratorOptions)o position:(nullable OSLogPosition *)p predicate:(nullable NSPredicate *)q error:(NSError **)e; - (nullable OSLogEnumerator<OSLogEntry *> *)entriesEnumeratorAndReturnError:(NSError **)e; - (OSLogPosition *)positionWithDate:(NSDate *)d; - (OSLogPosition *)positionWithTimeIntervalSinceEnd:(NSTimeInterval)t; - (OSLogPosition *)positionWithTimeIntervalSinceLatestBoot:(NSTimeInterval)t; @end
NS_ASSUME_NONNULL_END
