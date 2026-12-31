#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export TMPDIR="$PWD/build/tmp"
export HOME="$PWD/build/home"
export CLANG_MODULE_CACHE_PATH="$PWD/build/clang-modules"
readonly repo="${1:?source tree required}"
export STRICT="${2:?pass 0 or 1}"
shift 2
mkdir -p "$HOME" "$TMPDIR" build/Replay/{Codec/include,Core,Menu,Tests,ReceiverPractice}
read_source() { cat "$repo/$1"; }
put() {
    if ! cmp -s "$1" "$2"; then cp "$1" "$2"; fi
}
copy_source() {
    read_source "$1" >build/tmp/source
    put build/tmp/source "build/Replay/$2"
}
for file in Gestures Radio; do
    copy_source "Sources/RemoteCore/$file.swift" "Core/$file.swift"
done
for file in Interaction BeatTimeline; do
    copy_source "Sources/MenuApp/$file.swift" "Menu/$file.swift"
done
for file in MicAudio.h module.modulemap; do
    copy_source "Sources/MicAudio/include/$file" "Codec/include/$file"
done
printf '#include "MicAudio.h"\n' >build/tmp/source; put build/tmp/source build/Replay/Codec/Empty.c
put Package.swift build/Replay/Package.swift
put Platform.swift build/Replay/Menu/Platform.swift
put Probe.swift build/Replay/Tests/Probe.swift
put Entry.swift build/Replay/Tests/Entry.swift
copy_source Tests/MenuAppTests/ReceiverPracticeTests.swift Tests/ReceiverPracticeTests.swift
copy_source Tests/ReceiverPractice/cases.json ReceiverPractice/cases.json
{
    echo 'import Testing'
    echo 'import RemoteCore'
    echo '@testable import MenuApp'
    cat Proposed.swift
    if [[ "$STRICT" == 1 ]]; then
        cat ProposedEntry.swift
        read_source Tests/MenuAppTests/ReconnectTests.swift | sed -n '/^@MainActor @Test func practiceRequiresANewPhysicalPress()/,/^@MainActor @Test func queuedUSBPressCannotEscapePracticeOrABounceGuard()/{/queuedUSBPressCannotEscapePracticeOrABounceGuard/d;p;}'
    fi
} >build/tmp/source; put build/tmp/source build/Replay/Tests/Proposed.swift
{
    echo 'import Testing'
    echo 'import RemoteCore'
    echo '@testable import MenuApp'
    echo '@MainActor private final class CalibrationRun { var time = 8000 }'
    read_source Tests/MenuAppTests/BeatTests.swift | sed -n '/^@MainActor @Test func practiceDelayDoesNotAffectUSBOrScreenTaps()/,/^}/p; /^func visualAndPhysicalSlotsFollowOrder(/,/^}/{ /^func visualAndPhysicalSlotsFollowOrder(/i @MainActor @Test(arguments: BeatOrder.choices)
p; }'
    read_source Tests/MenuAppTests/CalibrationTests.swift | sed -n '/^@MainActor @Test func personalizedTimingIsIdenticalInNormalAndPractice()/,/^}/p'
} >build/tmp/extract.swift
put build/tmp/extract.swift build/Replay/Tests/SourceClockTests.swift
sha256sum build/Replay/{Menu/Interaction,Core/Gestures,Tests/SourceClockTests}.swift
swift test -c release --package-path "$PWD/build/Replay" --cache-path "$PWD/build/cache" --security-path "$PWD/build/security" --config-path "$PWD/build/config" --no-parallel "$@"
