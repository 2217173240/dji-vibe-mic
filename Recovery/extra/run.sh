#!/usr/bin/env bash
# Synthetic Linux checks. Only pinned Git objects and fake events are used.
set -euo pipefail
export PYTHONDONTWRITEBYTECODE=1 LC_ALL=C.UTF-8 GIT_NO_REPLACE_OBJECTS=1
unset PYTHONOPTIMIZE
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "${1:?path to restored Git checkout}" && pwd)
group=${2:-all}
case "$group" in audio|delivery|interaction|usb|all) ;; *) echo 'Use audio, delivery, interaction, usb or all.' >&2; exit 2 ;; esac
work=$(mktemp -d)
work=$(cd "$work" && pwd)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
snapshot(){
    local pin="$1" output="$2"
    [[ -d "$output" ]] && return 0
    test "$(git -C "$repo" rev-parse "$pin^{commit}")" = "$pin"
    mkdir "$output"
    git -C "$repo" archive "$pin" | tar -x -C "$output"
}
b42=b42b0ceaddbf2e37ab42409406a991cc45f0e321
v201=eb6678d3927eddab79c9fa63a69bf5bbe4826b0b
v203=14c549907ac668e82ad3a6d1aa6d738f7d2569fe
if [[ "$group" == "delivery" || "$group" == "all" ]]; then
    snapshot "$v201" before
    snapshot "$v203" tree
    cp -R "$here/delivery" delivery
    mkdir delivery/Replay
    old=0
    bash delivery/run.sh "$work/before" > old.txt 2>&1 || old=$?
    if [[ "$old" != 1 ]] || ! grep -qx 'failures 9' old.txt; then tail -25 old.txt; exit 1; fi
    bash delivery/run.sh "$work/tree" > new.txt 2>&1 || { tail -25 new.txt;exit 1; }
    grep -qx 'failures 0' new.txt
    test "$(grep -c '^ok ' new.txt)" = 14
    echo 'Window recheck: reproduced 9 failures on 2.0.1, all 14 pass on 2.0.3.'
fi
if [[ "$group" == "interaction" || "$group" == "all" ]]; then
    snapshot "$v203" tree
    for path in Docs Sources Tests Vendor;do ln -s "tree/$path" "$path";done
    mkdir Replay ReplayTests
    python3 "$here/interaction/extract.py"
    swift test -c release --no-parallel > extended.log 2>&1 || { tail -45 extended.log;exit 1; }
    python3 "$here/interaction/verify.py"
fi
if [[ "$group" == "usb" || "$group" == "all" ]]; then
    snapshot "$v201" before
    snapshot 5f694c6d4f624b67366f8087516e4f1a2e084f78 practice
    cp -R "$here/usb" usb
    bash usb/run.sh "$work/before" 0 > base.txt 2>&1 || { tail -35 base.txt; exit 1; }
    bash usb/run.sh "$work/practice" 1 > practice.txt 2>&1 || { tail -35 practice.txt;exit 1; }
    grep -Fx 'strict=false queuedUSB=6084/7224 sameUSB=36 queuedBT=354/1032 sameBT=6 freshUSB=6/6 freshBT=6/6' base.txt
    grep -Fx 'strict=true queuedUSB=0/7224 sameUSB=0 queuedBT=0/1032 sameBT=0 freshUSB=6/6 freshBT=6/6' practice.txt
fi
if [[ "$group" == "audio" || "$group" == "all" ]]; then
    cp -R "$here/audio" audio
    snapshot "$b42" audio/before
    snapshot "$v201" audio/after
    bash audio/repeat.sh
fi
echo "PASS $group"
