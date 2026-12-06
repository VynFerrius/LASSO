#!/usr/bin/env bash
# Assembles and signs LASSO.app (or "LASSO Demo.app" with --demo) in build/.
#
#   scripts/build-app.sh                 # release, ad-hoc signed
#   scripts/build-app.sh --demo          # isolated demo build
#   LASSO_SIGN_IDENTITY="LASSO Dev" scripts/build-app.sh   # sign with your own cert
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

NAME="LASSO"; BUNDLE_ID="io.github.lasso.LASSO"
if [[ $DEMO == 1 ]]; then NAME="LASSO Demo"; BUNDLE_ID="io.github.lasso.LASSO.demo"; fi

APP="$ROOT/build/$NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$ROOT/build/release/bin/LASSO" "$APP/Contents/MacOS/LASSO"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

PLIST="$APP/Contents/Info.plist"
cp "$ROOT/Resources/Info.plist" "$PLIST"
plutil -replace CFBundleIdentifier -string "$BUNDLE_ID" "$PLIST"
plutil -replace CFBundleName -string "$NAME" "$PLIST"
plutil -replace CFBundleDisplayName -string "$NAME" "$PLIST"
plutil -replace LassoDemoMode -bool "$([[ $DEMO == 1 ]] && echo YES || echo NO)" "$PLIST"

# Finder/quarantine extended attributes break codesign ("detritus").
xattr -cr "$APP"

IDENTITY="${LASSO_SIGN_IDENTITY:--}"   # "-" = ad-hoc
codesign --force --deep --sign "$IDENTITY" "$APP"
codesign --verify --strict "$APP"
echo "✓ $APP (signed: $IDENTITY)"
