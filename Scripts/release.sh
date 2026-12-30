#!/bin/bash
# Prepare the cask and release assets from a published source tag.
# No credentials, git pushes, release writes, or installation here.
set -euo pipefail
cd "$(dirname "$0")/.."
version="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
driver="$(plutil -extract CFBundleShortVersionString raw Driver/Info.plist)"
pattern='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'
[[ "$version" =~ $pattern && "$driver" =~ $pattern ]] || { echo 'Expected a stable x.y.z version.' >&2; exit 1; }
grep -Fqx "#define VM_DRIVER_VERSION \"$driver\"" Sources/MicAudio/include/MicAudio.h || exit 1
xcrun swift Artwork/PracticeAssets.swift --check
# Keep all guides in sync with the Cask and the app’s repair link.
# Older English installations open README.en.md directly for setup and repair.
cmp -s README.md README.en.md || { echo 'Sync the legacy English guide with cp README.md README.en.md' >&2; exit 1; }
guides=(README.md README.zh-Hans.md README.zh-Hant.md README.ja.md README.ko.md)
for guide in "${guides[@]}"; do
    for other in "${guides[@]}"; do
        if [[ "$guide" != "$other" ]] && ! grep -Fq "]($other)" "$guide"; then
            echo "Missing link to $other in $guide" >&2
            exit 1
        fi
    done
    case "$guide" in
        README.md) folder=Docs/Screenshots/en ;;
        README.zh-Hans.md) folder=Docs/Screenshots ;;
        *) locale="${guide#README.}"; folder="Docs/Screenshots/${locale%.md}" ;;
    esac
    for animation in "$folder"/Selector{,-dark}.gif; do
        if [[ ! -s "$animation" || "$(head -c 6 "$animation")" != GIF89a ]] ||
            ! grep -Fq "\"$animation\"" "$guide"; then
            echo "Missing selector animation in $guide: $animation" >&2
            exit 1
        fi
    done
    for image in "$folder"/{Menu,Device,Shortcuts,Practice,Calibration,Guide}{,-dark}.png Docs/Screenshots/en/Models{,-dark}.png Docs/Screenshots/Codex/SingleTap.png; do
        if [[ ! -s "$image" ]] || ! grep -Fq "\"$image\"" "$guide"; then
            echo "Missing $image in $guide" >&2
            exit 1
        fi
    done
    for line in '<a id="install"></a>' '<a id="setup"></a>' '<a id="codex"></a>' '<a id="update"></a>' '<a id="repair"></a>' \
        'brew install --cask misakago/tap/dji-vibe-mic' \
        'brew upgrade --cask dji-vibe-mic' 'brew uninstall --cask dji-vibe-mic'; do
        grep -Fqx "$line" "$guide" || { echo "Missing or stale entry in $guide: $line" >&2; exit 1; }
    done
done
tag="v$version"
source="dji-vibe-mic-$version.tar.gz"
recipe=dji-vibe-mic.rb
folder="dist/$tag"
mkdir -p build "$folder"
stage="$(mktemp -d "$PWD/build/release.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
if [[ "${1:-}" == --check ]]; then
    # Exercise the release generator locally without publishing a tag.
    git archive --format=tar.gz --prefix="dji-vibe-mic-$version/" HEAD > "$stage/$source"
    folder="$stage/fixture"
    mkdir "$folder"
else
    [[ $# == 0 && "$(git rev-parse "$tag^{commit}")" == "$(git rev-parse HEAD)" ]] || {
        echo "Expected HEAD to match $tag" >&2; exit 1
    }
    test -z "$(git status --porcelain)" || { echo 'The source tree has local changes.' >&2; exit 1; }
    url="https://github.com/Misakago/dji-vibe-mic/archive/refs/tags/$tag.tar.gz"
    curl --proto '=https' --proto-redir '=https' -fLsS --retry 3 --max-time 120 "$url" -o "$stage/$source"
fi
mkdir "$stage/expected" "$stage/received"
git archive HEAD | tar -xf - -C "$stage/expected"
tar -xzf "$stage/$source" -C "$stage/received"
test "$(ls -A "$stage/received")" = "dji-vibe-mic-$version"
diff -qr "$stage/expected" "$stage/received/dji-vibe-mic-$version" || {
    echo 'The archive differs from this commit. Refusing to publish.' >&2; exit 1
}
file_digest() { shasum -a 256 "$1" | cut -d ' ' -f 1; }
sha="$(file_digest "$stage/$source")"
sed -e "s/@VERSION@/$version/g" -e "s/@SHA@/$sha/g" Distribution/dji-vibe-mic.rb.in > "$stage/$recipe"
recipe_sha="$(file_digest "$stage/$recipe")"
printf '{"version":"%s","driver":"%s","sourceSHA256":"%s","caskSHA256":"%s","draft":false,"prerelease":false}\n' \
    "$version" "$driver" "$sha" "$recipe_sha" > "$stage/update.json"
notes=Distribution/ReleaseNotes.json
test "$(plutil -extract version raw "$notes")" = "$version" || {
    echo "Update $notes for $tag before publishing." >&2; exit 1
}
for language in en zh-Hans zh-Hant ja ko; do
    summary="$(plutil -extract "notes.$language" raw -expect string "$notes")"
    [[ -n "${summary//[[:space:]]/}" && ${#summary} -le 360 ]] || {
        echo "Expected a short summary in $language." >&2; exit 1
    }
done
plutil -insert notes -json "$(plutil -extract notes json -o - "$notes")" "$stage/update.json"
test "$(wc -c < "$stage/update.json")" -lt 4096
test "$(plutil -extract version raw "$stage/update.json")" = "$version"
test "$(plutil -extract driver raw "$stage/update.json")" = "$driver"
grep -Fqx "  version \"$version\"" "$stage/$recipe"
grep -Fqx "  sha256 \"$sha\"" "$stage/$recipe"
grep -Fqx '  url "https://github.com/Misakago/dji-vibe-mic/archive/refs/tags/v#{version}.tar.gz"' "$stage/$recipe"
grep -Fq 'args:       ["install", "/Applications", version.to_s, "--open-on-first-install"]' "$stage/$recipe"
grep -Fq 'args:       ["uninstall", "/Applications"]' "$stage/$recipe"
! grep -E '@(VERSION|SHA)@|auto_updates|sudo:[[:space:]]*true' "$stage/$recipe" || exit 1
(cd "$stage" && shasum -a 256 "$source" "$recipe" update.json > SHA256SUMS && shasum -a 256 -c SHA256SUMS)
cp "$stage/"{"$source","$recipe",update.json,SHA256SUMS} "$folder/"
echo "Verified $tag · HAL $driver · $sha"
