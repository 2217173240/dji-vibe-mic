#!/bin/bash
# Optional Blender 5.3 artwork regeneration. Never invoked during installation.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/Art
# Both Finder sizes use the same camera, brushed plate and lighting.
blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
    --threads 2 -P Artwork/Transmitter.py -- --output build/Art
xcrun swift Artwork/Export.swift build/Art/Transmitter.png
xcrun swift Scripts/Icon.swift build/Art/Preview.iconset Resources/Transmitter.png Resources/Transmitter-small.png
cp build/Art/Preview.iconset/icon_512x512.png Docs/Icon.png
