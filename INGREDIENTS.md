# Build ingredients

| Ingredient | Pin | Use |
| --- | --- | --- |
| OpenAI Codex | `components/codex/version`: `REF=rust-v0.161.0`, `DIGEST=979011409de0a60b52f179721948e65531d26144`, the family's tag-with-commit pin. Renovate (`git-refs` on `openai/codex`, with a versioning that admits only `rust-v<x.y.z>`, so prereleases such as `rust-v0.162.0-alpha.1` are never proposed) moves REF and DIGEST together. A bump publishes a Codex build, never a pkg | CLI source and Cargo workspace, built into the Codex builds the package installs |
| Mavergreen Rust toolchain (`rust` on 10.9, `rust-cross` on a modern Mac) | `components/rust/version` (`1.99.0-mavericks.2`, the first release whose `rustc` defers its back-fill to a linker that already links `librecaulk.a`, as clang-22's `clang++` does); on a Mac, shipyard's `fetch_rust.sh` (`rust`) or `fetch_product_pkg.sh --with-deps` (`rust-cross`) verifies the released `.pkg` against the release's `SHA256SUMS` and extracts it with the openssl35 its `cargo` loads, never installing it; an installed `rust` at the pinned release is used as it is. Renovate tracks it (`github-releases` on `Mavergreen/rust`, `-mavericks.N` versioning); a merged bump publishes a Codex build, never a pkg. `build/check-rust-pin.sh` refuses a pin whose upstream version is older than Codex's `rust-toolchain.toml` channel (`1.95.0`); a newer one builds it | Rust compiler, Cargo, and target support for `x86_64-apple-darwin` on 10.9 |
| Mavergreen clang-22 (`clang22` on 10.9, `clang22-cross` on a modern Mac, and `libcxx22`) | `components/clang-22/version` (`22.1.1-mavericks.8`). On macOS, Shipyard's `fetch_clang22.sh` selects the pinned compiler and prepares its SDK path. Codex fetches the native `libcxx22` pkg separately, verifies it against `SHA256SUMS` and extracts it under the build root. Linux uses Shipyard's `cargo-env.sh`. Renovate tracks it (`github-releases` on `Mavergreen/clang-22`, `-mavericks.N` versioning); a merged bump publishes a Codex build, never a pkg | C and C++ compiler for Codex's native dependencies (`CC_x86_64_apple_darwin`, `CXX_x86_64_apple_darwin`), and its `clang++` is the linker (`CARGO_TARGET_X86_64_APPLE_DARWIN_LINKER`). `libcxx22` is the libc++ runtime that the build-time `protoc` runs on, natively only. It is never linked into the shipped binaries |
| Mavergreen Recaulk Objective-C provider (`recaulk.nsworkspace.open-urls.v1`) | `components/recaulk/version` (`20261201.1`, a Recaulk release tag, `YYYYMMDD.N`), the release that carries the provider and its source receipt (`share/recaulk/objc-source.receipt`). The released pkg is fetched and verified against the release's `SHA256SUMS` by shipyard's `fetch_product_pkg.sh` and extracted under the build root, never installed. A development build names a staged prefix (Recaulk's `build/build-objc.sh STAGE WORK`) with `CODEX_DEV_RECAULK_PREFIX`: its manifest says `recaulk_origin=development`, its version is `<codex>-mavericks.0`, and packaging refuses it. Renovate tracks the pin (`github-releases` on `Mavergreen/recaulk`, `YYYYMMDD.N` versioning); a bump must pass the gate test (`tests/objc-gate-test.sh`) and the publication check before it merges, and a merged bump publishes a Codex build, never a pkg | `lib/librecaulk-objc.a`, linked into the `codex` binary alone by patch 0014 with shipyard's `objc-provider-link-args.sh` arguments, back-fills `-[NSWorkspace openURLs:withApplicationAtURL:options:configuration:error:]`, which `codex login` sends through `webbrowser`, on 10.9 |
| Mavergreen shipyard | `v1.0.1274` or later: that release's `fetch_product_pkg.sh --with-deps` gives a Mac a Rust that runs, and `v1.0.1273` added `objc-exceptions.sh`. The fetch scripts verify their downloads (clang-22 and `rusty_v8`) with `shipyard_fetch_verified`, called by its canonical name in `build/fetch-release-pkg.sh` and `build/fetch-rusty-v8.sh`, so they do not depend on the `mav_*` aliases. The workflows pin `Mavergreen/shipyard/...@v1`, which Renovate's github-actions manager tracks, and `@v1` moving publishes nothing by itself | SDK, build mode, source fetch, compatibility, and package helpers |
| Wowfunhappy's AquaTransport (runtime requirement, not a build input) | `components/aquatransport/min-version`, the oldest release that has the TLS fixes Codex's native-tls needs: 2026.10.25. Before such a release existed it held `unreleased`, which the release workflow (`build/check-aquatransport-pin.sh`), both workflows' 10.9 jobs and the nightly `reconcile.yml` still refuse, so no pkg or build can be published from that pin. The pin is copied to `tree/share/codex-cli/aquatransport-min-version`, and a test keeps the two identical. When the pin moves, the Mavericks VM image (Mavergreen/mavericks-vm) must carry at least that release; the VM jobs refuse an older one. Not on Renovate: AquaTransport is a dmg, not a tracked release | The launcher reads the `Wowfunhappy.AquaTransport` pkg receipt (`pkgutil --pkg-info`, `YYYY.MM.DD`) and refuses to run Codex without it or with an older one, because Codex's HTTPS clients use native-tls, which goes through AquaTransport on 10.9 (patch 0001 once forced rustls instead). AquaTransport speaks TLS 1.0 to 1.3, so Codex's native-tls to rustls fallback, which exists because modern macOS's Secure Transport lacks TLS 1.3, is not needed here. Two paths still verify through rustls, with roots that `rustls-native-certs` reads from the 10.9 keychain: WebSockets (`codex-websocket-client` always uses rustls) and the OTLP gRPC exporter. On those paths AquaTransport's ModernRootCertificates may still matter, which release testing checks. The `codex-http-client` tests of that fallback pass on 10.9 with 2026.10.25, which returns stock Secure Transport's handshake failure codes. The family's 10.9 VM image already carries AquaTransport, so the VM jobs install nothing and only check the receipt |
| Sparkle, in the updater | shipyard's `fetch_sparkle_framework.sh`, pinned by hash there; the family EdDSA public key is `updater/ed25519_key.pub`, the same file every Mavergreen product carries | Update channel for the package itself: the launcher, the installer and the updater. Codex builds never go through it. Untrackable here: shipyard owns the Sparkle pin |
| OpenAI prebuilt `rusty_v8` | Derived from Codex's `Cargo.lock` (`v8` package), so a Codex bump moves it with no separate pin and Renovate tracks nothing extra; verified against upstream's published `.sha256` checksums file | Static V8 archive linked into `codex-code-mode-host`; prebuilt because building V8 needs Chromium's toolchain and python3, which a native 10.9 build lacks. `build/strip-v8-cxxabi.sh` links a copy without V8's own libc++abi (16 members, recorded as `rusty_v8_removed`), so the host has one C++ runtime: 10.9's libc++abi and Recaulk. V8 keeps its private libc++ (`std::__Cr`), whose names cannot collide |

This product ships in two streams from this one repo. **Codex builds** are what users run: each is
one tarball in upstream's package layout, published to this repo's `codex-builds` release (the
builds channel, below) and installed by `codex update` or the launcher's first run into the user's
`~/.codex/packages/standalone`. The **pkg**, `codex-cli-<YYYYMMDD.N>.pkg`, carries no Codex binary:
only the launcher, the installer, `requires` and the Sparkle updater. Every ingredient in the table
above is an ingredient of the Codex builds; the pkg is built from `tree/`, `updater/` and shipyard
alone, so it is its own upstream, versioned by `UPSTREAM_VERSION` (the pkg's own date, `YYYYMMDD`).
`components/codex/min-pkg` is the oldest pkg (`YYYYMMDD.N`) the current source needs, or empty; each
build records it in its channel metadata (see "A build that needs a newer pkg").

`rg`, `ed25519`, `computer-use-macosx` and `agent-command-shims` are required at install and run time
(`tree/share/codex-cli/requires`, checked by the pkg's preinstall and by the launcher). The pkg does
not ship them, and the standalone archive bundles them (see "Standalone archive"). The launcher
hands Codex the computer-use-macosx MCP server (see "Computer use") and its shell commands Agent
Command Shims (see "Shell commands"). Each build's
`codex-path/rg` is a two-line script that runs the rg Codex is handed in `CODEX_MAVERGREEN_RG` (the
archive's own), else the `rg` package's `/usr/local/mavergreen/rg/bin/rg`. The installer checks
each build's signature with the archive's `ed25519-verify`, else the `ed25519` product's beside its
tree. What CI tests against is
pinned all the same: the 10.9 smokes install, and `builds.yml` signs with, the releases named in
`components/rg/version`, `components/ed25519/version`, `components/computer-use-macosx/version` and
`components/agent-command-shims/version`, which shipyard's
`install-products.sh --fetch-to` fetches with their requires and checks against each release's `SHA256SUMS`, and Renovate's
`github-releases` moves. The pins say
what was tested, not what a user needs: `requires` asks for the packages, at any version.

Codex is fetched into a host-local build root with shipyard's `clone_pinned.sh`. The exact Codex
commit is verified before committed `patches/*.patch` files are applied. `patches/README.md` says
what each patch changes and why, and `PROVENANCE.md` says where they came from. The `codex/`
directory is an ignored inspection checkout and is never a build input. The Rust toolchain is
fetched and verified independently from its release. Build and transfer staging directories
must remain outside this product source tree; `MAVERICKS_BUILD_ROOT` overrides the default
`${TMPDIR:-/tmp}/mm-build`.

`build/build-codex.sh native` runs on ultimate-hat (Mac OS X 10.9). It fetches the released Mavergreen
Rust toolchain and builds Codex CLI for `x86_64-apple-darwin`. `build/build-codex.sh cross` runs on modern
macOS. Both modes use shipyard's pinned 10.9 SDK, which is also the SDK the clang-22 product compiles against. Both paths set `MACOSX_DEPLOYMENT_TARGET=10.9`, use
Cargo's locked dependency graph, and set `CARGO_NET_GIT_FETCH_WITH_CLI=true` for nested Git sources.
Cargo home, target output, extracted toolchains, and transfer staging stay under the local build root.

`codex-cli` and `codex-code-mode-host` are built and transferred together: Codex finds the host in
its package's `bin/`. The host links V8, so the build fetches OpenAI's prebuilt
`rusty_v8` archive with `build/fetch-rusty-v8.sh` (the one declared non-Mavergreen input) and records
`rusty_v8_version` in the build manifest. No build includes `codex-voice-host`, the
native voice runtime, or `codex-resources/voice`; voice support is deferred. The native build on ultimate-hat was last run on 2026-10-17,
in `MAVERICKS_BUILD_ROOT=$HOME/Library/Caches/mm-build` (macOS sweeps `$TMPDIR` nightly). Testing the
current self-updating layout end to end on 10.9 waits for the AquaTransport release with the TLS fixes
Codex needs: see `docs/compatibility-matrix.md`.

## Declared state

- upstream: UPSTREAM_VERSION

Only the pkg's own input is declared, as in mavergreen-claude-code. The Codex and toolchain pins
move the Codex builds, not the pkg; declaring them would make the nightly `reconcile` backstop cut a
pkg for every Codex bump, which is exactly what the builds stream exists to avoid. The builds
channel has its own backstop in `reconcile.yml` (see "Releasing").

## No repackage-on-ingredient-bump caller here

The pkg bakes in no build ingredient: it carries no Codex binary, so `components/codex/version`,
`components/rust/version`, `components/clang-22/version` and `patches/` are
ingredients of the Codex builds alone, as is `packaging/build-codex-package.sh`, which lays out each
build's tarball. A merged change to any of them publishes a build through `builds.yml`'s own push
filter, and a caller would only dispatch a pkg release that changes nothing. The pkg's other
inputs are `shipyard@v1`, whose moving tag no path filter can observe, and its own `tree/` and
`updater/`, which a person releases by dispatch. Add a caller the day the pkg bakes in a file-based
ingredient pin.

## Compatibility gate implementation

Both imported Rust executables, `codex` and `codex-code-mode-host`, are checked by shipyard's
`assert_binary_compatible.sh`, through `build/compat-guard.sh`, as CTest tests (`compat_guard_codex`, `compat_guard_codex-code-mode-host`), run by
`shipyard-ctest --preset x86_64`, as mavergreen-gh does. They are not a build-time step.
Shipyard's `mavericks_assert_binary_compatible()` attaches a `POST_BUILD` command to a compiled
target, while CMake does not permit that command on an imported executable. The tests therefore
invoke the same shipyard checker on each exact imported file. The tests `load_paths_codex` and
`load_paths_codex-code-mode-host` run `build/check-load-paths.sh` on each, which refuses any library outside `/usr/lib/` and `/System/Library/` and any `LC_RPATH`:
shipyard's checker does not look at load paths, and it passed a `codex` that loaded pkgsrc's
`/opt/pkg` dylibs. `build/verify-artifact.sh` runs the same load-path check on a transferred
artifact. It is interim, until shipyard's family guard checks load paths.

CMake registers these four tests only when it finds a build in the build root's `codex-native` or
`codex-cross`, since configuring for the pkg needs no Codex. `builds.yml` fails if any of the four
is missing, so a build that is not where CMake looks cannot pass unguarded. Only the updater is
compiled for the pkg, and it is guarded as it is built.

The guard's Objective-C half is shipyard's strict analyzer, which needs each build's proof:
`build/objc-build-evidence.sh MODE` binds the build evidence, the reviewed rows in `objc/HOST/`, the
provider codex linked and its source receipt to the exact bytes, and records each strict run's
exit. The rows are Drydock's schema 2: each names its function by demangled path and lists the files
it rests on, with their hashes, in the prepared tree (`tree:`), the crate sources (`crate:`) or the
10.9 SDK (`sdk:`). Every build fills in their exact symbols and crate disambiguators from the binary
(`drydock-objc resolve`), and the analyzer hashes each cited file itself, in the tree
`build-manifest` says the build compiled (`source_tree_sha256`) and the crate sources it names
(`crate_sources`). Each crate a row pins must be the version this build's Cargo.lock locked
(`build/check-crate-pins.sh`), since the crate sources hold every version cargo has unpacked. So a
review holds while the files it rests on are unchanged: a Codex or Rust update that touches none of
them, and moves no cited crate to another version, proves and automerges. One that does fails closed
naming the file to re-review (`guard-source-changed`, `position-source-changed`) or the crate pin to
update, as does a guarded call site added to a reviewed function (`guard-coverage-changed`). The revision and patch series a record was
reviewed at are provenance, shown and never compared. Codex carries no guard records, and so nothing a
maintainer signs: the two NSWorkspace sends 10.9 lacks are provided by Recaulk, not guarded. `objc/x86_64-apple-darwin/` and
`objc/aarch64-apple-darwin/` hold the same rows; `build/objc-reviewed-dir.sh` picks the build host's. `build/compat-guard.sh` fails while that proof no longer describes the bytes, so `builds.yml`
writes it right after the build and before CTest, and uploads it as the `codex-build-objc-proof`
diagnostic (never part of the payload). Then `build/objc-publication-check.sh cross` runs before
packaging, and again with the tarball before signing: it refuses a stale or missing proof, a strict
run that did not exit 0, a development Recaulk provider, and a tarball whose `codex`,
`codex-code-mode-host` or `build-manifest` is not the proven one. No cached report authorizes a
build on its own: the CTest guards rerun the analysis first.

## Packaging

**The pkg.** `packaging/build-pkg.sh UPDATER-APP VERSION OUT-DIR` stages `tree/` as committed at
`HEAD` (it warns about uncommitted changes there, which it leaves out), the repo's `README.md` and the
updater under `/usr/local/mavergreen/codex-cli`, and wraps them in `OUT-DIR/codex-cli-VERSION.pkg`
with shipyard's `stage_product.sh`, `build_component_pkg.sh` and `set_install_floor.sh`; nothing is
hand-written. `VERSION` is the pkg's own `YYYYMMDD.N`. The tree is:

| Path under `/usr/local/mavergreen/codex-cli` | What |
| --- | --- |
| `bin/codex` | the launcher, a shell script, and the only file exported to `/usr/local/mavergreen/bin` |
| `libexec/codex-cli/lib.sh`, `link.sh`, `mcp.sh` | the launcher's modules |
| `libexec/codex-cli/install.sh` | the installer, derived from upstream's `install.sh` (see `PROVENANCE.md`) |
| `share/codex-cli/requires` | `rg`, `ed25519`, `computer-use-macosx` and `agent-command-shims`, which the preinstall and the launcher require |
| `share/codex-cli/version` | the release's `YYYYMMDD.N`, which the installer reads where there is no `mavergreen.plist` |
| `share/codex-cli/ed25519_key.pub` | the family EdDSA public key, against which the installer checks each build's signature |
| `share/doc/codex-cli/` | the repo's `README.md`, copied at package time as mavergreen-gh does, and the `LICENSE` and `NOTICE` of Codex, which the installer is derived from |

The updater is installed in `/Library/Application Support/Mavergreen/codex-cli-updater.app`, with
its LaunchAgent. `build-pkg.sh` refuses a payload holding any Mach-O file or a Codex binary, and
`tests/package-test.sh PKG` checks the pkg with no Bats and no Python: exactly that payload, no
Codex binary, a preinstall that requires each product in `requires`, the link farm exporting
`codex` alone and resolving to the launcher, a clean upgrade and uninstall (run against a temporary
target root, never `/`), and the updater's bundle ID, feed and versions against shipyard's
registry and the pkg's version.

**The launcher.** `/usr/local/mavergreen/bin/codex` resolves its own symlinks, sources its modules,
checks `requires`, and then runs the user's Codex: `${CODEX_HOME:-~/.codex}/packages/standalone/current/bin/codex`,
with the arguments unchanged but for the computer-use-macosx server it puts in front of them (see
"Computer use"), when that is a complete Mavergreen build (its `codex-package.json`
names a `mavergreenBuild`). On the first run there is none, so it says `installing Codex (first
run; this downloads Codex and can take a minute)`, runs the installer non-interactively, and then
runs what it installed; if the installer fails, it says why and exits 1. It seeds the newest build
`latest.json` names, as Claude's launcher does, not a build pinned in the pkg as pi's does: the
retention rule below would delete a pinned build within months and break an older pkg's first run.
It points `~/.local/bin/codex` at itself, as Claude's launcher does with `claude`, unless that path
is someone else's, which it leaves alone and mentions once; the installer never touches it or a
shell profile, so there is one `codex` on `PATH`.

**The installer.** `libexec/codex-cli/install.sh` is what both the launcher's first run and
`codex update` run. It reads `latest.json` (or `codex-build-<ID>.json` for `--release <ID>`) from the
builds channel, checks its signature against `share/codex-cli/ed25519_key.pub` before parsing it,
downloads the tarball it names, checks the sha256 the signed metadata gives, stages it, and only
then moves `current`, under upstream's lock and in upstream's layout. A build already installed says
so. It also implements the guarded modes the app-server daemon's background update loop runs it
in. Its header lists every change from upstream's.

**A Codex build.** `packaging/build-codex-package.sh CODEX-OUT BUILD-ID OUT-DIR` lays a build's
artifact directory (`codex-native` or `codex-cross`) out as upstream's package:
`bin/codex`, `bin/codex-code-mode-host`, an empty `codex-resources/`, `codex-path/rg` (a script that
execs the handed rg, else the `rg` package's `rg`), `codex-package.json` (upstream's fields plus `"mavergreenBuild":"<ID>"`), and
the artifact's `build-manifest`, `LICENSE` and `NOTICE`, in
`OUT-DIR/codex-package-x86_64-apple-darwin-<ID>.tar.gz`. It refuses an artifact with a voice
runtime. Upstream's macOS package can also carry OpenAI's prebuilt zsh fork in `codex-resources/`;
this one never does (see "Deviations").

`check-readme-reviewed.sh`, run by shipyard's `publish-release.yml`, refuses a release while
`README.md` carries shipyard's unreviewed-README marker line. The maintainer's edit removed it.

The updater is built by shipyard's `build_updater.sh` with clang22, x86_64 only, on whatever host
the job runs on (Linux for releases). Its version is the pkg's own, as mavergreen-claude-code's is,
because Sparkle compares the feed's version with the bundle's. The updater never links the CLI binary.

## The builds channel

The channel is the GitHub release `codex-builds` on `Mavergreen/codex-cli`, titled "Codex builds
(fetched by codex update)" and created once with `--latest=false`, so it is never the release
GitHub marks Latest; the family's Sparkle feed is the Latest release's, which is always a pkg. Its
tag never moves. Everything reads it at its fixed download URL,
`https://github.com/Mavergreen/codex-cli/releases/download/codex-builds/`, never through the GitHub
API and its anonymous limit.

| Asset | What |
| --- | --- |
| `codex-package-x86_64-apple-darwin-<ID>.tar.gz` | one build |
| `codex-build-<ID>.json`, `.json.sig` | that build's metadata and its signature |
| `latest.json`, `latest.json.sig` | byte copies of the newest build's metadata and signature |

`<ID>` is the build identity, `<x.y.z>-mavericks.<N>`: Codex's version and this product's build
number for it, from 1. `codex --version` prints only `x.y.z`; `codex doctor` and the startup notice
show the identity. The metadata is one line shaped like a GitHub release, so the installer's parser
(upstream's) reads it: `tag_name` (`rust-v<ID>`), `mavergreen_build`, `mavergreen_codex_version`,
`mavergreen_min_pkg`, `mavergreen_state` (the build state below) and one asset with its
`sha256:` digest. The signature is the base64 line that the family EdDSA key's `ed25519-sign`
prints for the metadata file's bytes; the installer refuses metadata whose signature does not
verify, and the sha256 inside then vouches for the tarball.

`build/build-id.sh` decides each build's identity and whether to publish it. The build state is a
sha256 over, in order, `components/codex/version`, `components/rust/version`,
`components/clang-22/version`, every `patches/*.patch` in `LC_ALL=C` order, and
`packaging/build-codex-package.sh`, which decides what each tarball holds. A run publishes only
when that state differs from the newest build of the same Codex version on the channel, and the
build number is the next one for that version; a dispatch with `rebuild` always takes the next.
`build/channel-json.sh` writes the metadata, and `build/channel-publish.sh` signs and uploads
(below). It refuses a build older than one already on the channel, and a same-numbered build
whose metadata differs. This repo signs and publishes the channel itself, from `.github/workflows/builds.yml`, not through shipyard, which has no machinery for a builds channel yet; when it does, the channel moves to it.

**Retention.** After each publish, `build/channel-prune.sh` keeps a build if it is one of the newest
10 builds, the last build of one of the newest 30 `major.minor`s, or the last build of a minor
divisible by 10 or of a major (kept forever); "last" is the highest patch, then the highest build
number. Everything else is deleted. A build's membership depends only on its own version and what was
published after it, so a build kept forever is never deleted later. The counts are
`channel-publish.sh upload`'s `--keep-newest` and `--keep-minors`.

**A build that needs a newer pkg.** When `components/codex/min-pkg` names a pkg version, every build
records it as `mavergreen_min_pkg`, and `channel-publish.sh` refuses to publish a build that names a
pkg newer than the repo's Latest release. The installer compares it with the installed pkg's
`mavergreen.plist` version: when the pkg is older, it installs nothing and exits 3. A run with
someone at the terminal opens the package's updater; a guarded run, such as the daemon's background
update, only says why. The installer never falls back to an older build the installed pkg could
run.

## License notices

Codex is Apache-2.0, whose section 4 requires the license text and the NOTICE file to accompany
redistributed binaries. `build/build-codex.sh` copies `LICENSE` and `NOTICE` from the fetched, pinned
Codex source root into the artifact directory, next to the binaries and `build-manifest`, in both modes
and failing if either is missing or empty. `transfer-artifact.sh` and `verify-artifact.sh` carry and
require them, so a cross artifact moved from the modern Mac has them too.
`packaging/build-codex-package.sh` puts the artifact's copies in every build's tarball, beside the
binaries, and fails without them. The pkg carries no Codex binary, but its installer is derived from
Codex's `install.sh`, so the pkg carries Codex's `LICENSE` and `NOTICE` too, from
`tree/share/doc/codex-cli/`, and `tests/package-test.sh` checks both are in the pkg.

The binaries are built from Codex's sources as modified by the patches in `patches/` (Apache-2.0
section 4(b)); `patches/README.md` says what each patch changes.

The binaries also contain open-source dependencies under their own licenses, listed in Codex's
pinned [`codex-rs/Cargo.lock`](https://github.com/openai/codex/blob/979011409de0a60b52f179721948e65531d26144/codex-rs/Cargo.lock).
No third-party notices file is shipped, which matches upstream's own releases (maintainer decision,
2026-10-15). Codex's tree at the pinned commit has none: besides `LICENSE` and `NOTICE` it has
only `docs/license.md`, which points at `LICENSE`, and `codex-rs/deny.toml`, cargo-deny's
configuration, which includes a license policy for its dependencies. The link names the commit, so
a Codex bump updates it here along with the DIGEST in `components/codex/version`.

## Deviations

- **Codex resolves with the link map.** Both resolution and strict analysis use the map
  and object directories to check possible Objective-C references in undecoded bytes.
  For the CLI, `build/objc-build-evidence.sh` calls the resolver from shipyard's
  `fetch_drydock.sh` directly. Switch back to the host binary's wrapper once it accepts
  these inputs. On 2026-12-27, `sh scripts/objc-resolve.sh --artifact x --reviewed y
  --output z --link-map m` in shipyard v1.0.1289 printed usage and exited 2.
- **Generic updater icon.** The updater passes `ALLOW_GENERIC` and ships no `.icns`: Codex's mark is
  OpenAI's, and this is an unofficial build that must not read as official. `updater/ICON-CREDIT.txt`
  says why and what ends the deviation, as mavergreen-rg does.
- **Codex is not built by CMake.** The CMake project imports the two executables that
  `build/build-codex.sh` made, to run the compatibility guards on them; each build is packaged by
  `packaging/build-codex-package.sh` from that output rather than from CMake install rules.
- **Codex is installed per user, not by the pkg.** The pkg installs a launcher, and Codex itself
  lands in each user's `~/.codex/packages/standalone` on first run, as upstream's standalone install
  does. `sudo mavergreen uninstall codex-cli` removes the launcher, the installer and the updater,
  and leaves every user's `~/.codex` alone, as Claude's uninstall leaves users' home directories
  alone.
- **No voice.** No build has `codex-voice-host` or `codex-resources/voice`, so Codex's voice
  features are unsupported. `packaging/build-codex-package.sh` refuses an artifact that has either.
  Voice is deferred, not dropped: a first native probe linked `codex-voice-host` on 10.9 with
  scratch changes (`docs/compatibility-matrix.md`, "Voice, a first native probe"), and its runtime
  and packaging are not yet built here. `realtime_conversation` is `deferred` in the feature ledger.
- **No `shell_zsh_fork`.** Upstream's macOS package carries OpenAI's prebuilt zsh fork in
  `codex-resources/` for this feature, which is under development and off by default. It is
  OpenAI's binary, so no build carries it, and the feature is unsupported. The patch and the zsh
  commit it applies to are public (`codex-rs/shell-escalation/README.md`), so a family build could
  carry one. It is `deferred` in the feature ledger.
- **Upstream parity is reviewed per bump.** `components/codex/features` records verdicts for
  features upstream turns on by default or offers in `/experimental`: `works`, `needs-work` or
  `deferred`, the last two with a reason. The advisory job in `builds.yml` reports registry
  changes and missing verdicts on bump PRs and main. Decisions can follow in
  `components/codex/parity-review.md`. The report runs independently of automerge and release.
- **No `codex app`.** `codex app` downloads and opens OpenAI's desktop app, which is not a Codex CLI
  build and does not run on 10.9. It is left as upstream's, unpatched, and unsupported.
- **`codex-path/rg` is the family's `rg`.** Upstream's package carries BurntSushi's macOS `rg` in
  `codex-path/`, which Codex puts first on the agent shell's `PATH`. Here it is a script,
  `exec "${CODEX_MAVERGREEN_RG:-/usr/local/mavergreen/rg/bin/rg}" "$@"`. Under the pkg it runs the
  `rg` package the pkg requires, as pi uses that `rg`; under the standalone archive, the rg the
  archive carries. It is not a link because the app-server daemon copies the package and refuses any link
  that resolves outside it.
- **Updates come from this product's builds.** The startup check, `codex update`, `codex doctor`
  and the app-server daemon's background updates all use the builds channel and the package's
  installer, never OpenAI's releases (0011 to 0013). Their wording and defaults are upstream's: the
  startup check and the daemon are on.
- **Recaulk's `objc-providers.json` is read as a plist (interim).** `build/fetch-recaulk-objc.sh` and
  `build/objc-build-evidence.sh` read the provider declaration by converting its JSON to an xml1 plist
  (`build/decl-plist.sh`: `plutil` on a Mac, libplist's `plistutil` on Linux, from Ubuntu's unpinned
  `libplist-utils`) and reading that with shipyard's `stevedore plist get`. It reads metadata only
  and builds nothing, so the distro tool is not pinned; the build manifest records it as
  `decl_reader`. It ends in the first release after Drydock ships a schema-aware `drydock-objc`
  manifest query, which these reads then use.
- **Biometric user verification reports unsupported** (0004), because it needs LocalAuthentication
  and Secure Enclave APIs, which 10.9 lacks. It cannot be turned on.
- **Limited debug info.** Release builds use `debug = "limited"`, not upstream's `"line-tables-only"`
  (`split-debuginfo` stays `"off"`), set by `build/codex-build-env.sh`. Drydock matches an
  Objective-C send inside inlined code by the linkage names in DWARF, which line tables alone lack.
  `build/rustc-save-temps.sh` keeps the post-LTO objects of `codex` and `codex-code-mode-host`, which
  their debug maps name, and `build/build-codex.sh` runs `dsymutil` on each binary after the link,
  into `objc-MODE/dsym/`. The dSYMs are for the Objective-C gate alone: never in the pkg or the
  archive. Debug info is part of rustc's crate hash, so this changed the shipped code once, when it
  was adopted; keeping the objects changes none (`__text` measured identical with and without).
  Reconsider when Drydock can match inlined code without linkage names.

## Versioning

- self-upstream-date

## Trust

- trust: deviates: QUEUE 286: rustls WebSocket and OTLP paths skip the keychain

## Conformance deviations

- self-upstream-exclude:diagnostics/mio-compat/**: these standalone probes test Mio wakeups on Mavericks. The launcher package neither builds nor ships them. Reconsider if the launcher build or package ever uses them.
- self-upstream-exclude:components/codex/features: the upstream feature parity ledger is read only by the advisory parity report; the launcher package neither builds nor ships it. Reconsider if packaging ever reads or ships it.
- self-upstream-exclude:components/codex/parity-review.md: upstream parity review notes are read only by the advisory parity report; the launcher package neither builds nor ships them. Reconsider if packaging ever reads or ships them.
- self-upstream-exclude:docs/compatibility-matrix.md: Mavericks compatibility documentation is never built or shipped by the launcher package. Reconsider if packaging ever ships it.
- self-upstream-exclude:patches/**: the patches change only the Codex build, which builds.yml publishes to the codex-builds channel; the pkg carries no Codex binary, so a Codex bump that rebases a patch must not cut a pkg. Reconsider if the pkg ever bakes in Codex
- self-upstream-exclude:packaging/build-codex-package.sh: it packages the Codex build for the channel (build/build-id.sh's STATE), never the pkg. Reconsider if the pkg ever bakes in Codex
- self-upstream-exclude:objc/**: the reviewed Objective-C evidence describes the Codex binaries on the channel, and Codex bumps refresh it; the pkg carries no Codex binary. Reconsider if the pkg ever bakes in Codex
- self-upstream-exclude:build/objc-*.sh: these scripts prove the Codex build's Objective-C, which builds.yml publishes to the codex-builds channel; the pkg carries no Codex binary and packaging runs none of them. Reconsider if the pkg ever bakes in Codex
- self-upstream-exclude:build/fetch-rust.sh: it fetches the toolchain a Mac builds Codex with; the pkg compiles no Rust and packaging never runs it. Reconsider if the pkg ever builds anything with Rust
- self-upstream-exclude:build/fetch-release-pkg.sh: only build/fetch-clang-22.sh calls it, for a native Codex build; packaging never runs it. Reconsider if the pkg ever ships what it fetches
- objc-api:codex: evidence=objc/tail-excuses.json#curve25519_x25519base first refusal: indexed stack read (slot-offset); later sinks not evaluated; constant table read by s2n-bignum hand-written asm; prover limit; see drydock-objc(1) LIMITS
- objc-api:codex: evidence=objc/tail-excuses.json#curve25519_x25519base_alt first refusal: indexed stack read (slot-offset); later sinks not evaluated; constant table read by s2n-bignum hand-written asm; prover limit; see drydock-objc(1) LIMITS
- objc-api:codex: evidence=objc/tail-excuses.json#edwards25519_scalarmulbase first refusal: indexed stack read (slot-offset); later sinks not evaluated; constant table read by s2n-bignum hand-written asm; prover limit; see drydock-objc(1) LIMITS
- objc-api:codex: evidence=objc/tail-excuses.json#edwards25519_scalarmulbase_alt first refusal: indexed stack read (slot-offset); later sinks not evaluated; constant table read by s2n-bignum hand-written asm; prover limit; see drydock-objc(1) LIMITS
- unpinned:build/channel-publish.sh: before it publishes a build whose metadata names a min-pkg, it reads this repo's own Latest release, because the check is that the pkg the build needs is already offered to users, which only the newest release can say; a pin would be the very staleness it guards against. Reconsider if shipyard's builds-channel machinery takes over that check

The items under "Deviations" are product facts, not exceptions to a family check.

## Releasing

Two streams are released from this repo, and no ordinary commit to `main` publishes anything else. A pull request is held to what `main` would decide for its merge (`release-decision.sh --as-main`): where the merge would cut a pkg, the pull request needs release notes and builds and tests that version (maintainer's choice, 2026-12-25: publish on push, as claude-code, pi and antigravity-cli do).

| Stream | What | Version | Published by | Offered by |
| --- | --- | --- | --- | --- |
| Codex builds | one tarball per build, on the `codex-builds` channel | `<x.y.z>-mavericks.<N>` | `builds.yml`, when a push to `main` changes the build state (a merged bump of `components/codex/version`, `components/rust/version` or `components/clang-22/version`, or a merged change to `patches/*.patch` or `packaging/build-codex-package.sh`), or by dispatch | `codex` itself: the startup notice, `codex update`, and the daemon's background updates |
| The pkg | the launcher, the installer, `requires` and the updater | `YYYYMMDD.N` | `release.yml`, when shipyard's `release-decision.sh` says so: on a push to `main` that changes own code or a declared ingredient no release carries, on the nightly reconcile's dispatch, or by a `local_release` dispatch | Sparkle |

A packaging-only release (a new `.N` of `UPSTREAM_VERSION`'s date, or a new date after bumping it):

    gh workflow run release.yml -R Mavergreen/codex-cli --ref main -f local_release=true

Another build of the same Codex version, with nothing in the build state changed:

    gh workflow run builds.yml -R Mavergreen/codex-cli --ref main -f rebuild=true

The first release is both, in this order: a build on the channel, then the first pkg. A pkg must
never be published while the channel is empty, or every first run fails; `release.yml`'s
`on-mavericks` job fails when the channel names no build.

Nothing publishes while `components/aquatransport/min-version` says `unreleased`: the test pkg's
launcher refuses every command, so both workflows' `on-mavericks` jobs fail as they start
("AquaTransport pin is unreleased; set it when the fixed AquaTransport ships"), `builds.yml`'s
`publish` never runs, and the nightly backstops dispatch nothing. The pin now names 2026.10.25 in
both pin files, so the first build publishes once the VM image carries that release: the next
nightly reconcile dispatches `builds.yml`, since the channel has no `latest.json`, or dispatch it
by hand:

    gh workflow run builds.yml -R Mavergreen/codex-cli --ref main

Then the first pkg, by the `local_release` dispatch above (shipyard's nightly backstop may dispatch
`release.yml` as well); its `on-mavericks` holds it back until the build is on the channel.

**A Codex bump is one automatic Renovate PR.** `components/codex/version` pins the tag with its
commit, as the family does (`REPO`, `REF`, `DIGEST`, like recaulk's
`components/macports-legacy-support/version`), and Renovate's `git-refs` moves REF and DIGEST
together, writing the commit an annotated tag points at (measured with Renovate 44.181.3 on
2026-10-24: `rust-v0.164.0` gave its commit `6aaac69`, not the tag object `fe3b294`; Renovate 41
wrote the tag object). Every script reads the pin through `build/codex-pin.sh`, which prints the
version, tag, commit or repository and refuses a malformed pin. `build/check-upstream-pin.sh
--remote`, the first step after install in `builds.yml`, fails the PR before anything is built if
DIGEST is not the commit REF points at, naming that commit: a moved tag or a hand edit of one line.
A bump whose patches no longer apply fails the build, and the PR stays red until `patches/` is
refreshed on its branch. The pin refuses a prerelease or otherwise non-`x.y.z` tag:
`0.162.0-alpha.1-mavericks.1` has no order the update check can compare, so the form is
unsupported rather than mapped.

`builds.yml` has a `build-upstream-parity` job on `ubuntu-latest` (the upstream-pin check, the build identity and
publish decision, the cross build, the updater, the compat guard tests, the repo tests, the
tarball and its metadata, a second tarball one build number later, signing with the family key, a
check that the signature verifies against the key the pkg ships, and a test pkg), `on-mavericks`,
`scan` (key-log scan of the job that held the key) and `publish`, which needs all three and holds
no key. `on-mavericks` installs the pinned `rg` and `ed25519` packages and the test pkg in a real 10.9 VM,
points the launcher at the staged channel with `CODEX_BUILDS_URL`, and checks that the first run
seeds the build, `codex --version`, `--help`, `codex-code-mode-host --help`, that the host is not
exported, `codex sandbox -- /usr/bin/true`, that a daemon start seeds the daemon's own package
root with the build, that `codex update` moves to the second build, and that `codex app-server daemon
update` runs the package's installer in the daemon's guarded mode, moves the daemon's root to the
second build and restarts the running daemon into it. Before the VM starts, the job fails if the
AquaTransport pin is `unreleased`, and the guest refuses an AquaTransport older than the pin. A run
that does not publish signs in the guest with a key made there.
`publish` (`build/channel-publish.sh upload`) verifies every signature, uploads the build,
replaces `latest.json`, re-points it if a concurrent run published a newer build meanwhile, and
prunes. Each run that can publish is alone in its concurrency group, so none is evicted while
queued.

`release.yml` has a `build` job on `macos-26` (the version step, the updater and its compat guard,
the repo tests, the pkg, the package test, notes, feeds, conformance), `on-mavericks` (installs the
pkg and its requirements in a real 10.9 VM, and checks that the first run seeds the build the
published channel names, `codex --help`, `codex-code-mode-host --help`, that the host is not
exported, and `codex sandbox -- /usr/bin/true`; no login and no secrets beyond the VM key), `scan`
and `publish`, which needs `build`, `scan` and `on-mavericks`. The pkg becomes the repo's Latest.

The nightly `reconcile.yml` runs shipyard's backstop for the pkg and its own for the channel: when
the channel's newest build was not made from `main`'s build state, and no `builds.yml` run is in
flight, it dispatches `builds.yml`. While the AquaTransport pin is `unreleased` it runs neither, and
logs a notice instead: no run could publish, and each would cost a 4-hour macOS build. The
`conventions` check is gh's, unchanged. Voice is not built or smoked.

Two CI-specific points:

- CI has no native build to compare against, so the cross configure passes
  `-DCODEX_CROSS_ONLY_MANIFEST=ON`, which runs `build/check-build-manifests.sh --cross-only`: the cross
  manifest is checked against the committed pins (source commit, Rust, clang-22, target, deployment
  target, SDK shape, host protoc). The native-vs-cross comparison is an out-of-band check, like the logged-in smokes: nothing enforces it before a release. Run it with the
  native artifact transferred from ultimate-hat.
- The logged-in smokes (an `exec` turn with a `code_mode_only` model, run through the launcher) need
  credentials and stay out-of-band checks on ultimate-hat; see `docs/compatibility-matrix.md`.

## Hardware validation

The current self-updating layout (the launcher, the installer and the builds channel) is not yet
tested end to end on 10.9 hardware. That waits for the AquaTransport release with the TLS fixes Codex needs;
the checks it will run are listed as pending in `docs/compatibility-matrix.md`.

An earlier patch series, which still had 0001 (every HTTPS client on rustls), was run through the
same layout on 2026-10-17 on ultimate-hat, natively built, from a `file://` channel with a scratch
`HOME` and `CODEX_HOME`. The first run seeded the build; a `code_mode_only` `exec` turn ran through
the launcher; the startup notice offered the second build (from a seeded version cache, since the
channel was not live); `codex update` installed it (through a test shim for the fixed installer
path); `--release` stepped back; `check_for_update_on_startup = false` hid the notice; and
`codex doctor` reported the standalone installer. The daemon did not
start (`package link escapes its root`), which is why `codex-path/rg` became a script. Results are
in `docs/compatibility-matrix.md`, "The self-updating Codex, end to end on 10.9".

With the earlier packaging, which put both binaries in the pkg: on 2026-10-15, out of band, on ultimate-hat (Mac OS X 10.9.5): the native package and a package of
the cross-built binaries were each installed and passed the non-interactive smokes, the
maintainer's TUI turns, and, for the native one, login and `exec` on a clean `CODEX_HOME`. The native and cross
builds had matching inputs, and matching architecture, deployment target and SDK, linked libraries
and undefined symbols, with no `LC_RPATH`. Their hashes and sizes differ, with expected causes,
partly unmeasured. Results are in `docs/compatibility-matrix.md`:
"Installed native package on 10.9", "Native versus cross" and "Cross binaries on 10.9".

Open shipyard dependency: a pkg built on a modern Mac that tags files with
`com.apple.provenance` (macOS 27) carries `._` entries and is not releasable until shipyard fixes
it. The cross pkg was therefore packaged on 10.9. CI-built pkgs are likely fine, but that is
unmeasured, and measuring it is shipyard's.

## Computer use

The launcher passes the executable computer-use-macosx path to Codex and to daemons it starts.
It uses the archive's bundled copy or the installed product's `bin/computer-use-macosx`. Patch
0020 supplies the command when the effective configuration has no command or URL for that server.
An explicit transport wins, and `enabled = false` turns the server off. This uses Codex's normal
config merge and leaves the user's config file untouched.

The launcher checks the selected release's `build-manifest` for `computer_use_config_default=1`.
Older builds still receive the original `-c` integration and use embedded mode when the launcher
adds that override. With a compatible build, the launcher forwards the user's arguments as given.
A daemon launched before the change needs a restart with a compatible daemon build to receive the
computer-use default.

The server's guard against typing into the terminal hosting Codex finds that terminal only from
`__CFBundleIdentifier` or `TERM_PROGRAM`. Codex starts MCP servers with an allowlisted environment
(`HOME`, `PATH`, `TERM` and a few more), so under Codex the guard never finds the terminal.
computer-use-macosx is moving its detection to the process ancestry.

## Shell commands

Codex's agent writes GNU-style commands (`sed -i`, `head -n -1`, `timeout`, `realpath`) that 10.9
refuses or answers differently. Every command it runs finds Agent Command Shims
(Mavergreen/agent-command-shims) first, through the product's own `share/agent-command-shims/env.sh`,
which every family agent sources: it puts `$AGENT_COMMAND_SHIMS_BIN` (else the pkg's
`/usr/local/mavergreen/agent-command-shims/bin`) first on PATH, once. A launcher PATH would not do: on
10.9 `/etc/zshenv` runs `path_helper` in every zsh, and `/etc/profile` in every login shell, which put
`/usr/bin` back first, and the person's dotfiles run after them. Patch 0019 has Codex source the file
named by `CODEX_SHELL_ENV_FILE` on the first line of each local command's script, after all of that,
with or without a shell snapshot. The launcher points it at the pkg's `env.sh`; for the standalone
archive, at a file of its own under `~/Library/Application Support/dev.mavergreen.codex-cli/shell-env/`
that sets `AGENT_COMMAND_SHIMS_BIN` to the bundled bin and sources the bundled `env.sh` (both through
install.sh's `current` link), so a `shell_environment_policy` that filters variables cannot lose it.
A command the product adds reaches Codex with the product, with no codex-cli change.
`tests/shims-path-test.sh` runs the pinned release's `env.sh` in each command shape under 10.9's real
shells with dotfile PATH entries. Family design: mavergreen-claude-code
`.superpowers/specs/2026-12-13-shims-product-design.md`.

## Standalone archive

The release's primary form is `codex-cli-VERSION-macos-x86_64.tar.gz`, and the pkg is derived from it
(the maintainer's archive-first ruling, 2026-11-23). `packaging/build-standalone.sh` stages:
- `tree/` as committed, less the pkg-only `libexec/mavergreen`;
- the README and `share/codex-cli/version`;
- each requirement `packaging/codex-cli.standalone-bundled` names, unpacked under
  `libexec/codex-cli/bundled/SHORT` from its pinned release's own standalone archive, which shipyard's
  `fetch_product_tar.sh` fetches and verifies. A fetch never falls back from one platform to another, so
  ed25519 is fetched as `macos-universal`, the only archive it publishes, and the rest as `macos-x86_64`.

It is archived with shipyard's `stage_standalone.sh` and judged by `check-standalone-archive.sh`.
`packaging/build-pkg.sh` makes the pkg from it with shipyard's `stage_pkg_from_archive.sh`. That
checks the archive, drops the bundled requirements (each must be one of `requires`) and adds the
uninstall hook. `tests/build-pkg-test.sh` checks that the result is the pkg as it was before the
archive.

A tree with `libexec/codex-cli/bundled` is the archive's, and in it:
- the launcher meets each requirement with the bundled copy;
- it links `~/.local/bin/codex` to itself;
- it hands Codex `CODEX_MAVERGREEN_INSTALLER` (its own installer, which `codex update` and the
  app-server daemon run, per patches 0011 to 0013), `CODEX_MAVERGREEN_RG` and `CODEX_SHELL_ENV_FILE`.

The installer names no install prefix. It finds its tree from its own path, or from
`CODEX_MAVERGREEN_INSTALLER` when it is piped to `sh -s`. A build that needs a newer archive installs
nothing and says where to download one: the archive has no updater.
`packaging/install.sh`, the README's one-liner, installs it by default, as the user with no sudo: it
unpacks the latest archive under `~/.local/share/codex-cli` and links `~/.local/bin/codex`. With
`--pkg` it installs the pkg and its requirements with sudo instead. With the pkg already installed, the default
still installs the archive and notes that `--pkg` updates the pkg. A standalone user comes first;
a Mavergreen user gets the requirements through the package manager (shipyard QUEUE 263).
