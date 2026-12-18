#!/usr/bin/env bash
# Executed from output/ on the macOS runner after Xcode links the simulator app.
set -euo pipefail
device=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
devices = json.load(sys.stdin)["devices"]
print(next(d["udid"] for runtime, group in reversed(list(devices.items()))
           if ".iOS-" in runtime for d in group if d["name"].startswith("iPhone"))) ' )
xcrun simctl boot "$device"
trap 'xcrun simctl shutdown "$device" || true' EXIT
xcrun simctl bootstatus "$device" -b
xcrun simctl install "$device" app/Anchor.app
xcrun simctl launch --console "$device" org.conganeordo.anchor --headless --verbose --audio-driver Dummy > ios.log 2>&1 &
launcher=$!
for i in {1..150}; do
    if grep 'ANCHOR_PLAYBACK_OK iOS' ios.log; then exit 0; fi
    if ! kill -0 "$launcher" 2>/dev/null; then break; fi
    sleep 2
done
tail -80 ios.log
find ~/Library/Logs/DiagnosticReports -name "Anchor*.ips" -exec head -c 2600 {} \;
exit 1
