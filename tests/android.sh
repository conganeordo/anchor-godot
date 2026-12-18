#!/usr/bin/env bash
set -euo pipefail
sudo chmod 666 /dev/kvm
image='system-images;android-35;google_apis;x86_64'
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"
sdkmanager "$image" emulator >/dev/null
echo no | avdmanager create avd -n anchor -k "$image"
"$ANDROID_HOME/emulator/emulator" -avd anchor -no-snapshot -no-audio -no-window -no-boot-anim -gpu swiftshader_indirect > output/emulator.log 2>&1 &
pid=$!
trap 'kill "$pid" || true' EXIT
timeout 240 adb wait-for-device || { tail -40 output/emulator.log; exit 1; }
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
