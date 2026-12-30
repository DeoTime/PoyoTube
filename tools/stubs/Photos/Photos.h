#pragma once
#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
typedef NS_ENUM(NSInteger, PHAuthorizationStatus) { PHAuthorizationStatusNotDetermined, PHAuthorizationStatusRestricted, PHAuthorizationStatusDenied, PHAuthorizationStatusAuthorized, PHAuthorizationStatusLimited }; typedef NS_ENUM(NSInteger, PHAccessLevel) { PHAccessLevelAddOnly = 1, PHAccessLevelReadWrite = 2 };
@interface PHPhotoLibrary : NSObject + (PHPhotoLibrary *)sharedPhotoLibrary; + (void)requestAuthorizationForAccessLevel:(PHAccessLevel)l handler:(void (^)(PHAuthorizationStatus s))h; + (PHAuthorizationStatus)authorizationStatusForAccessLevel:(PHAccessLevel)l; - (void)performChanges:(dispatch_block_t)b completionHandler:(nullable void (^)(BOOL ok, NSError *_Nullable e))h; @end
@interface PHAssetChangeRequest : NSObject + (instancetype)creationRequestForAssetFromImage:(UIImage *)i; + (nullable instancetype)creationRequestForAssetFromImageAtFileURL:(NSURL *)u; @end
NS_ASSUME_NONNULL_END
