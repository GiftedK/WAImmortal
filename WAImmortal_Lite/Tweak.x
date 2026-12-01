#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <substrate.h>
#include <sys/sysctl.h>
#include <string.h>
#include <errno.h>

static NSInteger gRealMajor = 15;
static NSInteger gRealMinor = 1;
static NSInteger gRealPatch = 1;
static BOOL gShouldSpoofRuntime = YES;

static NSString *gRuntimeVersion = @"15.8.8";
static NSInteger gRuntimeMajor = 15;
static NSInteger gRuntimeMinor = 8;
static NSInteger gRuntimePatch = 8;

static NSString *gNetworkOSVersion = @"26.7.3";
static NSString *gNetworkOSBuild = nil;
static NSString *gDeviceMachine = @"iPhone14,2";

static int (*_orig_sysctlbyname)(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen) = NULL;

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
            NSArray<NSString *> *parts = [[NSString stringWithUTF8String:osBuf] componentsSeparatedByString:@"."];
            if (parts.count >= 1) gRealMajor = [parts[0] integerValue];
            gRealMinor = parts.count >= 2 ? [parts[1] integerValue] : 0;
            gRealPatch = parts.count >= 3 ? [parts[2] integerValue] : 0;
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
            gRuntimeVersion = [NSString stringWithUTF8String:osBuf];
        }

        if (gRealMajor >= 17) {
            gNetworkOSVersion = gRuntimeVersion;
            char buildBuf[64] = {0};
            size_t buildLen = sizeof(buildBuf);
            if (sysctlbyname("kern.osversion", buildBuf, &buildLen, NULL, 0) == 0 && buildBuf[0] != '\0') {
                gNetworkOSBuild = [NSString stringWithUTF8String:buildBuf];
            }
        } else if ([gDeviceMachine hasPrefix:@"iPhone8,"] ||
                   [gDeviceMachine hasPrefix:@"iPhone9,"] ||
                   [gDeviceMachine hasPrefix:@"iPod9,"] ||
                   [gDeviceMachine hasPrefix:@"iPad5,"]) {
            gNetworkOSVersion = @"15.8.8";
            gNetworkOSBuild = @"19H422";
        } else if ([gDeviceMachine hasPrefix:@"iPhone10,"]) {
            gNetworkOSVersion = @"16.7.16";
            gNetworkOSBuild = @"20H392";
        } else if ([gDeviceMachine hasPrefix:@"iPhone11,"]) {
            gNetworkOSVersion = @"18.7.12";
            gNetworkOSBuild = @"22H390";
        } else if ([gDeviceMachine hasPrefix:@"iPhone12,"] ||
                   [gDeviceMachine hasPrefix:@"iPhone13,"] ||
                   [gDeviceMachine hasPrefix:@"iPhone14,"] ||
                   [gDeviceMachine hasPrefix:@"iPhone15,"] ||
                   [gDeviceMachine hasPrefix:@"iPhone16,"] ||
                   [gDeviceMachine hasPrefix:@"iPhone17,"] ||
                   [gDeviceMachine hasPrefix:@"iPhone18,"]) {
            gNetworkOSVersion = @"26.7.3";
            gNetworkOSBuild = @"23H131";
        } else if (gRealMajor == 16) {
            gNetworkOSVersion = @"16.7.16";
            gNetworkOSBuild = @"20H392";
        } else {
            gNetworkOSVersion = @"15.8.8";
            gNetworkOSBuild = @"19H422";
        }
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
        errno = EINVAL;
        return -1;
    }
    size_t len = strlen(str) + 1;
    if (!oldp) {
        *oldlenp = len;
        return 0;
    }
    if (*oldlenp < len) {
        *oldlenp = len;
        errno = ENOMEM;
        return -1;
    }
    memcpy(oldp, str, len);
    *oldlenp = len;
    return 0;
}

static int _new_sysctlbyname(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    if (name && strcmp(name, "kern.osversion") == 0) {
        waimmortal_initSpoofConfig();
        if (gRealMajor < 17) {
            return waimmortal_writeSysctlString([gNetworkOSBuild UTF8String], oldp, oldlenp);
        }
    }
    if (name && strcmp(name, "kern.osproductversion") == 0) {
        waimmortal_initSpoofConfig();
        if (gShouldSpoofRuntime) {
            return waimmortal_writeSysctlString([gRuntimeVersion UTF8String], oldp, oldlenp);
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
    if (gRealMajor >= 17) return %orig;
    return [NSString stringWithFormat:@"Version %@ (Build %@)", gNetworkOSVersion, gNetworkOSBuild];
}

%end

static NSDictionary *waimmortal_spoofSystemVersionDict(NSDictionary *dict, NSString *path) {
    if (!dict || !path || ![path isEqualToString:@"/System/Library/CoreServices/SystemVersion.plist"]) {
        return dict;
    }
    waimmortal_initSpoofConfig();
    if (gRealMajor >= 17) return dict;
    NSMutableDictionary *mut = [dict mutableCopy];
    if (gShouldSpoofRuntime) {
        mut[@"ProductVersion"] = gRuntimeVersion;
    }
    mut[@"ProductBuildVersion"] = gNetworkOSBuild;
    return [mut copy];
}

%hook NSDictionary

+ (NSDictionary *)dictionaryWithContentsOfFile:(NSString *)path {
    NSDictionary *res = %orig(path);
    return waimmortal_spoofSystemVersionDict(res, path);
}

- (instancetype)initWithContentsOfFile:(NSString *)path {
    id res = %orig(path);
    return waimmortal_spoofSystemVersionDict(res, path);
}

+ (NSDictionary *)dictionaryWithContentsOfURL:(NSURL *)url error:(NSError **)error {
    NSDictionary *res = %orig(url, error);
    return waimmortal_spoofSystemVersionDict(res, url.path);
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
    NSString *cName = NSStringFromClass([v class]);
    if ([cName containsString:@"Banner"] ||
        [cName containsString:@"Notice"] ||
        [cName containsString:@"Promotion"]) {
        if (waimmortal_viewContainsOSUpdateWarning(v, 0)) {
            v.hidden = YES;
            v.alpha = 0.0;
            v.userInteractionEnabled = NO;
            CGRect f = v.frame;
            f.size.height = 0.0;
            v.frame = f;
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
    NSString *cName = NSStringFromClass([self class]);
    if ([cName containsString:@"Banner"] ||
        [cName containsString:@"Notice"] ||
        [cName containsString:@"Promotion"]) {
        if (waimmortal_viewContainsOSUpdateWarning(self, 0)) {
            self.hidden = YES;
            self.alpha = 0.0;
            self.userInteractionEnabled = NO;
            CGRect f = self.frame;
            f.size.height = 0.0;
            self.frame = f;
        }
    }
}

%end

%hook UIViewController

- (void)viewDidLayoutSubviews {
    %orig;
    NSString *cName = NSStringFromClass([self class]);
    if ([cName containsString:@"ChatList"] && ![cName containsString:@"Conversation"]) {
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
            if ([combined containsString:@"Update to the latest version of iOS"] ||
                [combined containsString:@"stop supporting this version of iOS"] ||
                [combined containsString:@"unsupported version of iOS"] ||
                [combined containsString:@"WhatsApp will stop supporting"] ||
                [combined containsString:@"Update your software to protect your account"] ||
                [combined containsString:@"iOS update required"] ||
                [combined containsString:@"no longer supports your phone"]) {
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
    if (gRealMajor >= 17) return %orig;
    return gNetworkOSBuild;
}

- (void)setOs_build_number:(NSString *)build {
    waimmortal_initSpoofConfig();
    %orig(gRealMajor >= 17 ? build : gNetworkOSBuild);
}

%end

// -------------------------------------------------------------
// 5. Dynamic Symbol Hooks for SharedModules / Global Scope
// -------------------------------------------------------------
static NSDate * (*_orig_WADeprecatedPlatformCutOffDate)(void);
static NSDate * (*_orig_WAAppExpirationDate)(void);
static BOOL (*_orig_WAIsAfterDeprecatedPlatformCutoffDate)(void);
static NSString * (*_orig_WASystemVersion)(void);
static void (*_orig_WAPresentDeviceNotSupportedAlertViewIfNeeded)(void);
static void (*_orig_WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion)(void (^completion)(void));

static NSDate *_new_FarFutureDate(void) {
    return [NSDate distantFuture];
}

static BOOL _new_ReturnNO(void) {
    return NO;
}

static NSString *_new_WASystemVersion(void) {
    waimmortal_initSpoofConfig();
    return gNetworkOSVersion;
}

static void _new_NoOp(void) {
    return;
}

static void _new_NoOpWithCompletion(void (^completion)(void)) {
    if (completion) completion();
}

static void safelyHookSymbolOnce(const char *name, void *replacement, void **orig) {
    void *sym = dlsym(RTLD_DEFAULT, name);
    if (!sym && name[0] != '_') {
        char prefixed[128];
        snprintf(prefixed, sizeof(prefixed), "_%s", name);
        sym = dlsym(RTLD_DEFAULT, prefixed);
    }
    if (sym) {
        uint32_t insn = *(uint32_t *)sym;
        if ((insn & 0xFC000000) == 0x14000000) {
            NSLog(@"[WAImmortal-Lite] Skipping 4-byte ARM64 B thunk at %s", name);
            return;
        }
        NSLog(@"[WAImmortal-Lite] Successfully hooked symbol %s", name);
        MSHookFunction(sym, replacement, orig);
    }
}

%ctor {
    @autoreleasepool {
        NSLog(@"[WAImmortal-Lite] Initializing v1.2.1 lightweight dual-layer bypass...");
        waimmortal_initSpoofConfig();
        MSHookFunction((void *)&sysctlbyname, (void *)&_new_sysctlbyname, (void **)&_orig_sysctlbyname);

        NSString *bundlePath = [[NSBundle mainBundle] bundlePath];
        NSString *sharedModulesPath = [bundlePath stringByAppendingPathComponent:@"Frameworks/SharedModules.framework/SharedModules"];
        dlopen([sharedModulesPath UTF8String], RTLD_LAZY);

        safelyHookSymbolOnce("WASystemVersion", (void *)&_new_WASystemVersion, (void **)&_orig_WASystemVersion);
        safelyHookSymbolOnce("WADeprecatedPlatformCutOffDate", (void *)&_new_FarFutureDate, (void **)&_orig_WADeprecatedPlatformCutOffDate);
        safelyHookSymbolOnce("WAIsAfterDeprecatedPlatformCutoffDate", (void *)&_new_ReturnNO, (void **)&_orig_WAIsAfterDeprecatedPlatformCutoffDate);
        safelyHookSymbolOnce("WAAppExpirationDate", (void *)&_new_FarFutureDate, (void **)&_orig_WAAppExpirationDate);
        safelyHookSymbolOnce("WAPresentDeviceNotSupportedAlertViewIfNeeded", (void *)&_new_NoOp, (void **)&_orig_WAPresentDeviceNotSupportedAlertViewIfNeeded);
        safelyHookSymbolOnce("WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion", (void *)&_new_NoOpWithCompletion, (void **)&_orig_WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion);

        NSLog(@"[WAImmortal-Lite] Active spoof: network=%@ (%@), runtime=%@ (%@)", gNetworkOSVersion, gNetworkOSBuild, gRuntimeVersion, gDeviceMachine);
    }
}
