#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${1:-release}"
if [[ "$EUID" == 0 ]]; then echo 'Build with your regular account, without sudo.' >&2; exit 1; fi
if [[ "$(uname -m)" != arm64 || "$(sw_vers -productVersion | cut -d. -f1)" -lt 26 ]]; then
    echo 'Requires Apple silicon and macOS 26 or later.' >&2; exit 1
fi
# A working brew or a /usr/bin/swiftc shim does not imply an installed SDK.
# Check before creating build products, without switching developer directories.
if ! xcode-select -p >/dev/null 2>&1; then
    echo 'Apple Command Line Tools are missing. Run xcode-select --install, finish the Apple installer, then retry.' >&2
    exit 1
fi
if ! sdk="$(xcrun --sdk macosx --show-sdk-version 2>/dev/null)" ||
    ! [[ "$sdk" =~ ^[0-9]+([.][0-9]+)*$ ]] ||
    ! xcrun --sdk macosx --find clang >/dev/null 2>&1 ||
    ! swift_version="$(xcrun --sdk macosx swiftc -version 2>&1)" ||
    ! [[ "$swift_version" =~ Swift[[:space:]]version[[:space:]]([0-9]+)\.([0-9]+) ]]; then
    echo 'Apple Command Line Tools are unavailable. Check the active developer tools and any pending Xcode setup, then retry.' >&2
    exit 1
fi
if (( ${sdk%%.*} < 26 || BASH_REMATCH[1] < 6 || (BASH_REMATCH[1] == 6 && BASH_REMATCH[2] < 2) )); then
    echo 'Update Apple Command Line Tools in System Settings > General > Software Update, or update Xcode.' >&2
    echo "Requires Swift 6.2+ and macOS SDK 26+. Found Swift ${BASH_REMATCH[1]}.${BASH_REMATCH[2]} and SDK $sdk." >&2
    exit 1
fi
release="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
driver_version="$(plutil -extract CFBundleShortVersionString raw Driver/Info.plist)"
if [[ -n "${2:-}" && "$2" != "$release" ]]; then echo 'Tap and source versions differ.' >&2; exit 1; fi
grep -Fqx "#define VM_DRIVER_VERSION \"$driver_version\"" Sources/MicAudio/include/MicAudio.h || {
    echo 'Inconsistent audio component versions.' >&2; exit 1
}
source_install=false
if [[ "$mode" == homebrew ]]; then
    mode=release
    source_install=true
    # Keep all compiler caches inside the network-free Homebrew staging area.
    unset SIGN_IDENTITY
    mkdir -p .build/home
    export HOME="$PWD/.build/home"
    export CLANG_MODULE_CACHE_PATH="$HOME/clang"
fi
case "$mode" in
    release) output=build/Products.noindex/dji-vibe-mic.app ;;
    debug) output=build/Products.noindex/PanelPreview.app ;;
    *) echo "usage: $0 [debug|release|homebrew]" >&2; exit 2 ;;
esac
mkdir -p build/Products.noindex
staging="$(mktemp -d "$PWD/build/app.XXXXXXXX")"
trap 'rm -rf "$staging"' EXIT
if [[ "$mode" == release ]]; then
    echo "Building dji-vibe-mic $release from source" >&2
    if ! ./Scripts/compile-release.sh "$staging" "$sdk" "$source_install" >build/compiler.log 2>&1; then
        tail -80 build/compiler.log >&2
        echo 'Build failed. Check free space and the installed Command Line Tools.' >&2
        exit 1
    fi
    products="$staging"
else
    swift build -c debug --disable-keychain --product dji-vibe-mic
    products="$(swift build -c debug --disable-keychain --show-bin-path)"
    xcrun swiftc -O Scripts/Icon.swift -o "$staging/Draw"
fi
bundle="$staging/dji-vibe-mic.app"
mkdir -p "$bundle/Contents/"{MacOS,Resources}
cp "$products/dji-vibe-mic" "$bundle/Contents/MacOS/"
cp Resources/Info.plist "$bundle/Contents/"
if [[ "$mode" == release ]]; then
    # Drop local source paths and debug symbols before the final signature.
    codesign --remove-signature "$bundle/Contents/MacOS/dji-vibe-mic"
    xcrun strip -S -x "$bundle/Contents/MacOS/dji-vibe-mic"
fi
if [[ "$mode" == debug ]]; then
    plutil -replace CFBundleIdentifier -string local.dji-vibe-mic.preview "$bundle/Contents/Info.plist"
fi
"$staging/Draw" "$staging/AppIcon.iconset" Resources/Transmitter.png Resources/Transmitter-small.png
iconutil -c icns -o "$bundle/Contents/Resources/AppIcon.icns" "$staging/AppIcon.iconset"
cp "$staging"/Transmitter{,Idle}Template{,@2x}.png "$bundle/Contents/Resources/"
cp LICENSE "$bundle/Contents/Resources/LICENSE.txt"
for locale in en zh-Hans zh-Hant ja ko; do
    folder="$locale.lproj"
    plutil -lint "Resources/$folder/"*.strings >/dev/null
    mkdir "$bundle/Contents/Resources/$folder"
    cp "Resources/$folder/"{Localizable,InfoPlist}.strings "$bundle/Contents/Resources/$folder/"
done
mkdir "$bundle/Contents/Resources/Codex"
cp Docs/Screenshots/Codex/SingleTap.png "$bundle/Contents/Resources/Codex/"
for model in . Mini2 Mini2S Mic Mic2 Mic3; do
    dest="$bundle/Contents/Resources/Practice/$model"
    mkdir -p "$dest"
    cp "Resources/Practice/$model"/{Transmitter.mesh,Rest.png,Down.png,Turn*.png} "$dest/"
done

cp Vendor/liblc3/LICENSE "$bundle/Contents/Resources/liblc3-LICENSE.txt"
cp Vendor/liblc3/UPSTREAM.txt "$bundle/Contents/Resources/liblc3.txt"
codesign --force --sign "${SIGN_IDENTITY:--}" --timestamp=none --options runtime --entitlements Resources/Audio.entitlements "$bundle"
codesign --verify --deep --strict "$bundle"
plutil -lint "$bundle/Contents/Info.plist"
if [[ -e "$output" ]]; then mv "$output" "$staging/previous.app"; fi
mv "$bundle" "$output"
if [[ "$mode" == release ]]; then
    delivery="$staging/Delivery.noindex"
    mkdir -p "$delivery"
    mv "$staging/Deploy" "$delivery/Deploy"
    codesign --remove-signature "$delivery/Deploy"
    xcrun strip -S -x "$delivery/Deploy"
    codesign --force --sign - --timestamp=none --options runtime "$delivery/Deploy"
    codesign --verify --strict "$delivery/Deploy"
    ditto -c -k --keepParent "$output" "$delivery/Application.zip"
    cp build/DictationInput.pkg "$delivery/"
    shasum -a 256 build/DictationInput.pkg | awk '{print $1}' > "$delivery/Package.sha256"
    echo "$driver_version" > "$delivery/Driver.version"
    if [[ -e build/Delivery.noindex ]]; then mv build/Delivery.noindex "$staging/previous"; fi
    mv "$delivery" build/
    if [[ "$source_install" == false ]]; then
        mkdir -p dist
        ditto -c -k --keepParent build/Delivery.noindex dist/dji-vibe-mic.zip
        (cd dist && shasum -a 256 dji-vibe-mic.zip > SHA256SUMS)
    fi
fi
echo "$PWD/$output"
