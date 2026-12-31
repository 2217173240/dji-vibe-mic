#!/usr/bin/env bash
set -eo pipefail
cd "$(dirname "$0")"
export HOME=$PWD TMPDIR=$PWD/temp
mkdir -p temp suite/temp suite/Tests/Checks
ulimit -c 0
echo 'Checking ring and HAL (three negative controls intentionally assert)'
(cd after; bash Scripts/test-buffer.sh; SANITIZE=address CC=clang bash Scripts/test-buffer.sh) 2>&1 | tee ring.log
bash runhost.sh >hal.log 2>&1
grep -q "host-baseline: .*Assertion .*b\[j\] == 0.*failed" hal.log
grep -q "host-noseed: .*Assertion .*b\[i\] == .5f.*failed" hal.log
grep -q "host-forget: .*Assertion .*b\[j\] == 0.*failed" hal.log
grep PASS hal.log
echo 'Checking USB inventory recreation'
for phase in before after; do
  python3 routeprobe.py "$phase" > "$phase-route.swift"
  swiftc -O -swift-version 6 -module-cache-path .cache "$phase-route.swift" -o "$phase-route"
  "./$phase-route"
done | tee usb.log
test "$(grep '^cycles' usb.log | cut -f2 -d ' ' | paste -sd,)" = "1,2"
echo 'Checking writer with HAL failure injection'
sed '/^import \(CoreAudio\|MicAudio\|os\)$/d' after/Sources/MenuApp/AudioWriter.swift > AudioWriter.swift
for f in run set; do
    sed -n "/^static OSStatus $f(/,/^}/p" after/Driver/DictationInput.c > "driver_$f.inc"
done
bash build.sh
(./fixture; ./fixture fail once; ./fixture fail once stop; ./fixture fail; ./fixture fail stop) | tee inject.log
test "$(grep -c '^Old PCM leak 0' inject.log)" = 3
test "$(grep -c '^positive from old=0 negative from fresh=2048 ' inject.log)" = 3
test "$(grep -c '^new source blocked' inject.log)" = 2
echo 'Checking source-extracted Swift tests'
sed -n '/^@MainActor @Test(arguments: \[false, true\])$/,$p' after/Tests/MenuAppTests/StreamTests.swift > writer-test.swift
(sed -n '/^@Test func replugChangesAudioRouteIdentityWithoutHIDPermission/,/^}/p' after/Tests/MenuAppTests/RouteTests.swift
 sed -n '/^@Test @MainActor func receiverDiscoveryRequiresAPhysicalDJIAndACompatibleEndpoint/,/^}/p' after/Tests/MenuAppTests/CompatibilityTests.swift) > route-test.swift
(sed -n '/^nonisolated struct OutputHistory/,/^\/\/\/ No disk history/{ /^\/\/\/ No disk history/!p; }' after/Sources/MenuApp/OutputProtection.swift
 sed -e '/^@testable/d' -e '/^@MainActor @Test func protectionDefaultsOn/,/^}/d' after/Tests/MenuAppTests/OutputProtectionTests.swift) > suite/Tests/Checks/Output.swift
bash makerunner.sh after >suite.log 2>&1 || { tail -40 suite.log; exit 1; }
(cd suite; export HOME=$PWD TMPDIR=$PWD/temp; swift test -c release --no-parallel --scratch-path .build) >optimized.log 2>&1 || { tail -40 optimized.log; exit 1; }
for result in suite.log optimized.log; do
   grep '18 tests .*passed' "$result"
done
echo 'Checking simulated host permission with source-extracted Hub controls'
bash rungate.sh
cmp auth/log-Onone.txt auth/log-O.txt
grep -q "^original simulated OS authority false real permission reads 1 focus snapshots 0 fake sequences 0 status window" auth/log-O.txt
test "$(grep -c "real permission reads 0 focus snapshots 1 fake sequences 1 status posted" auth/log-O.txt)" = 4
