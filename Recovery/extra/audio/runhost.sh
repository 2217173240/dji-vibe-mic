set -eo pipefail
ulimit -c 0
for trial in 'before baseline' 'after full' 'after noseed' 'after forget' 'after race'; do
    read -r phase mode <<< "$trial"
    python3 hostprobe.py "$phase" "$mode" > "$mode".c
    clang -std=c11 -fsanitize=undefined,address -fno-omit-frame-pointer -g -O2 -I "$phase/Driver" -I "$phase"/Sources/MicAudio/include "$mode".c -lm -pthread -o "host-$mode"
    echo "$mode"
    if "./host-$mode"; then
        case "$mode" in baseline|noseed|forget) echo "expected failure missing";exit 1;; esac
    else
        case "$mode" in full|race) echo "unexpected failure";exit 1;; esac
    fi
done
