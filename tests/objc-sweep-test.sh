#!/bin/sh
# platform: host-agnostic -- plain sh over the repo's own files
# spec: shipyard scripts/objc-compat.sh header -- --link-map, the map the evidence names, and each --object-dir
#       let the analyzer attest which bytes of __text are relocations, so data in code is not read as a reference.
#   usage: sh tests/objc-sweep-test.sh
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup
E=$(cat "$H_REPO/build/objc-build-evidence.sh")
h_assert_contains "$E" 'TARGET="$BUILD_ROOT/codex-$MODE-target"' "the objects are the ones build-codex.sh linked"
h_assert_contains "$E" 'dirs=$(sh "$HERE/objc-object-dirs.sh" "$MAP" "$TARGET")' "use the directories the map names"
h_assert_contains "$E" '--build-evidence "$EV" --provider-prefix "$PREFIX"' "strict analysis keeps the provider and evidence"
h_assert_contains "$E" 'run_objc codex "$drydock/bin/drydock-objc" resolve' "resolve gets the link inputs"
h_assert_contains "$E" 'run_objc "$name" sh "$SHIPYARD_SCRIPTS/objc-compat.sh"' "strict analysis uses the same inputs"
h_assert_contains "$E" 'sh "$SHIPYARD_SCRIPTS/objc-resolve.sh" --artifact "$ART/codex-code-mode-host"' "host resolution stays independent"
# Exercise the argument builder with paths containing spaces and a command that fails.
sed -n '/^run_objc() {/,/^}/p' "$H_REPO/build/objc-build-evidence.sh" > "$H/run.sh"
. "$H/run.sh"
MAP="$H/codex.map"
dirs="$H/first dir
$H/second dir"
record_args() { printf '%s\n' "$@"; return 4; }
rc=0
run_objc codex record_args --dsym "$H/codex.dSYM" > "$H/args" || rc=$?
h_assert_eq 4 "$rc" "resolver failure reaches the caller"
h_assert_eq "--dsym
$H/codex.dSYM
--link-map
$MAP
--object-dir
$H/first dir
--object-dir
$H/second dir" "$(cat "$H/args")" "pass each object directory separately"
run_objc codex-code-mode-host printf '%s\n' host > "$H/args"
h_assert_eq host "$(cat "$H/args")" "no CLI map or objects for the host"
G=$(cat "$H_REPO/build/compat-guard.sh")
h_assert_contains "$G" 'LINKMAP="$BUILD_ROOT/objc-$MODE/linkmaps/codex.map"' "the gate gives codex the map its proof names"
h_assert_contains "$G" 'OBJDIRS=$(sh "$HERE/objc-object-dirs.sh" "$LINKMAP" "$(mavericks_build_root)/codex-$MODE-target")' "and the directories its objects came from"
h_assert_contains "$G" '"MAVERGREEN_OBJC_LINK_MAP=$LINKMAP"' "as shipyard's guard takes them"
h_done
