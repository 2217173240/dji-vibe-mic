#!/bin/bash
# Launch a debug-only renderer with an isolated store and no devices.
set -euo pipefail
cd "$(dirname "$0")/.."
./Scripts/build.sh debug
build/Products.noindex/PanelPreview.app/Contents/MacOS/dji-vibe-mic --snapshots "${1:-$PWD/Docs/Screenshots}"
