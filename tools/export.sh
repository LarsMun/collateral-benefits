#!/bin/bash
# Builds standalone versions for macOS and Windows into build/.
set -e
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
command -v "$GODOT" >/dev/null 2>&1 || GODOT=/Applications/Godot.app/Contents/MacOS/Godot
rm -rf build
mkdir -p build/macos build/windows
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-release "macOS" "build/macos/Collateral Benefits.app"
"$GODOT" --headless --path . --export-release "Windows" "build/windows/Collateral Benefits.exe"
echo "Done: build/macos and build/windows"
