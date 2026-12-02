#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#if __has_feature(ptrauth_calls)
#include <ptrauth.h>
#endif
#import "../WAImmortal/JailedHook.h"
#import "../WAImmortal/WAImmortalShared.h"
#include <os/lock.h>
#ifndef WAIMMORTAL_JAILED
#include <substrate.h>
#endif
#include <sys/sysctl.h>
#include <sys/stat.h>
#include <stdio.h>
#include <limits.h>
#include <string.h>
#include <errno.h>

static NSInteger gRealMajor = 15;
static NSInteger gRealMinor = 1;
static NSInteger gRealPatch = 1;
static BOOL gShouldSpoofRuntime = YES;
static BOOL gShouldSpoofNetwork = YES;

static NSString *gRuntimeVersion = @"15.8.8";
static NSInteger gRuntimeMajor = 15;
static NSInteger gRuntimeMinor = 8;
static NSInteger gRuntimePatch = 8;

static NSString *gNetworkOSVersion = @"27.2.1";
static NSString *gNetworkOSBuild = nil;
static NSString *gDeviceMachine = @"iPhone14,2";
static NSString *gRealVersionStr = nil;
static NSString *gRealBuildStr = nil;

static char gRuntimeVersionCStr[32] = "15.8.8";
static char gNetworkOSBuildCStr[32] = {0};
static volatile int gSpoofConfigReady = 0;

static int gProductVersionMIB[CTL_MAXNAME];
static size_t gProductVersionMIBLen = 0;
static int gBuildVersionMIB[CTL_MAXNAME];
static size_t gBuildVersionMIBLen = 0;

static int (*_orig_sysctlbyname)(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen) = NULL;
static int (*_orig_sysctl)(int *name, u_int namelen, void *oldp, size_t *oldlenp, void *newp, size_t newlen) = NULL;

static void waimmortal_initSpoofConfig(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        char machineBuf[64] = {0};
        size_t machineLen = sizeof(machineBuf);
        if (sysctlbyname("hw.machine", machineBuf, &machineLen, NULL, 0) == 0 && machineBuf[0] != '\0') {
            gDeviceMachine = [NSString stringWithUTF8String:machineBuf];
        }

        char osBuf[64] = {0};
        size_t osLen = sizeof(osBuf);
        if (sysctlbyname("kern.osproductversion", osBuf, &osLen, NULL, 0) == 0 && osBuf[0] != '\0') {
            gRealVersionStr = [NSString stringWithUTF8String:osBuf];
            NSArray<NSString *> *parts = [gRealVersionStr componentsSeparatedByString:@"."];
            if (parts.count >= 1) gRealMajor = [parts[0] integerValue];
            gRealMinor = parts.count >= 2 ? [parts[1] integerValue] : 0;
            gRealPatch = parts.count >= 3 ? [parts[2] integerValue] : 0;
        }

        char realBuildBuf[64] = {0};
        size_t realBuildLen = sizeof(realBuildBuf);
        if (sysctlbyname("kern.osversion", realBuildBuf, &realBuildLen, NULL, 0) == 0 && realBuildBuf[0] != '\0') {
            gRealBuildStr = [NSString stringWithUTF8String:realBuildBuf];
        }

        size_t mibLen = CTL_MAXNAME;
        if (sysctlnametomib("kern.osproductversion", gProductVersionMIB, &mibLen) == 0) {
            gProductVersionMIBLen = mibLen;
        }
        mibLen = CTL_MAXNAME;
        if (sysctlnametomib("kern.osversion", gBuildVersionMIB, &mibLen) == 0) {
            gBuildVersionMIBLen = mibLen;
        }

        if (gRealMajor == 15) {
            gShouldSpoofRuntime = YES;
            gRuntimeMajor = 15;
            gRuntimeMinor = 8;
            gRuntimePatch = 8;
            gRuntimeVersion = @"15.8.8";
        } else if (gRealMajor == 16) {
            gShouldSpoofRuntime = YES;
            gRuntimeMajor = 16;
            gRuntimeMinor = 7;
            gRuntimePatch = 16;
            gRuntimeVersion = @"16.7.16";
        } else {
            gShouldSpoofRuntime = NO;
            gRuntimeMajor = gRealMajor;
            gRuntimeMinor = gRealMinor;
            gRuntimePatch = gRealPatch;
            gRuntimeVersion = gRealVersionStr ?: [NSString stringWithFormat:@"%ld.%ld.%ld", (long)gRealMajor, (long)gRealMinor, (long)gRealPatch];
        }

        gShouldSpoofNetwork = (gRealMajor <= 27);
        if (!gShouldSpoofNetwork) {
            gNetworkOSVersion = gRuntimeVersion;
            gNetworkOSBuild = gRealBuildStr;
        } else {
            NSString *spoofVersion = nil, *spoofBuild = nil;
            waimmortal_selectSpoofTarget(gDeviceMachine, gRealMajor, 0, &spoofVersion, &spoofBuild);
            gNetworkOSVersion = spoofVersion;
            gNetworkOSBuild = spoofBuild;
        }
        NSInteger spoofMajor = [gNetworkOSVersion integerValue];
        if (spoofMajor > 0 && spoofMajor < gRealMajor && gRealBuildStr.length > 0) {
            gNetworkOSVersion = gRuntimeVersion;
            gNetworkOSBuild = gRealBuildStr;
            gShouldSpoofNetwork = NO;
        }
        if (gRuntimeVersion.length > 0) {
            snprintf(gRuntimeVersionCStr, sizeof(gRuntimeVersionCStr), "%s", [gRuntimeVersion UTF8String]);
        }
        if (gNetworkOSBuild.length > 0) {
            snprintf(gNetworkOSBuildCStr, sizeof(gNetworkOSBuildCStr), "%s", [gNetworkOSBuild UTF8String]);
        }
        __atomic_store_n(&gSpoofConfigReady, 1, __ATOMIC_RELEASE);
    });
}

// Forward declarations of internal classes
@interface WARootViewController : UIViewController
- (bool)isBuildExpired;
- (void)expireBuild;
@end

@interface WhatsAppAppDelegate : NSObject
- (bool)isBuildExpired;
@end

@interface WARootViewControllerInitializationManager : NSObject
- (bool)isBuildExpired;
- (void)setBuildExpiredByServer;
@end

@interface WamEventDaily : NSObject
- (double)iphone_jailbroken;
- (NSString *)os_build_number;
- (void)setOs_build_number:(NSString *)build;
@end

// -------------------------------------------------------------
// 1. Dual-Layer OS Version & Build Hooks
// -------------------------------------------------------------
static int waimmortal_writeSysctlString(const char *str, void *oldp, size_t *oldlenp) {
    if (!oldlenp) {
        errno = EFAULT;
        return -1;
    }
    size_t len = strlen(str) + 1;
    if (!oldp) {
        *oldlenp = len;
        return 0;
    }
    size_t copied = (*oldlenp < len) ? *oldlenp : len;
    memcpy(oldp, str, copied);
    *oldlenp = copied;
    if (copied < len) {
        errno = ENOMEM;
        return -1;
    }
    return 0;
}

static int _new_sysctl(int *name, u_int namelen, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    if (name && !newp && newlen == 0) {
        if (gBuildVersionMIBLen > 0 && namelen == gBuildVersionMIBLen &&
            memcmp(name, gBuildVersionMIB, namelen * sizeof(int)) == 0) {
            if (!__atomic_load_n(&gSpoofConfigReady, __ATOMIC_ACQUIRE)) waimmortal_initSpoofConfig();
            if (gShouldSpoofNetwork && gNetworkOSBuildCStr[0] != '\0') {
                return waimmortal_writeSysctlString(gNetworkOSBuildCStr, oldp, oldlenp);
            }
        }
        if (gProductVersionMIBLen > 0 && namelen == gProductVersionMIBLen &&
            memcmp(name, gProductVersionMIB, namelen * sizeof(int)) == 0) {
            if (!__atomic_load_n(&gSpoofConfigReady, __ATOMIC_ACQUIRE)) waimmortal_initSpoofConfig();
            if (gShouldSpoofRuntime && gRuntimeVersionCStr[0] != '\0') {
                return waimmortal_writeSysctlString(gRuntimeVersionCStr, oldp, oldlenp);
            }
        }
    }
    return _orig_sysctl ? _orig_sysctl(name, namelen, oldp, oldlenp, newp, newlen) : -1;
}

static int _new_sysctlbyname(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    if (name && strcmp(name, "kern.osversion") == 0) {
        if (!__atomic_load_n(&gSpoofConfigReady, __ATOMIC_ACQUIRE)) waimmortal_initSpoofConfig();
        if (gShouldSpoofNetwork && gNetworkOSBuildCStr[0] != '\0') {
            return waimmortal_writeSysctlString(gNetworkOSBuildCStr, oldp, oldlenp);
        }
    }
    if (name && strcmp(name, "kern.osproductversion") == 0) {
        if (!__atomic_load_n(&gSpoofConfigReady, __ATOMIC_ACQUIRE)) waimmortal_initSpoofConfig();
        if (gShouldSpoofRuntime && gRuntimeVersionCStr[0] != '\0') {
            return waimmortal_writeSysctlString(gRuntimeVersionCStr, oldp, oldlenp);
        }
    }
    return _orig_sysctlbyname ? _orig_sysctlbyname(name, oldp, oldlenp, newp, newlen) : -1;
}

%hook UIDevice

- (NSString *)systemVersion {
    waimmortal_initSpoofConfig();
    if (!gShouldSpoofRuntime) return %orig;
    return gRuntimeVersion;
}

%end

%hook NSProcessInfo

- (NSOperatingSystemVersion)operatingSystemVersion {
    waimmortal_initSpoofConfig();
    if (!gShouldSpoofRuntime) return %orig;
    return (NSOperatingSystemVersion){ gRuntimeMajor, gRuntimeMinor, gRuntimePatch };
}

- (BOOL)isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion)version {
    waimmortal_initSpoofConfig();
    if (!gShouldSpoofRuntime) return %orig(version);
    if (version.majorVersion < gRuntimeMajor) return YES;
    if (version.majorVersion == gRuntimeMajor) {
        if (version.minorVersion < gRuntimeMinor) return YES;
        if (version.minorVersion == gRuntimeMinor) {
            return version.patchVersion <= gRuntimePatch;
        }
    }
    return NO;
}

- (NSString *)operatingSystemVersionString {
    waimmortal_initSpoofConfig();
    if (!gShouldSpoofNetwork) return %orig;
    return [NSString stringWithFormat:@"Version %@ (Build %@)", gNetworkOSVersion, gNetworkOSBuild];
}

%end

static __thread BOOL tInPlistRewrite = NO;
static NSString *gSystemVersionSnapshotPath = nil;
static char gSystemVersionSnapshotCStr[PATH_MAX] = {0};

static CFPropertyListRef (*_orig_CFPropertyListCreateWithData)(CFAllocatorRef, CFDataRef, CFOptionFlags, CFPropertyListFormat *, CFErrorRef *) = NULL;
static FILE *(*_orig_fopen)(const char *, const char *) = NULL;
static CFReadStreamRef (*_orig_CFReadStreamCreateWithFile)(CFAllocatorRef, CFURLRef) = NULL;

static BOOL waimmortal_isSystemVersionPath(id pathOrURL) {
    NSString *p = nil;
    if ([pathOrURL isKindOfClass:[NSURL class]]) {
        NSURL *u = (NSURL *)pathOrURL;
        if (!u.isFileURL) return NO;
        p = u.path;
    } else if ([pathOrURL isKindOfClass:[NSString class]]) {
        p = (NSString *)pathOrURL;
    }
    if (!p.length) return NO;
    return [[p stringByStandardizingPath] isEqualToString:@"/System/Library/CoreServices/SystemVersion.plist"];
}

static NSDictionary *waimmortal_rewriteSystemVersionDict(NSDictionary *dict, BOOL pathMatched) {
    if (![dict isKindOfClass:[NSDictionary class]]) return dict;
    waimmortal_initSpoofConfig();
    if (!pathMatched) {
        if (![dict[@"ProductName"] isEqual:@"iPhone OS"]) return dict;
        if (gRealVersionStr && ![dict[@"ProductVersion"] isEqual:gRealVersionStr]) return dict;
        if (gRealBuildStr && ![dict[@"ProductBuildVersion"] isEqual:gRealBuildStr]) return dict;
    }
    if (!gShouldSpoofNetwork) return dict;
    NSMutableDictionary *mut = [dict mutableCopy];
    if (gShouldSpoofRuntime) {
        mut[@"ProductVersion"] = gRuntimeVersion;
        if (mut[@"ProductUserVisibleVersion"]) {
            mut[@"ProductUserVisibleVersion"] = gRuntimeVersion;
        }
    }
    mut[@"ProductBuildVersion"] = gNetworkOSBuild;
    return [dict isKindOfClass:[NSMutableDictionary class]] ? mut : [mut copy];
}

static NSData *waimmortal_rewriteSystemVersionData(NSData *data, id pathOrURL) {
    if (tInPlistRewrite || !data || !waimmortal_isSystemVersionPath(pathOrURL)) return data;
    tInPlistRewrite = YES;
    NSPropertyListFormat fmt = NSPropertyListXMLFormat_v1_0;
    id parsed = [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:&fmt error:nil];
    NSDictionary *rewritten = [parsed isKindOfClass:[NSDictionary class]] ? waimmortal_rewriteSystemVersionDict(parsed, YES) : nil;
    NSData *outData = (rewritten && rewritten != parsed) ? [NSPropertyListSerialization dataWithPropertyList:rewritten format:fmt options:0 error:nil] : nil;
    tInPlistRewrite = NO;
    if (!outData) return data;
    return [data isKindOfClass:[NSMutableData class]] ? [outData mutableCopy] : outData;
}

static void waimmortal_prepareSystemVersionSnapshot(void) {
    if (!gShouldSpoofRuntime && !gShouldSpoofNetwork) return;
    NSData *data = [NSData dataWithContentsOfFile:@"/System/Library/CoreServices/SystemVersion.plist"];
    if (!data) return;
    NSPropertyListFormat fmt = NSPropertyListXMLFormat_v1_0;
    id parsed = [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:&fmt error:nil];
    NSDictionary *rewritten = [parsed isKindOfClass:[NSDictionary class]] ? waimmortal_rewriteSystemVersionDict(parsed, YES) : nil;
    if (!rewritten || rewritten == parsed) return;
    NSData *outData = [NSPropertyListSerialization dataWithPropertyList:rewritten format:fmt options:0 error:nil];
    if (!outData) return;
    NSString *caches = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) firstObject];
    if (!caches.length) return;
    NSString *dir = [caches stringByAppendingPathComponent:@"WAImmortal"];
    NSString *path = [dir stringByAppendingPathComponent:@"SystemVersion.plist"];
    if ([[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil] &&
        [outData writeToFile:path options:NSDataWritingAtomic error:nil]) {
        chmod(path.fileSystemRepresentation, 0644);
        gSystemVersionSnapshotPath = [path copy];
        snprintf(gSystemVersionSnapshotCStr, sizeof(gSystemVersionSnapshotCStr), "%s", path.fileSystemRepresentation);
    }
}

static CFPropertyListRef _new_CFPropertyListCreateWithData(CFAllocatorRef allocator, CFDataRef data, CFOptionFlags options, CFPropertyListFormat *format, CFErrorRef *error) {
    CFPropertyListRef res = _orig_CFPropertyListCreateWithData ? _orig_CFPropertyListCreateWithData(allocator, data, options, format, error) : NULL;
    if (tInPlistRewrite || !res || CFGetTypeID(res) != CFDictionaryGetTypeID()) return res;
    if (!CFDictionaryContainsKey((CFDictionaryRef)res, CFSTR("ProductBuildVersion"))) return res;
    CFPropertyListRef copy = NULL;
    @autoreleasepool {
        NSDictionary *rewritten = waimmortal_rewriteSystemVersionDict((__bridge NSDictionary *)res, NO);
        if (rewritten && (id)rewritten != (__bridge id)res) {
            copy = CFPropertyListCreateDeepCopy(allocator, (__bridge CFPropertyListRef)rewritten, options);
        }
    }
    if (!copy) return res;
    CFRelease(res);
    return copy;
}

static FILE *_new_fopen(const char *path, const char *mode) {
    if (gSystemVersionSnapshotCStr[0] != '\0' && path && mode && mode[0] == 'r' && !strchr(mode, '+')) {
        if (strcmp(path, "/System/Library/CoreServices/SystemVersion.plist") == 0 ||
            strcmp(path, "/System/Library/CoreServices//SystemVersion.plist") == 0) {
            path = gSystemVersionSnapshotCStr;
        }
    }
    return _orig_fopen ? _orig_fopen(path, mode) : NULL;
}

static CFReadStreamRef _new_CFReadStreamCreateWithFile(CFAllocatorRef alloc, CFURLRef url) {
    if (gSystemVersionSnapshotPath && url && waimmortal_isSystemVersionPath((__bridge NSURL *)url)) {
        CFURLRef rep = CFURLCreateWithFileSystemPath(kCFAllocatorDefault, (__bridge CFStringRef)gSystemVersionSnapshotPath, kCFURLPOSIXPathStyle, false);
        if (rep) {
            CFReadStreamRef stream = _orig_CFReadStreamCreateWithFile ? _orig_CFReadStreamCreateWithFile(alloc, rep) : NULL;
            CFRelease(rep);
            return stream;
        }
    }
    return _orig_CFReadStreamCreateWithFile ? _orig_CFReadStreamCreateWithFile(alloc, url) : NULL;
}

%hook NSDictionary

+ (NSDictionary *)dictionaryWithContentsOfFile:(NSString *)path {
    NSDictionary *res = %orig(path);
    return waimmortal_isSystemVersionPath(path) ? waimmortal_rewriteSystemVersionDict(res, YES) : res;
}

- (instancetype)initWithContentsOfFile:(NSString *)path {
    id res = %orig(path);
    return waimmortal_isSystemVersionPath(path) ? waimmortal_rewriteSystemVersionDict(res, YES) : res;
}

+ (NSDictionary *)dictionaryWithContentsOfURL:(NSURL *)url {
    NSDictionary *res = %orig(url);
    return waimmortal_isSystemVersionPath(url) ? waimmortal_rewriteSystemVersionDict(res, YES) : res;
}

+ (NSDictionary *)dictionaryWithContentsOfURL:(NSURL *)url error:(NSError **)error {
    NSDictionary *res = %orig(url, error);
    return waimmortal_isSystemVersionPath(url) ? waimmortal_rewriteSystemVersionDict(res, YES) : res;
}

%end

%hook NSData

+ (instancetype)dataWithContentsOfFile:(NSString *)path {
    id res = %orig(path);
    return waimmortal_rewriteSystemVersionData(res, path);
}

+ (instancetype)dataWithContentsOfFile:(NSString *)path options:(NSDataReadingOptions)mask error:(NSError **)errorPtr {
    id res = %orig(path, mask, errorPtr);
    return waimmortal_rewriteSystemVersionData(res, path);
}

+ (instancetype)dataWithContentsOfURL:(NSURL *)url {
    id res = %orig(url);
    return waimmortal_rewriteSystemVersionData(res, url);
}

+ (instancetype)dataWithContentsOfURL:(NSURL *)url options:(NSDataReadingOptions)mask error:(NSError **)errorPtr {
    id res = %orig(url, mask, errorPtr);
    return waimmortal_rewriteSystemVersionData(res, url);
}

%end

%hook NSPropertyListSerialization

+ (id)propertyListWithData:(NSData *)data options:(NSPropertyListReadOptions)opt format:(NSPropertyListFormat *)format error:(NSError **)error {
    id res = %orig(data, opt, format, error);
    if (tInPlistRewrite || ![res isKindOfClass:[NSDictionary class]]) return res;
    NSDictionary *rewritten = waimmortal_rewriteSystemVersionDict(res, NO);
    if (!rewritten || rewritten == res) return res;
    id deepCopy = CFBridgingRelease(CFPropertyListCreateDeepCopy(kCFAllocatorDefault, (__bridge CFPropertyListRef)rewritten, opt));
    return deepCopy ?: res;
}

%end

// -------------------------------------------------------------
// 2. WhatsApp Root / Expiration Hooks
// -------------------------------------------------------------
%hook WARootViewController

- (bool)isBuildExpired {
    return NO;
}

- (void)expireBuild {
    return;
}

%end

%hook WhatsAppAppDelegate

- (bool)isBuildExpired {
    return NO;
}

%end

%hook WARootViewControllerInitializationManager

- (bool)isBuildExpired {
    return NO;
}

- (void)setBuildExpiredByServer {
    return;
}

%end

// -------------------------------------------------------------
// 3. UI Deprecation Warning Modal / Alert & Banner Suppression
// -------------------------------------------------------------
// didMoveToWindow runs for every view in the app: decide "banner-like class?" once per class.
static CFMutableDictionaryRef gWAIBannerClassCache = NULL;
static os_unfair_lock gWAIBannerClassLock = OS_UNFAIR_LOCK_INIT;

static BOOL waimmortal_isBannerLikeClass(Class cls) {
    if (!cls) return NO;
    os_unfair_lock_lock(&gWAIBannerClassLock);
    if (!gWAIBannerClassCache) gWAIBannerClassCache = CFDictionaryCreateMutable(kCFAllocatorDefault, 0, NULL, NULL);
    uintptr_t cached = (uintptr_t)CFDictionaryGetValue(gWAIBannerClassCache, (__bridge const void *)cls);
    os_unfair_lock_unlock(&gWAIBannerClassLock);
    if (cached) return cached == 2;
    NSString *cName = NSStringFromClass(cls);
    BOOL banner = [cName containsString:@"Banner"] || [cName containsString:@"Notice"] || [cName containsString:@"Promotion"];
    os_unfair_lock_lock(&gWAIBannerClassLock);
    CFDictionarySetValue(gWAIBannerClassCache, (__bridge const void *)cls, (const void *)(uintptr_t)(banner ? 2 : 1));
    os_unfair_lock_unlock(&gWAIBannerClassLock);
    return banner;
}

static BOOL waimmortal_viewContainsOSUpdateWarning(UIView *v, int depth) {
    if (!v || depth > 6) return NO;
    if ([v isKindOfClass:[UITableViewCell class]] ||
        [v isKindOfClass:[UITableView class]] ||
        [v isKindOfClass:[UITabBar class]] ||
        [v isKindOfClass:[UINavigationBar class]]) {
        return NO;
    }
    NSString *text = nil;
    if ([v isKindOfClass:[UILabel class]]) {
        text = ((UILabel *)v).text;
    } else if ([v isKindOfClass:[UITextView class]]) {
        text = ((UITextView *)v).text;
    }
    if (text && text.length > 0) {
        if ([text localizedCaseInsensitiveContainsString:@"iOS update required"] ||
            [text localizedCaseInsensitiveContainsString:@"Update your software to protect your account"] ||
            [text localizedCaseInsensitiveContainsString:@"software to log back in"] ||
            [text localizedCaseInsensitiveContainsString:@"Update your phone's software"] ||
            [text localizedCaseInsensitiveContainsString:@"Update your phone to a newer version of iOS"] ||
            [text localizedCaseInsensitiveContainsString:@"stop supporting this version of iOS"]) {
            return YES;
        }
    }
    for (UIView *sub in v.subviews) {
        if (waimmortal_viewContainsOSUpdateWarning(sub, depth + 1)) {
            return YES;
        }
    }
    return NO;
}

static void waimmortal_scanAndHideOSUpdateBanner(UIView *v, int depth) {
    if (!v || depth > 6) return;
    if ([v isKindOfClass:[UITableViewCell class]] ||
        [v isKindOfClass:[UITableView class]] ||
        [v isKindOfClass:[UITabBar class]] ||
        [v isKindOfClass:[UINavigationBar class]]) {
        return;
    }
    if (waimmortal_isBannerLikeClass([v class])) {
        if (waimmortal_viewContainsOSUpdateWarning(v, 0)) {
            if (!v.hidden) {
                v.hidden = YES;
                v.alpha = 0.0;
                v.userInteractionEnabled = NO;
                CGRect f = v.frame;
                if (f.size.height > 0.5f) {
                    f.size.height = 0.0;
                    v.frame = f;
                }
            }
            return;
        }
    }
    for (UIView *sub in v.subviews) {
        waimmortal_scanAndHideOSUpdateBanner(sub, depth + 1);
    }
}

%hook UIView

- (void)didMoveToWindow {
    %orig;
    if (!self.window) return;
    if (waimmortal_isBannerLikeClass([self class])) {
        if (!self.hidden && waimmortal_viewContainsOSUpdateWarning(self, 0)) {
            self.hidden = YES;
            self.alpha = 0.0;
            self.userInteractionEnabled = NO;
            CGRect f = self.frame;
            if (f.size.height > 0.5f) {
                f.size.height = 0.0;
                self.frame = f;
            }
        }
    }
}

%end

%hook UIViewController

- (void)viewDidLayoutSubviews {
    %orig;
    static Class chatListClass = Nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ chatListClass = NSClassFromString(@"WAChatListViewController"); });
    if (chatListClass && [self class] == chatListClass) {
        waimmortal_scanAndHideOSUpdateBanner(self.view, 0);
    }
}

- (void)presentViewController:(UIViewController *)viewControllerToPresent animated:(BOOL)flag completion:(void (^)(void))completion {
    if (viewControllerToPresent) {
        NSString *className = NSStringFromClass([viewControllerToPresent class]);
        if ([className containsString:@"WAExpired"] ||
            [className containsString:@"BuildExpired"] ||
            [className containsString:@"OSDeprecated"] ||
            [className containsString:@"PlatformDeprecated"] ||
            [className containsString:@"UnsupportedOS"] ||
            [className containsString:@"DeviceNotSupported"] ||
            [className containsString:@"JailbrokenDeviceNotSupported"]) {
            if (completion) completion();
            return;
        }

        if ([viewControllerToPresent isKindOfClass:[UIAlertController class]]) {
            UIAlertController *alert = (UIAlertController *)viewControllerToPresent;
            NSString *combined = [NSString stringWithFormat:@"%@ %@", alert.title ?: @"", alert.message ?: @""];
            if ([combined localizedCaseInsensitiveContainsString:@"Update to the latest version of iOS"] ||
                [combined localizedCaseInsensitiveContainsString:@"stop supporting this version of iOS"] ||
                [combined localizedCaseInsensitiveContainsString:@"unsupported version of iOS"] ||
                [combined localizedCaseInsensitiveContainsString:@"WhatsApp will stop supporting"] ||
                [combined localizedCaseInsensitiveContainsString:@"Update your software to protect your account"] ||
                [combined localizedCaseInsensitiveContainsString:@"software to log back in"] ||
                [combined localizedCaseInsensitiveContainsString:@"Update your phone's software"] ||
                [combined localizedCaseInsensitiveContainsString:@"Update your phone to a newer version of iOS"] ||
                [combined localizedCaseInsensitiveContainsString:@"iOS update required"] ||
                [combined localizedCaseInsensitiveContainsString:@"no longer supports your phone"]) {
                if (completion) completion();
                return;
            }
        }
    }
    %orig(viewControllerToPresent, flag, completion);
}

%end

// -------------------------------------------------------------
// 4. Suppress Meta Analytics Jailbreak Flag & Spoof Build
// -------------------------------------------------------------
%hook WamEventDaily

- (double)iphone_jailbroken {
    return 0;
}

- (NSString *)os_build_number {
    waimmortal_initSpoofConfig();
    if (!gShouldSpoofNetwork) return %orig;
    return gNetworkOSBuild;
}

- (void)setOs_build_number:(NSString *)build {
    waimmortal_initSpoofConfig();
    %orig(!gShouldSpoofNetwork ? build : gNetworkOSBuild);
}

%end

// -------------------------------------------------------------
// 5. Dynamic Symbol Hooks for SharedModules / Global Scope
// -------------------------------------------------------------
static NSDate * (*_orig_WADeprecatedPlatformCutOffDate)(void);
static NSDate * (*_orig_WAAppExpirationDate)(void);
static BOOL (*_orig_WAIsAfterDeprecatedPlatformCutoffDate)(void);
static NSString * (*_orig_WASystemVersion)(void);
static NSString * (*_orig_WASystemVersionFromOSVersion)(NSOperatingSystemVersion);
#ifdef WAIMMORTAL_JAILED
static NSString * (*_orig_WABuildHTTPUserAgentString)(void);
#endif
static BOOL (*_orig_WAPresentDeviceNotSupportedAlertViewIfNeeded)(id);
static BOOL (*_orig_WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion)(id, void (^)(void), id);
static BOOL (*_orig_METAOSBuildIsAtLeastiOSMajorVersion)(NSInteger);
static BOOL (*_orig_METAOSBuildIsAtLeastiOSMajorVersion_inline)(NSInteger);

static BOOL _new_METAOSBuildIsAtLeastiOSMajorVersion(NSInteger major) {
    waimmortal_initSpoofConfig();
    return gRealMajor >= major;
}

static NSDate *_new_FarFutureDate(void) {
    return [NSDate distantFuture];
}

static BOOL _new_ReturnNO(void) {
    return NO;
}

static NSString *_new_WASystemVersion(void) {
    waimmortal_initSpoofConfig();
    if (!gShouldSpoofNetwork && _orig_WASystemVersion) {
        return _orig_WASystemVersion();
    }
    return gNetworkOSVersion;
}

static NSString *_new_WASystemVersionFromOSVersion(NSOperatingSystemVersion version) {
    waimmortal_initSpoofConfig();
    if (gShouldSpoofNetwork && gNetworkOSVersion.length > 0) {
        BOOL matchesReal = (version.majorVersion == gRealMajor &&
                            version.minorVersion == gRealMinor &&
                            version.patchVersion == gRealPatch);
        BOOL matchesRuntime = (version.majorVersion == gRuntimeMajor &&
                               version.minorVersion == gRuntimeMinor &&
                               version.patchVersion == gRuntimePatch);
        if (matchesReal || matchesRuntime) {
            return gNetworkOSVersion;
        }
    }
    if (_orig_WASystemVersionFromOSVersion) {
        return _orig_WASystemVersionFromOSVersion(version);
    }
    if (version.patchVersion > 0) {
        return [NSString stringWithFormat:@"%ld.%ld.%ld",
                (long)version.majorVersion, (long)version.minorVersion, (long)version.patchVersion];
    }
    return [NSString stringWithFormat:@"%ld.%ld",
            (long)version.majorVersion, (long)version.minorVersion];
}

#ifdef WAIMMORTAL_JAILED
static NSString *_new_WABuildHTTPUserAgentString(void) {
    NSString *ua = _orig_WABuildHTTPUserAgentString ? _orig_WABuildHTTPUserAgentString() : nil;
    waimmortal_initSpoofConfig();
    if (!ua.length || !gShouldSpoofNetwork || !gNetworkOSVersion.length) return ua;
    NSString *target = [NSString stringWithFormat:@"/%@ Device/", gNetworkOSVersion];
    NSArray<NSString *> *candidates = @[
        [NSString stringWithFormat:@"/%@ Device/", gRuntimeVersion],
        [NSString stringWithFormat:@"/%ld.%ld Device/", (long)gRuntimeMajor, (long)gRuntimeMinor],
        gRealVersionStr.length ? [NSString stringWithFormat:@"/%@ Device/", gRealVersionStr] : @"",
        [NSString stringWithFormat:@"/%ld.%ld Device/", (long)gRealMajor, (long)gRealMinor]
    ];
    for (NSString *cand in candidates) {
        if (cand.length > 0 && [ua containsString:cand]) {
            return [ua stringByReplacingOccurrencesOfString:cand withString:target];
        }
    }
    return ua;
}
#endif

static BOOL _new_PresentDeviceNotSupported(id arg0) {
    return NO;
}

static BOOL _new_PresentJailbrokenNotSupported(id arg0, void (^completion)(void), id arg2) {
    return NO;
}

static void waimmortal_installClientPayloadHooks(void) {
    if (!gShouldSpoofNetwork || !gNetworkOSVersion.length || !gNetworkOSBuild.length) return;
    Class cls = NSClassFromString(@"WAPBClientPayload_UserAgent");
    if (!cls) return;

    NSArray<NSString *> *fields = @[@"osVersion", @"osBuildNumber"];
    NSArray<NSString *> *setters = @[@"setOsVersion:", @"setOsBuildNumber:"];
    NSArray<NSString *> *values = @[gNetworkOSVersion, gNetworkOSBuild];

    for (NSUInteger i = 0; i < fields.count; i++) {
        NSString *field = fields[i];
        objc_property_t prop = class_getProperty(cls, field.UTF8String);
        const char *attrs = prop ? property_getAttributes(prop) : NULL;
        if (!attrs || !strstr(attrs, "T@\"NSString\"")) continue;

        SEL setter = NSSelectorFromString(setters[i]);
        Method sm = class_getInstanceMethod(cls, setter);
        if (!sm && [cls resolveInstanceMethod:setter]) sm = class_getInstanceMethod(cls, setter);
        SEL getter = NSSelectorFromString(field);
        Method gm = class_getInstanceMethod(cls, getter);
        if (!gm && [cls resolveInstanceMethod:getter]) gm = class_getInstanceMethod(cls, getter);

        if (!sm || !gm || method_getNumberOfArguments(sm) != 3 || method_getNumberOfArguments(gm) != 2) continue;
        char sRet[16] = {0}, sArg[16] = {0}, gRet[16] = {0};
        method_getReturnType(sm, sRet, sizeof(sRet));
        method_getArgumentType(sm, 2, sArg, sizeof(sArg));
        method_getReturnType(gm, gRet, sizeof(gRet));
        if (sRet[0] != 'v' || sArg[0] != '@' || gRet[0] != '@') continue;

        NSString *rep = values[i];
        IMP origSet = method_getImplementation(sm);
        IMP hookSet = imp_implementationWithBlock(^(id receiver, id val) {
            ((void(*)(id, SEL, id))origSet)(receiver, setter, rep);
        });
        class_replaceMethod(cls, setter, hookSet, method_getTypeEncoding(sm));

        IMP origGet = method_getImplementation(gm);
        IMP hookGet = imp_implementationWithBlock(^id(id receiver) {
            (void)((id(*)(id, SEL))origGet)(receiver, getter);
            return rep;
        });
        class_replaceMethod(cls, getter, hookGet, method_getTypeEncoding(gm));
        NSLog(@"[WAImmortal-Lite] Hooked WAPBClientPayload_UserAgent.%@", field);
    }
}

static BOOL _new_DisableOpticCallCameraOnLegacyIOS(id receiver, SEL _cmd) {
    return NO;
}

static void waimmortal_installLegacyCallCameraFix(void) {
    waimmortal_initSpoofConfig();
    if (gRealMajor >= 17) return;

    Class cls = NSClassFromString(@"WAABProperties");
    if (!cls) return;

    SEL sel = NSSelectorFromString(@"enable_calling_optic_camera_ios");
    Method m = class_getInstanceMethod(cls, sel);
    if (!m && [cls resolveInstanceMethod:sel]) {
        m = class_getInstanceMethod(cls, sel);
    }
    if (!m || method_getNumberOfArguments(m) != 2) return;

    char retType[16] = {0};
    method_getReturnType(m, retType, sizeof(retType));
    if (retType[0] != 'B' && retType[0] != 'c') return;

    method_setImplementation(m, (IMP)&_new_DisableOpticCallCameraOnLegacyIOS);
    NSLog(@"[WAImmortal-Lite] Disabled broken pre-iOS 17 Optic call camera pipeline on iOS %ld", (long)gRealMajor);
}

typedef void (*WAHookFnPtr)(void *, void *, void **);

static void safelyHookSymbolOnce(const char *name, void *replacement, void **orig, WAHookFnPtr hookFn) {
    if (!hookFn) return;
    void *sym = dlsym(RTLD_DEFAULT, name);
    if (!sym && name[0] != '_') {
        char prefixed[128];
        snprintf(prefixed, sizeof(prefixed), "_%s", name);
        sym = dlsym(RTLD_DEFAULT, prefixed);
    }
    if (sym) {
#if __has_feature(ptrauth_calls)
        const uint32_t *insnPtr = (const uint32_t *)ptrauth_strip(sym, ptrauth_key_asia);
#else
        const uint32_t *insnPtr = (const uint32_t *)sym;
#endif
        uint32_t insn = *insnPtr;
        if ((insn & 0xFC000000) == 0x14000000) {
            NSLog(@"[WAImmortal-Lite] Skipping 4-byte ARM64 B thunk at %s", name);
            return;
        }
        NSLog(@"[WAImmortal-Lite] Successfully hooked symbol %s", name);
        hookFn(sym, replacement, orig);
    } else {
        NSLog(@"[WAImmortal-Lite] Symbol unavailable: %s", name);
    }
}

%ctor {
    @autoreleasepool {
        if (waimmortal_isAppExtensionProcess()) {
            return;
        }
        NSLog(@"[WAImmortal-Lite] Initializing v%s lightweight dual-layer bypass...", WAIMMORTAL_VERSION);
        waimmortal_initSpoofConfig();
        waimmortal_prepareSystemVersionSnapshot();

        NSString *bundlePath = [[NSBundle mainBundle] bundlePath];
        NSString *sharedModulesPath = [bundlePath stringByAppendingPathComponent:@"Frameworks/SharedModules.framework/SharedModules"];
        if (!dlopen([sharedModulesPath UTF8String], RTLD_LAZY)) {
            NSLog(@"[WAImmortal-Lite] SharedModules could not be loaded: %s", dlerror());
        }

        waimmortal_installClientPayloadHooks();
        waimmortal_installLegacyCallCameraFix();

        _orig_sysctlbyname = (int (*)(const char *, void *, size_t *, void *, size_t))dlsym(RTLD_NEXT, "sysctlbyname");
        _orig_sysctl = (int (*)(int *, u_int, void *, size_t *, void *, size_t))dlsym(RTLD_NEXT, "sysctl");
        _orig_CFPropertyListCreateWithData = (CFPropertyListRef (*)(CFAllocatorRef, CFDataRef, CFOptionFlags, CFPropertyListFormat *, CFErrorRef *))dlsym(RTLD_NEXT, "CFPropertyListCreateWithData");
        _orig_fopen = (FILE *(*)(const char *, const char *))dlsym(RTLD_NEXT, "fopen");
        _orig_CFReadStreamCreateWithFile = (CFReadStreamRef (*)(CFAllocatorRef, CFURLRef))dlsym(RTLD_NEXT, "CFReadStreamCreateWithFile");

#ifdef WAIMMORTAL_JAILED
        WAHookFnPtr dynMSHook = (WAHookFnPtr)dlsym(RTLD_DEFAULT, "MSHookFunction");
        if (dynMSHook) {
            struct waimmortal_rebinding cRebindings[] = {
                {"sysctlbyname", (void *)&_new_sysctlbyname, (void **)&_orig_sysctlbyname},
                {"sysctl", (void *)&_new_sysctl, (void **)&_orig_sysctl},
                {"CFPropertyListCreateWithData", (void *)&_new_CFPropertyListCreateWithData, (void **)&_orig_CFPropertyListCreateWithData},
                {"fopen", (void *)&_new_fopen, (void **)&_orig_fopen},
                {"CFReadStreamCreateWithFile", (void *)&_new_CFReadStreamCreateWithFile, (void **)&_orig_CFReadStreamCreateWithFile},
                {"METAOSBuildIsAtLeastiOSMajorVersion", (void *)&_new_METAOSBuildIsAtLeastiOSMajorVersion, (void **)&_orig_METAOSBuildIsAtLeastiOSMajorVersion},
                {"WAIsPlatformDeprecated", (void *)&_new_ReturnNO, NULL},
                {"WAShouldShowPlatformDeprecationNags", (void *)&_new_ReturnNO, NULL}
            };
            waimmortal_rebind_symbols(cRebindings, sizeof(cRebindings) / sizeof(cRebindings[0]));
            safelyHookSymbolOnce("METAOSBuildIsAtLeastiOSMajorVersion", (void *)&_new_METAOSBuildIsAtLeastiOSMajorVersion, (void **)&_orig_METAOSBuildIsAtLeastiOSMajorVersion_inline, dynMSHook);
            safelyHookSymbolOnce("WASystemVersion", (void *)&_new_WASystemVersion, (void **)&_orig_WASystemVersion, dynMSHook);
            safelyHookSymbolOnce("WASystemVersionFromOSVersion", (void *)&_new_WASystemVersionFromOSVersion, (void **)&_orig_WASystemVersionFromOSVersion, dynMSHook);
            safelyHookSymbolOnce("WADeprecatedPlatformCutOffDate", (void *)&_new_FarFutureDate, (void **)&_orig_WADeprecatedPlatformCutOffDate, dynMSHook);
            safelyHookSymbolOnce("WAIsAfterDeprecatedPlatformCutoffDate", (void *)&_new_ReturnNO, (void **)&_orig_WAIsAfterDeprecatedPlatformCutoffDate, dynMSHook);
            safelyHookSymbolOnce("WAAppExpirationDate", (void *)&_new_FarFutureDate, (void **)&_orig_WAAppExpirationDate, dynMSHook);
            safelyHookSymbolOnce("WAPresentDeviceNotSupportedAlertViewIfNeeded", (void *)&_new_PresentDeviceNotSupported, (void **)&_orig_WAPresentDeviceNotSupportedAlertViewIfNeeded, dynMSHook);
            safelyHookSymbolOnce("WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion", (void *)&_new_PresentJailbrokenNotSupported, (void **)&_orig_WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion, dynMSHook);
        } else {
            struct waimmortal_rebinding rebindings[] = {
                {"sysctlbyname", (void *)&_new_sysctlbyname, (void **)&_orig_sysctlbyname},
                {"sysctl", (void *)&_new_sysctl, (void **)&_orig_sysctl},
                {"CFPropertyListCreateWithData", (void *)&_new_CFPropertyListCreateWithData, (void **)&_orig_CFPropertyListCreateWithData},
                {"fopen", (void *)&_new_fopen, (void **)&_orig_fopen},
                {"CFReadStreamCreateWithFile", (void *)&_new_CFReadStreamCreateWithFile, (void **)&_orig_CFReadStreamCreateWithFile},
                {"METAOSBuildIsAtLeastiOSMajorVersion", (void *)&_new_METAOSBuildIsAtLeastiOSMajorVersion, (void **)&_orig_METAOSBuildIsAtLeastiOSMajorVersion},
                {"WASystemVersion", (void *)&_new_WASystemVersion, (void **)&_orig_WASystemVersion},
                {"WASystemVersionFromOSVersion", (void *)&_new_WASystemVersionFromOSVersion, (void **)&_orig_WASystemVersionFromOSVersion},
                {"WABuildHTTPUserAgentString", (void *)&_new_WABuildHTTPUserAgentString, (void **)&_orig_WABuildHTTPUserAgentString},
                {"WADeprecatedPlatformCutOffDate", (void *)&_new_FarFutureDate, (void **)&_orig_WADeprecatedPlatformCutOffDate},
                {"WAIsAfterDeprecatedPlatformCutoffDate", (void *)&_new_ReturnNO, (void **)&_orig_WAIsAfterDeprecatedPlatformCutoffDate},
                {"WAIsPlatformDeprecated", (void *)&_new_ReturnNO, NULL},
                {"WAShouldShowPlatformDeprecationNags", (void *)&_new_ReturnNO, NULL},
                {"WAAppExpirationDate", (void *)&_new_FarFutureDate, (void **)&_orig_WAAppExpirationDate},
                {"WAPresentDeviceNotSupportedAlertViewIfNeeded", (void *)&_new_PresentDeviceNotSupported, (void **)&_orig_WAPresentDeviceNotSupportedAlertViewIfNeeded},
                {"WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion", (void *)&_new_PresentJailbrokenNotSupported, (void **)&_orig_WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion}
            };
            waimmortal_rebind_symbols(rebindings, sizeof(rebindings) / sizeof(rebindings[0]));
        }
#else
        WAHookFnPtr rootlessHook = (WAHookFnPtr)&MSHookFunction;
        struct waimmortal_rebinding cRebindings[] = {
            {"sysctlbyname", (void *)&_new_sysctlbyname, (void **)&_orig_sysctlbyname},
            {"sysctl", (void *)&_new_sysctl, (void **)&_orig_sysctl},
            {"CFPropertyListCreateWithData", (void *)&_new_CFPropertyListCreateWithData, (void **)&_orig_CFPropertyListCreateWithData},
            {"fopen", (void *)&_new_fopen, (void **)&_orig_fopen},
            {"CFReadStreamCreateWithFile", (void *)&_new_CFReadStreamCreateWithFile, (void **)&_orig_CFReadStreamCreateWithFile},
            {"METAOSBuildIsAtLeastiOSMajorVersion", (void *)&_new_METAOSBuildIsAtLeastiOSMajorVersion, (void **)&_orig_METAOSBuildIsAtLeastiOSMajorVersion},
            {"WAIsPlatformDeprecated", (void *)&_new_ReturnNO, NULL},
            {"WAShouldShowPlatformDeprecationNags", (void *)&_new_ReturnNO, NULL}
        };
        waimmortal_rebind_symbols(cRebindings, sizeof(cRebindings) / sizeof(cRebindings[0]));

        safelyHookSymbolOnce("METAOSBuildIsAtLeastiOSMajorVersion", (void *)&_new_METAOSBuildIsAtLeastiOSMajorVersion, (void **)&_orig_METAOSBuildIsAtLeastiOSMajorVersion_inline, rootlessHook);
        safelyHookSymbolOnce("WASystemVersion", (void *)&_new_WASystemVersion, (void **)&_orig_WASystemVersion, rootlessHook);
        safelyHookSymbolOnce("WASystemVersionFromOSVersion", (void *)&_new_WASystemVersionFromOSVersion, (void **)&_orig_WASystemVersionFromOSVersion, rootlessHook);
        safelyHookSymbolOnce("WADeprecatedPlatformCutOffDate", (void *)&_new_FarFutureDate, (void **)&_orig_WADeprecatedPlatformCutOffDate, rootlessHook);
        safelyHookSymbolOnce("WAIsAfterDeprecatedPlatformCutoffDate", (void *)&_new_ReturnNO, (void **)&_orig_WAIsAfterDeprecatedPlatformCutoffDate, rootlessHook);
        safelyHookSymbolOnce("WAAppExpirationDate", (void *)&_new_FarFutureDate, (void **)&_orig_WAAppExpirationDate, rootlessHook);
        safelyHookSymbolOnce("WAPresentDeviceNotSupportedAlertViewIfNeeded", (void *)&_new_PresentDeviceNotSupported, (void **)&_orig_WAPresentDeviceNotSupportedAlertViewIfNeeded, rootlessHook);
        safelyHookSymbolOnce("WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion", (void *)&_new_PresentJailbrokenNotSupported, (void **)&_orig_WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion, rootlessHook);
#endif

        NSLog(@"[WAImmortal-Lite] Active spoof: network=%@ (%@), runtime=%@ (%@)", gNetworkOSVersion, gNetworkOSBuild, gRuntimeVersion, gDeviceMachine);
    }
}
