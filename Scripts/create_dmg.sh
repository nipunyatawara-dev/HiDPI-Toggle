#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
source "$ROOT/version.env"
APP_NAME=${APP_NAME:-HiDPIToggle}
APP="$ROOT/$APP_NAME.app"
DMG_NAME="${APP_NAME}-v${MARKETING_VERSION%.0}.dmg"
DMGBUILD=${DMGBUILD:-dmgbuild}

if ! command -v "$DMGBUILD" >/dev/null; then
  echo 'Install dmgbuild 2.0.0 first. See the DMG section in README.md.' >&2
  exit 1
fi

# Rebuild so the disk image always contains the current source and bundle version.
ARCHES=arm64 APP_NAME="$APP_NAME" "$ROOT/Scripts/package_app.sh" "${1:-release}"
codesign --verify --strict "$APP"
[[ "$(lipo -archs "$APP/Contents/MacOS/$APP_NAME")" == arm64 ]] || {
  echo "Expected an Apple Silicon app." >&2
  exit 1
}

mkdir -p "$ROOT/dist"
STAGING=$(mktemp -d "$ROOT/dist/installer.XXXXXX")
trap 'rm -rf "$STAGING"' EXIT
"$DMGBUILD" -s Scripts/DMG/settings.py -D "app=$APP" "$APP_NAME" "$STAGING/$DMG_NAME"
hdiutil verify "$STAGING/$DMG_NAME"
mv "$STAGING/$DMG_NAME" "$ROOT/dist/$DMG_NAME"
echo "Created $ROOT/dist/$DMG_NAME"
