#!/bin/sh
# platform: host-agnostic -- plain sh over the repo's own files
# spec: shipyard scripts/objc-resolve.sh and objc-compat.sh headers -- --dsym is the artifact's dSYM, through
#       which Drydock resolves a reviewed path and a send that were inlined; build-codex.sh makes each one.
#   usage: sh tests/objc-dsym-test.sh
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup
E=$(cat "$H_REPO/build/objc-build-evidence.sh")
h_assert_contains "$E" 'DSYMS="$OBJC/dsym"' "the dSYMs are the ones build-codex.sh made beside the link map"
h_assert_contains "$E" '--artifact "$ART/codex" --reviewed "$REVIEWED" --dsym "$DSYMS/codex.dSYM"' "codex's rows resolve through its dSYM"
h_assert_contains "$E" '--artifact "$ART/codex-code-mode-host" --reviewed "$REVIEWED_HOST" --dsym "$DSYMS/codex-code-mode-host.dSYM"' "and the host's through its own"
h_assert_contains "$E" 'set -- "$@" --dsym "$DSYMS/$name.dSYM"' "each strict pass gets its binary's dSYM"
h_assert_contains "$E" '"$DSYMS/codex.dSYM/Contents/Resources/DWARF/codex"' "the proof's identity covers codex's DWARF"
h_assert_contains "$E" '"$DSYMS/codex-code-mode-host.dSYM/Contents/Resources/DWARF/codex-code-mode-host"' "and the host's"
h_done
