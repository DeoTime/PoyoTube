#pragma once
#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@class SFSafariViewController;
@protocol SFSafariViewControllerDelegate <NSObject> @optional - (void)safariViewControllerDidFinish:(SFSafariViewController *)c; @end
@interface SFSafariViewControllerConfiguration : NSObject <NSCopying> @property (nonatomic) BOOL entersReaderIfAvailable, barCollapsingEnabled; @end
@interface SFSafariViewController : UIViewController - (instancetype)initWithURL:(NSURL *)u; - (instancetype)initWithURL:(NSURL *)u configuration:(SFSafariViewControllerConfiguration *)c; @property (nonatomic, weak, nullable) id<SFSafariViewControllerDelegate> delegate; @property (nonatomic, nullable) UIColor *preferredBarTintColor, *preferredControlTintColor; @end
NS_ASSUME_NONNULL_END
