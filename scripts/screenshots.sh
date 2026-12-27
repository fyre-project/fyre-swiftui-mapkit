#!/usr/bin/env bash
# Takes the pictures of the README again. They show the pages in Example/Sources/ExamplePages/Pages, as the example app draws them.
#
#   ./scripts/screenshots.sh                 Build the app, and take all pictures
#   ./scripts/screenshots.sh build           Only build the app for all simulators
#   ./scripts/screenshots.sh take iphone     Take the pictures of one device: iphone, ipad, tv, watch or vision
#   ./scripts/screenshots.sh mac             Show a small window on this Mac for five seconds, and take its pictures
#
# Every device is a simulator of its own, "Fyre pictures …", without a window. The script makes it if it is not there. The Mac is not one of "all pictures",
# because its window is visible: the system draws nothing of a hidden one, and what the tests draw of it has no balloons.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

BUNDLE="$(sed -n 's/.*PRODUCT_BUNDLE_IDENTIFIER: //p' Example/project.yml | head -1)"
# The first page has a picture from every device, and the others only from an iPhone.
PAGES=(delivery walk)
DERIVED_DATA="${DERIVED_DATA:-.build/example}"
PRODUCTS="$DERIVED_DATA/Build/Products"
# How long an app may need until everything has loaded. The simulator of an Apple Vision Pro is slow.
SECONDS_TO_LOAD="${SECONDS_TO_LOAD:-20}"

build() {
  local system scheme
  for system in iOS tvOS visionOS watchOS; do
    scheme=Example
    [[ "$system" != watchOS ]] || scheme=ExampleWatch
    xcodebuild -quiet -project Example/Example.xcodeproj -scheme "$scheme" -configuration Release \
      -destination "generic/platform=$system Simulator" -derivedDataPath "$DERIVED_DATA" ARCHS="$(uname -m)" build
  done
}

# Prints the simulator with this name, and makes it first if there is none.
simulator() {
  local name="$1" type="$2" system="$3" udid runtime
  udid="$(xcrun simctl list devices available | sed -n "s/^ *$name (\([0-9A-F-]*\)).*/\1/p" | head -1)"
  if [[ -z "$udid" ]]; then
    runtime="$(xcrun simctl list runtimes available | sed -n "s/^$system .* - \(com.apple.*\)$/\1/p" | tail -1)"
    udid="$(xcrun simctl create "$name" "$type" "$runtime")"
  fi
  echo "$udid"
}

# Saves the picture $1 as docs/images/$2.jpg, not wider or higher than $3 pixels.
save() {
  mkdir -p docs/images
  sips -s format jpeg -s formatOptions 82 -Z "$3" "$1" --out "docs/images/$2.jpg" > /dev/null
}

# Prints the time zone in which it is 9:41 in the minute $1, counted from 1970.
nine_forty_one() {
  local offset=$((9 * 60 + 41 - $1 % 1440)) sign=+
  ((offset > -720)) || offset=$((offset + 1440))
  ((offset <= 720)) || offset=$((offset - 1440))
  ((offset >= 0)) || { sign=-; offset=$((-offset)); }
  printf 'GMT%s%02d%02d' "$sign" $((offset / 60)) $((offset % 60))
}

take() {
  local device="$1" udid app looks=(light) size=1200 seconds="$SECONDS_TO_LOAD" minute=0 name look picture bundle="$BUNDLE"
  work="$(mktemp -d)"
  trap 'rm -rf "$work"' EXIT
  case "$device" in
    iphone) udid="$(simulator "Fyre pictures iPhone" "iPhone 18 Pro" iOS)" app="$PRODUCTS/Release-iphonesimulator/Example.app" looks=(light dark) ;;
    ipad) udid="$(simulator "Fyre pictures iPad" "iPad Pro 11-inch (M5)" iOS)" app="$PRODUCTS/Release-iphonesimulator/Example.app" ;;
    tv) udid="$(simulator "Fyre pictures TV" "Apple TV 4K (4th generation)" tvOS)" app="$PRODUCTS/Release-appletvsimulator/Example.app" ;;
    vision) udid="$(simulator "Fyre pictures Vision" "Apple Vision Pro" visionOS)" app="$PRODUCTS/Release-xrsimulator/Example.app" seconds=$((SECONDS_TO_LOAD * 3)) ;;
    watch) udid="$(simulator "Fyre pictures Watch" "Apple Watch Series 12 (46mm)" watchOS)" app="$PRODUCTS/Release-watchsimulator/ExampleWatch.app" size=500 bundle="$BUNDLE.watch" ;;
    *) echo "There is no device '$device'." >&2; exit 1 ;;
  esac
  picture="$work/picture.png"
  # An Apple Watch has no status bar that simctl knows. So its simulator starts in a time zone in which it is 9:41 soon, and the picture waits for that.
  if [[ "$device" == watch ]]; then
    minute=$(($(date +%s) / 60 + 4))
    SIMCTL_CHILD_TZ="$(nine_forty_one "$minute")" xcrun simctl boot "$udid"
  fi
  xcrun simctl bootstatus "$udid" -b > /dev/null
  trap 'rm -rf "$work"; xcrun simctl shutdown "'"$udid"'" 2> /dev/null || true' EXIT
  # Not every system has a status bar, or a dark mode that can be chosen.
  xcrun simctl status_bar "$udid" override --time 9:41 --batteryState discharging --batteryLevel 100 --wifiBars 3 --cellularBars 4 2> /dev/null || true
  xcrun simctl install "$udid" "$app"
  [[ "$device" == iphone ]] || PAGES=("${PAGES[0]}")
  for name in "${PAGES[@]}"; do
    for look in "${looks[@]}"; do
      xcrun simctl ui "$udid" appearance "$look" 2> /dev/null || true
      xcrun simctl launch --terminate-running-process "$udid" "$bundle" -page "$name" > /dev/null
      sleep "$seconds"
      while (($(date +%s) / 60 < minute)); do sleep 1; done
      xcrun simctl io "$udid" screenshot "$picture" 2> /dev/null
      save "$picture" "$name-$device$([[ "$look" != dark ]] || echo -dark)" "$size"
    done
  done
}

mac() {
  work="$(mktemp -d)"
  trap 'rm -rf "$work"' EXIT
  FYRE_WINDOW=visible FYRE_PICTURES="$work" swift test --filter PictureTests
  save "$work/${PAGES[0]}-4.png" "${PAGES[0]}-mac" 1200
  save "$work/${PAGES[0]}-dark-4.png" "${PAGES[0]}-mac-dark" 1200
}

case "${1:-all}" in
  build) build ;;
  take) take "$2" ;;
  mac) mac ;;
  all)
    build
    for device in iphone ipad tv watch vision; do "$0" take "$device"; done ;;
  *) sed -n '2,8p' "$0"; exit 1 ;;
esac
