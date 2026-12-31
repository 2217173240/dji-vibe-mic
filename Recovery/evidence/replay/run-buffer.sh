#!/usr/bin/env bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
src="$(cd "$1" && pwd)"
out="${2:-$here/../data}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"
"${CC:-clang}" -O3 -std=c11 -I "$src/Driver" -I "$src/Sources/MicAudio/include" "$here/buffer-grid.c" -lm -o grid
./grid 0 > "$out/buffer.csv"
printf '%s\n' {1..10} | xargs -P 3 -I% bash -c './grid "$1" >"$1.out"' _ %
for i in {1..10};do cat "$i.out" >> "$out/buffer.csv"; done
wc -l "$out/buffer.csv"
"${CC:-clang}" -O3 -std=c11 -I "$src/Driver" -I "$src/Sources/MicAudio/include" "$here/trace.c" -lm -o trace
./trace > "$out/buffer-trace.csv"
