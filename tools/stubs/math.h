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
#define POYO_M1(n) extern double n(double); extern float n##f(float);
#define POYO_M2(n) extern double n(double, double); extern float n##f(float, float);
POYO_M1(sin) POYO_M1(cos) POYO_M1(tan) POYO_M1(asin) POYO_M1(acos) POYO_M1(atan) POYO_M1(sinh) POYO_M1(cosh) POYO_M1(tanh) POYO_M1(exp) POYO_M1(exp2) POYO_M1(log) POYO_M1(log2) POYO_M1(log10)
POYO_M1(sqrt) POYO_M1(cbrt) POYO_M1(fabs) POYO_M1(floor) POYO_M1(ceil) POYO_M1(round) POYO_M1(trunc) POYO_M1(rint) POYO_M1(nearbyint)
POYO_M2(pow) POYO_M2(fmod) POYO_M2(atan2) POYO_M2(hypot) POYO_M2(fmin) POYO_M2(fmax) POYO_M2(copysign) POYO_M2(fdim) POYO_M2(remainder)
extern long lround(double), lroundf(float), lrint(double); extern long long llround(double), llrint(double);
extern double modf(double, double *);
