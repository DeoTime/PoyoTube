#pragma once
#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@class WKWebView, WKNavigation, WKNavigationAction;
typedef NS_OPTIONS(NSUInteger, WKAudiovisualMediaTypes) { WKAudiovisualMediaTypeNone = 0 };
@interface WKWebsiteDataStore : NSObject
@property (class, nonatomic, readonly, strong) WKWebsiteDataStore *nonPersistentDataStore;
@end
@interface WKWebViewConfiguration : NSObject <NSCopying>
@property (nonatomic) BOOL allowsInlineMediaPlayback;
@property (nonatomic) WKAudiovisualMediaTypes mediaTypesRequiringUserActionForPlayback;
@property (nonatomic, strong) WKWebsiteDataStore *websiteDataStore;
@end
typedef NS_ENUM(NSInteger, WKNavigationActionPolicy) { WKNavigationActionPolicyCancel, WKNavigationActionPolicyAllow };
@interface WKNavigationAction : NSObject @property (nonatomic, readonly, copy) NSURLRequest *request; @end
@protocol WKNavigationDelegate <NSObject> @optional - (void)webView:(WKWebView *)w decidePolicyForNavigationAction:(WKNavigationAction *)a decisionHandler:(void (^)(WKNavigationActionPolicy))h; - (void)webView:(WKWebView *)w didFinishNavigation:(null_unspecified WKNavigation *)n; - (void)webView:(WKWebView *)w didFailNavigation:(null_unspecified WKNavigation *)n withError:(NSError *)e; @end
@interface WKWebView : UIView - (instancetype)initWithFrame:(CGRect)f configuration:(WKWebViewConfiguration *)c; @property (nullable, nonatomic, weak) id<WKNavigationDelegate> navigationDelegate; @property (nonatomic, readonly) UIScrollView *scrollView; @property (nullable, nonatomic, readonly, copy) NSURL *URL; @property (nullable, nonatomic, readonly, copy) NSString *title; - (nullable WKNavigation *)loadRequest:(NSURLRequest *)r; - (nullable WKNavigation *)loadHTMLString:(NSString *)s baseURL:(nullable NSURL *)u; - (void)evaluateJavaScript:(NSString *)s completionHandler:(void (^_Nullable)(id _Nullable r, NSError *_Nullable e))h; @end
@interface WKWebView (Media)
- (void)stopLoading;
- (void)pauseAllMediaPlaybackWithCompletionHandler:(void (^_Nullable)(void))handler;
@end
NS_ASSUME_NONNULL_END
