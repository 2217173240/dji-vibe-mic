set -e
cc -std=c11 -I after/Driver -I after/Sources/MicAudio/include -c glue.c -O2 -o glue.o
swiftc -O -swift-version 6 -import-objc-header test.h -module-cache-path .cache AudioWriter.swift compat.swift harness.swift glue.o -o fixture
