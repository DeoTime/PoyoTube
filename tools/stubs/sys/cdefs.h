#pragma once
#define __BEGIN_DECLS
#define __END_DECLS
#define __unused __attribute__((__unused__))
#define __used __attribute__((__used__))
#define __deprecated __attribute__((__deprecated__))
#define __printflike(f, a) __attribute__((__format__(__printf__, f, a)))
#define __dead2 __attribute__((__noreturn__))
