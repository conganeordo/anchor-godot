#!/usr/bin/env bash
set -euo pipefail
platform=$1
mkdir -p output
cp -R tests/export project
cp tests/chest.anchor.json project/
unzip -q bundle/Anchor-Godot.zip -d project
version=4.8-stable
url=https://github.com/godotengine/godot/releases/download/$version/Godot_v$version
download() {
  curl -fsSL --retry 4 "$url$1" -o "$2"
  echo "$3  $2" | shasum -a 256 -c -
}
if [[ $platform == ios ]]; then
  # Godot 4.8 templates reference iOS 26 Metal APIs even in Compatibility mode.
  export DEVELOPER_DIR="$(python3 - <<'PY'
from pathlib import Path
import re
apps = [p for p in Path("/Applications").glob("Xcode_26*.app") if "beta" not in p.name.lower()]
print(max(apps, key=lambda p: tuple(map(int, re.findall(r"\d+", p.name)))) / "Contents/Developer")
PY
)"
  xcodebuild -version
  download _macos.arm64.zip engine.zip dfeed8673bc0795672fd895cec7ec0b0a7fe11185b1bff75cfe9883af6f1868a
  templates="$HOME/Library/Application Support/Godot/export_templates/4.8.stable"
  engine="$PWD/engine/Godot.app/Contents/MacOS/Godot"
  pattern='ios*.zip'
else
  download _linux.x86_64.zip engine.zip df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893
  engine="$PWD/engine/Godot_v4.8-stable_linux.x86_64"
  templates="$HOME/.local/share/godot/export_templates/4.8.stable"
  pattern='web*.zip'
  if [[ $platform == android ]]; then pattern='android*'; fi
fi
unzip -q engine.zip -d engine
if [[ ! -e templates.tpz ]]; then
  download _export_templates.tpz templates.tpz b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78
fi
mkdir -p "$templates"
unzip -ojq templates.tpz "templates/$pattern" -d "$templates"
if [[ $platform == android ]]; then
  mkdir -p ~/.config/godot
  cat > ~/.config/godot/editor_settings-4.8.tres <<EOF
[gd_resource type="EditorSettings" format=3]
[resource]
export/android/android_sdk_path = "$ANDROID_HOME"
export/android/java_sdk_path = "$JAVA_HOME"
EOF
fi
"$engine" --headless --path project --editor --max-fps 60 --quit-after 180
case "$platform" in
  web)
    for mode in Web Threads; do
      mkdir -p "output/$mode"
      "$engine" --headless --path project --export-release "$mode" "$PWD/output/$mode/index.html"
      suffix=''
      if [[ $mode == Threads ]]; then suffix=.threads; fi
      test -s "output/$mode/anchor_godot$suffix.wasm"
    done
    python3 -m venv .venv
    .venv/bin/pip install -q playwright
    CHROME_BIN=$(which google-chrome) .venv/bin/python tests/browser.py
    ;;
  android)
    "$engine" --headless --path project --export-debug Android "$PWD/output/test.apk"
    unzip -Z1 output/test.apk > output/contents
    for abi in x86_64 arm64-v8a; do grep -Fx "lib/$abi/libanchor_godot.so" output/contents; done
    ;;
  ios)
    "$engine" --headless --path project --export-debug iOS "$PWD/output/Anchor.zip"
    cd output
    if [[ -e Anchor.zip ]]; then unzip -qo Anchor.zip; fi
    project=$(find . -name '*.xcodeproj' -type d | head -1)
    grep -q 'AnchorCore.xcframework' "$project/project.pbxproj"
    # Official Godot 4.8 templates include x86_64 simulator code and arm64 device code.
    xcodebuild -project "$project" -configuration Debug -sdk iphoneos -arch arm64 \
        CODE_SIGNING_ALLOWED=NO CONFIGURATION_BUILD_DIR="$PWD/device" build > device.log || { tail -60 device.log; exit 1; }
    nm -gU device/*.app/Anchor | grep -w _gdext_rust_init
    xcodebuild -project "$project" -configuration Debug -sdk iphonesimulator -arch x86_64 \
        CODE_SIGNING_ALLOWED=NO CONFIGURATION_BUILD_DIR="$PWD/app" build > build.log || { tail -60 build.log; exit 1; }
    nm -gU app/*.app/Anchor | grep -w _gdext_rust_init
    bash ../tests/ios.sh
    ;;
esac
