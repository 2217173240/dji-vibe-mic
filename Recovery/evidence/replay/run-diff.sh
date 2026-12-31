#!/usr/bin/env bash
# Compare parsing, frame ages and controls against the pre-fix reader.
set -eu -o pipefail
here="$(cd "$(dirname "$0")" && pwd)"
old="$(cd "${1:?e389c37 source}" && pwd)"
new="$(cd "${2:?v2.0.2 source}" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"
sed 's/public struct Radio:/public struct MainRadio:/' "$old/Sources/RemoteCore/Radio.swift" > MainRadio.swift
sed -e '/import LC3/d' -e '/public func packets(/,$d' "$old/Tests/RadioFixtures/RadioFixtures.swift" > Samples.swift
cp "$here/Differential.swift" main.swift
swiftc -O -I "$new/Sources/MicAudio/include" -whole-module-optimization -swift-version 6 -o compare MainRadio.swift "$new"/Sources/RemoteCore/Radio.swift Samples.swift main.swift
./compare "${3:-100000}"
