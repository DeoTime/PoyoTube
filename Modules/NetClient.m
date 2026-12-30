#import "NetClient.h"
#import <objc/runtime.h>

static NSString *const kClient = @"PoyoTube/0.1";

static NSURLSessionConfiguration *configuration(void) {
    NSURLSessionConfiguration *c = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    c.HTTPCookieStorage = nil; c.HTTPShouldSetCookies = NO; c.URLCache = nil; c.URLCredentialStorage = nil;
    c.HTTPAdditionalHeaders = @{@"User-Agent": kClient};
    c.timeoutIntervalForResource = 60;
    return c;
}

@interface POYOHeaderProbe : NSObject <NSURLSessionDataDelegate>
@end
@implementation POYOHeaderProbe
static char kProbeDone;
+ (NSURLSession *)session {
    static NSURLSession *s; static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSURLSessionConfiguration *c = configuration();
        c.HTTPMaximumConnectionsPerHost = 6;
        s = [NSURLSession sessionWithConfiguration:c delegate:[POYOHeaderProbe new] delegateQueue:nil];
    });
    return s;
}
- (void)finish:(NSURLSessionTask *)task status:(NSInteger)status image:(BOOL)image {
    void (^done)(NSInteger, BOOL) = objc_getAssociatedObject(task, &kProbeDone);
    objc_setAssociatedObject(task, &kProbeDone, nil, OBJC_ASSOCIATION_COPY);
    if (done) done(status, image);
}
- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveResponse:(NSURLResponse *)response
 completionHandler:(void (^)(NSURLSessionResponseDisposition))handler {
    NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
    [self finish:task status:status image:status / 100 == 2 && [response.MIMEType hasPrefix:@"image/"]];
    handler(NSURLSessionResponseCancel);
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    [self finish:task status:0 image:NO];
}
@end

NSURL *POYONetURL(NSString *base, NSString *path, NSDictionary<NSString *, NSString *> *query) {
    while ([base hasSuffix:@"/"]) base = [base substringToIndex:base.length - 1];
    NSURLComponents *c = [NSURLComponents componentsWithString:[base stringByAppendingString:path]];
    if (![c.scheme.lowercaseString isEqualToString:@"https"] || !c.host.length) return nil;
    if (query.count) {
        NSMutableArray *items = [NSMutableArray new];
        for (NSString *k in query) [items addObject:[NSURLQueryItem queryItemWithName:k value:query[k]]];
        c.queryItems = items;
        // A literal plus would be read as a space.
        c.percentEncodedQuery = [c.percentEncodedQuery stringByReplacingOccurrencesOfString:@"+" withString:@"%2B"];
    }
    return c.URL;
}

static void run(NSMutableURLRequest *request, NSTimeInterval timeout, POYONetDone done) {
    static NSURLSession *session; static dispatch_once_t once;
    dispatch_once(&once, ^{ session = [NSURLSession sessionWithConfiguration:configuration()]; });
    request.timeoutInterval = timeout;
    [request setValue:@"application/json" forHTTPHeaderField:@"Accept"];
    [[session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = !error && [response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        id json = status && data.length ? [NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingAllowFragments error:NULL] : nil;
        NSString *text = status && data.length && data.length < 2000 ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
        done(status, json, text);
    }] resume];
}
static void unavailable(POYONetDone done) { dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ done(0, nil, nil); }); }

void POYONetGet(NSURL *url, NSTimeInterval timeout, POYONetDone done) {
    if (!url) { unavailable(done); return; }
    run([NSMutableURLRequest requestWithURL:url], timeout, done);
}
void POYONetPost(NSURL *url, NSDictionary *body, NSTimeInterval timeout, POYONetDone done) {
    NSData *data = body ? [NSJSONSerialization dataWithJSONObject:body options:0 error:NULL] : [NSData data];
    if (!url || !data) { unavailable(done); return; }
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:url];
    r.HTTPMethod = @"POST"; r.HTTPBody = data;
    if (body) [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    run(r, timeout, done);
}
void POYONetProbe(NSURL *url, void (^done)(NSInteger, BOOL)) {
    if (!url) { unavailable(^(NSInteger s, id j, NSString *t) { done(0, NO); }); return; }
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:url];
    r.timeoutInterval = 10;
    NSURLSessionDataTask *task = [POYOHeaderProbe.session dataTaskWithRequest:r];
    objc_setAssociatedObject(task, &kProbeDone, done, OBJC_ASSOCIATION_COPY);
    [task resume];
}
NSString *POYONetProblem(NSInteger status) {
    if (!status) return @"no connection";
    return status == 429 ? @"too many requests" : [NSString stringWithFormat:@"error %ld", (long)status];
}

static NSString *privateKey(NSString *key) { return [@"poyotube.private." stringByAppendingString:key]; }
id POYOPrivateValue(NSString *key) { return [NSUserDefaults.standardUserDefaults objectForKey:privateKey(key)]; }
void POYOSetPrivateValue(NSString *key, id value) {
    if (value) [NSUserDefaults.standardUserDefaults setObject:value forKey:privateKey(key)];
    else [NSUserDefaults.standardUserDefaults removeObjectForKey:privateKey(key)];
}
NSString *POYORandomToken(NSUInteger length) {
    static const char set[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789";
    NSMutableString *s = [NSMutableString stringWithCapacity:length];
    for (NSUInteger i = 0; i < length; i++) [s appendFormat:@"%c", set[arc4random_uniform(sizeof set - 1)]];
    return s;
}
