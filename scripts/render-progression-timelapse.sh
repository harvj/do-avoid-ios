#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

days="${1:-365}"
output="${2:?Usage: ./scripts/render-progression-timelapse.sh 365|750 NEW_OUTPUT_DIRECTORY}"
case "$days" in
    365|750) ;;
    *) echo "Choose 365 or 750 simulated days." >&2; exit 2 ;;
esac
mkdir "$output"
output="$(cd "$output" && pwd)"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/doavoid-timelapse.XXXXXX")"
device=""
cleanup() {
    if [[ -n "$device" ]]; then
        xcrun simctl shutdown "$device" 2>/dev/null || true
        xcrun simctl delete "$device" 2>/dev/null || true
    fi
    rm -rf "$scratch"
}
trap cleanup EXIT

runtime="$(xcrun simctl list runtimes -j | python3 -c '
import json, sys
ios = [r for r in json.load(sys.stdin)["runtimes"] if r["isAvailable"] and ".iOS-" in r["identifier"]]
print(max(ios, key=lambda r: tuple(map(int, r["version"].split("."))))["identifier"])
')"
device="$(xcrun simctl create "DoAvoid disposable time-lapse" com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro "$runtime")"
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b

xcodebuild -project DoAvoid.xcodeproj -scheme "DoAvoid Dev" -configuration DevRelease \
    -destination "generic/platform=iOS Simulator" -derivedDataPath "$scratch/build" \
    CODE_SIGNING_ALLOWED=NO build >"$output/build.log" 2>&1
app="$scratch/build/Build/Products/DevRelease-iphonesimulator/DoAvoid Dev.app"
if [[ ! -d "$app" ]]; then
    app="$(find "$scratch/build/Build/Products/DevRelease-iphonesimulator" -maxdepth 1 -name '*.app' -print -quit)"
fi
bundle="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist")"
xcrun simctl install "$device" "$app"
container="$(xcrun simctl get_app_container "$device" "$bundle" data)"
frames="$container/Documents/ProgressionTimelapse"
SIMCTL_CHILD_DOAVOID_TIMELAPSE_DAYS="$days" xcrun simctl launch "$device" "$bundle"

for ((attempt = 0; attempt < 600; attempt++)); do
    if [[ -f "$frames/error" ]]; then cat "$frames/error" >&2; exit 1; fi
    if [[ -f "$frames/done" ]]; then break; fi
    sleep 2
done
[[ -f "$frames/done" ]] || { echo "Simulator export timed out." >&2; exit 1; }
xcrun swiftc -module-cache-path "$scratch/cache" scripts/encode-progression-timelapse.swift -o "$scratch/encode"
"$scratch/encode" "$frames" "$output"
