#!/bin/bash
# Captures d'écran de la fiche App Store, dans ios/AppStore/screenshots/.
# Crée un simulateur par format, y joue le parcours StoreScreenshots, puis le supprime.
#
# Usage : scripts/store_screenshots.sh [dossier]   (ex. iphone-6.3 ; sans argument, tous les formats)
# SORTIE=/tmp/essai scripts/store_screenshots.sh iphone-6.9 : essai, sans toucher aux captures versionnées.
set -euo pipefail
cd "$(dirname "$0")/../ios"
OUT="${SORTIE:-$PWD/AppStore/screenshots}"

capture() ( # <dossier> <type de simulateur>
  dir="$OUT/$1"
  SIM=$(xcrun simctl create "combien-il-reste-captures-$1" "$2" 2>/dev/null)
  trap 'xcrun simctl shutdown "$SIM" >/dev/null 2>&1 || true; xcrun simctl delete "$SIM"' EXIT
  xcrun simctl boot "$SIM"
  xcrun simctl bootstatus "$SIM" >/dev/null
  xcrun simctl status_bar "$SIM" override --time "9:41" --batteryState charged --batteryLevel 100 \
    --wifiBars 3 --cellularBars 4 --dataNetwork wifi
  rm -rf "$dir" "build/captures-$1.xcresult"
  TEST_RUNNER_SCREENSHOT_DIR="$dir" xcodebuild -project CombienIlReste.xcodeproj -scheme CombienIlReste \
    -destination "id=$SIM" -derivedDataPath build -resultBundlePath "build/captures-$1.xcresult" \
    -only-testing:CombienIlResteUITests/StoreScreenshots -quiet test-without-building
  echo "✓ $1 : $(ls "$dir" | wc -l | tr -d ' ') captures"
)

xcodegen >/dev/null
xcodebuild -project CombienIlReste.xcodeproj -scheme CombienIlReste \
  -destination "generic/platform=iOS Simulator" -derivedDataPath build -quiet build-for-testing

# Une compilation, puis les formats en parallèle.
ONLY="${1:-}"
PIDS=()
run() { [ -n "$ONLY" ] && [ "$ONLY" != "$1" ] || { capture "$@" & PIDS+=($!); }; }
run iphone-6.9 "iPhone 17 Pro Max"
run iphone-6.3 "iPhone 17 Pro"
run ipad-13 "iPad Pro 13-inch (M5)"
CODE=0
for pid in "${PIDS[@]}"; do wait "$pid" || CODE=1; done
exit $CODE
