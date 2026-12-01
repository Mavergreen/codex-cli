#!/bin/sh
# Diagnostic branch only: minimal locked probe build, no Codex or kernel changes.
# Usage: released shipyard cargo-env.sh exports, then build-linux.sh OUT
set -eu
[ "$(uname -s)" = Linux ] || { echo 'build-linux: Linux cross-build only' >&2; exit 2; }
[ "$#" -eq 1 ] || { echo 'usage: build-linux.sh OUT' >&2; exit 2; }
: "${CARGO:?use pinned shipyard cargo-env.sh}" "${RUSTC:?}" "${OTOOL:?}" "${LIPO:?}" "${CARGO_TARGET_X86_64_APPLE_DARWIN_LINKER:?}"
[ "${MACOSX_DEPLOYMENT_TARGET:-}" = 10.9 ] || { echo 'build-linux: expected deployment target 10.9' >&2; exit 2; }
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
case "$1" in /*) out=$1 ;; *) out=$PWD/$1 ;; esac
: "${MAVERICKS_BUILD_ROOT:?set an external build root}"
export CARGO_TARGET_DIR="$MAVERICKS_BUILD_ROOT/runtime-probes-target"
"$CARGO" build --locked --release --target x86_64-apple-darwin --manifest-path "$here/Cargo.toml"
mkdir -p "$out"
for probe in mio-wake-probe tokio-wait-probe; do
  cp "$CARGO_TARGET_DIR/x86_64-apple-darwin/release/$probe" "$out/$probe"
  [ "$("$LIPO" -archs "$out/$probe" | tr -d "[:space:]")" = x86_64 ] || { echo "wrong probe architecture: $probe" >&2; exit 1; }
  "$OTOOL" -L "$out/$probe" > "$out/$probe.dylibs"
  awk 'NR>1 { n++; if ($1!="/usr/lib/libSystem.B.dylib") bad=1 } END { exit bad || n!=1 }' "$out/$probe.dylibs" || {
    cat "$out/$probe.dylibs" >&2; echo "unexpected runtime dependency: $probe" >&2; exit 1;
  }
done
cp "$here/run-mio-tokio.sh" "$here/Cargo.lock" "$out/"
{
  "$RUSTC" -vV
  printf 'mio=1.2.4\ntokio=1.52.3\ntarget=x86_64-apple-darwin\ndeployment_target=10.9\n'
  sha256sum "$here/Cargo.lock" "$here/src/bin/"*.rs
} > "$out/build-evidence.txt"
(cd "$out" && sha256sum mio-wake-probe tokio-wait-probe run-mio-tokio.sh Cargo.lock build-evidence.txt > SHA256SUMS)
