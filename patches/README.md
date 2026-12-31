# Patches

`build/fetch-codex.sh` applies every `*.patch` here, in lexical order, to the Codex commit
pinned in `components/codex/version`. Each patch also applies on its own to that commit, because `git apply
--check` runs on all of them before any is applied. A new patch is added only for an
incompatibility measured on Mac OS X 10.9, or to make Codex update from this product's own builds
rather than OpenAI's. Patches 0004 to 0007 are Wowfunhappy's; `PROVENANCE.md` says where each came
from. 0008, 0009 and 0011 to 0022 are this product's own. 0001, 0002, 0003 and 0010 are removed,
and their numbers are not reused: "Removed patches"
at the end says what each did and why it went.

## 0004-user-verification-unsupported.patch

- **What:** `codex-rs/user-verification/src/lib.rs` routes macOS through Codex's existing
  unsupported provider: `platform_supported()` and `device_supported()` return `false`, and the
  native macOS modules are no longer compiled.
- **Why:** Codex's biometric user verification uses LocalAuthentication and Secure Enclave APIs.
  10.9 has neither, so the build must not advertise a native verifier it cannot provide.
- **Invariant kept:** other platforms already used the unsupported provider; it is not changed.
- **When to reconsider:** when the floor rises to a macOS release with LocalAuthentication and the
  Secure Enclave APIs.

## 0006-seatbelt-policies.patch

- **What:** `codex-rs/sandboxing/src/seatbelt_base_policy.sbpl`,
  `seatbelt_preferences_policy.sbpl`, `seatbelt_network_policy.sbpl` and
  `seatbelt_read_only_platform_defaults.sbpl` are made readable by 10.9's Seatbelt.
  `generated_seatbelt_profiles_are_accepted_by_sandbox_exec` runs 72 composed profiles through
  the real `sandbox-exec`: read-only/workspace-write, unrestricted/restricted reads, network
  disabled/enabled, three process/helper profiles, and direct/managed-proxy/Unix-socket rules.
  The Mavericks release acceptance job also runs `tests/seatbelt-profiles-test.sh` against the
  staged binary, checking process startup, read/write confinement and local TCP access.
  `base_policy_allows_kmp_registration_shm_read_create_and_unlink` now expects the guarded KMP
  rule.
- **Why:** 10.9 rejects a target filter on `process-info*` and on `process-info-listpids`, and has
  no `sysctl-name`, `sysctl-name-regex`, `ipc-posix-name-regex` or `ipc-posix-name-prefix` filter
  and no `iokit-registry-entry-class`. Restricted-read defaults also use newer operations,
  `path-ancestors` and `FSIOC_CAS_BSDFLAGS`. Rust executables need `sysctl-read` at startup.
- **Invariant kept:** every newer-macOS rule stays behind `(if (defined? …))`. An unfiltered
  fallback is added only where 10.9 cannot parse the filter: `(allow sysctl-read)` when
  `sysctl-name` is undefined. The six target-filterable `process-info-*` operations keep the
  same-sandbox restriction; `process-info-listpids` is allowed without a target. This split, and
  `(literal "/dev/null")` for `(path "/dev/null")`, apply on every macOS release. Where
  `iokit-registry-entry-class` is undefined, it is defined as `iokit-user-client-class`.
  Where `file-test-existence` is undefined, it uses the older `file-read-metadata` operation.
  The base sysctl fallback already covers the network fragment, so that fragment needs no broader
  fallback. Newer restricted-read operations are omitted only where their symbols are undefined.
- **When to reconsider:** when the floor rises past 10.9, or upstream guards these rules itself.

## 0007-seatbelt-runtime-policy.patch

- **What:** `codex-rs/sandboxing/src/seatbelt.rs` puts the `xpc-service-name-prefix` mach-lookup
  deny and the `system-fcntl` deny behind `(if (defined? …))`. `seatbelt_daemon.rs` keeps the
  pathname-qualified unix-socket deny for the daemon directory when `ipc-posix-name-prefix` is
  defined, and otherwise denies all outbound unix-socket connections. Pathname-scoped Unix-socket
  grants are likewise guarded: on 10.9 they grant no socket access. Directory unlink denies omit
  their `vnode-type DIRECTORY` filter on 10.9, where that filter silently fails to match renames;
  literal file roots retain replacement and deletion support.
- **Why:** 10.9 defines neither `xpc-service-name-prefix` nor `system-fcntl`, and rejects pathname
  filters nested inside `unix-socket`. It also accepts `vnode-type DIRECTORY` in an unlink deny
  without actually preventing directory renames; a real rename probe confirmed the bypass.
- **Invariant kept:** newer-macOS rules stay behind `(if (defined? …))`. The 10.9 fallback for the
  daemon socket and directory unlink protections are broader denies, so the boundaries still hold.
  Explicit Unix-socket allowlists are unavailable on 10.9 rather than expanded to unrestricted IPC.
- **When to reconsider:** when the floor rises past 10.9, or upstream guards these rules itself.
- **Trimmed:** Wowfunhappy's runtime patch also changed `codex-rs/cli/src/debug_sandbox.rs` to
  deny TIOCSTI by number. That section is dropped. At the pinned commit, `debug_sandbox.rs`
  already writes the deny with the numeric `libc::TIOCSTI`, and the old hunk no longer applies.

## 0008-pty-addchdir-runtime-lookup.patch

- **What:** `codex-rs/utils/pty/src/posix_child.rs` looks up `posix_spawn_file_actions_addchdir_np`
  with `dlsym` on macOS, as it already does on glibc, instead of declaring it as a hard `extern`.
  When the lookup fails, `NativeChild::spawn` returns `Ok(None)`, and the caller falls back to
  `tokio::process::Command`. Only Rust's bundled musl keeps the hard `extern`.
- **Why:** the function is new in macOS 10.15. As a hard `extern` it once made `codex` and
  `logs_client` fail to link against 10.9's libSystem (`undefined symbol:
  posix_spawn_file_actions_addchdir_np`). Recaulk back-fills it since 20261104.1, so the link no
  longer needs this patch. The patch stays for `POSIX_SPAWN_SETSID`, below.
- **Invariant kept:** on 10.15 and later, the lookup finds the function and native spawning
  behaves exactly as upstream's. On 10.9 every native spawn takes the compatibility fallback that
  upstream already uses for glibc without the function.
- **Why widening the fallback is safe:** 10.9 also lacks `POSIX_SPAWN_SETSID` (macOS 10.15), so
  every `NativeChild` spawn would need a fallback there, not only spawns with a cwd. The lookup
  fails before the cwd is looked at, so all of them take upstream's existing Tokio/std path,
  rather than a native one that 10.9 cannot run.
- **What changes on 10.9:** callers that ask for `SpawnFallback::ReturnError`, and hook spawns,
  also go through Tokio's or std's `Command`, so they get the executable-text and `PATH`
  fallbacks they otherwise avoid. Upstream's tests that expect a native child (pty
  `macos_child_tests.rs`, hooks `command_runner_tests.rs`) are valid only on 10.15 and later.
- **When to reconsider:** when the floor rises to 10.15, or upstream looks the function up at
  runtime itself.

## 0009-code-mode-host-beside-resolved-executable.patch

- **What:** `codex-rs/install-context/src/lib.rs` looks for `codex-code-mode-host` beside the file
  `codex` resolves to, not beside the path it was started by. If that path cannot be resolved, it
  looks where upstream does. `code_mode_host_program_follows_a_symlinked_codex_to_its_directory`
  tests it.
- **Why:** on 10.9, `_NSGetExecutablePath`, and so `std::env::current_exe()`, returns the path
  `codex` was started by, a symlink included. Upstream resolves only that path's directory, so a
  symlink to `codex` in another directory made Code Mode fail with "host executable was not
  found". Measured on 2026-10-15. Whether newer macOS returns the resolved path was not measured.
- **Invariant kept:** a package layout or standalone release directory is used first, as before.
  Started from its own directory, `codex` finds the host where it always did.
- **When to reconsider:** when upstream resolves the executable before taking its directory.
- **To be measured:** whether Codex still needs it now that the launcher runs the real binary from
  the user's standalone install, where Codex looks in its package's `bin/` before this code runs.

## 0011-mavergreen-build-identity.patch

- **What:** `codex-rs/install-context/src/mavergreen.rs`, a new module, holds what a build knows
  about where its updates come from: the builds channel and its `latest.json`, the package's
  installer (`/usr/local/mavergreen/codex-cli/libexec/codex-cli/install.sh`) and the package's
  updater. Its `BuildId` reads a build identity, `<x.y.z>-mavericks.<N>` with N at least 1 and no
  leading zero, as the channel's identity rule has it, or a plain `x.y.z` as build 0, and orders
  builds by Codex version and then by build number. Its `installer_path()` is
  `$CODEX_MAVERGREEN_INSTALLER` when that is an absolute path, else the package's installer: the
  standalone archive's launcher names its own installer there.
  `CodexPackageManifest` in `install-context/src/lib.rs` reads `codex-package.json`'s
  `mavergreenBuild`, and `current_build_id` returns it for the running package. Tests in
  `mavergreen.rs` cover parsing, ordering, the manifest and the installer path.
- **Why:** a rebuild of the same Codex version, for a patch or a toolchain change, must reach users
  as an update, while `codex --version` keeps printing OpenAI's version. Upstream's update check
  compares versions with `parse_version`, which reads only `x.y.z`, so it cannot tell
  `0.161.0-mavericks.2` from `0.161.0-mavericks.1`. The build's identity travels in its package
  manifest instead, which `packaging/build-codex-package.sh` writes.
- **Invariant kept:** `codex --version` and the workspace version are OpenAI's. A manifest without
  `mavergreenBuild` reads as before, and its build is the plain Codex version.
- **When to reconsider:** when the channel, the package's installer or its updater moves. Nothing
  upstream would replace the build identity while Codex reaches 10.9 as this product's own builds.

## 0012-update-from-the-mavergreen-channel.patch

- **What:** the TUI's startup check (`codex-rs/tui/src/updates.rs`) and `codex doctor`'s update
  section (`codex-rs/cli/src/doctor/updates.rs`) read the newest build from the channel's
  `latest.json`, not from `api.github.com/repos/openai/codex/releases/latest`, and compare it with
  the running build using 0011's `BuildId` (`codex-rs/tui/src/update_versions.rs`). The Homebrew
  cask probe is removed, and installs from Homebrew, npm, bun, vp or pnpm check nothing. The
  standalone update action (`codex-rs/tui/src/update_action.rs`), which `codex update` and the
  startup notice run, is `CODEX_NON_INTERACTIVE=1 exec /bin/sh
  "${CODEX_MAVERGREEN_INSTALLER:-/usr/local/mavergreen/codex-cli/libexec/codex-cli/install.sh}"`,
  so the standalone archive's installer serves it too (tested by
  `standalone_unix_update_runs_the_installer_the_environment_names`), instead of piping
  `chatgpt.com/codex/install.sh` into `sh`. The Windows action only reports that it is unsupported.
  When the installer exits 3 because the newest build needs a newer codex-cli package,
  `codex update` (`codex-rs/cli/src/main.rs`) says so, where to get the newer package (its updater,
  or the package's latest release), and to run it again then, rather than that the command failed.
  It does not assume the updater opened, since a run with nobody at a terminal opens nothing; the
  installer's own lines come first, as before.
  The two standalone history-cell snapshots show the new commands. Upstream's test that the Unix
  update fails when its installer download fails becomes a test that it fails when the installed
  installer is missing. `codex doctor`'s update section
  names the running build (`running build: <ID>`) and, for a standalone install, the `latest.json`
  it checks (`update channel: <URL>`). When the newest build is a rebuild of the running Codex
  version, the startup notice and its history cell (`tui/src/update_prompt.rs`,
  `tui/src/history_cell/notices.rs`) show both build identities, `0.161.0-mavericks.1 →
  0.161.0-mavericks.2`; for a new Codex version they show the plain versions, as upstream's do.
- **Why:** upstream's check offers OpenAI's newest release, and its update action installs OpenAI's
  build, which 10.9 cannot run. Nothing on a 10.9 Mac may fetch or run OpenAI's builds. With the
  check reading this product's channel and `codex update` running the package's installer, the
  startup check can stay on, as upstream ships it, so 0002 is removed. `codex --version` stays
  OpenAI's, so the build number shows where a user looks for it: `codex doctor`, and the notice
  for a rebuild, which plain versions would show as `0.161.0 → 0.161.0`.
- **Invariant kept:** upstream's notice, its wording, its dismissal and its 20-hour cache are
  unchanged, and so is `check_for_update_on_startup`, which still turns the check off. The notice's
  release-notes link is still upstream's.
- **When to reconsider:** when the channel or the package's installer moves (both are in 0011).

## 0013-daemon-updates-through-the-package-installer.patch

- **What:** `codex-rs/app-server-daemon/src/update_loop.rs`: the app-server daemon's background
  update loop, the migration its manual update runs, and the background-server update that
  `codex update` runs after updating the CLI (`CliUpdate`), read the installer from disk at 0011's
  `installer_path()`, and pipe it to `sh -s` with `CODEX_MAVERGREEN_INSTALLER` set to that path so
  the installer knows its tree (`the_piped_installer_is_told_where_it_lives`), instead of downloading `https://chatgpt.com/codex/install.sh`. A failed scheduled
  update is logged on the updater's stderr (`warning: scheduled update failed: …`) where upstream
  dropped it. Upstream adds the tail of the installer's stderr to a failure's message, but exit 3
  is not a failure, so it gets its own message that says why: the newest build needs a newer
  codex-cli package, and nothing was installed.
  `local_installer_reads_the_package_installer` in `update_loop_tests.rs` checks that the script's
  bytes come back unchanged and that a missing script is an error naming its path, and
  `an_installer_that_needs_a_newer_package_says_why` checks the exit-3 message.
  The daemon runs its updater, and restarts into what it installed, only while its selected release
  is a "stable" one, which upstream recognises by a plain `x.y.z` in the release's name.
  `codex-rs/app-server-daemon/src/managed_install.rs` also accepts the installer's
  `<x.y.z>-mavericks.<N>` names, and `prepare_install.rs` names the daemon's first release for the
  package's build (`mavergreenBuild`), as the installer would. `mavergreen_build_releases_are_stable`
  and `a_mavergreen_package_seeds_a_release_named_for_its_build` test both.
- **Why:** upstream's loop downloads OpenAI's installer and runs it, which installs OpenAI's builds.
  Read from the package, the installer fetches only this product's signed builds. With that, the
  daemon can start on its own, as upstream's does, so 0003 is removed. Without the build names,
  the daemon's first scheduled update would install the running build again under its build name,
  and then count that release as unstable: it would never restart into a newer build, and would
  stop updating once restarted.
- **Invariant kept:** the loop's guarded runs (`CODEX_INSTALL_IF_LATEST`,
  `CODEX_INSTALL_IF_CURRENT`, `CODEX_INSTALL_DAEMON_ONLY`, `CODEX_INSTALL_DEFER_SELECTION`,
  `CODEX_UPDATE_FROM_RELEASE`) and their environment are upstream's. The package's installer
  implements each of them as upstream's `install.sh` does.
- **When to reconsider:** when the package's installer moves.

## 0014-explicit-recaulk-objc-linkage.patch

- **What:** `codex-rs/cli/build.rs` keeps upstream's `-ObjC` and, for an x86_64 macOS target
  (`CARGO_CFG_TARGET_OS`/`CARGO_CFG_TARGET_ARCH`, never the host), reads the file
  `MAVERICKS_OBJC_LINK_ARGS_FILE` names and emits each line as `cargo:rustc-link-arg-bin=codex=`.
  `build/codex-build-env.sh` writes that file from shipyard's `objc-provider-link-args.sh`: Recaulk's
  provider archive, `-Wl,-u,___recaulk_objc_activate`, `-framework AppKit`, `-framework Carbon`
  and the link map. The hook reruns when the file, the archive or the archive's digest
  (`MAVERICKS_OBJC_PROVIDER_ARCHIVE_SHA256`) changes. Without the variable an x86_64 macOS build
  fails and names `build/build-codex.sh` and `build/cargo-dev.sh`.
- **Why:** `codex login` opens the browser through the `webbrowser` crate, which sends
  `-[NSWorkspace openURLs:withApplicationAtURL:options:configuration:error:]` (10.15). 10.9's
  NSWorkspace has no such method, and the unrecognized selector aborts Codex. Recaulk's
  `recaulk.nsworkspace.open-urls.v1` provider adds it on 10.9; this links it. It is build
  integration: no browser code changes and no dependency is downgraded.
- **Invariant kept:** the arguments reach only the `codex` binary: not `logs_client`,
  `codex-code-mode-host`, a build script or a proc macro, and never rustflags. Every other target
  builds as upstream's. Where NSWorkspace or a superclass already has the method, the provider adds
  nothing (Recaulk's `register.m` is add-only).
- **When to reconsider:** when the floor rises past 10.15, or `webbrowser` stops sending the selector.

## 0015-code-mode-host-needs-foundation.patch

- **What:** a new `codex-rs/code-mode-host/build.rs` gives the crate's binaries
  `-Wl,-needed_framework,Foundation` when the target (`CARGO_CFG_TARGET_OS`, never the host) is
  macOS.
- **Why:** `codex-code-mode-host` sends messages to Foundation classes: NSString, NSError and
  NSData through objc2-foundation, and NSPropertyListSerialization through os_info's
  `current_platform`. It looks the classes up at run time, so no symbol keeps the Foundation that
  objc2-foundation's `#[link]` asks for, and the linker drops it. The host links libobjc,
  CoreFoundation, CFNetwork, SystemConfiguration, Security, libSystem and libc++abi, and on 10.9
  none of them loads Foundation: measured with `DYLD_PRINT_LIBRARIES` on the shipped 0.165 host,
  and by Drydock's strict pass, whose floor closure from those load commands has no Foundation.
  There the classes are nil and the sends do nothing.
- **Invariant kept:** only the host's link gets the argument, not `codex` (which already links
  Foundation) or `logs_client`. No Objective-C code changes.
- **When to reconsider:** when objc2-foundation or the linker keeps Foundation itself, or the host
  stops using Foundation classes.

## Removed patches

### 0001-force-rustls.patch

- **What it did:** put every HTTPS client on the bundled rustls backend instead of native-tls, with
  one shared rustls config in `codex-rs/http-client` that loaded the platform's native roots at the
  first certificate check; moved the OTLP exporters and the Responses API proxy onto rustls too; and
  marked the six `http-client` tests of upstream's native-TLS-to-rustls retry ignored. It was
  Wowfunhappy's, and was rewritten here.
- **Why it was removed:** it worked around AquaTransport answering `kSSLIdle` from
  `SSLGetSessionState` while a handshake was in progress, where Secure Transport answers
  `kSSLHandshake`. native-tls asks there before fetching the peer trust, so security-framework
  refused with `-909` and every native-tls request failed. AquaTransport fixed that. With that
  fix, probe clients' native-tls connections work; Codex's own is still to be measured on 10.9.
  The launcher now requires an AquaTransport release that has the TLS fixes Codex's native-tls
  needs (`components/aquatransport/min-version`, 2026.10.25). Codex's HTTPS clients then need neither the patch nor
  its roughly 450 ms of root loading on first use. The dependence on 10.9's keychain roots, and so on
  AquaTransport's ModernRootCertificates, did not go with it: WebSockets (`codex-websocket-client`
  always uses rustls) and the OTLP gRPC exporter still verify through rustls, loading the
  keychain's roots with `rustls-native-certs` when first used. The six ignored tests run again,
  and all six pass on 10.9 with 2026.10.25 (`docs/compatibility-matrix.md`, "TLS with
  native-tls").

### 0002-update-check-off-by-default.patch

- **What it did:** made `check_for_update_on_startup` default to `false`. It was Wowfunhappy's.
- **Why it was removed:** it existed because every update path Codex detected failed here, and
  Homebrew's would have installed upstream's build. Now Codex runs from the standalone layout, its
  check reads this product's channel, and `codex update` runs the package's installer (0012).
  Upstream's default, on, is what users should see.

### 0003-daemon-auto-start-off-by-default.patch

- **What it did:** made the `daemon_auto_start` feature default to off, so the TUI hosted the app
  server in-process, and updated the two TUI tests that relied on that. It was Wowfunhappy's.
- **Why it was removed:** both of its reasons are gone. The daemon needed a packaged install, which
  the standalone layout is, and its updater installed upstream's builds, which 0013 ends.

### 0010-update-through-the-package-updater.patch

- **What it did:** reported a `codex` under `/usr/local/mavergreen` as a Mavergreen install, and
  made `codex update` open the package's Sparkle updater instead of running `brew upgrade --cask
  codex`.
- **Why it was removed:** the real binary now runs from the user's standalone layout, so Codex
  identifies the install as standalone by itself, and an ordinary Codex update no longer goes
  through Sparkle. The one part still needed, sending the user to the updater when a build needs
  a newer package, moved into the package's installer, which exits 3 for such a build.

## 0016-mio-mavericks-waker.patch

- **What:** locks registry Mio to1.2.0 with its published checksum, leaving Tokio1.52.3 and
  every other selected dependency unchanged. This is a deliberate Darwin compatibility pin.
- **Why:** Mio1.2.4 submits an initial EV_ADD|EV_ONESHOT+NOTE_TRIGGER, whose trigger stock10.9
  drops. Mio1.2.0 first registers EV_ADD|EV_CLEAR|EV_RECEIPT, then triggers the existing knote;
  its wake, Tokio timer and runtime shutdown probes pass without RecaulkKernelFixes.
- **Invariant kept:** upstream registry provenance, no modified shared Cargo cache or vendored
  code, and no daemon timeout/retry workaround. Full locked application metadata validates.
  This product builds macOS artifacts; the intervening upstream changelog's Windows, Linux,
  Haiku, Solaris and BSD fixes are not needed by its Darwin kqueue runtime.
- **When to reconsider:** after a newer Mio release or a reviewed targeted correction passes
  initial/repeated/concurrent wake and Tokio runtime-drop tests on stock10.9. Kernel fixes
  may also be installed, but application compatibility must not silently depend on them.
- **Evidence/limit:** `diagnostics/mio-compat` contains locked minimal probes and reproduction.
  New full Codex build/daemon/update acceptance remains required before release; the old
  verified candidate does not gain this change by metadata or repackaging.


## 0017-doctor-mavericks-endpoint.patch

- **What:** On Mavericks, Codex Doctor checks for loaded kernel extensions from Sophos,
  Symantec and SentinelOne, and a running Avecto Defendpoint daemon. It reports any
  matching components and which probes were unavailable.
- **Why:** Mavericks lacks `systemextensionsctl`. An [archived Sophos report](https://community.sophos.com/free-tools/f/discussions/7021/sophos-related-kernel-panic)
  records `com.sophos.kext.sav` loaded on Darwin 13.3.0. Broadcom's
  [AutoProtect article](https://knowledge.broadcom.com/external/article/162631)
  identifies `com.symantec.kext.SymAPComm`, also loaded in a
  [Darwin 13.4.0 report](https://forums.macrumors.com/threads/mid-2010-15-macbook-pro-suddenly-restarts.1898387/).
  SentinelOne's [technical brief](https://info.lookout.com/rs/051-ESQ-475/images/SEN0202_DataSheet_EPP_WEB.pdf)
  lists 10.9 and its [legacy agent guide](https://www.docdroid.net/file/download/ObxjlFJ/s1-iguazu-userguide-pdf.pdf#page=39)
  identifies `com.sentinelone.sentinel-kext`.
  The [Avecto datasheet](https://www.4itsec.com/wp-content/uploads/2015/12/Avecto-Application-Control.pdf#page=2)
  lists Mavericks. [Deployment records](https://community.jamf.com/general-discussions-2/avecto-defendpoint-on-mac-15436)
  identify `com.avecto.pgdaemon`, its `PrivilegeGuardDaemon.app` bundle and its rename to
  `defendpointd.app` in 5.2. The [BeyondTrust 5.6 guide](https://www.beyondtrust.com/docs/archive/privilege-management/windows-and-mac/5-6/pm-mac-epo-admin-guide-5-6.pdf#page=36)
  identifies the renamed daemon. Doctor uses process paths to detect a running daemon.
- **Coverage:** This checks the named components for presence. Doctor cannot infer product
  settings or exclusions from this evidence. The modern system extension check stays in place.

## 0018-zsh-runtime-path-after-startup.patch

- **What:** `codex-rs/core/src/tools/runtimes/mod.rs` `maybe_wrap_shell_lc_with_snapshot`: when the
  command's shell is zsh, the runtime PATH prepends (the package's `codex-path`) are applied again on
  the first line of the script the original zsh runs, after its startup files, as well as before it.
  `maybe_wrap_shell_lc_with_snapshot_keeps_runtime_path_prepend_after_zsh_startup` runs a real zsh whose
  `.zshenv` puts its own entry first, and checks `codex-path` still comes first.
- **Why:** With shell snapshots (on by default), Codex prepends `codex-path` in an outer shell, then
  execs the original shell with `-c`. Zsh reads `/etc/zshenv` and `$ZDOTDIR/.zshenv` even for `-c`, and
  on 10.9 `/etc/zshenv` runs `path_helper`, which moves `codex-path` behind `/usr/bin`; a person's own
  `.zshenv` entries land in front of it too. Measured on 10.9 (2026-12-14): the command's PATH ended
  `...:/usr/local/mavergreen/sbin:<codex-path>`. So the `rg` wrapper in `codex-path` lost to any
  other `rg` on PATH under zsh. Bash `-c` reads only `$BASH_ENV`, so it is unchanged.
- **Invariant kept:** an explicit PATH override still suppresses the runtime prepends; the exports
  share one line with the script, so its line numbers do not move; other shells are unchanged.
- **When to reconsider:** when upstream applies runtime prepends after the original shell's startup
  (to be reported upstream), or when `login_shell_package_path` replaces this path and moves an
  already-present entry to the front.
- **Not covered:** a command run without a snapshot (snapshot failed, or turned off) still loses
  `codex-path` to path_helper. Agent Command Shims do not depend on this patch (see 0019).

## 0019-shell-env-file.patch

- **What:** `codex-rs/core/src/tools/runtimes/mod.rs` gains `source_shell_env_file`: when Codex's own
  environment names a file in `CODEX_SHELL_ENV_FILE`, a `sh`, `bash` or `zsh` `-c`/`-lc` command's
  script gains `if [ -r 'FILE' ]; then . 'FILE'; fi; ` on its first line. `unified_exec.rs` (the
  agent's commands, local only) and `tasks/user_shell.rs` (the person's `!` commands) apply it before
  snapshot wrapping, so it runs inside the original shell. Codex's tests check the prefix and quoting,
  and run real bash `-lc` and snapshot-wrapped zsh whose startup files put their own entry first.
- **Why:** Codex has no point where a file of the person's or a product's choosing runs after the
  command shell's startup files (Claude Code has `CLAUDE_ENV_FILE`). On 10.9, `/etc/zshenv` (every
  zsh) and `/etc/profile` (every login shell) run `path_helper`, which moves every inherited PATH
  entry behind `/usr/bin`, so a launcher's PATH cannot put Agent Command Shims first. The family's
  answer is the product's own `env.sh`, sourced by each agent after startup (INGREDIENTS.md "Shell
  commands"); this is Codex's place to source it. Measured on 10.9 (2026-12-14, `tests/shims-path-test.sh`):
  without it, a dotfile's `sed` wins in every shape Codex runs.
- **Invariant kept:** unset or empty, nothing changes; the source shares the script's first line, so its
  line numbers do not move; a missing file is skipped; remote environments, other shells and other
  flags are unchanged; the variable is read from Codex's process, so `shell_environment_policy`
  cannot drop it.
- **When to reconsider:** when upstream offers a shell env file or startup hook (to be proposed
  upstream: this patch is written to be offered as is).

## 0020-computer-use-config-default.patch

- **What:** The launcher passes an executable computer-use server path through
  `CODEX_MAVERGREEN_COMPUTER_USE`. Codex supplies it as a missing transport after merging
  configuration layers. The build manifest lets the launcher use the original `-c` behavior
  with older releases.
- **Why:** The launcher-generated `-c` makes ordinary starts use embedded mode. The package default
  can be read by a daemon launched through the wrapper. An explicit command or URL takes precedence,
  and the server's other settings, including `enabled`, keep their configured values.
- **When to reconsider:** When Codex offers a package-configurable default that can supply a
  transport without interfering with an explicit transport choice.

## 0021-recap-plays-silently.patch

- **What:** `codex-rs/tui/Cargo.toml` takes `cpal` only for Windows MSVC, and
  `codex-rs/tui/src/recap/mod.rs` and `player.rs` give macOS the silent audio module and no mute
  hint that upstream already uses on Linux. The seasonal Codex Recap still plays, without music.
- **Why:** Codex 0.179.0 links `cpal`'s CoreAudio output into `codex` on macOS. Its
  `AudioOutputUnitStart` and `AudioOutputUnitStop` are not in the 10.9 SDK's AudioToolbox (10.9
  keeps them in AudioUnit), so the link fails; and the product ships no audio or voice runtime,
  whose 10.9 behaviour nobody has measured.
- **Invariant kept:** the recap's film, captions and controls are upstream's; only the music is
  absent, exactly as on Linux. `Cargo.lock` is unchanged, since Windows still takes `cpal`.
- **When to reconsider:** when the product measures CoreAudio output on 10.9 and links AudioUnit
  for it, or when upstream drops the recap.

## 0022-sidebar-reveal-in-finder.patch

- **What changes.** The macOS sidebar offers Show in Finder. Direct viewer,
  browser and default-app requests remain unavailable. The patch hides the
  Open button and shortcut and keeps the other platforms' choices.
- **Why.** The 0.180.0 handler combines reveal with viewer selection for
  modern macOS. Mavericks lacks some of those app paths. The original 0.179
  handler also had unresolved Objective-C receivers. Use the TUI's existing
  Core Foundation dependency for the two URL conversions needed by reveal.
- **File identity.** Check the original path and the path resolved from the
  file reference against the inspected file, then check cancellation.
  Pass the reference URL to `/usr/bin/open -R --`. Never fall back to opening
  a path. Keep the independent NSURL expectation in the macOS tests.
- **Verification.** On 10.9.5, `cargo test --lib` in an isolated harness for
  the patched sidebar module passed both macOS tests with core-foundation
  0.10.1. The harness supplied local adapters for the surrounding Codex APIs.
  A manual call to `perform(Action::Reveal, …)` on `report #1.txt` changed the
  Finder selection from a control file. An AppleScript comparison of the
  selected item's POSIX path with the test path returned true.
  On 2026-12-30, the native build passed both Objective-C proofs and
  compatibility guards. In Mavericks WezTerm with a loopback provider and
  `--disable daemon_auto_start`, I sent `f` and then SGR mouse events to the
  sidebar. After resetting Finder to `control.txt` before each check,
  `osascript` reported the selection as `report.txt` in both cases.
  `sh build/cargo-dev.sh test --locked --target x86_64-apple-darwin -p codex-tui --lib -- --test-threads=1 sidebar_file:: sidebar_document:: path_actions_tests::`
  reported 19 passed and 0 failed with `INSTA_UPDATE=no`. The image and
  refresh checks expect Finder to stay available and Open to remain absent.
  The full TUI suite and hosted cross-build remain UNVERIFIED.
- **Revisit** when the sidebar's file identity rules change, including folder
  reveal, or when the viewer checks and app locations are verified for 10.9.
