// The log, and a way to pin one of the app's yes/no flags. Shared by the Shell files.
#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN

void POYOShellLog(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);   // ordinary events; written only while the detailed log is on
void POYOShellError(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2); // always written, and shown on screen unless that is turned off

// Makes a flag getter answer the same every time. NO if this version has no such getter or it has another type.
BOOL POYOShellForceFlag(NSString *className, NSString *getter, BOOL value);

// A small file next to the app's data, written at once; settings may still be in memory when an app crashes.
NSURL *_Nullable POYOShellFile(NSString *name);

NS_ASSUME_NONNULL_END
