#!/bin/sh
# platform: macOS-only -- drives the launcher with 10.9's tar, curl and shasum
#   usage: sh tests/standalone-launch-test.sh
#          The standalone archive's tree, unpacked anywhere with no /usr/local/mavergreen: the launcher
#          seeds Codex with the ed25519-verify it carries, links ~/.local/bin/codex to itself, and hands
#          Codex the installer, the rg, the Agent Command Shims and the computer-use-macosx MCP server beside it. `codex update`'s installer run finds the archive's
#          tree from CODEX_MAVERGREEN_INSTALLER alone, and a build that needs a newer archive opens no
#          updater.
set -eu
. "$(dirname "$0")/lib/harness.sh"
. "$(dirname "$0")/lib/fixtures.sh"
h_setup
unset AGENT_COMMAND_SHIMS_BIN CODEX_SHELL_ENV_FILE
CV=$(sh "$H_REPO/build/codex-pin.sh" version)
A=$CV-mavericks.1
B=$CV-mavericks.2
S="$HOME/.codex/packages/standalone"
LINK="$HOME/.local/bin/codex"
D="$H/apps/my codex/codex-cli-20261123.1"
X="$D/libexec/codex-cli/bundled"

mkdir -p "$D"
cp -R "$H_REPO/tree/." "$D/"
rm -rf "$D/libexec/mavergreen"
printf '20261123.1\n' > "$D/share/codex-cli/version"
printf '2026.10.20\n' > "$D/share/codex-cli/aquatransport-min-version"
CODEX_AQUATRANSPORT_VERSION=2026.10.20
export CODEX_AQUATRANSPORT_VERSION
h_fake_verify
unset CODEX_ED25519_VERIFY
mkdir -p "$X/ed25519/bin" "$X/rg/bin" "$X/computer-use-macosx/bin" "$X/agent-command-shims/bin"
printf '#!/bin/sh\n' > "$X/computer-use-macosx/bin/computer-use-macosx"
chmod 0755 "$X/computer-use-macosx/bin/computer-use-macosx"
cp "$H/bin/fake-verify" "$X/ed25519/bin/ed25519-verify"
printf '#!/bin/sh\necho "bundled rg $*"\n' > "$X/rg/bin/rg"
chmod 0755 "$X/rg/bin/rg"
h_fake_open
h_channel $A

run() { "$@" >"$H/out" 2>"$H/err" && rc=0 || rc=$?; }

run "$D/bin/codex" --help
h_assert_eq 0 "$rc" "first run exits 0 ($(cat "$H/err"))"
CU="-c mcp_servers.computer-use-macosx.command=\"$X/computer-use-macosx/bin/computer-use-macosx\""
h_assert_eq "fake codex $A $CU --help" "$(cat "$H/out")" "first run execs the seeded build, handing it the archive's computer-use-macosx"
h_assert_present "$H/verify-calls" "the seed verified the channel with the archive's ed25519-verify"
h_assert_eq "$D/bin/codex" "$(readlink "$LINK")" "~/.local/bin/codex links to the archive's launcher"

run "$LINK" again
h_assert_eq 0 "$rc" "the link runs ($(cat "$H/err"))"
h_assert_eq "fake codex $A $CU again" "$(cat "$H/out")" "the link execs the installed build"

R="$(cd -P "$S/current" && pwd)"
mv "$R/bin/codex" "$R/bin/codex.real"
printf 'computer_use_config_default=1\n' >> "$R/build-manifest"
cat > "$R/bin/codex" <<'CODEX'
#!/bin/sh
printf '%s\n' "$CODEX_MAVERGREEN_INSTALLER" "$CODEX_MAVERGREEN_RG" "${AGENT_COMMAND_SHIMS_BIN-unset}" \
  "${CODEX_SHELL_ENV_FILE-unset}" "${CODEX_MAVERGREEN_COMPUTER_USE-unset}"
CODEX
chmod 0755 "$R/bin/codex"
# spec: patches/0019-shell-env-file.patch -- each command sources CODEX_SHELL_ENV_FILE; Agent Command
#       Shims' env.sh reads AGENT_COMMAND_SHIMS_BIN. The archive's env file sets that itself, so a
#       shell_environment_policy that filters the command's environment cannot lose it.
XS="$X/agent-command-shims"
mkdir -p "$XS/share/agent-command-shims"
printf 'PATH="${AGENT_COMMAND_SHIMS_BIN:-/usr/local/mavergreen/agent-command-shims/bin}:$PATH"\n' > "$XS/share/agent-command-shims/env.sh"
# first PATH entry of a bare shell, as a filtering policy leaves it, after sourcing FILE
first() { env -i PATH=/usr/bin:/bin /bin/sh -c '. "$1"; printf "%s\n" "${PATH%%:*}"' sh "$1"; }
run "$D/bin/codex"
h_assert_eq "$D/libexec/codex-cli/install.sh
$X/rg/bin/rg
unset" "$(sed -n 1,3p "$H/out")" "Codex is handed the archive's installer and rg, and no shims variable"
EF="$(sed -n 4p "$H/out")"
h_assert_contains "$EF" "$HOME/Library/Application Support/dev.mavergreen.codex-cli/" "the archive's env file is the launcher's own"
h_assert_eq "$XS/bin" "$(first "$EF")" "the archive's env file puts the bundled shims first, with nothing inherited"
h_assert_eq "$X/computer-use-macosx/bin/computer-use-macosx" "$(sed -n 5p "$H/out")" "the archive provides its own computer-use server"

# a state folder it cannot write leaves Codex the bundled env.sh, with the bin in its environment
mv "$HOME/Library/Application Support/dev.mavergreen.codex-cli/shell-env" "$H/shell-env-aside"
: > "$HOME/Library/Application Support/dev.mavergreen.codex-cli/shell-env"
run "$D/bin/codex"
h_assert_eq 0 "$rc" "Codex still runs ($(cat "$H/err"))"
h_assert_eq "$XS/bin
$XS/share/agent-command-shims/env.sh" "$(sed -n 3,4p "$H/out")" "without its own env file, the launcher hands Codex the bundled bin and env.sh"
rm "$HOME/Library/Application Support/dev.mavergreen.codex-cli/shell-env"
mv "$H/shell-env-aside" "$HOME/Library/Application Support/dev.mavergreen.codex-cli/shell-env"

# unpacked by install.sh, the tree is reached through current, so an update that removes this
# versioned tree leaves a running Codex's shims in place
ln -s "$(basename "$D")" "$(dirname "$D")/current"
C="$(dirname "$D")/current/libexec/codex-cli/bundled/agent-command-shims"
run "$D/bin/codex"
h_assert_eq "$C/bin" "$(first "$(sed -n 4p "$H/out")")" "beside a current link to it, the shims are named through current"
h_assert_contains "$(cat "$(sed -n 4p "$H/out")")" "'$C/share/agent-command-shims/env.sh'" "and so is env.sh"
h_assert_eq "$(dirname "$D")/current/libexec/codex-cli/bundled/computer-use-macosx/bin/computer-use-macosx" \
  "$(sed -n 5p "$H/out")" "a daemon can keep using the bundled computer-use server through current"
rm "$(dirname "$D")/current"

# an archive tree without the bundle, beside an installed shims product, uses that product's env.sh
mv "$XS" "$H/shims-aside"
mkdir -p "$(dirname "$D")/agent-command-shims"
: > "$(dirname "$D")/agent-command-shims/mavergreen.plist"
run "$D/bin/codex"
h_assert_eq 0 "$rc" "the installed shims product meets the requirement ($(cat "$H/err"))"
h_assert_eq "unset
$(dirname "$D")/agent-command-shims/share/agent-command-shims/env.sh" "$(sed -n 3,4p "$H/out")" "no bundled shims: the product's env.sh, with its own default bin"
rm -r "$(dirname "$D")/agent-command-shims"
mv "$H/shims-aside" "$XS"
mv "$R/bin/codex.real" "$R/bin/codex"

run env CODEX_MAVERGREEN_RG="$X/rg/bin/rg" "$S/current/codex-path/rg" --files
h_assert_eq "bundled rg --files" "$(cat "$H/out")" "the build's rg runs the rg Codex is handed"

# as `codex update` runs it: only the installer's path says where the archive is
h_channel $B
run env CODEX_MAVERGREEN_INSTALLER="$D/libexec/codex-cli/install.sh" CODEX_NON_INTERACTIVE=1 \
  /bin/sh "$D/libexec/codex-cli/install.sh"
h_assert_eq 0 "$rc" "the update installs from the archive's tree ($(cat "$H/err"))"
h_assert_eq "$S/releases/$B-x86_64-apple-darwin" "$(readlink "$S/current")" "the update moved current"

# as the daemon runs it: piped to sh -s, so only CODEX_MAVERGREEN_INSTALLER says where the archive is
h_channel $CV-mavericks.4
run env CODEX_MAVERGREEN_INSTALLER="$D/libexec/codex-cli/install.sh" /bin/sh -s < "$D/libexec/codex-cli/install.sh"
h_assert_eq 0 "$rc" "the daemon's update installs from the archive's tree ($(cat "$H/err"))"
run /bin/sh -s < "$D/libexec/codex-cli/install.sh"
h_assert_eq 1 "$rc" "a piped installer with no CODEX_MAVERGREEN_INSTALLER refuses"
h_assert_contains "$(cat "$H/err")" "Cannot tell which codex-cli this installer belongs to" "and says why"

C=$CV-mavericks.3
h_channel $C 20261124.1
run env CODEX_MAVERGREEN_INSTALLER="$D/libexec/codex-cli/install.sh" CODEX_INSTALL_ASSUME_TTY=1 \
  /bin/sh "$D/libexec/codex-cli/install.sh"
h_assert_eq 3 "$rc" "a build that needs a newer archive installs nothing"
h_assert_contains "$(cat "$H/err")" "installed: 20261123.1" "the archive's version is the installed one"
h_assert_contains "$(cat "$H/err")" "download the newer standalone archive from https://github.com/Mavergreen/codex-cli/releases/latest" "it says where the newer archive is"
h_assert_absent "$H/open-calls" "the standalone archive has no updater to open"

h_done
