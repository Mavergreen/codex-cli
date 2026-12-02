# Application compatibility without the kernel patch

Patch0016 selects upstream registry Mio1.2.0, whose kqueue Waker registers before triggering.
Tokio1.52.3 accepts this version. No local crate-cache edits, vendoring or daemon timeouts.
The exact source archive checksum is50b7e5b27aa02a74bac8c3f23f448f8d87ff11f92d3aac1a6ed369ee08cc56c1.
All69 cached published source files were compared byte for byte with that authenticated crate.
The lock retains every other version/checksum from the original .172 minimal-probe lock.

Using the candidate's pinned Rust1.99.1-mavericks.23/clang22.1.8-mavericks.35 toolchain:

```sh
# cargo-env.sh from shipyard1.0.1003 supplies these variables on Linux.
# A native diagnostic can use the same pinned installed toolchain, no installation needed.
CARGO_TARGET_DIR=/private/tmp/codex-mio-compat-probe-target \
MACOSX_DEPLOYMENT_TARGET=10.9 \
CARGO_TARGET_X86_64_APPLE_DARWIN_LINKER=/usr/local/mavergreen/clang22/bin/clang++ \
cargo build --manifest-path diagnostics/mio-compat/Cargo.toml --locked --offline \
  --release --target x86_64-apple-darwin
sh diagnostics/mio-compat/run-unpatched.sh \
  /private/tmp/codex-mio-compat-probe-target/x86_64-apple-darwin/release
```

Observed on real10.9.5, without user_attach_trigger capability: unmodified Mio1.2.4 wake returns
success but delivers0events in500ms (exit101); new probes with Mio1.2.0 deliver1event in51.73544ms.
Tokio read120.496us, timer52.276868ms, read-timer52.86832ms, all exit through runtime drop.
Repeated probe passes128rounds/8192concurrent/coalesced wakes. All three binaries depend only
on libSystem. Minimal native compilation took12.88s. No full Codex compilation occurred.

Full prepared Codex source accepts `cargo metadata --locked --filter-platform x86_64-apple-darwin`
with Mio1.2.0/Tokio1.52.3 and unchanged lock after the intended patch and existing preparation.
Missing crate bodies were fetched at their original locked versions/checksums; no dependency update.
An exploratory `cargo update` normalized unrelated Windows-only edges; that scratch result was
rejected/restored, and none of those changes are in this patch. The complete --locked metadata
check then passed without modifying the original two-field compatibility lock.

This proves the selected runtime path on unpatched Mavericks, not a rebuilt Codex release.
A newly built candidate still needs strict Objective-C/compat guards, sandbox and full
standalone/daemon/update acceptance on unpatched10.9 before shipping. No kernel prerequisite
for this Mio bug is intended for the application-fixed release. The old immutable candidate and
its manifest/hashes are preserved; it does not contain this correction. No full build, merge,
signing or publication is authorized/performed here. The0.165 first-/rename UI delay remains
separately uncharacterized.

Kernel scope: the probes establish that the initial-trigger defect is present and the user_attach_trigger capability is absent. They do not inventory older kqueue_scan_restart, wait_result_prepost or signal_target_exit fixes and do not attest a fully stock kernel.
