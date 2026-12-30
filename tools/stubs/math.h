#pragma once
#define M_E 2.71828182845904523536
#define M_PI 3.14159265358979323846
#define M_PI_2 1.57079632679489661923
#define M_PI_4 0.785398163397448309616
#define M_SQRT2 1.41421356237309504880
#undef INFINITY
#define INFINITY __builtin_inff()
#undef NAN
#define NAN __builtin_nanf("")
#define HUGE_VAL __builtin_huge_val()
#define isnan(x) __builtin_isnan(x)
#define isinf(x) __builtin_isinf(x)
#define isfinite(x) __builtin_isfinite(x)
#define signbit(x) __builtin_signbit(x)
#define OVL_M1(n) extern double n(double); extern float n##f(float);
#define OVL_M2(n) extern double n(double, double); extern float n##f(float, float);
OVL_M1(sin) OVL_M1(cos) OVL_M1(tan) OVL_M1(asin) OVL_M1(acos) OVL_M1(atan) OVL_M1(sinh) OVL_M1(cosh) OVL_M1(tanh) OVL_M1(exp) OVL_M1(exp2) OVL_M1(log) OVL_M1(log2) OVL_M1(log10)
OVL_M1(sqrt) OVL_M1(cbrt) OVL_M1(fabs) OVL_M1(floor) OVL_M1(ceil) OVL_M1(round) OVL_M1(trunc) OVL_M1(rint) OVL_M1(nearbyint)
OVL_M2(pow) OVL_M2(fmod) OVL_M2(atan2) OVL_M2(hypot) OVL_M2(fmin) OVL_M2(fmax) OVL_M2(copysign) OVL_M2(fdim) OVL_M2(remainder)
extern long lround(double), lroundf(float), lrint(double); extern long long llround(double), llrint(double);
extern double modf(double, double *);
