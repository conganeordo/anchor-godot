#!/usr/bin/env bash
set -euo pipefail
sudo chown "$(id -u)" /dev/kvm
export ANDROID_AVD_HOME="$RUNNER_TEMP/avds"
mkdir -p "$ANDROID_AVD_HOME"
image='system-images;android-35;google_apis;x86_64'
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"
sdkmanager "$image" emulator >/dev/null
avdmanager create avd -n anchor -k "$image" -p "$ANDROID_AVD_HOME/anchor.avd" --device pixel_6 <<< no
test -f "$ANDROID_AVD_HOME/anchor.ini"
"$ANDROID_HOME/emulator/emulator" -list-avds | grep -x anchor
"$ANDROID_HOME/emulator/emulator" -avd anchor -no-snapshot -no-audio -no-window -no-boot-anim -gpu swiftshader > output/emulator.log 2>&1 &
pid=$!
trap 'kill "$pid" || true' EXIT
for i in {1..90}; do
  kill -0 "$pid" || { tail -50 output/emulator.log; exit 1; }
  if adb get-state 2>/dev/null | grep -q '^device'; then break; fi
  sleep 2
done
timeout 15 adb wait-for-device || { tail -40 output/emulator.log; exit 1; }
for i in {1..100}; do
  if [[ $(adb shell getprop sys.boot_completed | tr -d '\r') == 1 ]]; then break; fi
  sleep 2
done
adb install output/test.apk
adb logcat -c
adb shell monkey -p org.conganeordo.anchor 1
for i in {1..60}; do
  adb logcat -d > output/logcat
  if grep 'ANCHOR_PLAYBACK_OK Android' output/logcat; then exit 0; fi
  sleep 2
done
grep -Ei 'godot|anchor|fatal|crash' output/logcat | tail -80
exit 1
