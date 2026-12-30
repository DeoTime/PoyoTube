#include <stdlib.h>
#undef assert
#define assert(e) ((void)((e) ? 0 : (abort(), 0)))
#ifndef static_assert
#define static_assert _Static_assert
#endif
