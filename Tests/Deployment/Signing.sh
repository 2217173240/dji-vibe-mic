#!/bin/bash
# Local only. Sign two different app versions using an isolated disposable
# keychain. Check both directions of identity and reject a substituted signer.
set -euo pipefail
umask 077
dir=$(mktemp -d "${TMPDIR%/}/dji-signing.XXXXXXXX")
key="$dir/test.keychain-db"
cleanup() {
    for item in "$key" "$dir/other.keychain-db"; do
        if [[ -e "$item" ]]; then /usr/bin/security delete-keychain "$item"; fi
    done
    rm -rf "$dir"
}
trap cleanup EXIT
xcrun swiftc -swift-version 6 Scripts/LocalSigning.swift Tests/Deployment/Signing.swift -o "$dir/test-sign"
for item in "$key" "$dir/other.keychain-db"; do
    /usr/bin/security create-keychain -p '' "$item"
    /usr/bin/security unlock-keychain -p '' "$item"
done
for v in 1 2 3; do
    app="$dir/$v.app"
    ditto "$1" "$app"
    cp Resources/Info.plist "$app/Contents/"
    plutil -replace CFBundleShortVersionString -string "0.0.$v" "$app/Contents/Info.plist"
    codesign -f -s - --options runtime --timestamp=none --entitlements Resources/Audio.entitlements "$app"
done
"$dir/test-sign" "$key" "$dir/1.app" "$dir/2.app"
"$dir/test-sign" "$key" "$dir/2.app" "$dir/1.app"
for v in 1 2; do
    app="$dir/$v.app"
    codesign -d -r- "$app" 2>&1 | grep '^designated =>' >"$dir/$v.dr"
    grep -q 'certificate leaf' "$dir/$v.dr"
    codesign -dvvv "$app" 2>&1 | grep '^CDHash=' >"$dir/$v.hash"
    codesign --verify --strict "$app"
    codesign -d --entitlements - "$app" 2>/dev/null | grep -q 'com.apple.security.device.audio-input'
done
cmp "$dir/1.dr" "$dir/2.dr"
! cmp -s "$dir/1.hash" "$dir/2.hash" || exit 1
"$dir/test-sign" "$dir/other.keychain-db" "$dir/3.app"
if "$dir/test-sign" "$dir/other.keychain-db" "$dir/3.app" "$dir/1.app" >"$dir/result" 2>&1; then exit 1; fi
grep -q 'Signing identity changed' "$dir/result"
echo 'PASS: independent builds share a local identity, reject a replacement key and preserve entitlements'
