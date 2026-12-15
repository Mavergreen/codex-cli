#!/bin/sh
# platform: macOS-only -- needs 10.9's /etc/zshenv path_helper, /bin/zsh and /bin/bash
#   usage: sh tests/shims-path-test.sh
#          Patch 0019 has each command Codex runs source CODEX_SHELL_ENV_FILE first, on its script's
#          first line, which the launcher points at Agent Command Shims' env.sh. Zsh reads /etc/zshenv
#          (path_helper on 10.9) and $ZDOTDIR/.zshenv even for -c, and a login bash reads /etc/profile
#          and ~/.bash_profile, so anything set before them loses. With the pinned release's real
#          env.sh, under real 10.9 shells whose startup files put a decoy sed first, this checks the
#          shim's sed wins in the command shapes Codex runs: through its shell snapshot (the default),
#          and plain zsh -lc and bash -lc. tests/prepared-source.bats holds these shapes to Codex's
#          source. Skips (77) without SHIPYARD_SCRIPTS or the network.
# spec: patches/0019-shell-env-file.patch -- the prefix and the command shapes
# spec: tree/libexec/codex-cli/lib.sh -- AGENT_COMMAND_SHIMS_BIN and CODEX_SHELL_ENV_FILE
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup
grep -q path_helper /etc/zshenv 2>/dev/null || { echo "SKIP shims-path: /etc/zshenv runs no path_helper"; h_done; exit 77; }
[ -x /bin/zsh ] && [ -x /bin/bash ] || { echo "SKIP shims-path: no /bin/zsh or /bin/bash"; h_done; exit 77; }
if [ -z "${SHIPYARD_SCRIPTS:-}" ] || [ ! -d "$SHIPYARD_SCRIPTS" ]; then
  echo "SKIP shims-path: no SHIPYARD_SCRIPTS"; h_done; exit 77
fi
ulimit -v 1000000 2>/dev/null || :
pin=$(tr -d '[:space:]' < "$H_REPO/components/agent-command-shims/version")
if ! /usr/bin/perl -e 'alarm 300; exec @ARGV' sh "$SHIPYARD_SCRIPTS/fetch_product_tar.sh" --platform macos-x86_64 agent-command-shims "$pin" "$H/acs" > "$H/fetch.log" 2>&1; then
  echo "SKIP shims-path: cannot fetch agent-command-shims $pin ($(tail -1 "$H/fetch.log"))"; h_done; exit 77
fi
BIN="$H/acs/bin"
ENVSH="$H/acs/share/agent-command-shims/env.sh"
h_assert_present "$ENVSH" "agent-command-shims $pin ships share/agent-command-shims/env.sh"

mkdir -p "$H/decoy" "$H/home"
printf '#!/bin/sh\necho decoy\n' > "$H/decoy/sed"
chmod 0755 "$H/decoy/sed"
q=$(printf '%s' "$H/decoy" | sed "s/'/'\\\\''/g")
for f in .zshenv .bash_profile; do printf "export PATH='%s':\"\$PATH\"\n" "$q" > "$H/home/$f"; done
sq() { printf '%s' "$1" | sed "s/'/'\\\\''/g"; }
SNAP="$H/snapshot.sh"
printf '# Snapshot file\n' > "$SNAP"
PROBE='command -v sed'
# with_shell_env_file in 0019
PREFIX="if [ -r '$(sq "$ENVSH")' ]; then . '$(sq "$ENVSH")'; fi; "
# run SHELL-ARGS...: as Codex does, with the launcher's variables and a PATH that already holds the shims
run() {
  env HOME="$H/home" ZDOTDIR="$H/home" AGENT_COMMAND_SHIMS_BIN="$BIN" PATH="$BIN:/usr/bin:/bin" \
    /usr/bin/perl -e 'alarm 30; exec @ARGV' "$@"
}
# snapshot SCRIPT: the command maybe_wrap_shell_lc_with_snapshot builds for /bin/zsh -lc SCRIPT
snapshot() {
  run /bin/zsh -c "if . '$(sq "$SNAP")' >/dev/null 2>&1; then :; fi

exec '/bin/zsh' -c '$(sq "$1")'"
}

h_assert_eq "$H/decoy/sed" "$(snapshot "$PROBE")" "without 0019, zsh's startup files put the decoy first"
h_assert_eq "$BIN/sed" "$(snapshot "$PREFIX$PROBE")" "through the snapshot, the shims' sed comes first"
h_assert_eq "$BIN/sed" "$(run /bin/zsh -lc "$PREFIX$PROBE")" "in a plain zsh -lc, the shims' sed comes first"
h_assert_eq "$BIN/sed" "$(run /bin/bash -lc "$PREFIX$PROBE")" "in a plain bash -lc, the shims' sed comes first"
h_assert_eq "x" "$(run /bin/zsh -lc "${PREFIX}echo x | sed -n p")" "the shims' sed runs"
h_done
