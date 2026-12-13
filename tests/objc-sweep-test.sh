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
h_assert_contains "$E" '--provider-prefix "$PREFIX" --link-map "$MAP"' "codex's strict pass gets the map its evidence names"
h_assert_contains "$E" 'dirs=$(sh "$HERE/objc-object-dirs.sh" "$MAP" "$TARGET")' "and the directories its objects came from"
h_assert_contains "$E" 'set -- "$@" --object-dir "$d"' "each as an --object-dir"
G=$(cat "$H_REPO/build/compat-guard.sh")
h_assert_contains "$G" 'LINKMAP="$BUILD_ROOT/objc-$MODE/linkmaps/codex.map"' "the gate gives codex the map its proof names"
h_assert_contains "$G" 'OBJDIRS=$(sh "$HERE/objc-object-dirs.sh" "$LINKMAP" "$(mavericks_build_root)/codex-$MODE-target")' "and the directories its objects came from"
h_assert_contains "$G" '"MAVERGREEN_OBJC_LINK_MAP=$LINKMAP"' "as shipyard's guard takes them"
h_done
