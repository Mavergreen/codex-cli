#!/bin/sh
# platform: host-agnostic -- apply the application dependency patch to upstream-shaped lock data
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup
mkdir -p "$H/source/codex-rs"
cat > "$H/source/codex-rs/Cargo.lock" <<'LOCK'

[[package]]
name = "mio"
version = "1.2.4"
source = "registry+https://github.com/rust-lang/crates.io-index"
checksum = "1788edb87fdc09c7e26304471e2f5be8cdefb1b6930d6e3985fc02ff53bf86ee"
dependencies = [
 "libc",
 "log",
 "wasi",
 "windows-sys 0.61.2",
]
LOCK
patch_file="$H_REPO/patches/0016-mio-mavericks-waker.patch"
rc=0; out="$(git -C "$H/source" apply "$patch_file" 2>&1)" || rc=$?
h_assert_eq 0 "$rc" "Mio compatibility patch applies ($out)"
h_assert_contains "$(cat "$H/source/codex-rs/Cargo.lock")" 'version = "1.2.0"' "application uses registered-waker release"
h_assert_contains "$(cat "$H/source/codex-rs/Cargo.lock")" 'checksum = "50b7e5b27aa02a74bac8c3f23f448f8d87ff11f92d3aac1a6ed369ee08cc56c1"' "application retains registry provenance"
h_done
