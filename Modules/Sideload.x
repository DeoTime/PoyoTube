// Re-signing with a personal Apple ID changes the app's team, so the keychain and shared-folder names built into the
// app no longer belong to it and signing in fails. These hooks point it at the ones the new signature does own.
// They are installed only when the app is not signed by its original team.
#import <UIKit/UIKit.h>
#import <Security/Security.h>
#import <dlfcn.h>

static NSString *const kOriginalTeam = @"EQHXZ8M8AV", *const kOriginalBundle = @"com.google.ios.youtube";
static NSString *gGroup;

#pragma mark - The keychain group

// The signature itself names the groups, and the first one is the default. Reading it asks the kernel, not the keychain, so it is quick
// and also works before the iPad has been unlocked. The functions are not in the public headers, hence the lookup by name.
static NSString *signedGroup(void) {
    CFTypeRef (*create)(CFAllocatorRef) = (CFTypeRef (*)(CFAllocatorRef))dlsym(RTLD_DEFAULT, "SecTaskCreateFromSelf");
    CFTypeRef (*copy)(CFTypeRef, CFStringRef, CFErrorRef *) = (CFTypeRef (*)(CFTypeRef, CFStringRef, CFErrorRef *))dlsym(RTLD_DEFAULT, "SecTaskCopyValueForEntitlement");
    CFTypeRef task = create && copy ? create(NULL) : NULL;
    if (!task) return nil;
    id groups = CFBridgingRelease(copy(task, CFSTR("keychain-access-groups"), NULL));
    id identifier = CFBridgingRelease(copy(task, CFSTR("application-identifier"), NULL)); // the default when no groups are listed
    CFRelease(task);
    id group = [groups isKindOfClass:NSArray.class] && [groups count] ? [groups firstObject] : identifier;
    if (![group isKindOfClass:NSString.class] || ![group length]) return nil;
    return [group containsString:@"*"] ? nil : group; // copied from a profile as it was; only the keychain knows what that turns into
}

// The system files a new item under the app's default access group; reading it back tells us its name.
static NSString *probedGroup(void) {
    NSDictionary *item = @{(__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
                           (__bridge id)kSecAttrService: @"poyotube.probe", (__bridge id)kSecAttrAccount: @"poyotube.probe"};
    NSMutableDictionary *query = [item mutableCopy];
    query[(__bridge id)kSecReturnAttributes] = @YES;
    CFTypeRef found = NULL;
    OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &found);
    if (status == errSecItemNotFound) {
        query[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleAfterFirstUnlock;
        status = SecItemAdd((__bridge CFDictionaryRef)query, &found);
    }
    NSDictionary *attributes = CFBridgingRelease(found);
    if (status != errSecSuccess || ![attributes isKindOfClass:NSDictionary.class]) return nil;
    NSString *group = attributes[(__bridge id)kSecAttrAccessGroup];
    return [group isKindOfClass:NSString.class] && group.length ? group : nil;
}

#pragma mark - Hooks

%group Resigned
%hook SSOKeychainHelper // [21.51.1]
+ (NSString *)accessGroup { return gGroup; }
+ (NSString *)sharedAccessGroup { return gGroup; }
%end

%hook SSOFolsomKeychainUtils // [21.51.1]
- (NSString *)sharedAccessGroup { return gGroup; }
%end

%hook CHMConfiguration // [21.51.1]
- (NSString *)keychainAccessGroup { return %orig ? gGroup : nil; }
%end

%hook GNPEncryptionConfiguration // [21.51.1]
- (NSString *)keychainAccessGroup { return %orig ? gGroup : nil; }
%end

// The app identifies itself to its own servers by bundle ID, which signing tools rename.
%hook YTVersionUtils // [21.51.1]
+ (NSString *)appID { return kOriginalBundle; }
%end

%hook GPCDeviceInfo // [21.51.1]
+ (NSString *)bundleId { return kOriginalBundle; }
%end

// Shared folders need an app group the new signature lacks. A private folder keeps the callers working.
%hook NSFileManager
- (NSURL *)containerURLForSecurityApplicationGroupIdentifier:(NSString *)identifier {
    NSURL *shared = %orig;
    if (shared || !identifier.length || [identifier containsString:@"/"]) return shared;
    NSURL *base = [self URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    NSURL *own = [[base URLByAppendingPathComponent:@"PoyoTube/Groups" isDirectory:YES] URLByAppendingPathComponent:identifier isDirectory:YES];
    return own && [self createDirectoryAtURL:own withIntermediateDirectories:YES attributes:nil error:NULL] ? own : nil;
}
%end
%end

// YES once there is nothing left to find out.
static BOOL install(void) {
    static BOOL done;
    if (done) return YES;
    gGroup = signedGroup() ?: probedGroup();
    if (!gGroup) return NO;
    done = YES;
    if (![gGroup hasPrefix:kOriginalTeam]) {
        %init(Resigned);
    }
    return YES;
}

%ctor {
    @autoreleasepool {
        if (install()) return;
        // The keychain is closed until the first unlock after a restart, and iPadOS may start apps before that.
        NSLog(@"[PoyoTube] Error: could not read this app's keychain group; signing in may fail. Trying again when the app opens.");
        __block id token = [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
            if (install() && token) { [NSNotificationCenter.defaultCenter removeObserver:token]; token = nil; }
        }];
    }
}
