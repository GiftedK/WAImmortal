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
#import "../WAImmortal/WABannerHelpers.h"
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

static NSInteger waimmortal_configuredProfile(void) { return 0; }
#import "../WAImmortal/WAVersionRuntime.h"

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
static NSData *gSystemVersionSnapshotData;
static char gSystemVersionSnapshotCStr[PATH_MAX] = {0};

static FILE *(*_orig_fopen)(const char *, const char *) = NULL;
static FILE *(*_orig_fopen_darwin_extsn)(const char *, const char *) = NULL;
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

static NSDictionary *waimmortal_rewriteSystemVersionDict(NSDictionary *dict) {
    if (![dict isKindOfClass:[NSDictionary class]]) return dict;
    waimmortal_initSpoofConfig();
    if (!gShouldSpoofNetwork) return dict;
    NSMutableDictionary *mut = [dict mutableCopy];
    mut[@"ProductBuildVersion"] = gNetworkOSBuild;
    return [dict isKindOfClass:[NSMutableDictionary class]] ? mut : [mut copy];
}

static NSData *waimmortal_rewriteSystemVersionData(NSData *data, id pathOrURL) {
    if (!data || !waimmortal_isSystemVersionPath(pathOrURL)) return data;
    NSPropertyListFormat fmt = NSPropertyListXMLFormat_v1_0;
    id parsed = [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:&fmt error:nil];
    NSDictionary *rewritten = [parsed isKindOfClass:[NSDictionary class]] ? waimmortal_rewriteSystemVersionDict(parsed) : nil;
    NSData *outData = (rewritten && rewritten != parsed) ? [NSPropertyListSerialization dataWithPropertyList:rewritten format:fmt options:0 error:nil] : nil;
    if (!outData) return data;
    return [data isKindOfClass:[NSMutableData class]] ? [outData mutableCopy] : outData;
}

static void waimmortal_prepareSystemVersionSnapshot(void) {
    if (!gShouldSpoofNetwork) return;
    NSData *data = [NSData dataWithContentsOfFile:@"/System/Library/CoreServices/SystemVersion.plist"];
    if (!data) return;
    NSPropertyListFormat fmt = NSPropertyListXMLFormat_v1_0;
    id parsed = [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:&fmt error:nil];
    NSDictionary *rewritten = [parsed isKindOfClass:[NSDictionary class]] ? waimmortal_rewriteSystemVersionDict(parsed) : nil;
    if (!rewritten || rewritten == parsed) return;
    NSData *outData = [NSPropertyListSerialization dataWithPropertyList:rewritten format:fmt options:0 error:nil];
    if (!outData) return;
    gSystemVersionSnapshotData = outData;
    NSString *caches = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) firstObject];
    if (!caches.length) return;
    NSString *dir = [caches stringByAppendingPathComponent:@"WAImmortal"];
    NSString *path = [dir stringByAppendingPathComponent:@"SystemVersion.plist"];
    if ([[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil] &&
        [outData writeToFile:path options:NSDataWritingAtomic error:nil]) {
        chmod(path.fileSystemRepresentation, 0644);
        snprintf(gSystemVersionSnapshotCStr, sizeof(gSystemVersionSnapshotCStr), "%s", path.fileSystemRepresentation);
    }
}

static FILE *waimmortal_redirectFopen(const char *path, const char *mode, FILE *(*origFn)(const char *, const char *)) {
    FILE *(*fn)(const char *, const char *) = origFn ?: fopen;
    if (gSystemVersionSnapshotCStr[0] != '\0' && path && mode && mode[0] == 'r' && !strchr(mode, '+')) {
        if (strcmp(path, "/System/Library/CoreServices/SystemVersion.plist") == 0 ||
            strcmp(path, "/System/Library/CoreServices//SystemVersion.plist") == 0) {
            FILE *file = fn(gSystemVersionSnapshotCStr, mode);
            if (file) return file;
        }
    }
    return fn(path, mode);
}

static FILE *_new_fopen(const char *path, const char *mode) {
    return waimmortal_redirectFopen(path, mode, _orig_fopen);
}

static FILE *_new_fopen_darwin_extsn(const char *path, const char *mode) {
    return waimmortal_redirectFopen(path, mode, _orig_fopen_darwin_extsn ?: _orig_fopen);
}

static CFReadStreamRef _new_CFReadStreamCreateWithFile(CFAllocatorRef alloc, CFURLRef url) {
    if (gSystemVersionSnapshotData && url && waimmortal_isSystemVersionPath((__bridge NSURL *)url)) {
        // The immutable backing data outlives the stream.
        CFReadStreamRef stream = CFReadStreamCreateWithBytesNoCopy(alloc, gSystemVersionSnapshotData.bytes,
            (CFIndex)gSystemVersionSnapshotData.length, kCFAllocatorNull);
        if (stream) return stream;
    }
    return (_orig_CFReadStreamCreateWithFile ?: CFReadStreamCreateWithFile)(alloc, url);
}

%hook NSDictionary

+ (NSDictionary *)dictionaryWithContentsOfFile:(NSString *)path {
    NSDictionary *res = %orig(path);
    return waimmortal_isSystemVersionPath(path) ? waimmortal_rewriteSystemVersionDict(res) : res;
}

- (instancetype)initWithContentsOfFile:(NSString *)path {
    id res = %orig(path);
    return waimmortal_isSystemVersionPath(path) ? waimmortal_rewriteSystemVersionDict(res) : res;
}

+ (NSDictionary *)dictionaryWithContentsOfURL:(NSURL *)url {
    NSDictionary *res = %orig(url);
    return waimmortal_isSystemVersionPath(url) ? waimmortal_rewriteSystemVersionDict(res) : res;
}

+ (NSDictionary *)dictionaryWithContentsOfURL:(NSURL *)url error:(NSError **)error {
    NSDictionary *res = %orig(url, error);
    return waimmortal_isSystemVersionPath(url) ? waimmortal_rewriteSystemVersionDict(res) : res;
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

static void waimmortal_collapseBannerView(UIView *v) {
    if (!v.hidden || v.alpha > 0.01f || v.userInteractionEnabled) {
        v.hidden = YES;
        v.alpha = 0.0;
        v.userInteractionEnabled = NO;
    }
    CGRect f = v.frame;
    if (f.size.height > 0.5f) {
        f.size.height = 0.0;
        v.frame = f;
    }
}

static void waimmortal_scanAndHideOSUpdateBanner(UIView *v, int depth) {
    if (!v || depth > 8) return;
    if ([v isKindOfClass:[UITabBar class]] ||
        [v isKindOfClass:[UINavigationBar class]]) {
        return;
    }
    if ([v isKindOfClass:[UITableView class]]) {
        UITableView *tv = (UITableView *)v;
        if (tv.tableHeaderView && waimmortal_bannerViewContainsOSUpdateWarning(tv.tableHeaderView, 0, YES)) {
            waimmortal_collapseBannerView(tv.tableHeaderView);
        }
        for (UITableViewCell *cell in tv.visibleCells) {
            if (waimmortal_isBannerLikeClass([cell class]) &&
                waimmortal_bannerViewContainsOSUpdateWarning(cell, 0, YES)) {
                waimmortal_collapseBannerView(cell);
            }
        }
        return;
    }
    if ([v isKindOfClass:[UITableViewCell class]]) {
        if (waimmortal_isBannerLikeClass([v class]) &&
            waimmortal_bannerViewContainsOSUpdateWarning(v, 0, YES)) {
            waimmortal_collapseBannerView(v);
        }
        return;
    }
    if (waimmortal_isBannerLikeClass([v class])) {
        if (waimmortal_bannerViewContainsOSUpdateWarning(v, 0, YES)) {
            waimmortal_collapseBannerView(v);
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
        if (!self.hidden && waimmortal_bannerViewContainsOSUpdateWarning(self, 0, YES)) {
            waimmortal_collapseBannerView(self);
        }
    }
}

%end

%hook QPWhatsAppOSVersionFilter

- (BOOL)version:(NSString *)minVersion isSmallerThanOrEqualTo:(NSString *)currentVersion {
    waimmortal_initSpoofConfig();
    if (gShouldSpoofNetwork && gNetworkOSVersion.length > 0 && [currentVersion isKindOfClass:[NSString class]]) {
        NSString *majorMinor = [NSString stringWithFormat:@"%ld.%ld", (long)gRealMajor, (long)gRealMinor];
        if ((gRealVersionStr.length > 0 && [currentVersion isEqualToString:gRealVersionStr]) ||
            [currentVersion isEqualToString:majorMinor]) {
            return %orig(minVersion, gNetworkOSVersion);
        }
    }
    return %orig(minVersion, currentVersion);
}

%end

%hook WADeprecationBanner

- (BOOL)isEligible {
    return NO;
}

%end

%hook WAQuickPromotionsManager

- (NSArray *)getPromotionsOrderedByPriorityForSurfaceID:(id)surfaceID triggerID:(id)triggerID {
    return waimmortal_filterOSUpdatePromotions(%orig(surfaceID, triggerID));
}

- (id)chooseBestPromotionForSurfaceID:(id)surfaceID triggerID:(id)triggerID {
    id promo = %orig(surfaceID, triggerID);
    return (promo && waimmortal_isOSUpdateQuickPromotion(promo)) ? nil : promo;
}

- (id)chooseBestPromotionForSurfaceID:(id)surfaceID triggerID:(id)triggerID orderedPromotions:(NSArray *)orderedPromotions {
    id promo = %orig(surfaceID, triggerID, waimmortal_filterOSUpdatePromotions(orderedPromotions));
    return (promo && waimmortal_isOSUpdateQuickPromotion(promo)) ? nil : promo;
}

- (NSArray *)getAllEligiblePromotionsForSurfaceID:(id)surfaceID triggerID:(id)triggerID {
    return waimmortal_filterOSUpdatePromotions(%orig(surfaceID, triggerID));
}

%end

%hook WABannersManager

- (id)eligibleBannerCell {
    id cell = %orig;
    if (cell && [cell isKindOfClass:[UIView class]] &&
        waimmortal_bannerViewContainsOSUpdateWarning((UIView *)cell, 0, YES)) {
        return nil;
    }
    return cell;
}

- (id)eligibleBannerCellCopy {
    id cell = %orig;
    if (cell && [cell isKindOfClass:[UIView class]] &&
        waimmortal_bannerViewContainsOSUpdateWarning((UIView *)cell, 0, YES)) {
        return nil;
    }
    return cell;
}

%end

@interface WDSBanner : UIView
@end

%hook WDSBanner

- (void)layoutSubviews {
    %orig;
    if (!self.hidden && waimmortal_bannerViewContainsOSUpdateWarning(self, 0, YES)) {
        waimmortal_collapseBannerView(self);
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
            if (waimmortal_textIsOSUpdateWarning(combined)) {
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
static NSString * (*_orig_WABuildHTTPUserAgentString)(void);
static BOOL (*_orig_WAPresentDeviceNotSupportedAlertViewIfNeeded)(id);
static BOOL (*_orig_WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion)(id, void (^)(void), id);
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
        if (matchesReal) {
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

static NSString *_new_WABuildHTTPUserAgentString(void) {
    NSString *ua = _orig_WABuildHTTPUserAgentString ? _orig_WABuildHTTPUserAgentString() : nil;
    waimmortal_initSpoofConfig();
    if (!ua.length || !gShouldSpoofNetwork || !gNetworkOSVersion.length) return ua;
    NSString *target = [NSString stringWithFormat:@"/%@ Device/", gNetworkOSVersion];
    NSArray<NSString *> *candidates = @[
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
    if (gRealMajor <= 0 || gRealMajor >= 17) return;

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

    class_replaceMethod(cls, sel, (IMP)&_new_DisableOpticCallCameraOnLegacyIOS, method_getTypeEncoding(m));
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
        if ((uintptr_t)insnPtr % sizeof(uint32_t)) return;
        uint32_t insn;
        memcpy(&insn, insnPtr, sizeof(insn));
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
        if (waimmortal_isAppExtensionProcess() || waimmortal_disabledAtLaunch()) {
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

        %init;
        waimmortal_installClientPayloadHooks();
        waimmortal_installLegacyCallCameraFix();

        _orig_sysctlbyname = (int (*)(const char *, void *, size_t *, void *, size_t))dlsym(RTLD_NEXT, "sysctlbyname");
        _orig_sysctl = (int (*)(int *, u_int, void *, size_t *, void *, size_t))dlsym(RTLD_NEXT, "sysctl");
        _orig_fopen = (FILE *(*)(const char *, const char *))dlsym(RTLD_NEXT, "fopen");
        _orig_fopen_darwin_extsn = (FILE *(*)(const char *, const char *))dlsym(RTLD_NEXT, "fopen$DARWIN_EXTSN") ?: _orig_fopen;
        _orig_CFReadStreamCreateWithFile = (CFReadStreamRef (*)(CFAllocatorRef, CFURLRef))dlsym(RTLD_NEXT, "CFReadStreamCreateWithFile");
        _orig_WABuildHTTPUserAgentString = (NSString *(*)(void))dlsym(RTLD_DEFAULT, "WABuildHTTPUserAgentString");

#ifdef WAIMMORTAL_JAILED
        WAHookFnPtr dynMSHook = (WAHookFnPtr)dlsym(RTLD_DEFAULT, "MSHookFunction");
        if (dynMSHook) {
            struct waimmortal_rebinding cRebindings[] = {
                {"sysctlbyname", (void *)&_new_sysctlbyname, (void **)&_orig_sysctlbyname},
                {"sysctl", (void *)&_new_sysctl, (void **)&_orig_sysctl},
                {"fopen", (void *)&_new_fopen, (void **)&_orig_fopen},
                {"fopen$DARWIN_EXTSN", (void *)&_new_fopen_darwin_extsn, (void **)&_orig_fopen_darwin_extsn},
                {"CFReadStreamCreateWithFile", (void *)&_new_CFReadStreamCreateWithFile, (void **)&_orig_CFReadStreamCreateWithFile},
                {"WABuildHTTPUserAgentString", (void *)&_new_WABuildHTTPUserAgentString, (void **)&_orig_WABuildHTTPUserAgentString},
                {"WADeprecatedPlatformCutOffDate", (void *)&_new_FarFutureDate, NULL},
                {"WAIsAfterDeprecatedPlatformCutoffDate", (void *)&_new_ReturnNO, NULL},
                {"WAIsPlatformDeprecated", (void *)&_new_ReturnNO, NULL},
                {"WAShouldShowPlatformDeprecationNags", (void *)&_new_ReturnNO, NULL},
                {"WAAppExpirationDate", (void *)&_new_FarFutureDate, NULL},
                {"WAPresentDeviceNotSupportedAlertViewIfNeeded", (void *)&_new_PresentDeviceNotSupported, NULL},
                {"WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion", (void *)&_new_PresentJailbrokenNotSupported, NULL}
            };
            waimmortal_rebind_symbols(cRebindings, sizeof(cRebindings) / sizeof(cRebindings[0]));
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
                {"fopen", (void *)&_new_fopen, (void **)&_orig_fopen},
                {"fopen$DARWIN_EXTSN", (void *)&_new_fopen_darwin_extsn, (void **)&_orig_fopen_darwin_extsn},
                {"CFReadStreamCreateWithFile", (void *)&_new_CFReadStreamCreateWithFile, (void **)&_orig_CFReadStreamCreateWithFile},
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
            {"fopen", (void *)&_new_fopen, (void **)&_orig_fopen},
            {"fopen$DARWIN_EXTSN", (void *)&_new_fopen_darwin_extsn, (void **)&_orig_fopen_darwin_extsn},
            {"CFReadStreamCreateWithFile", (void *)&_new_CFReadStreamCreateWithFile, (void **)&_orig_CFReadStreamCreateWithFile},
            {"WABuildHTTPUserAgentString", (void *)&_new_WABuildHTTPUserAgentString, (void **)&_orig_WABuildHTTPUserAgentString},
            {"WADeprecatedPlatformCutOffDate", (void *)&_new_FarFutureDate, NULL},
            {"WAIsAfterDeprecatedPlatformCutoffDate", (void *)&_new_ReturnNO, NULL},
            {"WAIsPlatformDeprecated", (void *)&_new_ReturnNO, NULL},
            {"WAShouldShowPlatformDeprecationNags", (void *)&_new_ReturnNO, NULL},
            {"WAAppExpirationDate", (void *)&_new_FarFutureDate, NULL},
            {"WAPresentDeviceNotSupportedAlertViewIfNeeded", (void *)&_new_PresentDeviceNotSupported, NULL},
            {"WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion", (void *)&_new_PresentJailbrokenNotSupported, NULL}
        };
        waimmortal_rebind_symbols(cRebindings, sizeof(cRebindings) / sizeof(cRebindings[0]));

        safelyHookSymbolOnce("WASystemVersion", (void *)&_new_WASystemVersion, (void **)&_orig_WASystemVersion, rootlessHook);
        safelyHookSymbolOnce("WASystemVersionFromOSVersion", (void *)&_new_WASystemVersionFromOSVersion, (void **)&_orig_WASystemVersionFromOSVersion, rootlessHook);
        safelyHookSymbolOnce("WADeprecatedPlatformCutOffDate", (void *)&_new_FarFutureDate, (void **)&_orig_WADeprecatedPlatformCutOffDate, rootlessHook);
        safelyHookSymbolOnce("WAIsAfterDeprecatedPlatformCutoffDate", (void *)&_new_ReturnNO, (void **)&_orig_WAIsAfterDeprecatedPlatformCutoffDate, rootlessHook);
        safelyHookSymbolOnce("WAAppExpirationDate", (void *)&_new_FarFutureDate, (void **)&_orig_WAAppExpirationDate, rootlessHook);
        safelyHookSymbolOnce("WAPresentDeviceNotSupportedAlertViewIfNeeded", (void *)&_new_PresentDeviceNotSupported, (void **)&_orig_WAPresentDeviceNotSupportedAlertViewIfNeeded, rootlessHook);
        safelyHookSymbolOnce("WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion", (void *)&_new_PresentJailbrokenNotSupported, (void **)&_orig_WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion, rootlessHook);
#endif

        NSLog(@"[WAImmortal-Lite] Active spoof: network=%@ (%@), runtime=%@ (%@)", gNetworkOSVersion, gNetworkOSBuild, gRealVersionStr, gDeviceMachine);
    }
}
