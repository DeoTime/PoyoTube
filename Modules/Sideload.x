// Re-signing with a personal Apple ID changes the app's team, so the keychain and shared-folder names built into the
// app no longer belong to it and signing in fails. These hooks point it at the ones the new signature does own.
// They are installed only when the app is not signed by its original team.
// Signing tools also rename the bundle ID, and Google refuses to sign in to an app it does not know by name. A second set of hooks
// goes in when the ID was changed, and reports the original one.
#import <UIKit/UIKit.h>
#import <Security/Security.h>
#import <dlfcn.h>
#import <objc/runtime.h>

static NSString *const kOriginalTeam = @"EQHXZ8M8AV", *const kOriginalBundle = @"com.google.ios.youtube", *const kOriginalName = @"YouTube";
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

#pragma mark - The bundle ID

// NSBundle is hooked below and CoreFoundation is not, so this stays the ID the app is installed under.
static NSString *installedBundle(void) { return (__bridge NSString *)CFBundleGetIdentifier(CFBundleGetMainBundle()); }

// iPadOS turns away notification requests that name another app than the one that was signed. Everyone else is told the original ID,
// system frameworks too: IAmYouTube and uYouEnhanced both found that Google refuses to sign in when only the app's own code is.
static BOOL isNotificationCode(const void *address) {
    Dl_info found;
    if (!address || !dladdr(address, &found) || !found.dli_fname) return NO;
    return [@[@"UserNotifications", @"PushKit"] containsObject:@(found.dli_fname).lastPathComponent];
}

// What the main bundle says instead, or nil to leave the answer alone. make_ipa.py changes the visible name, signing the ID.
static NSString *originalValue(NSString *key) {
    if ([key isEqualToString:@"CFBundleIdentifier"]) return kOriginalBundle;
    return [key isEqualToString:@"CFBundleDisplayName"] ? kOriginalName : nil;
}

// Which methods to hook is known from IAmYouTube by PoomSmart, and that notifications need the installed ID from uYouEnhanced.
// See docs/NOTICES.md.
%group Renamed
%hook NSBundle
// The app looks up its own bundle by the ID it was told, and finds none of its resources without this.
+ (NSBundle *)bundleWithIdentifier:(NSString *)identifier {
    return [identifier isEqualToString:kOriginalBundle] ? NSBundle.mainBundle : %orig;
}
// The return address has to be taken in the hook itself. The installed ID is not asked of %orig, which may come back through these hooks.
- (NSString *)bundleIdentifier {
    if (self != NSBundle.mainBundle) return %orig;
    return isNotificationCode(__builtin_return_address(0)) ? installedBundle() : kOriginalBundle;
}
- (id)objectForInfoDictionaryKey:(NSString *)key {
    NSString *original = self == NSBundle.mainBundle ? originalValue(key) : nil;
    if (!original) return %orig;
    if (!isNotificationCode(__builtin_return_address(0))) return original;
    return original == kOriginalBundle ? installedBundle() : %orig;
}
- (NSDictionary *)infoDictionary {
    NSDictionary *info = %orig;
    if (!info || self != NSBundle.mainBundle || isNotificationCode(__builtin_return_address(0))) return info;
    NSMutableDictionary *told = [info mutableCopy];
    for (NSString *key in @[@"CFBundleIdentifier", @"CFBundleDisplayName"]) if (told[key]) told[key] = originalValue(key);
    return told;
}
%end

%hook YTVersionUtils // [21.51.1]
+ (NSString *)appID { return kOriginalBundle; }
%end

%hook GPCDeviceInfo // [21.51.1]
+ (NSString *)bundleId { return kOriginalBundle; }
%end

%hook SSOClientLogin // [unverified]
+ (NSString *)defaultSourceString { return kOriginalBundle; }
%end

%hook SSOConfiguration // [unverified]
- (id)initWithClientID:(id)clientID supportedAccountServices:(id)services {
    id made = %orig;
    // Not setValue:forKey:, which stops the app if a version names this differently.
    Ivar name = made ? class_getInstanceVariable(object_getClass(made), "_applicationIdentifier") : NULL;
    const char *type = name ? ivar_getTypeEncoding(name) : NULL;
    if (type && type[0] == '@') object_setIvarWithStrongDefault(made, name, kOriginalBundle);
    else if (made) NSLog(@"[PoyoTube] Error: this version keeps the app ID for signing in somewhere else; signing in may fail.");
    return made;
}
%end
%end

#pragma mark - The keychain and shared folders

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
        // Now, whether or not the keychain is open: the app's own code has not started and cannot have remembered the new ID yet. Later,
        // other threads would be using NSBundle while it is being hooked.
        NSString *installed = installedBundle();
        if (installed && ![installed isEqualToString:kOriginalBundle]) {
            %init(Renamed);
        }
        if (install()) return;
        // The keychain is closed until the first unlock after a restart, and iPadOS may start apps before that.
        NSLog(@"[PoyoTube] Error: could not read this app's keychain group; signing in may fail. Trying again when the app opens.");
        __block id token = [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:nil usingBlock:^(NSNotification *n) {
            if (install() && token) { [NSNotificationCenter.defaultCenter removeObserver:token]; token = nil; }
        }];
    }
}
