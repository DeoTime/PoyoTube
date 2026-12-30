#pragma once
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
NS_ASSUME_NONNULL_BEGIN
@class CALayer, CAAnimation, CAMediaTimingFunction, UIScreen;
typedef struct CATransform3D { CGFloat m11, m12, m13, m14, m21, m22, m23, m24, m31, m32, m33, m34, m41, m42, m43, m44; } CATransform3D;
extern const CATransform3D CATransform3DIdentity; extern CATransform3D CATransform3DMakeScale(CGFloat, CGFloat, CGFloat), CATransform3DMakeRotation(CGFloat, CGFloat, CGFloat, CGFloat), CATransform3DMakeTranslation(CGFloat, CGFloat, CGFloat), CATransform3DMakeAffineTransform(CGAffineTransform);
extern CFTimeInterval CACurrentMediaTime(void);
typedef NSString *CALayerCornerCurve, *CALayerContentsGravity, *CAMediaTimingFillMode, *CAMediaTimingFunctionName, *CATransitionType, *CATransitionSubtype, *CAGradientLayerType, *CAShapeLayerLineCap, *CAShapeLayerLineJoin, *CAShapeLayerFillRule, *CATextLayerAlignmentMode, *CATextLayerTruncationMode, *CALayerContentsFilter;
extern CALayerCornerCurve const kCACornerCurveCircular, kCACornerCurveContinuous; extern CALayerContentsGravity const kCAGravityCenter, kCAGravityResize, kCAGravityResizeAspect, kCAGravityResizeAspectFill; extern CAMediaTimingFillMode const kCAFillModeForwards, kCAFillModeBackwards, kCAFillModeBoth, kCAFillModeRemoved; extern CAMediaTimingFunctionName const kCAMediaTimingFunctionLinear, kCAMediaTimingFunctionEaseIn, kCAMediaTimingFunctionEaseOut, kCAMediaTimingFunctionEaseInEaseOut, kCAMediaTimingFunctionDefault; extern CATransitionType const kCATransitionFade, kCATransitionPush, kCATransitionMoveIn, kCATransitionReveal; extern CAShapeLayerLineCap const kCALineCapButt, kCALineCapRound, kCALineCapSquare; extern CAShapeLayerLineJoin const kCALineJoinRound, kCALineJoinMiter; extern CAShapeLayerFillRule const kCAFillRuleNonZero, kCAFillRuleEvenOdd; extern CATextLayerAlignmentMode const kCAAlignmentCenter, kCAAlignmentLeft, kCAAlignmentRight, kCAAlignmentNatural; extern CALayerContentsFilter const kCAFilterLinear, kCAFilterNearest, kCAFilterTrilinear;
typedef NS_OPTIONS(NSUInteger, CACornerMask) { kCALayerMinXMinYCorner = 1, kCALayerMaxXMinYCorner = 2, kCALayerMinXMaxYCorner = 4, kCALayerMaxXMaxYCorner = 8 };
typedef struct { float minimum, maximum, preferred; } CAFrameRateRange; extern CAFrameRateRange CAFrameRateRangeMake(float, float, float);
@protocol CAMediaTiming
@property CFTimeInterval beginTime, duration, timeOffset, repeatDuration; @property float speed, repeatCount; @property BOOL autoreverses; @property (copy) CAMediaTimingFillMode fillMode;
@end
@protocol CAAction - (void)runActionForKey:(NSString *)e object:(id)o arguments:(nullable NSDictionary *)d; @end
@protocol CALayerDelegate <NSObject> @optional
- (void)displayLayer:(CALayer *)l; - (void)drawLayer:(CALayer *)l inContext:(CGContextRef)c; - (void)layoutSublayersOfLayer:(CALayer *)l; - (nullable id<CAAction>)actionForLayer:(CALayer *)l forKey:(NSString *)k;
@end
@protocol CAAnimationDelegate <NSObject> @optional
- (void)animationDidStart:(CAAnimation *)a; - (void)animationDidStop:(CAAnimation *)a finished:(BOOL)f;
@end
@interface CALayer : NSObject <NSSecureCoding, CAMediaTiming>
+ (instancetype)layer; - (instancetype)init; - (instancetype)initWithLayer:(id)l; - (nullable instancetype)presentationLayer; - (instancetype)modelLayer;
@property CGRect bounds, frame, contentsRect, contentsCenter; @property CGPoint position, anchorPoint; @property CGFloat zPosition, contentsScale, cornerRadius, borderWidth, shadowRadius, rasterizationScale; @property CATransform3D transform, sublayerTransform; @property (getter=isHidden) BOOL hidden; @property (getter=isDoubleSided) BOOL doubleSided; @property BOOL masksToBounds, needsDisplayOnBoundsChange, drawsAsynchronously, shouldRasterize, allowsEdgeAntialiasing, allowsGroupOpacity; @property (getter=isOpaque) BOOL opaque; @property (nullable, strong) id contents; @property (copy) CALayerContentsGravity contentsGravity; @property (copy) CALayerContentsFilter minificationFilter, magnificationFilter;
@property (nullable) CGColorRef backgroundColor, borderColor, shadowColor; @property float opacity, shadowOpacity; @property CGSize shadowOffset; @property (nullable) CGPathRef shadowPath; @property CACornerMask maskedCorners; @property (copy) CALayerCornerCurve cornerCurve; @property (nullable, strong) __kindof CALayer *mask; @property (nullable, copy) NSString *name; @property (nullable, weak) id<CALayerDelegate> delegate; @property (nullable, copy) NSArray *filters, *backgroundFilters; @property (nullable, strong) id compositingFilter; @property (nullable, readonly) CALayer *superlayer; @property (nullable, copy) NSArray<__kindof CALayer *> *sublayers; @property (nullable, copy) NSDictionary<NSString *, id<CAAction>> *actions; @property (readonly) CGRect visibleRect;
- (CGAffineTransform)affineTransform; - (void)setAffineTransform:(CGAffineTransform)t; - (void)removeFromSuperlayer; - (void)addSublayer:(CALayer *)l; - (void)insertSublayer:(CALayer *)l atIndex:(unsigned)i; - (void)insertSublayer:(CALayer *)l below:(nullable CALayer *)s; - (void)insertSublayer:(CALayer *)l above:(nullable CALayer *)s; - (void)replaceSublayer:(CALayer *)a with:(CALayer *)b; - (CGPoint)convertPoint:(CGPoint)p fromLayer:(nullable CALayer *)l; - (CGPoint)convertPoint:(CGPoint)p toLayer:(nullable CALayer *)l; - (CGRect)convertRect:(CGRect)p fromLayer:(nullable CALayer *)l; - (CGRect)convertRect:(CGRect)p toLayer:(nullable CALayer *)l; - (nullable __kindof CALayer *)hitTest:(CGPoint)p; - (BOOL)containsPoint:(CGPoint)p; - (void)display; - (void)setNeedsDisplay; - (void)displayIfNeeded; - (void)drawInContext:(CGContextRef)c; - (void)renderInContext:(CGContextRef)c; - (CGSize)preferredFrameSize; - (void)setNeedsLayout; - (void)layoutIfNeeded; - (void)layoutSublayers; - (void)addAnimation:(CAAnimation *)a forKey:(nullable NSString *)k; - (void)removeAllAnimations; - (void)removeAnimationForKey:(NSString *)k; - (nullable NSArray<NSString *> *)animationKeys; - (nullable __kindof CAAnimation *)animationForKey:(NSString *)k; - (nullable id<CAAction>)actionForKey:(NSString *)k; + (nullable id<CAAction>)defaultActionForKey:(NSString *)k; + (BOOL)needsDisplayForKey:(NSString *)k;
@end
@interface CAShapeLayer : CALayer
@property (nullable) CGPathRef path; @property (nullable) CGColorRef fillColor, strokeColor; @property (copy) CAShapeLayerFillRule fillRule; @property CGFloat strokeStart, strokeEnd, lineWidth, miterLimit, lineDashPhase; @property (copy) CAShapeLayerLineCap lineCap; @property (copy) CAShapeLayerLineJoin lineJoin; @property (nullable, copy) NSArray<NSNumber *> *lineDashPattern;
@end
@interface CAGradientLayer : CALayer
@property (nullable, copy) NSArray *colors; @property (nullable, copy) NSArray<NSNumber *> *locations; @property CGPoint startPoint, endPoint; @property (copy) CAGradientLayerType type;
@end
@interface CATextLayer : CALayer
@property (nullable, copy) id string; @property (nullable) CFTypeRef font; @property CGFloat fontSize; @property (nullable) CGColorRef foregroundColor; @property (getter=isWrapped) BOOL wrapped; @property (copy) CATextLayerAlignmentMode alignmentMode; @property (copy) CATextLayerTruncationMode truncationMode;
@end
@interface CAReplicatorLayer : CALayer @property NSInteger instanceCount; @end
@interface CATransaction : NSObject
+ (void)begin; + (void)commit; + (void)flush; + (void)setDisableActions:(BOOL)d; + (BOOL)disableActions; + (void)setAnimationDuration:(CFTimeInterval)d; + (void)setAnimationTimingFunction:(nullable CAMediaTimingFunction *)f; + (void)setCompletionBlock:(nullable void (^)(void))b;
@end
@interface CAMediaTimingFunction : NSObject + (instancetype)functionWithName:(CAMediaTimingFunctionName)n; + (instancetype)functionWithControlPoints:(float)a :(float)b :(float)c :(float)d; @end
@interface CAAnimation : NSObject <NSSecureCoding, NSCopying, CAMediaTiming, CAAction>
+ (instancetype)animation; @property (nullable, strong) CAMediaTimingFunction *timingFunction; @property (nullable, strong) id<CAAnimationDelegate> delegate; @property (getter=isRemovedOnCompletion) BOOL removedOnCompletion; @property CAFrameRateRange preferredFrameRateRange;
@end
@interface CAPropertyAnimation : CAAnimation + (instancetype)animationWithKeyPath:(nullable NSString *)p; @property (nullable, copy) NSString *keyPath; @property (getter=isAdditive) BOOL additive; @property (getter=isCumulative) BOOL cumulative; @end
@interface CABasicAnimation : CAPropertyAnimation @property (nullable, strong) id fromValue, toValue, byValue; @end
@interface CASpringAnimation : CABasicAnimation @property CGFloat mass, stiffness, damping, initialVelocity; @property (readonly) CFTimeInterval settlingDuration; @end
@interface CAKeyframeAnimation : CAPropertyAnimation @property (nullable, copy) NSArray *values; @property (nullable, copy) NSArray<NSNumber *> *keyTimes; @property (nullable) CGPathRef path; @end
@interface CATransition : CAAnimation @property (copy) CATransitionType type; @property (nullable, copy) CATransitionSubtype subtype; @end
@interface CAAnimationGroup : CAAnimation @property (nullable, copy) NSArray<CAAnimation *> *animations; @end
@interface CADisplayLink : NSObject
+ (CADisplayLink *)displayLinkWithTarget:(id)t selector:(SEL)s; - (void)addToRunLoop:(NSRunLoop *)r forMode:(NSRunLoopMode)m; - (void)removeFromRunLoop:(NSRunLoop *)r forMode:(NSRunLoopMode)m; - (void)invalidate; @property (readonly) CFTimeInterval timestamp, duration, targetTimestamp; @property (getter=isPaused) BOOL paused; @property NSInteger preferredFramesPerSecond; @property CAFrameRateRange preferredFrameRateRange;
@end
@interface NSValue (CATransform3DAdditions) + (NSValue *)valueWithCATransform3D:(CATransform3D)t; @property (readonly) CATransform3D CATransform3DValue; @end
NS_ASSUME_NONNULL_END
