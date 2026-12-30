// Small HTTP layer for the community services. No cookies, no cache, a generic client name, HTTPS only.
#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN

// Every completion runs on a background queue. status is 0 when no answer arrived.
typedef void (^POYONetDone)(NSInteger status, id _Nullable json, NSString *_Nullable text);

// base may end with a slash; nil unless the result is a valid https URL.
NSURL *_Nullable POYONetURL(NSString *base, NSString *path, NSDictionary<NSString *, NSString *> *_Nullable query);
void POYONetGet(NSURL *_Nullable url, NSTimeInterval timeout, POYONetDone done);
void POYONetPost(NSURL *_Nullable url, NSDictionary *_Nullable body, NSTimeInterval timeout, POYONetDone done);
// Asks only for the response header, then hangs up.
void POYONetProbe(NSURL *_Nullable url, void (^done)(NSInteger status, BOOL isImage));
NSString *POYONetProblem(NSInteger status); // short text for a toast

// Values that must not leave the device through a settings export (service IDs, local statistics).
id _Nullable POYOPrivateValue(NSString *key);
void POYOSetPrivateValue(NSString *key, id _Nullable value);
NSString *POYORandomToken(NSUInteger length); // letters and digits

NS_ASSUME_NONNULL_END
