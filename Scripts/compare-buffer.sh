#!/bin/bash
# Requires the local Git history. Never fetch or change the working tree.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
work="$(mktemp -d "$PWD/build/compare.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT
git show 6e6e709974ea10b351b5349d309ed8d8cd697956:Driver/Buffer.h > "$work/Buffer.h"
flags=(-std=c11 -O2 -Wall -Wextra -Werror -I Sources/MicAudio/include)
"${CC:-cc}" "${flags[@]}" -I "$work" -DVM_BASELINE Tests/HAL/Compare.c -lm -o "$work/before"
"${CC:-cc}" "${flags[@]}" -I Driver Tests/HAL/Compare.c -lm -o "$work/after"
"$work/before" > "$work/before.csv"
"$work/after" > "$work/after.csv"
echo 'burst,render,ppm,baseline_start,baseline_unexpected,current_start,current_unexpected'
paste -d, "$work/before.csv" "$work/after.csv" | awk -F, '
    NF != 10 || $1 != $6 || $2 != $7 || $3 != $8 { exit 1 }
    { print $1 "," $2 "," $3 "," $4 "," $5 "," $9 "," $10 }
    END { if (NR != 84) exit 1 }'
