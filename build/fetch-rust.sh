#!/bin/sh
# platform: macOS-only -- a Linux build takes its Rust from shipyard's cargo-env.sh (build/codex-build-env.sh)
#   usage: fetch-rust.sh     prints the prefix of the pinned Mavergreen/rust toolchain for this host
#          On an x86_64 Mac (10.9 or modern) that is rust, from shipyard's fetch_rust.sh: the installed
#          one when it is the release components/rust/version names, else that release's pkg, verified,
#          extracted into shipyard's cache and seen to run. On Apple Silicon it is rust-cross, which runs
#          there and targets 10.9 (build/rust-toolchain.sh decides), extracted under the build root by
#          shipyard's fetch_product_pkg.sh. Either way the products its programs load come with it, and
#          nothing is installed, so no root is needed and the build uses exactly the pinned toolchain.
set -eu
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
MAVERICKS_BUILD_DIR=$HERE
export MAVERICKS_BUILD_DIR
. "$HERE/lib.sh"

short=$(sh "$HERE/rust-toolchain.sh" "$(sh "$SHIPYARD_SCRIPTS/mavericks_mode.sh")" "$(uname -m)")
if [ "$short" = rust ]; then exec sh "$SHIPYARD_SCRIPTS/fetch_rust.sh" "$MAVERICKS_ROOT/components/rust"; fi

RUST_VERSION=$(tr -d '[:space:]' < "$MAVERICKS_ROOT/components/rust/version")
[ -n "$RUST_VERSION" ] || { echo "fetch-rust: empty components/rust/version" >&2; exit 1; }
BUILD_ROOT=$(mavericks_build_root)
tc=$(sh "$SHIPYARD_SCRIPTS/fetch_product_pkg.sh" --with-deps "$short" "$RUST_VERSION" "$BUILD_ROOT/toolchain/$short-$RUST_VERSION/$short")
for tool in cargo rustc; do
  "$tc/bin/$tool" --version > /dev/null || { echo "fetch-rust: $short-$RUST_VERSION's $tool does not run" >&2; exit 1; }
done
printf '%s\n' "$tc"
