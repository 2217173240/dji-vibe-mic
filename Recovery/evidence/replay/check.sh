#!/usr/bin/env bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
src="$(cd "$1" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"
sed '/^@main /,$d' "$here/Contract.swift" > Stub.swift
sed '/^import LC3/d;/^public func sinePackets/,$d' "$src/Tests/RadioFixtures/RadioFixtures.swift" > Fixture.swift
swiftc -O -swift-version 6 -I "$src/Sources/MicAudio/include" -parse-as-library -emit-module -emit-library -static -module-name RemoteCore "$src/Sources/RemoteCore/"{Gestures,Radio}.swift
swiftc -O -swift-version 6 -I "$src/Sources/MicAudio/include" -I . -default-isolation MainActor -parse-as-library "$src/Sources/MenuApp/"{Interaction,BeatTimeline}.swift Stub.swift Fixture.swift "$here/${MODE:-Exercise}.swift" libRemoteCore.a -o check
./check
