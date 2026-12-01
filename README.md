# WAImmortal

Rootless iOS tweak for WhatsApp that bypasses the iOS 15/16 deprecation cutoff, expiration checks, and the "iOS update required / Update your software to protect your account" warning.

Works on rootless jailbreaks with ElleKit (Dopamine iOS 15.0 to 16.6.1, palera1n rootless, NathanLR) on `arm64` and `arm64e`, targeting WhatsApp and WhatsApp Business.

## Editions

Grab the prebuilt `.deb` (rootless jailbreak) or standalone `*_TrollStore.dylib` (for TrollFools / `cyan` injection into your own decrypted app) from the [Releases](https://github.com/teebee1337/WAImmortal/releases) page. Both `.deb` packages conflict with each other, so Sileo will swap them cleanly if you switch.

- **WAImmortal Lite** (`com.turkbro.waimmortal.lite`): just the OS/build spoofing, expiry bypass, and update banner/alert suppression. No UI changes, no settings menu.
- **WAImmortal** (`com.turkbro.waimmortal`): everything in Lite plus in-app settings (`WhatsApp Settings -> WAImmortal Settings`, or shake to open):
  - Anti-View-Once, Ghost Status, Freeze Last Seen, Hide Typing, No Blue Mic on voice notes
  - Manual Blue Ticks (sends read receipts only when you reply) and Anti-Revoke
  - Call Confirm, Unlimited Pinned Chats, Forward Limit Bypass
  - Status Downloader, Voice Note Exporter, Face ID Chat Lock
  - Hide Meta AI floating button, hide Channels/Communities tabs, move or hide Archived chats

## How the spoof works

This works on any rootless-jailbroken iPhone running iOS 15.0 to 16.7.x (including iPhone 11, 12, 13, 13 Pro, and 14 on iOS 15.x/16.x). You do not need to be on the versions listed below.

UIKit and `@available` checks stay on your real major iOS branch (`15.8.8` on iOS 15, `16.7.16` on iOS 16) so WhatsApp does not crash trying to call newer system APIs. Only what WhatsApp reports to its servers (`WASystemVersion`, `kern.osversion`, `SystemVersion.plist` build, and telemetry) is automatically spoofed to the latest patched iOS version and build for your device model:

- iPhone 6s / 7 / SE 1 / iPod touch 7 (`iPhone8,*`, `iPhone9,*`, `iPod9,*`, `iPad5,*`) -> spoofed to WhatsApp as `iOS 15.8.8` (`19H422`)
- iPhone 8 / X / iPad 5 (`iPhone10,*`, `iPad6,11`, `iPad6,12`) -> spoofed to WhatsApp as `iOS 16.7.16` (`20H392`)
- iPhone XS / XR (`iPhone11,*`) -> spoofed to WhatsApp as `iOS 18.7.12` (`22H390`)
- iPhone 11 / 12 / 13 / 14 series (`iPhone12,*`+) -> spoofed to WhatsApp as `iOS 27.2.1` (`24B156`)

<p>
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
