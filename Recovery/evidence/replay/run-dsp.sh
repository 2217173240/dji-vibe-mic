#!/usr/bin/env bash
# Use the repository's C encoder/decoder and the real VoiceDecoder mapping.
# No device, permission, audio file, network or system setting is used.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
src="$(cd "${1:?provide path to dji-vibe-mic source}" && pwd)"
out="${2:-$here/../data}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"
lc="$src/Vendor/liblc3"
mic="$src/Sources/MicAudio"
extra=()
if [[ "$(uname)" == Darwin ]]; then extra=(-framework CoreAudio -framework CoreFoundation); fi
"${CC:-clang}" -O2 -std=c11 -I "$lc/include" -I "$lc/src" -I "$mic/include" -c "$lc"/src/*.c "$mic/MicAudio.c"
swiftc -O -swift-version 6 -I "$lc/include" -I "$mic/include" "$src/Sources/RemoteCore/Audio.swift" "$here/Probe.swift" ./*.o "${extra[@]}" -o probe
./probe "$out"
python3 "$here/speech.py" input.f32
./probe input.f32 processed.f32
python3 "$here/speech.py" processed.f32 "$out/speech.csv"
