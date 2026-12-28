#!/bin/bash
# Optional artwork regeneration. Neither the installer nor the app runs this.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/Art
renderer=(blender --background --factory-startup --disable-autoexec --python-exit-code 1 -P Artwork/Transmitter.py --)
"${renderer[@]}" --save
"${renderer[@]}" --small --size 512 --samples 64 --output build/Art/Transmitter-small
xcrun swift Artwork/Export.swift
xcrun swift Scripts/Icon.swift build/Art/Preview.iconset Resources/Transmitter.png Resources/Transmitter-small.png
cp build/Art/Preview.iconset/icon_512x512.png Docs/Icon.png
