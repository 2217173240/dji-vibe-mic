#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
python3 extract.py "$1"
swiftc -swift-version 6 -default-isolation MainActor -parse-as-library -O -o cross Replay/Platform.swift Fault.swift
./cross
