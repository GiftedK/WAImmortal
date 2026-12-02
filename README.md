# WAImmortal

Rootless iOS tweak for WhatsApp that bypasses the iOS 15/16 deprecation cutoff, unpatched iOS 17/18 security build blocks, expiration checks, and the "iOS update required / Update your software to protect your account" warning.

Works on rootless jailbreaks with ElleKit (Dopamine iOS 15.0 to 16.6.1, Relaxin / RootHide iOS 17.0+, palera1n rootless, NathanLR) and jailed TrollStore injection on `arm64` and `arm64e`, targeting WhatsApp and WhatsApp Business.

## Editions

Grab the prebuilt `.deb` (rootless jailbreak) or standalone `*_TrollStore.dylib` (for TrollFools injection into an installed app, or `cyan` injection into a decrypted IPA) from the [Releases](https://github.com/teebee1337/WAImmortal/releases) page. Both `.deb` packages conflict with each other, so Sileo will swap them cleanly if you switch.

- **WAImmortal Lite** (`com.turkbro.waimmortal.lite`): just the OS/build spoofing, expiry bypass, and update banner/alert suppression. No UI changes, no settings menu.
- **WAImmortal** (`com.turkbro.waimmortal`): everything in Lite plus in-app settings (`WhatsApp Settings -> WAImmortal Settings`, or shake to open):
  - Anti-View-Once, Ghost Status, Freeze Last Seen, Hide Typing, No Blue Mic on voice notes
  - Manual Blue Ticks (sends read receipts only when you reply) and Anti-Revoke
  - Call Confirm, Unlimited Pinned Chats, Forward Limit Bypass
  - Status Downloader, Voice Note Exporter, Biometric Chat Lock (Face ID / Touch ID)
  - Hide Meta AI floating button, hide Channels/Communities tabs, move or hide Archived chats, optional Shake to Open settings

## How the spoof works

This works on rootless-jailbroken iPhones and iPads running iOS/iPadOS 15.0 to 18.x, as well as TrollStore devices on iOS 15.0 to 16.6.1, 16.7 RC, and 17.0. You do not need to be on the versions listed below.

UIKit, `@available` checks, `METAOSBuildIsAtLeastiOSMajorVersion`, and legacy pre-iOS 17 video call camera pipelines stay safely anchored to your real major iOS branch (`15.8.8` on iOS 15, `16.7.16` on iOS 16, and your real runtime version on iOS 17+) so WhatsApp never crashes trying to call newer system APIs or flips your front camera upside down on video calls. Only what WhatsApp reports to its servers (`WASystemVersion`, `WASystemVersionFromOSVersion`, `WAPBClientPayload_UserAgent`, `kern.osversion`, `SystemVersion.plist` build, and telemetry) is automatically spoofed to the latest patched iOS version and build for your device model:

- iPhone 6s / 7 / SE 1 / iPod touch 7 (`iPhone8,*`, `iPhone9,*`, `iPod9,*`, `iPad5,*`) -> spoofed to WhatsApp as `iOS 15.8.8` (`19H422`)
- iPhone 8 / X / iPad 5 / iPad Pro 1st gen (`iPhone10,*`, `iPad6,*`) -> spoofed to WhatsApp as `iOS 16.7.16` (`20H392`)
- iPad 6 / iPad Pro 2nd gen (`iPad7,1` to `iPad7,6`) -> spoofed to WhatsApp as `iPadOS 17.7.10` (`21H450`)
- iPhone XS / XR / iPad 7 (`iPhone11,*`, `iPad7,11`, `iPad7,12`) -> spoofed to WhatsApp as `iOS 18.7.12` (`22H390`)
- iPhone 11 / 12 / 13 / 14 / 15+ series & newer iPads (`iPhone12,*`+, `iPad8,*`+) -> spoofed to WhatsApp as `iOS 27.2.1` (`24B156`)

<p align="center">
  <img src="screenshots/firmware-spoofing.jpg" alt="WAImmortal Firmware Spoofing Settings" width="320">
</p>

## Install

Back up your chats first, then install the `.deb` in Sileo or Filza and restart WhatsApp.

- **Opening Settings (Full):** open WhatsApp **Settings** and tap the green shield icon (top-left) or the **WAImmortal Settings** button at the bottom, or shake your iPhone anywhere in WhatsApp.
- **Lite:** no settings menu, runs automatically after restarting WhatsApp.

## Troubleshooting

- **Still seeing `"Update your phone's software to log back in"` or blocked before OTP:** Check **Choicy** or **RootHide Manager** and make sure tweak injection is not disabled or blacklisted for WhatsApp. With **Full** installed, you can shake your phone right on the login screen to verify **WAImmortal Settings** opens.
- **RootHide / Relaxin jailbreaks:** Convert the `.deb` with **RootHide Patcher** before installing in Sileo, and ensure WhatsApp is not on the RootHide blacklist.
- **Using alongside other WhatsApp tweaks:** Install **WAImmortal Lite** instead of **Full** so you get the OS/expiry bypass without conflicting with other tweaks' privacy or UI hooks.

## Building

Requires [Theos](https://theos.dev/). Run inside either the Full (`WAImmortal`) or Lite (`WAImmortal_Lite`) directory:

```bash
make package FINALPACKAGE=1
# Or for standalone TrollStore / jailed dylibs:
./build_standalone.sh
```

## Donations

If WAImmortal keeps WhatsApp working on your jailbreak and you'd like to help keep it maintained:

<a href="https://buymeacoffee.com/turkbro" target="_blank"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" height="41"></a>
