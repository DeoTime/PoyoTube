#pragma once
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
NS_ASSUME_NONNULL_BEGIN
@interface CIImage : NSObject <NSCopying>
@property (readonly) CGRect extent; + (CIImage *)imageWithCGImage:(CGImageRef)i; - (nullable instancetype)initWithCGImage:(CGImageRef)i;
@end
@interface CIFilter : NSObject
@property (nullable, readonly) CIImage *outputImage; + (nullable CIFilter *)filterWithName:(NSString *)n;
@end
@interface CIContext : NSObject
+ (CIContext *)context; - (nullable CGImageRef)createCGImage:(CIImage *)i fromRect:(CGRect)r CF_RETURNS_RETAINED;
@end
NS_ASSUME_NONNULL_END
