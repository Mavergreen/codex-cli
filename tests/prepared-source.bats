#!/usr/bin/env bats
# platform: host-agnostic -- greps the prepared Codex source; CI's cross build runs it on Linux
#   The shims-path behaviour is tested on 10.9 (tests/shims-path-test.sh) against a model of the
#   command Codex builds; this holds the model to the source Codex is actually built from.

setup() {
  export MAVERGREEN_ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
  export MAVERICKS_ROOT="$MAVERGREEN_ROOT"
  export SHIPYARD_SCRIPTS="${SHIPYARD_SCRIPTS:-/home/schmonz/Documents/trees/mavergreen-shipyard/scripts}"
  export MAVERICKS_TAGS=""
  export MAVERICKS_BUILD_ROOT="$BATS_TEST_TMPDIR/local-build"
}

load lib/prepared-source

@test "the prepared source sources CODEX_SHELL_ENV_FILE before snapshot wrapping (patch 0019)" {
  source_to_scan
  R=$SRC/codex-rs/core/src
  grep -q 'pub(crate) const CODEX_SHELL_ENV_FILE_ENV_VAR: &str = "CODEX_SHELL_ENV_FILE";' "$R/tools/runtimes/mod.rs"
  grep -q -F "command[2] = format!(\"if [ -r '{file}' ]; then . '{file}'; fi; {}\", command[2]);" "$R/tools/runtimes/mod.rs"
  grep -q -F 'command = source_shell_env_file(&command);' "$R/tools/runtimes/unified_exec.rs"
  grep -q -F '&source_shell_env_file(display_command),' "$R/tasks/user_shell.rs"
}

@test "the prepared source repeats the runtime PATH prepends inside zsh (patch 0018)" {
  source_to_scan
  grep -q -F 'format!("{runtime_path_prepend_inline}; {original_script}")' "$SRC/codex-rs/core/src/tools/runtimes/mod.rs"
}
