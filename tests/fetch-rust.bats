#!/usr/bin/env bats
# platform: host-agnostic -- uname and shipyard's fetchers are stand-ins; shipyard's own tests cover the fetching

setup() {
  export PRODUCT_ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
  real="${SHIPYARD_SCRIPTS:?set SHIPYARD_SCRIPTS}"
  export SHIPYARD_SCRIPTS="$BATS_TEST_TMPDIR/scripts" MAVERICKS_BUILD_ROOT="$BATS_TEST_TMPDIR/local-build"
  version=$(tr -d '[:space:]' < "$PRODUCT_ROOT/components/rust/version")
  mkdir -p "$SHIPYARD_SCRIPTS" "$BATS_TEST_TMPDIR/bin" "$BATS_TEST_TMPDIR/tc/bin"
  for f in "$real"/*; do ln -s "$f" "$SHIPYARD_SCRIPTS/"; done
  for t in cargo rustc; do tool "$t" 0; done
  for f in fetch_rust.sh fetch_product_pkg.sh; do
    rm "$SHIPYARD_SCRIPTS/$f"
    printf '#!/bin/sh\necho "%s $*" >> "%s"\necho "%s"\n' "$f" "$BATS_TEST_TMPDIR/calls" "$BATS_TEST_TMPDIR/tc" > "$SHIPYARD_SCRIPTS/$f"
  done
  rm "$SHIPYARD_SCRIPTS/mavericks_mode.sh"; echo 'echo modern' > "$SHIPYARD_SCRIPTS/mavericks_mode.sh"
  export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
}
tool() { printf '#!/bin/sh\necho %s\nexit %s\n' "$1" "$2" > "$BATS_TEST_TMPDIR/tc/bin/$1"; chmod +x "$BATS_TEST_TMPDIR/tc/bin/$1"; }
arch() { printf '#!/bin/sh\n[ "$1" = -m ] && echo %s || echo Darwin\n' "$1" > "$BATS_TEST_TMPDIR/bin/uname"; chmod +x "$BATS_TEST_TMPDIR/bin/uname"; }

@test "an x86_64 Mac's toolchain is shipyard's fetch_rust.sh's, at this repo's pin" {
  arch x86_64
  out=$(sh "$PRODUCT_ROOT/build/fetch-rust.sh")
  [ "$out" = "$BATS_TEST_TMPDIR/tc" ]
  [ "$(cat "$BATS_TEST_TMPDIR/calls")" = "fetch_rust.sh $PRODUCT_ROOT/components/rust" ] || { cat "$BATS_TEST_TMPDIR/calls"; false; }
}

@test "Apple Silicon's is the pinned rust-cross pkg, with the products it loads, under the build root" {
  arch arm64
  out=$(sh "$PRODUCT_ROOT/build/fetch-rust.sh")
  [ "$out" = "$BATS_TEST_TMPDIR/tc" ]
  root=$(sh "$PRODUCT_ROOT/build/resolve-build-root.sh")
  [ "$(cat "$BATS_TEST_TMPDIR/calls")" = "fetch_product_pkg.sh --with-deps rust-cross $version $root/toolchain/rust-cross-$version/rust-cross" ] ||
    { cat "$BATS_TEST_TMPDIR/calls"; false; }
}

@test "a rust-cross whose cargo does not run is refused" {
  arch arm64; tool cargo 133
  run sh "$PRODUCT_ROOT/build/fetch-rust.sh"
  [ "$status" -eq 1 ]
  [[ "$output" == *"cargo does not run"* ]] || { echo "$output"; false; }
}

@test "a failed fetch prints no prefix" {
  for a in x86_64 arm64; do
    arch "$a"
    for f in fetch_rust.sh fetch_product_pkg.sh; do echo 'exit 1' > "$SHIPYARD_SCRIPTS/$f"; done
    run sh "$PRODUCT_ROOT/build/fetch-rust.sh"
    [ "$status" -ne 0 ] && [ -z "$output" ] || { echo "$a: $output"; false; }
  done
}
