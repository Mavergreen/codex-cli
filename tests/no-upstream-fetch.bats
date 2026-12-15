#!/usr/bin/env bats
# platform: host-agnostic -- runs build/fetch-codex.sh (git and shipyard's scripts) and grep; runs on ultimate-hat and modern macOS

setup() {
  export MAVERGREEN_ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
  export MAVERICKS_ROOT="$MAVERGREEN_ROOT"
  export SHIPYARD_SCRIPTS="${SHIPYARD_SCRIPTS:-/home/schmonz/Documents/trees/mavergreen-shipyard/scripts}"
  export MAVERICKS_TAGS=""
  export MAVERICKS_BUILD_ROOT="$BATS_TEST_TMPDIR/local-build"
}

load lib/prepared-source

# outside_test_modules: reads grep -n's FILE:LINE:TEXT matches and prints those that do not lie in an
# inline test module, a "#[cfg(test)]" line followed by "mod tests {", which Rust compiles only for
# cargo test, as the guard's --exclude of *_tests.rs and tests/ leaves out test files.
outside_test_modules() {
  while IFS= read -r match; do
    [ -n "$match" ] || continue
    file=${match%%:*} rest=${match#*:} line=${rest%%:*}
    start=$(awk 'prev ~ /^[ \t]*#\[cfg\(test\)\][ \t]*$/ && /^[ \t]*mod tests[ \t]*\{/ { print NR; exit } { prev = $0 }' "$file")
    [ -n "$start" ] && [ "$line" -gt "$start" ] && continue
    printf '%s\n' "$match"
  done
}

# The desktop-app installer is out of scope: it never runs on a Mac that can build this port.
@test "no shipped source fetches or runs an OpenAI Codex build" {
  source_to_scan
  run grep -rn \
    --exclude='*_tests.rs' \
    --exclude='*.md' \
    --exclude-dir=tests \
    --exclude-dir=desktop_app \
    -e 'chatgpt.com/codex/install' \
    -e 'api.github.com/repos/openai/codex/releases' \
    -e 'releases.openai.com' \
    -e 'formulae.brew.sh' \
    "$SRC/codex-rs"
  [ "$status" -le 1 ] || { printf 'grep failed:\n%s\n' "$output"; return 1; }
  shipped=$(printf '%s\n' "$output" | outside_test_modules)
  [ -z "$shipped" ] || { printf 'upstream fetches remain:\n%s\n' "$shipped"; return 1; }
}

@test "a CODEX_PREPARED_SRC that is not the pinned source fails the guard rather than skipping it" {
  CODEX_PREPARED_SRC="$BATS_TEST_TMPDIR/absent" run source_to_scan
  [ "$status" -ne 0 ]
  [[ "$output" == *"holds no codex-rs/"* ]] || false
  mkdir -p "$BATS_TEST_TMPDIR/not a checkout/codex-rs"
  CODEX_PREPARED_SRC="$BATS_TEST_TMPDIR/not a checkout" run source_to_scan
  [ "$status" -ne 0 ]
  [[ "$output" != *"skip"* ]] || false
}
