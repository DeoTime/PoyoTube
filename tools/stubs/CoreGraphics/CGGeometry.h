#pragma once
#include <CoreFoundation/CoreFoundation.h>
#include <math.h>
typedef double CGFloat;
#define CGFLOAT_IS_DOUBLE 1
#define CGFLOAT_MAX DBL_MAX
#define CGFLOAT_MIN DBL_MIN
#define CGFLOAT_EPSILON DBL_EPSILON
#define CG_INLINE static inline
#define CG_EXTERN POYO_EXTERN
#define CG_BOXABLE __attribute__((objc_boxable))
typedef struct CG_BOXABLE CGPoint { CGFloat x, y; } CGPoint;
typedef struct CG_BOXABLE CGSize { CGFloat width, height; } CGSize;
typedef struct CG_BOXABLE CGVector { CGFloat dx, dy; } CGVector;
typedef struct CG_BOXABLE CGRect { CGPoint origin; CGSize size; } CGRect;
typedef struct CGAffineTransform { CGFloat a, b, c, d, tx, ty; } CGAffineTransform;
typedef CF_ENUM(uint32_t, CGRectEdge) { CGRectMinXEdge, CGRectMinYEdge, CGRectMaxXEdge, CGRectMaxYEdge };
CG_EXTERN const CGPoint CGPointZero; CG_EXTERN const CGSize CGSizeZero; CG_EXTERN const CGRect CGRectZero, CGRectNull, CGRectInfinite; CG_EXTERN const CGAffineTransform CGAffineTransformIdentity;
CG_INLINE CGPoint CGPointMake(CGFloat x, CGFloat y) { CGPoint p = {x, y}; return p; }
CG_INLINE CGSize CGSizeMake(CGFloat w, CGFloat h) { CGSize s = {w, h}; return s; }
CG_INLINE CGVector CGVectorMake(CGFloat x, CGFloat y) { CGVector v = {x, y}; return v; }
CG_INLINE CGRect CGRectMake(CGFloat x, CGFloat y, CGFloat w, CGFloat h) { CGRect r = {{x, y}, {w, h}}; return r; }
CG_EXTERN CGFloat CGRectGetMinX(CGRect), CGRectGetMidX(CGRect), CGRectGetMaxX(CGRect), CGRectGetMinY(CGRect), CGRectGetMidY(CGRect), CGRectGetMaxY(CGRect), CGRectGetWidth(CGRect), CGRectGetHeight(CGRect);
CG_EXTERN bool CGPointEqualToPoint(CGPoint, CGPoint), CGSizeEqualToSize(CGSize, CGSize), CGRectEqualToRect(CGRect, CGRect), CGRectIsEmpty(CGRect), CGRectIsNull(CGRect), CGRectIsInfinite(CGRect), CGRectContainsPoint(CGRect, CGPoint), CGRectContainsRect(CGRect, CGRect), CGRectIntersectsRect(CGRect, CGRect);
CG_EXTERN CGRect CGRectStandardize(CGRect), CGRectInset(CGRect, CGFloat dx, CGFloat dy), CGRectIntegral(CGRect), CGRectUnion(CGRect, CGRect), CGRectIntersection(CGRect, CGRect), CGRectOffset(CGRect, CGFloat dx, CGFloat dy), CGRectApplyAffineTransform(CGRect, CGAffineTransform);
CG_EXTERN void CGRectDivide(CGRect, CGRect *slice, CGRect *remainder, CGFloat amount, CGRectEdge);
CG_EXTERN CGAffineTransform CGAffineTransformMake(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat), CGAffineTransformMakeTranslation(CGFloat, CGFloat), CGAffineTransformMakeScale(CGFloat, CGFloat), CGAffineTransformMakeRotation(CGFloat), CGAffineTransformTranslate(CGAffineTransform, CGFloat, CGFloat), CGAffineTransformScale(CGAffineTransform, CGFloat, CGFloat), CGAffineTransformRotate(CGAffineTransform, CGFloat), CGAffineTransformInvert(CGAffineTransform), CGAffineTransformConcat(CGAffineTransform, CGAffineTransform);
CG_EXTERN bool CGAffineTransformIsIdentity(CGAffineTransform), CGAffineTransformEqualToTransform(CGAffineTransform, CGAffineTransform);
CG_EXTERN CGPoint CGPointApplyAffineTransform(CGPoint, CGAffineTransform);
