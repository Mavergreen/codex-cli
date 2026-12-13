#!/bin/sh
# platform: host-agnostic -- plain sh over fake link maps and target trees
# spec: build/objc-object-dirs.sh header -- the directories under the target that a link map's objects
#       came from, in either cargo layout: release/deps before cargo 1.100, release/build/CRATE/HASH/out after.
#   usage: sh tests/objc-object-dirs-test.sh
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup
S="$H_REPO/build/objc-object-dirs.sh"
T="$H/target"
R="$T/x86_64-apple-darwin/release"

# map OBJECT...: a link map whose object files are OBJECT...
map() {
  { echo "# Path: codex"; echo "# Arch: x86_64"; echo "# Object files:"; echo "[  0] linker synthesized"
    i=1; for o in "$@"; do printf '[%3d] %s\n' "$i" "$o"; i=$((i + 1)); done
    echo "# Sections:"; echo "# Address Size Segment Section"; echo "0x100001000 0x10 __TEXT __text"; } > "$H/codex.map"
}

# cargo before 1.100: every object in release/deps, the codegen temps in a rustc dir already gone
mkdir -p "$R/deps"
map "$R/deps/codex-1.a.rcgu.o" "$R/deps/codex-1.b.rcgu.o" "$R/deps/rustcAbC/symbols.o" \
  "$H/toolchain/lib/libclang_rt.osx.a(foo.o)" "$H/recaulk/lib/librecaulk-objc.a"
h_assert_eq "$R/deps" "$(sh "$S" "$H/codex.map" "$T")" "the old layout names release/deps once"

# cargo 1.100: each unit's objects in its own release/build/CRATE/HASH/out
rm -rf "$R/deps"
mkdir -p "$R/build/codex-cli/0123456789abcdef/out" "$R/build/arboard/fedcba9876543210/out"
map "$R/build/codex-cli/0123456789abcdef/out/codex-1.a.rcgu.o" \
  "$R/build/codex-cli/0123456789abcdef/out/codex-1.b.rcgu.o" \
  "$R/build/arboard/fedcba9876543210/out/libarboard-1.rlib(arboard-1.arboard.0.rcgu.o)" \
  "$R/build/codex-cli/0123456789abcdef/out/rustcXyZ/symbols.o" \
  "$H/toolchain/lib/libclang_rt.osx.a(foo.o)"
h_assert_eq "$R/build/codex-cli/0123456789abcdef/out
$R/build/arboard/fedcba9876543210/out" "$(sh "$S" "$H/codex.map" "$T")" \
  "the new layout names each existing out dir under the target, in map order, once"

# a map with no object under the target names nothing, and is not an error
map "$H/toolchain/lib/libclang_rt.osx.a(foo.o)"
h_assert_eq "" "$(sh "$S" "$H/codex.map" "$T")" "objects outside the target name no directory"

h_assert_fails sh "$S" "$H/absent.map" "$T"
h_assert_fails sh "$S" "$H/codex.map"
h_done
