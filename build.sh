#!/bin/bash

# Copyright (C) 2026 Julian Xhokaxhiu
# This file is part of SummonKit and is distributed under the GPLv3 or later.

set -eo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
RUNTIME_VERSION="4.9.1"
RUNTIME_SHA256="edadb16265bd07547b6c470a86d3b1f6b9c7c9f7c046417e2c91dcf97bb0f3ed"
RUNTIME_URL="https://github.com/dappermint/winecx-gptk/releases/download/runtime-v${RUNTIME_VERSION}/Libraries.tar.gz"
RUNTIME_ARCHIVE="$SCRIPT_DIR/.cache/downloads/winecx-gptk-${RUNTIME_VERSION}.tar.gz"
EMOJI_REVISION="b979dba422e445492b0eb9951ac52ee0b4d648c3"
EMOJI_BASE="https://raw.githubusercontent.com/google/fonts/${EMOJI_REVISION}/ofl/notoemoji"
APP_VERSION="${_APP_VERSION:-0.0.0}"
BUILD_VERSION="${_BUILD_VERSION:-$(date +%s)}"
BUILD_CONFIGURATION="${_BUILD_CONFIGURATION:-release}"
DIST="$(pwd)/dist"
SIGN_IDENTITY=""
SKIP_RESOLVE=0
CLEAN_SWIFT_BUILD=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --dist)
      DIST="${2:-}"
      [ -n "$DIST" ] || { echo "ERROR: --dist requires a path" >&2; exit 1; }
      shift 2 ;;
    --sign)
      SIGN_IDENTITY="${2:-}"
      [ -n "$SIGN_IDENTITY" ] || { echo "ERROR: --sign requires an identity" >&2; exit 1; }
      shift 2 ;;
    --configuration)
      BUILD_CONFIGURATION="${2:-}"
      shift 2 ;;
    --skip-resolve)
      SKIP_RESOLVE=1
      shift ;;
    --clean-swift-build)
      CLEAN_SWIFT_BUILD=1
      shift ;;
    *)
      echo "ERROR: Unknown argument: $1" >&2
      exit 1 ;;
  esac
done

if [ "$BUILD_CONFIGURATION" != "release" ] && [ "$BUILD_CONFIGURATION" != "debug" ]; then
  echo "ERROR: --configuration must be either 'release' or 'debug'" >&2
  exit 1
fi

mkdir -p "$DIST"
DIST=$(cd "$DIST" && pwd)
APP="$DIST/SummonKit.app"
CONTENTS="$APP/Contents"
mkdir -p "$(dirname "$RUNTIME_ARCHIVE")"
if [ ! -f "$RUNTIME_ARCHIVE" ] || ! printf '%s  %s\n' "$RUNTIME_SHA256" "$RUNTIME_ARCHIVE" | shasum -a 256 -c - >/dev/null 2>&1; then
  echo "→ Downloading winecx-gptk runtime $RUNTIME_VERSION..."
  DOWNLOAD=$(mktemp "${RUNTIME_ARCHIVE}.XXXXXX")
  trap 'rm -f "$DOWNLOAD"' EXIT
  curl -fL --retry 3 -o "$DOWNLOAD" "$RUNTIME_URL"
  printf '%s  %s\n' "$RUNTIME_SHA256" "$DOWNLOAD" | shasum -a 256 -c -
  mv -f "$DOWNLOAD" "$RUNTIME_ARCHIVE"
  trap - EXIT
fi

echo "→ Assembling SummonKit.app..."
rm -rf "$APP"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources" "$CONTENTS/Frameworks"
tar -xzf "$RUNTIME_ARCHIVE" -C "$CONTENTS/Resources"
mkdir -p "$CONTENTS/Resources/Fonts"
for item in font license; do
  if [ "$item" = font ]; then
    url="$EMOJI_BASE/NotoEmoji%5Bwght%5D.ttf"
    target="$CONTENTS/Resources/Fonts/NotoEmoji.ttf"
    hash="de6c18832938afc99caf132b39d6a30a19bac7f2e812e28db2535b4608d27551"
  else
    url="$EMOJI_BASE/OFL.txt"
    target="$CONTENTS/Resources/Fonts/OFL-NotoEmoji.txt"
    hash="500bb1ccf43df7bbb522112f9133a52b16e1c35e809632f5d8609b179152de5b"
  fi
  curl -fL --retry 3 -o "$target" "$url"
  printf '%s  %s\n' "$hash" "$target" | shasum -a 256 -c -
done
RUNTIME="$CONTENTS/Resources/Libraries"
for path in Wine/bin/wine Wine/bin/wineserver Wine/lib/libMoltenVK.dylib \
            DXMT/x64/d3d11.dll DXMT/x32/d3d11.dll WhiskyWineVersion.plist; do
  if [ ! -f "$RUNTIME/$path" ]; then
    echo "ERROR: Runtime archive is missing $path" >&2
    exit 1
  fi
done

cd "$SCRIPT_DIR"
if [ "$SKIP_RESOLVE" -eq 0 ]; then
  swift package resolve
fi

ARM64_BUILD_PATH="$SCRIPT_DIR/.build-arm64"
if [ "$CLEAN_SWIFT_BUILD" -eq 1 ]; then
  rm -rf "$ARM64_BUILD_PATH"
fi
swift build -c "$BUILD_CONFIGURATION" --arch arm64 --build-path "$ARM64_BUILD_PATH"
cp "$ARM64_BUILD_PATH/$BUILD_CONFIGURATION/SummonKit" "$CONTENTS/MacOS/SummonKit"
install_name_tool -add_rpath "@executable_path/../Frameworks" "$CONTENTS/MacOS/SummonKit"

SPARKLE_FWK=$(find "$SCRIPT_DIR/.build/artifacts" -name "Sparkle.framework" -print -quit)
if [ -z "$SPARKLE_FWK" ]; then
  echo "ERROR: Sparkle.framework not found in SPM artifacts under .build/artifacts/" >&2
  exit 1
fi
cp -R "$SPARKLE_FWK" "$CONTENTS/Frameworks/"
cp "$SCRIPT_DIR/misc/Info.plist" "$CONTENTS/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_VERSION" "$CONTENTS/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $APP_VERSION" "$CONTENTS/Info.plist"
cp "$SCRIPT_DIR/misc/app.icns" "$CONTENTS/Resources/AppIcon.icns"
xattr -cr "$APP"

IDENTITY="${SIGN_IDENTITY:--}"
echo "→ Signing with: $IDENTITY"
find "$RUNTIME/Wine/lib" -type f -name '*.dylib' -print | while IFS= read -r lib; do
  codesign --force --sign "$IDENTITY" --entitlements "$SCRIPT_DIR/misc/entitlements.plist" "$lib"
done
for bin in "$RUNTIME/Wine/bin/wineserver" "$RUNTIME/Wine/lib/wine/x86_64-unix/wine"; do
  codesign --force --sign "$IDENTITY" --entitlements "$SCRIPT_DIR/misc/entitlements.plist" "$bin"
done
find "$CONTENTS/Frameworks/Sparkle.framework" \( -name '*.xpc' -o -name '*.app' \) -print | while IFS= read -r item; do
  codesign --force --sign "$IDENTITY" --options runtime "$item"
done
codesign --force --sign "$IDENTITY" --options runtime \
  "$CONTENTS/Frameworks/Sparkle.framework/Versions/Current/Sparkle"
if [ -n "$SIGN_IDENTITY" ]; then
  codesign --force --options runtime --entitlements "$SCRIPT_DIR/misc/entitlements.plist" --sign "$IDENTITY" "$APP"
else
  codesign --force --entitlements "$SCRIPT_DIR/misc/entitlements.plist" --sign - "$APP"
fi

echo "✓ Build complete: $APP"
echo "  Runtime: winecx-gptk $RUNTIME_VERSION"
if [ -n "${GITHUB_ENV:-}" ]; then
  echo "_RUNTIME_VERSION=${RUNTIME_VERSION}" >> "$GITHUB_ENV"
fi
