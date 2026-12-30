#pragma once
#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
@interface UNNotificationContent : NSObject @property (nonatomic, readonly, copy) NSString *title, *body; @property (nonatomic, readonly, copy) NSDictionary *userInfo; @end
@interface UNUserNotificationCenter : NSObject + (UNUserNotificationCenter *)currentNotificationCenter; @end
NS_ASSUME_NONNULL_END
