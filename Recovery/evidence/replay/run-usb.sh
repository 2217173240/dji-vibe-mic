#!/usr/bin/env bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
src="$(cd "$1" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"
python3 "$here/usb-inputs.py" generated.json
inputs=("$src/Tests/ReceiverPractice/cases.json" generated.json "$src/Tests/Interaction/selector.json")
cp "$here/Contract.cs" .
dotnet run --file Contract.cs -- "${inputs[@]}"
swiftc -O -swift-version 6 -I "$src/Sources/MicAudio/include" -parse-as-library -emit-module -emit-library -static -module-name RemoteCore "$src/Sources/RemoteCore/"{Gestures,Radio}.swift
swiftc -O -swift-version 6 -I "$src/Sources/MicAudio/include" -I . -default-isolation MainActor -parse-as-library "$src/Sources/MenuApp/"{Interaction,BeatTimeline}.swift "$here/Contract.swift" libRemoteCore.a -o check
./check "${inputs[@]}"
