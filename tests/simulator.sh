#!/usr/bin/env bash
# The official 4.8 simulator archive lacks arm64 (godotengine/godot#126450).
# Build a matching Godot simulator for this test only. Never package it in the plugin.
set -euo pipefail
source tests/xcode.sh
source_dir="$RUNNER_TEMP/engine-src"
mkdir -p "$source_dir"
curl --fail -sSL --retry 4 https://codeload.github.com/godotengine/godot/tar.gz/6b1d9928daae3867beddb1110a99468b4b09cf34 | tar -xz --strip-components=1 -C "$source_dir"
python3 -m venv "$RUNNER_TEMP/scons"
"$RUNNER_TEMP/scons/bin/pip" install 'scons>=4.8,<5'
"$RUNNER_TEMP/scons/bin/scons" -C "$source_dir" -j4 platform=ios target=template_debug arch=arm64 simulator=yes \
    optimize=none debug_symbols=no accesskit=no vulkan=no metal=no disable_3d=yes \
    modules_enabled_by_default=no module_gdscript_enabled=yes module_freetype_enabled=yes \
    module_text_server_fb_enabled=yes module_regex_enabled=yes module_svg_enabled=yes
cp "$source_dir"/bin/libgodot*.a simulator.a
lipo simulator.a -verify_arch arm64
