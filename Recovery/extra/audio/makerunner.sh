set -e
T=suite/Tests/Checks
sed '/^import \(CoreAudio\|MicAudio\|os\)$/d' "$1"/Sources/MenuApp/AudioWriter.swift > $T/AudioWriter.swift
sed 's/testDeliver(device, stamp, samples, count, mach_absolute_time())/0/' compat.swift > $T/compat.swift
(
echo 'import Testing'
echo 'import Foundation'
sed -n '/^@MainActor private func awaitDelivery/,/^}/p; /^@MainActor @Test func staleSamplesAreDiscarded/,/^}/p; /^@MainActor @Test func lateAudioCannotCross/,/^}/p' after/Tests/MenuAppTests/StreamTests.swift
cat writer-test.swift
) > $T/WriterTests.swift
(
echo 'import Testing'
python3 routeprobe.py after | sed '/^let preference = Preference.usb/,$d'
sed -n '/^private let receiver =/,/component: .ready)/p; /^@Test func onlyAnExplicitReader/,/^}/p; /^@Test func fallbackStays/,/^}/p; /^@MainActor @Test func multipleUSBReceivers/,/^}/p' after/Tests/MenuAppTests/RouteTests.swift
cat route-test.swift
) > $T/RouteTests.swift
cd suite
export HOME=$PWD
export TMPDIR=$PWD/temp
swift test --no-parallel --scratch-path .build
