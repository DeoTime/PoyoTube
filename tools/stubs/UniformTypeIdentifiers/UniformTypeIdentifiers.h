#pragma once
#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
@interface UTType : NSObject <NSCopying, NSSecureCoding>
@property (readonly) NSString *identifier; @property (nullable, readonly) NSString *preferredFilenameExtension, *preferredMIMEType, *localizedDescription; + (nullable instancetype)typeWithIdentifier:(NSString *)i; + (nullable instancetype)typeWithFilenameExtension:(NSString *)e; + (nullable instancetype)typeWithMIMEType:(NSString *)m; - (BOOL)conformsToType:(UTType *)t;
@end
extern UTType *const UTTypeItem, *const UTTypeData, *const UTTypeContent, *const UTTypeJSON, *const UTTypePropertyList, *const UTTypeText, *const UTTypePlainText, *const UTTypeUTF8PlainText, *const UTTypeURL, *const UTTypeFileURL, *const UTTypeImage, *const UTTypeJPEG, *const UTTypePNG, *const UTTypeMovie, *const UTTypeFolder, *const UTTypeXML, *const UTTypeCommaSeparatedText;
NS_ASSUME_NONNULL_END
