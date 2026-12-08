#!/usr/bin/env bash
# Assembles and signs Loupe.app (or "Loupe Demo.app" with --demo) in build/.
#
#   scripts/build-app.sh                 # release, ad-hoc signed
#   scripts/build-app.sh --demo          # isolated demo build
#   LOUPE_SIGN_IDENTITY="Loupe Dev" scripts/build-app.sh   # sign with your own cert
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEMO=0
for arg in "$@"; do
  case "$arg" in
    --demo) DEMO=1 ;;
    *) echo "Unknown option: $arg" >&2; exit 2 ;;
  esac
done

CONFIG=release "$ROOT/scripts/build.sh"

NAME="Loupe"; BUNDLE_ID="io.github.loupe.Loupe"
if [[ $DEMO == 1 ]]; then NAME="Loupe Demo"; BUNDLE_ID="io.github.loupe.Loupe.demo"; fi

APP="$ROOT/build/$NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$ROOT/build/release/bin/Loupe" "$APP/Contents/MacOS/Loupe"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

PLIST="$APP/Contents/Info.plist"
cp "$ROOT/Resources/Info.plist" "$PLIST"
plutil -replace CFBundleIdentifier -string "$BUNDLE_ID" "$PLIST"
plutil -replace CFBundleName -string "$NAME" "$PLIST"
plutil -replace CFBundleDisplayName -string "$NAME" "$PLIST"
plutil -replace LoupeDemoMode -bool "$([[ $DEMO == 1 ]] && echo YES || echo NO)" "$PLIST"

# Finder/quarantine extended attributes break codesign ("detritus").
xattr -cr "$APP"

IDENTITY="${LOUPE_SIGN_IDENTITY:--}"   # "-" = ad-hoc
codesign --force --deep --sign "$IDENTITY" "$APP"
codesign --verify --strict "$APP"
echo "✓ $APP (signed: $IDENTITY)"
