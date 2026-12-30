#pragma once
#import <Foundation/Foundation.h>
CF_IMPLICIT_BRIDGING_ENABLED
typedef int64_t CMTimeValue; typedef int32_t CMTimeScale; typedef int64_t CMTimeEpoch; typedef CF_OPTIONS(uint32_t, CMTimeFlags) { kCMTimeFlags_Valid = 1, kCMTimeFlags_HasBeenRounded = 2, kCMTimeFlags_PositiveInfinity = 4, kCMTimeFlags_NegativeInfinity = 8, kCMTimeFlags_Indefinite = 16 };
typedef struct { CMTimeValue value; CMTimeScale timescale; CMTimeFlags flags; CMTimeEpoch epoch; } CMTime; typedef struct { CMTime start, duration; } CMTimeRange; typedef struct { CMTime duration, presentationTimeStamp, decodeTimeStamp; } CMSampleTimingInfo; typedef struct { int32_t width, height; } CMVideoDimensions; typedef FourCharCode CMVideoCodecType, CMMediaType;
typedef const struct CF_BRIDGED_TYPE(id) opaqueCMFormatDescription *CMFormatDescriptionRef, *CMVideoFormatDescriptionRef, *CMAudioFormatDescriptionRef; typedef struct CF_BRIDGED_TYPE(id) opaqueCMSampleBuffer *CMSampleBufferRef; typedef struct CF_BRIDGED_TYPE(id) OpaqueCMTimebase *CMTimebaseRef;
extern const CMTime kCMTimeZero, kCMTimeInvalid, kCMTimePositiveInfinity, kCMTimeIndefinite; extern const CMTimeRange kCMTimeRangeZero, kCMTimeRangeInvalid;
#define CMTIME_IS_VALID(t) ((Boolean)(((t).flags & kCMTimeFlags_Valid) != 0))
#define CMTIME_IS_INDEFINITE(t) ((Boolean)(((t).flags & kCMTimeFlags_Indefinite) != 0))
#define CMTIME_IS_NUMERIC(t) ((Boolean)(((t).flags & (kCMTimeFlags_Valid | 28)) == kCMTimeFlags_Valid))
#define CMTIME_COMPARE_INLINE(a, op, b) ((Boolean)(CMTimeCompare(a, b) op 0))
extern CMTime CMTimeMake(int64_t, int32_t), CMTimeMakeWithSeconds(Float64, int32_t), CMTimeAdd(CMTime, CMTime), CMTimeSubtract(CMTime, CMTime), CMTimeRangeGetEnd(CMTimeRange); extern Float64 CMTimeGetSeconds(CMTime); extern int32_t CMTimeCompare(CMTime, CMTime); extern CMTimeRange CMTimeRangeMake(CMTime, CMTime);
extern CMVideoDimensions CMVideoFormatDescriptionGetDimensions(CMVideoFormatDescriptionRef); extern CMTime CMSampleBufferGetPresentationTimeStamp(CMSampleBufferRef); extern OSStatus CMTimebaseSetRate(CMTimebaseRef, Float64), CMTimebaseSetTime(CMTimebaseRef, CMTime); extern CMTime CMTimebaseGetTime(CMTimebaseRef);
CF_IMPLICIT_BRIDGING_DISABLED
