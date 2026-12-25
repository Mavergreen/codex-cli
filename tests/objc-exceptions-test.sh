#!/bin/sh
# platform: host-agnostic -- plain sh over a copy of the repo's declarations
# spec: build/objc-exceptions.sh header -- the proof's strict run excuses exactly the reviewed objc-api
#       records INGREDIENTS.md declares for that binary, as shipyard's compat guard does.
#   usage: sh tests/objc-exceptions-test.sh
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup
: "${SHIPYARD_SCRIPTS:?set SHIPYARD_SCRIPTS}"
R="$H/repo"; mkdir -p "$R/build" "$R/objc"
cp "$H_REPO/build/objc-exceptions.sh" "$H_REPO/build/lib.sh" "$H_REPO/build/msc.sh" "$R/build/"
printf '{}\n' > "$R/objc/e.json"
declare_devs() { { printf '## Conformance deviations\n\n'; cat; } > "$R/INGREDIENTS.md"; }
run() { rc=0; out=$(sh "$R/build/objc-exceptions.sh" "$1" 2>"$H/err") || rc=$?; err=$(cat "$H/err"); }
TOP=$(cd "$R" && pwd -P); T=$(printf '\t')

declare_devs <<'D'
- objc-api:codex: evidence=objc/e.json#one first reason; with punctuation
- objc-api:codex: evidence=objc/e.json#two second reason
D
run codex
h_assert_eq 0 "$rc" "declared records are listed"
h_assert_eq "$TOP/objc/e.json${T}one${T}first reason; with punctuation
$TOP/objc/e.json${T}two${T}second reason" "$out" "each as EVIDENCE, id and the reason word for word"
run codex-code-mode-host
h_assert_eq "0:" "$rc:$out" "a record for codex excuses nothing in codex-code-mode-host"

declare_devs <<'D'
- objc-api:codex: evidence=objc/gone.json#one a reason
D
run codex
h_assert_eq 4 "$rc" "missing evidence is cannot-measure"
h_assert_contains "$err" "not a plain file" "and says why"
printf '{}\n' > "$H/outside.json"
declare_devs <<'D'
- objc-api:codex: evidence=../outside.json#one a reason
D
run codex
h_assert_eq 4 "$rc" "evidence outside the repo is cannot-measure"
ln -s "$H/outside.json" "$R/objc/link.json"
declare_devs <<'D'
- objc-api:codex: evidence=objc/link.json#one a reason
D
run codex
h_assert_eq 4 "$rc" "evidence through a symlink is cannot-measure"
mkdir -p "$R/objc/sub"
for p in /objc/e.json objc/sub/../e.json; do
  declare_devs <<D
- objc-api:codex: evidence=$p#one a reason
D
  run codex
  h_assert_eq 4 "$rc" "evidence spelled $p is refused, as shipyard's guard refuses it"
done
declare_devs <<D
- objc-api:codex: evidence=objc/e.json#one a${T}tab
D
run codex
h_assert_eq 4 "$rc" "a tab, the list's separator, is refused"
declare_devs <<'D'
- objc-api:codex:
D
run codex
h_assert_eq 4 "$rc" "a malformed declaration is cannot-measure, never no excuses"
declare_devs <<'D'
- objc-api:codex*: evidence=objc/e.json#one both
D
run codex-code-mode-host
h_assert_eq "$TOP/objc/e.json${T}one${T}both" "$out" "a glob over both binaries reaches the host too"

rc=0; real=$(sh "$H_REPO/build/objc-exceptions.sh" codex) || rc=$?
h_assert_eq 0 "$rc" "this repo's own declarations are readable"
h_assert_eq "$(sh "$SHIPYARD_SCRIPTS/deviations.sh" "$H_REPO" | grep -c '^objc-api codex')" "$(printf '%s\n' "$real" | grep -c .)" "and every one is listed"
E=$(cat "$H_REPO/build/objc-build-evidence.sh")
h_assert_contains "$E" 'sh "$HERE/objc-exceptions.sh" "$name" > "$exceptions"' "the proof reads each binary's records"
h_assert_contains "$E" 'set -- "$@" --exceptions "$exceptions"' "and hands them to the strict run"
h_done
