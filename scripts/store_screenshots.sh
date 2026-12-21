#!/bin/bash
# Captures d'écran de la fiche App Store, dans ios/AppStore/screenshots/.
# Crée un simulateur par format, y joue le parcours StoreScreenshots, puis le supprime.
#
# Usage : scripts/store_screenshots.sh [dossier]   (ex. iphone-6.3 ; sans argument, tous les formats)
set -euo pipefail
cd "$(dirname "$0")/../ios"
OUT="$PWD/AppStore/screenshots"

capture() { # <dossier> <type de simulateur>
  local dir="$OUT/$1"
  SIM=$(xcrun simctl create "combien-il-reste-captures-$1" "$2")
  xcrun simctl boot "$SIM"
  xcrun simctl bootstatus "$SIM" >/dev/null
  xcrun simctl status_bar "$SIM" override --time "9:41" --batteryState charged --batteryLevel 100 \
    --wifiBars 3 --cellularBars 4 --dataNetwork wifi
  rm -rf "$dir"
  TEST_RUNNER_SCREENSHOT_DIR="$dir" xcodebuild -project CombienIlReste.xcodeproj -scheme CombienIlReste \
    -destination "id=$SIM" -derivedDataPath build \
    -only-testing:CombienIlResteUITests/StoreScreenshots -quiet test
  xcrun simctl shutdown "$SIM" >/dev/null 2>&1 || true
  xcrun simctl delete "$SIM"
  SIM=""
  echo "✓ $1 : $(ls "$dir" | wc -l | tr -d ' ') captures"
}

SIM=""
trap '[ -z "$SIM" ] || { xcrun simctl shutdown "$SIM"; xcrun simctl delete "$SIM"; } >/dev/null 2>&1 || true' EXIT
xcodegen >/dev/null
ONLY="${1:-}"
run() { [ -n "$ONLY" ] && [ "$ONLY" != "$1" ] || capture "$@"; }
run iphone-6.9 "iPhone 17 Pro Max"
run iphone-6.3 "iPhone 17 Pro"
run ipad-13 "iPad Pro 13-inch (M5)"
