#!/bin/bash
# Reuse the product's timing and native SwiftUI control at deterministic times.
set -euo pipefail
cd "$(dirname "$0")/.."
command -v ffmpeg >/dev/null || { echo "ffmpeg is required for the README artwork." >&2; exit 1; }
mkdir -p build
stage="$(mktemp -d "$PWD/build/selector.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
flags=(-parse-as-library -swift-version 6 -I Sources/MicAudio/include -whole-module-optimization)
xcrun swiftc "${flags[@]}" -module-name RemoteCore -emit-module -emit-module-path "$stage/RemoteCore.swiftmodule" \
    -emit-object Sources/RemoteCore/{Gestures,Radio}.swift -o "$stage/RemoteCore.o"
xcrun swiftc "${flags[@]}" -default-isolation MainActor -I "$stage" Sources/MenuApp/{BeatTimeline,Beat}.swift \
    Artwork/Selector.swift "$stage/RemoteCore.o" -o "$stage/Selector"
for lang in en zh zh-Hant ja ko; do
    dest=Docs/Screenshots
    if [[ "$lang" != zh ]]; then dest="$dest/$lang"; fi
    mkdir -p "$dest"
    for mode in light dark; do
        suffix=""
        if [[ "$mode" == dark ]]; then suffix="-dark"; fi
        "$stage/Selector" "$lang" "$mode" "$stage"
        # Use 20 ms frames to preserve the short handoff. Generate the palette
        # separately so ffmpeg need not hold the entire animation in memory.
        ffmpeg -v error -y -framerate 50 -i "$stage/%d.png" -vf 'palettegen=reserve_transparent=1' \
          -frames:v 1 -update 1 "$stage/palette.png"
        ffmpeg -v error -y -framerate 50 -i "$stage/%d.png" -i "$stage/palette.png" \
          -lavfi 'paletteuse=dither=none:diff_mode=rectangle' -loop 0 -final_delay 2 "$dest/Selector$suffix.gif"
    done
done
