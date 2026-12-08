#!/usr/bin/env bash
# Builds and launches "Loupe Demo": a fully isolated copy of the app.
#  • own bundle id and preferences domain
#  • API keys kept in memory only (Keychain is never touched)
#  • mock model that streams canned answers (no network, no cost)
#  • synthetic capture image (no Screen Recording permission requested)
#  • nothing is installed; quit it from its menu bar icon
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
"$ROOT/scripts/build-app.sh" --demo
pkill -f "Loupe Demo.app/Contents/MacOS/Loupe" 2>/dev/null || true
open "$ROOT/build/Loupe Demo.app"
