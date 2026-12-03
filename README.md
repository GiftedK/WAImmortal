# WAImmortal

Rootless iOS tweak for WhatsApp that bypasses the iOS 15/16 deprecation cutoff, unpatched iOS 17/18 security build blocks, expiration checks, and the "iOS update required / Update your software to protect your account" warning.

Works on rootless jailbreaks with ElleKit (Dopamine iOS 15.0 to 16.6.1, Relaxin / RootHide iOS 17.0+, palera1n rootless, NathanLR) and jailed TrollStore injection on `arm64` and `arm64e`, targeting both **WhatsApp Messenger** and **WhatsApp Business**.

<p align="center">
  <a href="https://buymeacoffee.com/turkbro" target="_blank"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" height="41"></a>
</p>

## Editions

Grab the prebuilt `.deb` (rootless jailbreak) or standalone `*_TrollStore.dylib` (for TrollFools injection into an installed app, or `cyan` injection into a decrypted IPA) from the [Releases](https://github.com/teebee1337/WAImmortal/releases) page. Both `.deb` packages conflict with each other, so Sileo will swap them cleanly if you switch.

- **WAImmortal Lite** (`com.turkbro.waimmortal.lite`): just the OS/build spoof, expiry bypass, and update banner/alert suppression. No UI changes, no settings menu.
- **WAImmortal** (`com.turkbro.waimmortal`): everything in Lite plus in-app settings (`WhatsApp Settings -> WAImmortal Settings`, or shake to open):
  - Anti-View-Once, Ghost Status, Freeze Last Seen, Hide Typing, No Blue Mic on voice notes
  - Manual Blue Ticks (sends read receipts only when you reply) and Anti-Revoke
  - Call Confirm, Unlimited Pinned Chats, Forward Limit Bypass
  - Status Downloader (saves original media files), Voice Note Exporter, Biometric Chat Lock (Face ID / Touch ID)
  - Hide Meta AI floating button, hide Channels/Communities tabs, move or hide Archived chats, optional Shake to Open settings

## How the spoof works

WAImmortal works on rootless-jailbroken iPhones and iPads running iOS/iPadOS 15.0 to 18.x, as well as TrollStore devices on iOS 15.0 to 16.6.1, 16.7 RC, and 17.0. You do not need to be on the iOS versions listed below.

UIKit, Foundation, `kern.osproductversion`, and `@available` checks stay untouched on your actual installed iOS version (including minor and patch numbers), so WhatsApp does not crash trying to call newer system APIs. On iOS 15/16, a targeted workaround on `WAABProperties` keeps the pre-iOS 17 video-call camera pipeline enabled so the front camera does not flip upside down.

Only what WhatsApp reports to its servers (`WASystemVersion`, `WASystemVersionFromOSVersion`, HTTP and protobuf User-Agent strings, `kern.osversion`, and `SystemVersion.plist` `ProductBuildVersion`) is spoofed to the latest Apple-patched iOS version and build for your hardware:

- iPhone 6s / 7 / SE 1 / iPod touch 7 (`iPhone8,*`, `iPhone9,*`, `iPod9,*`, `iPad5,*`) -> `iOS 15.8.8` (`19H422`)
- iPhone 8 / X / iPad 5 / iPad Pro 1st gen (`iPhone10,*`, `iPad6,*`) -> `iOS 16.7.16` (`20H392`)
- iPad 6 / iPad Pro 2nd gen (`iPad7,1` to `iPad7,6`) -> `iPadOS 17.7.10` (`21H450`)
- iPhone XS / XR / iPad 7 (`iPhone11,*`, `iPad7,11`, `iPad7,12`) -> `iOS 18.7.12` (`22H390`)
- iPhone 11 / 12 / 13 / 14 / 15+ series & newer iPads (`iPhone12,*`+, `iPad8,*`+) -> `iOS 27.2.1` (`24B156`)

<p align="center">
  <img src="screenshots/firmware-spoofing.jpg" alt="WAImmortal Firmware Spoofing Settings" width="320">
</p>

## Install

Back up your chats first, then install the `.deb` in Sileo or Filza and restart WhatsApp.

- **Opening Settings (Full):** open WhatsApp **Settings** and tap the green shield icon (top-left) or the **WAImmortal Settings** button at the bottom, or shake your iPhone anywhere in WhatsApp.
- **Lite:** no settings menu, runs automatically after restarting WhatsApp.
- **Jailed TrollStore:** inject `WAImmortal_TrollStore.dylib` (Full) or `WAImmortalLite_TrollStore.dylib` (Lite) with TrollFools or `cyan`.

## Troubleshooting

- **Temporarily disabling WAImmortal without uninstalling:** create an empty file named `WAImmortal.disabled` inside the app data container's `Documents` folder using Filza or a file manager, then quit and reopen WhatsApp. Delete the file and relaunch to re-enable it. Full and Lite use the same marker; WhatsApp Business has its own data container.
- **Still seeing `"Update your phone's software to log back in"` or blocked before OTP:** check **Choicy** or **RootHide Manager** and make sure tweak injection is not disabled or blacklisted for WhatsApp / WhatsApp Business. With **Full** installed, you can shake your phone right on the login screen to verify **WAImmortal Settings** opens.
- **RootHide / Relaxin jailbreaks:** convert the `.deb` with **RootHide Patcher** before installing in Sileo, and make sure WhatsApp is not on the RootHide blacklist.
- **Using alongside other WhatsApp tweaks:** install **WAImmortal Lite** instead of **Full** so you get the OS/expiry bypass without conflicting with other tweaks' privacy or UI hooks.

## Building

Requires [Theos](https://theos.dev/). Run inside either `WAImmortal` (Full) or `WAImmortal_Lite` (Lite):

```bash
make package FINALPACKAGE=1
# Or for standalone TrollStore / jailed dylibs:
./build_standalone.sh
```
