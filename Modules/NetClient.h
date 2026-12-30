// Small HTTP layer for the community services. No cookies, no cache, a generic client name, HTTPS only.
#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN

// Every completion runs on a background queue. status is 0 when no answer arrived.
typedef void (^OVLNetDone)(NSInteger status, id _Nullable json, NSString *_Nullable text);

// base may end with a slash; nil unless the result is a valid https URL.
NSURL *_Nullable OVLNetURL(NSString *base, NSString *path, NSDictionary<NSString *, NSString *> *_Nullable query);
void OVLNetGet(NSURL *_Nullable url, NSTimeInterval timeout, OVLNetDone done);
void OVLNetPost(NSURL *_Nullable url, NSDictionary *_Nullable body, NSTimeInterval timeout, OVLNetDone done);
// Asks only for the response header, then hangs up.
void OVLNetProbe(NSURL *_Nullable url, void (^done)(NSInteger status, BOOL isImage));
NSString *OVLNetProblem(NSInteger status); // short text for a toast

// Values that must not leave the device through a settings export (service IDs, local statistics).
id _Nullable OVLPrivateValue(NSString *key);
void OVLSetPrivateValue(NSString *key, id _Nullable value);
NSString *OVLRandomToken(NSUInteger length); // letters and digits

NS_ASSUME_NONNULL_END
