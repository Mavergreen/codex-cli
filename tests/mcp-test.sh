#!/bin/sh
# platform: macOS-only -- drives the launcher with 10.9's tar, curl, shasum and PlistBuddy
#   usage: sh tests/mcp-test.sh
#          The launcher hands Codex the installed computer-use-macosx MCP server as a -c override,
#          unless the user's config.toml gives that server its own command or url, and only while the
#          product is installed. It writes nothing to the user's config.
set -eu
. "$(dirname "$0")/lib/harness.sh"
. "$(dirname "$0")/lib/fixtures.sh"
[ -x /usr/libexec/PlistBuddy ] || exit 77
h_setup
MG="$H/root/usr/local/mavergreen"
T="$MG/codex-cli"
CV=$(sh "$H_REPO/build/codex-pin.sh" version)
A=$CV-mavericks.1
CFG="$HOME/.codex/config.toml"

mkdir -p "$T" "$MG/bin" "$H/links"
cp -R "$H_REPO/tree/." "$T/"
printf '2026.10.20\n' > "$T/share/codex-cli/aquatransport-min-version"
CODEX_AQUATRANSPORT_VERSION=2026.10.20
export CODEX_AQUATRANSPORT_VERSION
ln -s "$T/bin/codex" "$MG/bin/codex"
ln -s "$MG/bin/codex" "$H/links/codex"
for s in rg ed25519 computer-use-macosx agent-command-shims; do mkdir -p "$MG/$s"; : > "$MG/$s/mavergreen.plist"; done
CU_BIN="$MG/computer-use-macosx/bin/computer-use-macosx"
mkdir -p "$(dirname "$CU_BIN")"
printf '#!/bin/sh\n' > "$CU_BIN"
chmod 0755 "$CU_BIN"
h_fake_verify
h_fake_pkg 20261017.1
cp "$CODEX_PKG_ROOT/mavergreen.plist" "$T/mavergreen.plist"
unset CODEX_PKG_ROOT
h_channel $A

launch() { "$H/links/codex" "$@" >"$H/out" 2>"$H/err" && rc=0 || rc=$?; }
CU="-c mcp_servers.computer-use-macosx.command=\"$CU_BIN\""

launch --help
h_assert_eq 0 "$rc" "first run exits 0 ($(cat "$H/err"))"
h_assert_eq "fake codex $A $CU --help" "$(cat "$H/out")" "Codex is handed the installed computer-use-macosx before the user's arguments"
h_assert_absent "$CFG" "the launcher writes no config.toml"

printf 'model = "x"\n\n[mcp_servers.other]\ncommand = "/bin/other"\n' > "$CFG"
before="$(cat "$CFG")"
launch a
h_assert_eq "fake codex $A $CU a" "$(cat "$H/out")" "another server in the user's config changes nothing"
h_assert_eq "$before" "$(cat "$CFG")" "the launcher leaves the user's config as it was"

printf '[mcp_servers.computer-use-macosx]\nenabled = false\n' > "$CFG"
launch a
h_assert_eq "fake codex $A $CU a" "$(cat "$H/out")" "a user entry with only enabled = false still gets the command, so Codex reads it as disabled"

for c in \
  '[mcp_servers.computer-use-macosx]\ncommand = "/mine"\n' \
  '[mcp_servers."computer-use-macosx"]\n  command="/mine"\n' \
  '[ mcp_servers . computer-use-macosx ]\nurl = "http://localhost:1"\n' \
  'mcp_servers.computer-use-macosx.command = "/mine"\n' \
  '[mcp_servers]\ncomputer-use-macosx = { command = "/mine", args = [] }\n' \
  '[mcp_servers]\n"computer-use-macosx".url = "http://localhost:1"\n'
do
  printf "$c" > "$CFG"
  launch a
  h_assert_eq "fake codex $A a" "$(cat "$H/out")" "the user's own command or url wins: $c"
done

for c in \
  '# [mcp_servers.computer-use-macosx]\n# command = "/mine"\n' \
  '[mcp_servers.computer-use-macosx.env]\ncommand = "not the server command"\n' \
  '[mcp_servers.other]\ncommand = "/bin/computer-use-macosx"\n' \
  '[[mcp_servers.computer-use-macosx]]\ncommand = "/mine"\n'
do
  printf "$c" > "$CFG"
  launch a
  h_assert_eq "fake codex $A $CU a" "$(cat "$H/out")" "not the server's own command or url: $c"
done
rm -f "$CFG"

CODEX_HOME="$H/other home"
export CODEX_HOME
mkdir -p "$CODEX_HOME"
cp -R "$HOME/.codex/packages" "$CODEX_HOME/"
printf '[mcp_servers.computer-use-macosx]\ncommand = "/mine"\n' > "$CODEX_HOME/config.toml"
launch a
h_assert_eq "fake codex $A a" "$(cat "$H/out")" "the user's config is read from CODEX_HOME"
unset CODEX_HOME

chmod 0644 "$CU_BIN"
launch a
h_assert_eq "fake codex $A a" "$(cat "$H/out")" "a computer-use-macosx that cannot run is not handed to Codex"
chmod 0755 "$CU_BIN"

. "$T/libexec/codex-cli/mcp.sh"
h_assert_eq '"/a b/q\"x\\y"' "$(cx_toml_string '/a b/q"x\y')" "a path is quoted as a TOML basic string, its quotes and backslashes escaped"
h_done
