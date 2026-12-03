#!/bin/bash
set -euo pipefail

THEOS_DIR="${THEOS:-$HOME/theos}"
TOOLCHAIN="$THEOS_DIR/toolchain/linux/iphone/bin"
if [ ! -d "$TOOLCHAIN" ]; then
    TOOLCHAIN="$(dirname "$(ls "$THEOS_DIR"/toolchain/*/iphone/bin/clang 2>/dev/null | head -n 1)")"
fi
SDK="${THEOS_SDK:-$(ls -d "$THEOS_DIR"/sdks/iPhoneOS*.sdk | sort -V | tail -n 1)}"
LOGOS="$THEOS_DIR/bin/logos.pl"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
OUT_DIR="$SCRIPT_DIR/build"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

mkdir -p "$OUT_DIR"

"$LOGOS" "$SCRIPT_DIR/Tweak.x" | sed '/CydiaSubstrate/d' > "$TMP_DIR/Tweak.m"

COMMON_FLAGS=(
    -isysroot "$SDK"
    -shared
    -fobjc-arc
    -O2
    -DWAIMMORTAL_JAILED=1
    -I"$SCRIPT_DIR/jailed_include"
    -I"$SCRIPT_DIR"
    -Wno-deprecated-declarations
    -Wno-unused-function
    -framework Foundation
    -framework CoreFoundation
    -framework CoreData
    -framework UIKit
    -framework CoreGraphics
    -framework QuartzCore
    -framework Photos
    -framework AudioToolbox
    -framework LocalAuthentication
    -lobjc
    -install_name @rpath/WAImmortal.dylib
)

echo "Compiling WAImmortal (Full) arm64..."
"$TOOLCHAIN/clang" -target arm64-apple-ios15.0 "${COMMON_FLAGS[@]}" \
    "$TMP_DIR/Tweak.m" "$SCRIPT_DIR/Settings.m" "$SCRIPT_DIR/JailedHook.m" \
    -o "$TMP_DIR/WAImmortal_arm64.dylib"

echo "Compiling WAImmortal (Full) arm64e..."
"$TOOLCHAIN/clang" -target arm64e-apple-ios15.0 "${COMMON_FLAGS[@]}" \
    "$TMP_DIR/Tweak.m" "$SCRIPT_DIR/Settings.m" "$SCRIPT_DIR/JailedHook.m" \
    -o "$TMP_DIR/WAImmortal_arm64e.dylib"

echo "Creating universal & thin arm64 dylibs & ad-hoc signing..."
cp -f "$TMP_DIR/WAImmortal_arm64.dylib" "$OUT_DIR/WAImmortal_arm64.dylib"
ldid -S "$OUT_DIR/WAImmortal_arm64.dylib"
"$TOOLCHAIN/lipo" -create "$TMP_DIR/WAImmortal_arm64.dylib" "$TMP_DIR/WAImmortal_arm64e.dylib" \
    -output "$OUT_DIR/WAImmortal.dylib"
ldid -S "$OUT_DIR/WAImmortal.dylib"

echo "Verifying linkage..."
"$TOOLCHAIN/otool" -L "$OUT_DIR/WAImmortal.dylib"
ls -lh "$OUT_DIR/WAImmortal.dylib"
