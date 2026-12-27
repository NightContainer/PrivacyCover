#!/usr/bin/env bash
# Needs Linux with clang and lld. VERSION replaces the version in Info.plist.
set -euo pipefail
cd "$(dirname "$0")"

# The newest iOS SDK that Theos has. For newer APIs or Swift, build on a macOS runner with xcrun.
SDK=sdk/iPhoneOS16.5.sdk
if [ ! -d "$SDK" ]; then
  mkdir -p sdk
  curl -fsSL -o sdk/sdk.tar.xz https://github.com/theos/sdks/releases/download/master-146e41f/iPhoneOS16.5.sdk.tar.xz
  echo "5e0fd3f01266cce4ce012d4a99b38eb56578fca40d09edc81cd83dee958202fb  sdk/sdk.tar.xz" | sha256sum -c --quiet
  tar -xJf sdk/sdk.tar.xz -C sdk
fi

NAME="$(sed -n '/CFBundleExecutable</{n;s|.*<string>\(.*\)</string>.*|\1|p}' Info.plist)"
FRAMEWORK="out/$NAME.framework"

rm -rf out
mkdir -p "$FRAMEWORK"

clang -target arm64-apple-ios15.0 -isysroot "$SDK" -Os -Wall -std=gnu17 -fobjc-arc -fmodules \
  -dynamiclib -fuse-ld=lld -install_name "@rpath/$NAME.framework/$NAME" -o "$FRAMEWORK/$NAME" Sources/*.m \
  -Xlinker -dead_strip -Xlinker -x -Xlinker -adhoc_codesign

cp Info.plist Icon.png "$FRAMEWORK/"
if [ -n "${VERSION:-}" ]; then
  sed -i "/CFBundleShortVersionString<\|CFBundleVersion</{n;s|>.*<|>$VERSION<|}" "$FRAMEWORK/Info.plist"
fi

(cd out && zip -qrX "$NAME.framework.zip" "$NAME.framework")
echo "out/$NAME.framework.zip"
