# platform: host-agnostic -- git and grep over a prepared Codex source
# sourced by bats files (load lib/prepared-source); needs MAVERGREEN_ROOT and MAVERICKS_BUILD_ROOT

# source_to_scan: sets SRC to the prepared Codex source to scan.
# CODEX_PREPARED_SRC names a tree build/fetch-codex.sh already prepared (CI's cross build sets it);
# with it set the guard scans that tree and fails, never skips, when it is not the pinned source.
# Otherwise the guard prepares its own tree from the gitignored codex/ inspection checkout, and skips
# where that is missing, exactly where tests/build-inputs.bats's fetch tests skip.
source_to_scan() {
  revision=$(sh "$MAVERGREEN_ROOT/build/codex-pin.sh" revision)
  if [ -n "${CODEX_PREPARED_SRC:-}" ]; then
    [ -d "$CODEX_PREPARED_SRC/codex-rs" ] || {
      echo "CODEX_PREPARED_SRC=$CODEX_PREPARED_SRC holds no codex-rs/" >&2
      return 1
    }
    head=$(git -C "$CODEX_PREPARED_SRC" rev-parse HEAD) || return 1
    [ "$head" = "$revision" ] || {
      echo "CODEX_PREPARED_SRC=$CODEX_PREPARED_SRC is at $head, not the pinned $revision" >&2
      return 1
    }
    SRC=$CODEX_PREPARED_SRC
    return 0
  fi
  git -C "$MAVERGREEN_ROOT/codex" cat-file -e "$revision^{commit}" 2>/dev/null ||
    skip "codex/ is not a git checkout holding the pinned revision $revision, and CODEX_PREPARED_SRC is unset"
  CODEX_REPOSITORY="file://$MAVERGREEN_ROOT/codex" sh "$MAVERGREEN_ROOT/build/fetch-codex.sh" >/dev/null || return 1
  SRC=$MAVERICKS_BUILD_ROOT/codex-src
}
