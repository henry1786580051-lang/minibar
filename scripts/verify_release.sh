#!/bin/bash
set -euo pipefail

APP_PATH="${1:?Usage: verify_release.sh /path/to/Minibar.app [expected-version]}"
EXPECTED_VERSION="${2:-}"

if [[ ! -d "$APP_PATH" ]]; then
  echo "App not found: $APP_PATH" >&2
  exit 1
fi

codesign --verify --deep --strict --verbose=2 "$APP_PATH"

MAIN_BINARY="$APP_PATH/Contents/MacOS/Minibar"
HELPER_BINARY="$APP_PATH/Contents/Helpers/MinibarAgent"
WIDGET="$APP_PATH/Contents/PlugIns/CodexQuotaWidget.appex"

for path in "$MAIN_BINARY" "$HELPER_BINARY" "$WIDGET"; do
  if [[ ! -e "$path" ]]; then
    echo "Missing bundled component: $path" >&2
    exit 1
  fi
done

ARCHS="$(lipo -archs "$MAIN_BINARY")"
if [[ "$ARCHS" != *arm64* || "$ARCHS" != *x86_64* ]]; then
  echo "Expected a universal binary, got: $ARCHS" >&2
  exit 1
fi

VERSION="$(plutil -extract CFBundleShortVersionString raw "$APP_PATH/Contents/Info.plist")"
if [[ -n "$EXPECTED_VERSION" && "$VERSION" != "$EXPECTED_VERSION" ]]; then
  echo "Version mismatch: expected $EXPECTED_VERSION, got $VERSION" >&2
  exit 1
fi

ENTITLEMENTS="$(codesign -d --entitlements :- "$APP_PATH" 2>/dev/null || true)"
if [[ "$ENTITLEMENTS" == *com.apple.security.get-task-allow* ]]; then
  echo "Release app contains get-task-allow." >&2
  exit 1
fi

if strings "$MAIN_BINARY" "$HELPER_BINARY" | rg -n '/Users/[^/[:space:]]+'; then
  echo "Release binaries contain an absolute user path." >&2
  exit 1
fi

echo "Release verified: Minibar $VERSION ($ARCHS)"
