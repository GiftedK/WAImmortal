#pragma once
#include <unistd.h>

static NSInteger gRealMajor, gRealMinor, gRealPatch;
static BOOL gShouldSpoofNetwork;
static NSString *gRealVersionStr, *gRealBuildStr, *gNetworkOSVersion, *gNetworkOSBuild, *gDeviceMachine;
static char gNetworkOSBuildCStr[32];
static int gBuildVersionMIB[CTL_MAXNAME];
static size_t gBuildVersionMIBLen;
static int (*_orig_sysctlbyname)(const char *, void *, size_t *, void *, size_t);
static int (*_orig_sysctl)(int *, u_int, void *, size_t *, void *, size_t);

static NSString *waimmortal_readSystemString(const char *key) {
    char buf[128] = {0};
    size_t len = sizeof(buf);
    if (sysctlbyname(key, buf, &len, NULL, 0) != 0 || len < 2 ||
        len > sizeof(buf) || buf[len - 1] != '\0') return nil;
    return [NSString stringWithUTF8String:buf];
}

static void waimmortal_initSpoofConfig(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSOperatingSystemVersion real = NSProcessInfo.processInfo.operatingSystemVersion;
        gRealMajor = real.majorVersion;
        gRealMinor = real.minorVersion;
        gRealPatch = real.patchVersion;
        gRealVersionStr = waimmortal_readSystemString("kern.osproductversion") ?: UIDevice.currentDevice.systemVersion;
        gDeviceMachine = waimmortal_readSystemString("hw.machine");
        gRealBuildStr = waimmortal_readSystemString("kern.osversion");
        gNetworkOSVersion = gRealVersionStr;
        gNetworkOSBuild = gRealBuildStr;
        if (!gDeviceMachine.length || !gRealBuildStr.length || !gRealVersionStr.length ||
            gRealMajor <= 0 || gRealMajor > 27) return;
        NSString *version = nil, *build = nil;
        waimmortal_selectSpoofTarget(gDeviceMachine, gRealMajor, waimmortal_configuredProfile(), &version, &build);
        if (!version.length || !build.length || [version compare:gRealVersionStr options:NSNumericSearch] == NSOrderedAscending ||
            [build lengthOfBytesUsingEncoding:NSUTF8StringEncoding] >= sizeof(gNetworkOSBuildCStr)) return;
        gNetworkOSVersion = version;
        gNetworkOSBuild = build;
        snprintf(gNetworkOSBuildCStr, sizeof(gNetworkOSBuildCStr), "%s", build.UTF8String);
        size_t count = CTL_MAXNAME;
        if (sysctlnametomib("kern.osversion", gBuildVersionMIB, &count) == 0 && count <= CTL_MAXNAME)
            gBuildVersionMIBLen = count;
        gShouldSpoofNetwork = YES;
    });
}

static BOOL waimmortal_disabledAtLaunch(void) {
    NSString *marker = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/WAImmortal.disabled"];
    return access(marker.fileSystemRepresentation, F_OK) == 0;
}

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
    if (gShouldSpoofNetwork && !newp && newlen == 0 && name && gBuildVersionMIBLen &&
        namelen == gBuildVersionMIBLen && !memcmp(name, gBuildVersionMIB, namelen * sizeof(int)))
        return waimmortal_writeSysctlString(gNetworkOSBuildCStr, oldp, oldlenp);
    return (_orig_sysctl ?: sysctl)(name, namelen, oldp, oldlenp, newp, newlen);
}

static int _new_sysctlbyname(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    if (gShouldSpoofNetwork && !newp && newlen == 0 && name && !strcmp(name, "kern.osversion"))
        return waimmortal_writeSysctlString(gNetworkOSBuildCStr, oldp, oldlenp);
    return (_orig_sysctlbyname ?: sysctlbyname)(name, oldp, oldlenp, newp, newlen);
}
