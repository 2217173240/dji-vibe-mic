#!/usr/bin/env bash
# All source reads are pinned. This entry point does not fetch, switch branches or change the caller's checkout.
set -euo pipefail
export LC_ALL=C.UTF-8 OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1 DOTNET_CLI_WORKLOAD_UPDATE_NOTIFY_DISABLE=1
export GIT_NO_REPLACE_OBJECTS=1
unset PYTHONOPTIMIZE
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "${1:?local Git clone required, see README.md}" && pwd)"
out="${2:?new output directory required}"
if [[ -e "$out" ]]; then echo 'Choose a new output directory.' >&2; exit 1; fi
mkdir -p -- "$out"
out="$(cd "$out" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
snapshot(){
  git -C "$repo" cat-file -e "$2^{commit}"
  test "$(git -C "$repo" rev-parse "$2^{tree}")" = "$3"
  mkdir -p "$work/$1"
  git -C "$repo" archive --format=tar "$2" | tar -xf - -C "$work/$1"
}
snapshot base e389c3723505b6cd27208f2e4934ddcace7080c6 4e063b0e31dc13d25d6f23964206f07e06d9616d
snapshot v202 19cae4f2bf710b5c840a35df827162d86387ea44 b8c5c0d1c637202c7ad29a2c075ff8e27abd8c5c
snapshot p24 e74e072913c0b4ca9fcf9f29a3a0fc1eaaa4b1fd 1c5afe2aa25e72dc2ea2873d2dc73741adeafe4f
snapshot p25 6b27db72fb6f99d4d6967d6d0a43d53d026afc40 9e18f358f628dad44523a5330da5d2c7c974c14a
python3 "$here/physics.py" "$out"
python3 "$here/confirm.py" "$work/v202" "$work/p24" "$out"
python3 "$here/comparison.py" "$work/v202" "$work/p25" | tee "$out/discovery.txt"
grep -F 'Names 221229 priorBT 774 BTadded 465 existingUSB 2558 USBchanges 0 naiveNewUSB 1029' "$out/discovery.txt" >/dev/null
bash "$here/run-usb.sh" "$work/v202" | tee "$out/usb.txt"
bash "$here/run-usb.sh" "$work/p24" > "$out/usb-p24.txt"
cmp "$out/usb.txt" "$out/usb-p24.txt"
if git -C "$repo" cat-file -e '4530602bc5ab2fd95d5ce81c6d7599c9c981176a^{commit}' 2>/dev/null; then
  python3 "$here/windows-review.py" "$repo" | tee "$out/windows-review.txt"
else
  echo 'SKIP optional PR #9 snapshot unavailable.'
fi
bash "$here/run-diff.sh" "$work/base" "$work/v202" 100000 | tee "$out/differential.txt"
grep -F 'audio 12086271 controls 554793 interruptions 22696' "$out/differential.txt" >/dev/null
bash "$here/run-dsp.sh" "$work/v202" "$out"
bash "$here/run-buffer.sh" "$work/v202" "$out"
python3 "$here/compare-startup.py" "$work/v202" "$out"
python3 "$here/startup-bounds.py" "$work/v202" "$out"
if [[ -n "${3:-}" ]]; then
  for flavor in fixed_point floating_point; do test -x "$3/$flavor/LC3plus"; done
  python3 "$here/interop.py" "$work/v202" "$3" "$out"
  python3 "$here/wire.py" "$work/v202" "$3" "$out"
else
  echo 'SKIP optional ETSI runs. Supply both prebuilt reference encoders as described in README.md.'
fi
python3 "$here/check.py" "$out"
echo "Results at $out"
