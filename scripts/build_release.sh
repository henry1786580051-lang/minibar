#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:-0.3.1}"

if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Version must use MAJOR.MINOR.PATCH, for example 0.3.1" >&2
  exit 1
fi

# Keep signed build products outside Desktop/iCloud/File Provider folders. Those
# locations may attach Finder metadata that makes codesign reject the bundle.
BUILD_ROOT="${TMPDIR:-/tmp}/minibar-release/v$VERSION"
DERIVED_DATA="$BUILD_ROOT/DerivedData"
STAGING="$BUILD_ROOT/dmg"
PRODUCTS="$DERIVED_DATA/Build/Products/Release"
APP="$PRODUCTS/Minibar.app"
OUTPUT="$ROOT/artifacts/v$VERSION"
DMG="$OUTPUT/Minibar-$VERSION-universal.dmg"
ZIP="$OUTPUT/Minibar-$VERSION-universal.zip"

rm -rf "$BUILD_ROOT" "$OUTPUT"
mkdir -p "$BUILD_ROOT" "$OUTPUT"

"$ROOT/scripts/verify_privacy.sh"

env \
  TMPDIR="${TMPDIR:-/tmp}" \
  CLANG_MODULE_CACHE_PATH="$BUILD_ROOT/clang-cache" \
  SWIFTPM_MODULECACHE_OVERRIDE="$BUILD_ROOT/swiftpm-cache" \
  swift test

xcodebuild \
  -project "$ROOT/Minibar.xcodeproj" \
  -scheme Minibar \
  -configuration Release \
  -derivedDataPath "$DERIVED_DATA" \
  CODE_SIGN_IDENTITY=- \
  CODE_SIGNING_REQUIRED=YES \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
  ENABLE_HARDENED_RUNTIME=YES \
  clean build

"$ROOT/scripts/verify_release.sh" "$APP" "$VERSION"

mkdir -p "$STAGING"
ditto "$APP" "$STAGING/Minibar.app"
ln -s /Applications "$STAGING/Applications"
cp "$ROOT/Distribution/INSTALL.txt" "$STAGING/README.txt"

hdiutil create \
  -volname "Minibar $VERSION" \
  -srcfolder "$STAGING" \
  -ov \
  -format UDZO \
  "$DMG"

ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"

(
  cd "$OUTPUT"
  shasum -a 256 "$(basename "$DMG")" "$(basename "$ZIP")" > SHA256SUMS.txt
)

echo "Release artifacts created in $OUTPUT"
