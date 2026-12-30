#import <Foundation/Foundation.h>

// Returns a one-shot action for the caller to run immediately after recording the retry.
// A nil action leaves backup/timeout policy to the caller. Pass nil for a detached item.
typedef void (^POYONativeRetry)(void);
POYONativeRetry POYOPrepareNativeRetry(id item, id active, id overlay);
