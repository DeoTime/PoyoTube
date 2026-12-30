#pragma once
#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
extern NSString *const MPMediaItemPropertyTitle, *const MPMediaItemPropertyArtist, *const MPMediaItemPropertyAlbumTitle, *const MPMediaItemPropertyPlaybackDuration, *const MPMediaItemPropertyArtwork, *const MPNowPlayingInfoPropertyElapsedPlaybackTime, *const MPNowPlayingInfoPropertyPlaybackRate, *const MPNowPlayingInfoPropertyDefaultPlaybackRate, *const MPNowPlayingInfoPropertyIsLiveStream;
typedef NS_ENUM(NSUInteger, MPNowPlayingPlaybackState) { MPNowPlayingPlaybackStateUnknown, MPNowPlayingPlaybackStatePlaying, MPNowPlayingPlaybackStatePaused, MPNowPlayingPlaybackStateStopped, MPNowPlayingPlaybackStateInterrupted };
@interface MPMediaItemArtwork : NSObject - (instancetype)initWithBoundsSize:(CGSize)s requestHandler:(UIImage *(^)(CGSize size))h; @end
@interface MPNowPlayingInfoCenter : NSObject + (MPNowPlayingInfoCenter *)defaultCenter; @property (copy, nullable) NSDictionary<NSString *, id> *nowPlayingInfo; @property MPNowPlayingPlaybackState playbackState; @end
typedef NS_ENUM(NSInteger, MPRemoteCommandHandlerStatus) { MPRemoteCommandHandlerStatusSuccess = 0, MPRemoteCommandHandlerStatusNoSuchContent = 100, MPRemoteCommandHandlerStatusNoActionableNowPlayingItem = 110, MPRemoteCommandHandlerStatusDeviceNotFound = 120, MPRemoteCommandHandlerStatusCommandFailed = 200 };
@class MPRemoteCommand;
@interface MPRemoteCommandEvent : NSObject @property (nonatomic, readonly) MPRemoteCommand *command; @property (nonatomic, readonly) NSTimeInterval timestamp; @end
@interface MPSkipIntervalCommandEvent : MPRemoteCommandEvent @property (nonatomic, readonly) NSTimeInterval interval; @end
@interface MPChangePlaybackPositionCommandEvent : MPRemoteCommandEvent @property (nonatomic, readonly) NSTimeInterval positionTime; @end
@interface MPChangePlaybackRateCommandEvent : MPRemoteCommandEvent @property (nonatomic, readonly) float playbackRate; @end
@interface MPRemoteCommand : NSObject @property (nonatomic, assign, getter=isEnabled) BOOL enabled; - (void)addTarget:(id)t action:(SEL)a; - (void)removeTarget:(id)t action:(nullable SEL)a; - (void)removeTarget:(nullable id)t; - (id)addTargetWithHandler:(MPRemoteCommandHandlerStatus (^)(MPRemoteCommandEvent *event))h; @end
@interface MPSkipIntervalCommand : MPRemoteCommand @property (nonatomic, copy) NSArray<NSNumber *> *preferredIntervals; @end
@interface MPChangePlaybackPositionCommand : MPRemoteCommand @end
@interface MPChangePlaybackRateCommand : MPRemoteCommand @property (nonatomic, copy) NSArray<NSNumber *> *supportedPlaybackRates; @end
@interface MPRemoteCommandCenter : NSObject + (MPRemoteCommandCenter *)sharedCommandCenter; @property (nonatomic, readonly) MPRemoteCommand *playCommand, *pauseCommand, *stopCommand, *togglePlayPauseCommand, *nextTrackCommand, *previousTrackCommand, *seekForwardCommand, *seekBackwardCommand; @property (nonatomic, readonly) MPSkipIntervalCommand *skipForwardCommand, *skipBackwardCommand; @property (nonatomic, readonly) MPChangePlaybackPositionCommand *changePlaybackPositionCommand; @property (nonatomic, readonly) MPChangePlaybackRateCommand *changePlaybackRateCommand; @end
@interface MPVolumeView : UIView @property (nonatomic) BOOL showsVolumeSlider, showsRouteButton; @end
NS_ASSUME_NONNULL_END
