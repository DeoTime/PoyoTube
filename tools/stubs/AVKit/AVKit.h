#pragma once
#import <AVFoundation/AVFoundation.h>
#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@class AVPictureInPictureController, AVPlayerViewController;
@protocol AVPictureInPictureSampleBufferPlaybackDelegate <NSObject>
- (void)pictureInPictureController:(AVPictureInPictureController *)c setPlaying:(BOOL)p; - (CMTimeRange)pictureInPictureControllerTimeRangeForPlayback:(AVPictureInPictureController *)c; - (BOOL)pictureInPictureControllerIsPlaybackPaused:(AVPictureInPictureController *)c; - (void)pictureInPictureController:(AVPictureInPictureController *)c didTransitionToRenderSize:(CMVideoDimensions)s; - (void)pictureInPictureController:(AVPictureInPictureController *)c skipByInterval:(CMTime)i completionHandler:(void (^)(void))h;
@end
@interface AVPictureInPictureControllerContentSource : NSObject - (instancetype)initWithPlayerLayer:(AVPlayerLayer *)l; - (instancetype)initWithSampleBufferDisplayLayer:(AVSampleBufferDisplayLayer *)l playbackDelegate:(id<AVPictureInPictureSampleBufferPlaybackDelegate>)d; @property (nullable, nonatomic, readonly) AVPlayerLayer *playerLayer; @property (nullable, nonatomic, readonly) AVSampleBufferDisplayLayer *sampleBufferDisplayLayer; @end
@protocol AVPictureInPictureControllerDelegate <NSObject> @optional
- (void)pictureInPictureControllerWillStartPictureInPicture:(AVPictureInPictureController *)c; - (void)pictureInPictureControllerDidStartPictureInPicture:(AVPictureInPictureController *)c; - (void)pictureInPictureController:(AVPictureInPictureController *)c failedToStartPictureInPictureWithError:(NSError *)e; - (void)pictureInPictureControllerWillStopPictureInPicture:(AVPictureInPictureController *)c; - (void)pictureInPictureControllerDidStopPictureInPicture:(AVPictureInPictureController *)c; - (void)pictureInPictureController:(AVPictureInPictureController *)c restoreUserInterfaceForPictureInPictureStopWithCompletionHandler:(void (^)(BOOL restored))h;
@end
@interface AVPictureInPictureController : NSObject
+ (BOOL)isPictureInPictureSupported; - (nullable instancetype)initWithPlayerLayer:(AVPlayerLayer *)l; - (instancetype)initWithContentSource:(AVPictureInPictureControllerContentSource *)s; @property (nonatomic, strong, nullable) AVPictureInPictureControllerContentSource *contentSource; @property (nonatomic, weak, nullable) id<AVPictureInPictureControllerDelegate> delegate; @property (nonatomic, readonly, getter=isPictureInPicturePossible) BOOL pictureInPicturePossible; @property (nonatomic, readonly, getter=isPictureInPictureActive) BOOL pictureInPictureActive; @property (nonatomic, readonly, getter=isPictureInPictureSuspended) BOOL pictureInPictureSuspended; @property (nonatomic) BOOL requiresLinearPlayback, canStartPictureInPictureAutomaticallyFromInline; - (void)startPictureInPicture; - (void)stopPictureInPicture; - (void)invalidatePlaybackState;
@end
@interface AVPlayerViewController : UIViewController @property (nonatomic, strong, nullable) AVPlayer *player; @property (nonatomic) BOOL showsPlaybackControls, allowsPictureInPicturePlayback, canStartPictureInPictureAutomaticallyFromInline; @property (nonatomic, copy) AVLayerVideoGravity videoGravity; @property (nonatomic, readonly, nullable) UIView *contentOverlayView; @end
@interface AVRoutePickerView : UIView @property (nonatomic, null_resettable) UIColor *activeTintColor; @property (nonatomic) BOOL prioritizesVideoDevices; @end
NS_ASSUME_NONNULL_END
