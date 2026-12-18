#!/usr/bin/env bash
  # Godot 4.8 templates reference iOS 26 Metal APIs even in Compatibility mode.
  export DEVELOPER_DIR="$(python3 - <<'PY'
from pathlib import Path
import re
apps = [p for p in Path("/Applications").glob("Xcode_26*.app") if "beta" not in p.name.lower()]
print(max(apps, key=lambda p: tuple(map(int, re.findall(r"\d+", p.name)))) / "Contents/Developer")
PY
)"
  xcodebuild -version
