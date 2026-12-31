set -eo pipefail
python3 tap/make.py
python3 auth/make.py
if ! test -f tap/libRemoteCore.so; then
  swiftc -O -swift-version 6 -parse-as-library -module-cache-path .cache -I after/Sources/MicAudio/include -module-name RemoteCore -emit-module -emit-library -o tap/libRemoteCore.so after/Sources/RemoteCore/{Gestures,Radio}.swift
fi
for opt in Onone O; do
  swiftc -"$opt" -swift-version 6 -default-isolation MainActor -module-cache-path .cache -I after/Sources/MicAudio/include -I tap -L tap -lRemoteCore auth/{Focus,Gate}.swift tap/{Interaction,BeatTimeline}.swift -o auth/check-"$opt"
  LD_LIBRARY_PATH=tap auth/check-"$opt" | tee auth/log-"$opt".txt
done
