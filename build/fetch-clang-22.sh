#!/bin/sh
# platform: macOS-only -- compiler selection uses shipyard's shared fetcher.
#   usage: fetch-clang-22.sh clang22|clang22-cross|libcxx22
#          The compiler prefix includes the SDK wiring. Codex also needs the pinned libcxx22
#          pkg for the native protoc runtime, which the shared compiler fetcher does not supply.
#          CLANG22_RELEASES_URL overrides the libcxx22 download base (tests).
set -eu
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
MAVERICKS_BUILD_DIR=$HERE
export MAVERICKS_BUILD_DIR
. "$HERE/lib.sh"

[ "$#" -eq 1 ] || { echo "usage: fetch-clang-22.sh clang22|clang22-cross|libcxx22" >&2; exit 2; }
short=$1
case "$short" in
  clang22) CLANG22_HOST=mac109 exec sh "$SHIPYARD_SCRIPTS/fetch_clang22.sh" "$MAVERICKS_ROOT/components/clang-22" ;;
  clang22-cross) CLANG22_HOST=mac exec sh "$SHIPYARD_SCRIPTS/fetch_clang22.sh" "$MAVERICKS_ROOT/components/clang-22" ;;
  libcxx22) stem=libcxx22; probe=lib/libc++.1.dylib ;;
  *) echo "fetch-clang-22: no Mavergreen/clang-22 product '$short'" >&2; exit 2 ;;
esac
BUILD_ROOT=$(mavericks_build_root)
VERSION=$(tr -d '[:space:]' < "$MAVERICKS_ROOT/components/clang-22/version")
[ -n "$VERSION" ] || { echo "fetch-clang-22: empty components/clang-22/version" >&2; exit 1; }
exec sh "$HERE/fetch-release-pkg.sh" fetch-clang-22 \
  "${CLANG22_RELEASES_URL:-https://github.com/Mavergreen/clang-22/releases/download}/$VERSION" \
  "$stem-$VERSION.pkg" "$stem" "$BUILD_ROOT/toolchain/$short-$VERSION" \
  "usr/local/mavergreen/$short" "$probe"
