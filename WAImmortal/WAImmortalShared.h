// Shared between WAImmortal (Full) and WAImmortal_Lite.
// Keep the spoof table here so both editions report identical versions.
#pragma once
#import <Foundation/Foundation.h>

#define WAIMMORTAL_VERSION "1.3.3.7-1"

static inline BOOL waimmortal_machineMatches(NSString *machine, NSArray<NSString *> *prefixes, NSArray<NSString *> *exact) {
    for (NSString *p in prefixes) {
        if ([machine hasPrefix:p]) return YES;
    }
    for (NSString *e in exact) {
        if ([machine isEqualToString:e]) return YES;
    }
    return NO;
}

// profile: 0 = Auto (device-matched latest patched OS), 1 = Safe (latest patched build on the real major branch)
static inline void waimmortal_selectSpoofTarget(NSString *machine, NSInteger realMajor, NSInteger profile,
                                                NSString * __autoreleasing *outVersion,
                                                NSString * __autoreleasing *outBuild) {
    NSString *v15 = @"15.8.8",   *b15 = @"19H422";
    NSString *v16 = @"16.7.16",  *b16 = @"20H392";
    NSString *v17p = @"17.7.10", *b17p = @"21H450";
    NSString *v17 = @"17.7.2",   *b17 = @"21H221";
    NSString *v18 = @"18.7.12",  *b18 = @"22H390";
    NSString *v27 = @"27.2.1",   *b27 = @"24B156";

    BOOL iPadOS17Cap = waimmortal_machineMatches(machine, @[], @[@"iPad7,1", @"iPad7,2", @"iPad7,3", @"iPad7,4", @"iPad7,5", @"iPad7,6"]);
    NSString *version = v27, *build = b27;

    if (profile == 1) {
        if (realMajor <= 15)      { version = v15; build = b15; }
        else if (realMajor == 16) { version = v16; build = b16; }
        else if (realMajor == 17) { version = iPadOS17Cap ? v17p : v17; build = iPadOS17Cap ? b17p : b17; }
        else if (realMajor == 18) { version = v18; build = b18; }
        else                      { version = v27; build = b27; }
    } else if (waimmortal_machineMatches(machine, @[@"iPhone8,", @"iPhone9,", @"iPod9,", @"iPad5,"], @[])) {
        version = v15; build = b15;
    } else if (waimmortal_machineMatches(machine, @[@"iPhone10,"], @[@"iPad6,3", @"iPad6,4", @"iPad6,7", @"iPad6,8", @"iPad6,11", @"iPad6,12"])) {
        version = v16; build = b16;
    } else if (iPadOS17Cap) {
        version = v17p; build = b17p;
    } else if (waimmortal_machineMatches(machine, @[@"iPhone11,"], @[@"iPad7,11", @"iPad7,12"])) {
        version = v18; build = b18;
    } else if (waimmortal_machineMatches(machine, @[@"iPhone12,", @"iPhone13,", @"iPhone14,", @"iPhone15,", @"iPhone16,",
                                                    @"iPhone17,", @"iPhone18,", @"iPhone19,", @"iPad8,", @"iPad11,",
                                                    @"iPad12,", @"iPad13,", @"iPad14,", @"iPad15,", @"iPad16,"], @[])) {
        version = v27; build = b27;
    } else if (realMajor >= 17) {
        version = v27; build = b27;
    } else if (realMajor == 16) {
        version = v16; build = b16;
    } else {
        version = v15; build = b15;
    }
    if (outVersion) *outVersion = version;
    if (outBuild) *outBuild = build;
}

// Extensions (share, notification service, intents, widgets) must never load the tweak's UI hooks.
static inline BOOL waimmortal_isAppExtensionProcess(void) {
    NSBundle *main = [NSBundle mainBundle];
    if ([[main bundlePath] hasSuffix:@".appex"]) return YES;
    if ([main objectForInfoDictionaryKey:@"NSExtension"] != nil) return YES;
    return [[main bundleIdentifier] hasSuffix:@"Extension"];
}
