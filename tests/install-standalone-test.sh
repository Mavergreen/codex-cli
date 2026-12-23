#!/bin/sh
# platform: macOS-only -- drives packaging/install.sh with 10.9's curl, tar and shasum
#   usage: sh tests/install-standalone-test.sh
#          The README's default one-liner: from a file:// release tree it fetches the latest archive, checks it
#          against SHA256SUMS, unpacks it under ~/.local/share/codex-cli ($XDG_DATA_HOME/codex-cli when that is
#          absolute), points current at it and
#          ~/.local/bin/codex at current's launcher, with no sudo. A newer release replaces the older,
#          a mismatched archive changes nothing, and a ~/.local/bin/codex of someone else's is left alone.
#          When codex does not resolve to this install it prints a PATH line and the optional shared
#          /usr/local/bin/codex recipe, which this test runs under a fake root.
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup
I="$H_REPO/packaging/install.sh"
REL="$H/rel"
DL="$REL/codex-cli/releases/latest/download"
MAVERGREEN_RELEASES="file://$(printf %s "$REL" | sed "s/%/%25/g; s/ /%20/g; s/#/%23/g; s/?/%3F/g")"
PATH="$H/bin:$PATH"
H_RECEIPT=2026.10.25
# an empty root, so the host's own pkg is never what the installer finds
MAVERGREEN_INSTALL_ROOT="$H/root"
export MAVERGREEN_RELEASES PATH H_RECEIPT MAVERGREEN_INSTALL_ROOT
SHARE="$HOME/.local/share/codex-cli"
LINK="$HOME/.local/bin/codex"

printf '#!/bin/sh\necho "sudo $*" >> "$H/run.log"\nexit 1\n' > "$H/bin/sudo"
printf '#!/bin/sh\nprintf "%%s\\n" "${H_OSVER-10.9.5}"\n' > "$H/bin/sw_vers"
cat > "$H/bin/pkgutil" <<'PU'
#!/bin/sh
[ -n "${H_RECEIPT-}" ] || exit 1
printf 'package-id: Wowfunhappy.AquaTransport\nversion: %s\n' "$H_RECEIPT"
PU
# platform: the installer takes only an x86_64 Mac; CI's macOS runners are arm64
cat > "$H/bin/uname" <<'UN'
#!/bin/sh
case "$1" in -m) echo x86_64 ;; -s) echo Darwin ;; *) exec /usr/bin/uname "$@" ;; esac
UN
chmod +x "$H/bin/sudo" "$H/bin/sw_vers" "$H/bin/pkgutil" "$H/bin/uname"

release() {
  rm -rf "$DL" "$H/stage"
  mkdir -p "$DL" "$H/stage/codex-cli-$1/bin"
  printf '#!/bin/sh\necho "launcher %s $*"\n' "$1" > "$H/stage/codex-cli-$1/bin/codex"
  chmod +x "$H/stage/codex-cli-$1/bin/codex"
  ( cd "$H/stage" && tar -czf "$DL/codex-cli-$1-macos-x86_64.tar.gz" "codex-cli-$1" ) || return 1
  ( cd "$DL" && shasum -a 256 "codex-cli-$1-macos-x86_64.tar.gz" > SHA256SUMS &&
    printf '%s  codex-cli-%s.pkg\n' 0000000000000000000000000000000000000000000000000000000000000000 "$1" >> SHA256SUMS ) || return 1
}
run() { sh "$I" >"$H/out" 2>&1 && rc=0 || rc=$?; }

release 20261123.1
run
h_assert_eq 0 "$rc" "installs ($(cat "$H/out"))"
h_assert_eq "codex-cli-20261123.1" "$(readlink "$SHARE/current")" "current names the release"
h_assert_eq "$SHARE/current/bin/codex" "$(readlink "$LINK")" "~/.local/bin/codex links to current's launcher"
h_assert_eq "launcher 20261123.1 --version" "$("$LINK" --version)" "the link runs the archive's launcher"
h_assert_absent "$H/run.log" "no sudo"

release 20261124.1
run
h_assert_eq 0 "$rc" "upgrades ($(cat "$H/out"))"
h_assert_eq "codex-cli-20261124.1" "$(readlink "$SHARE/current")" "current names the newer release"
h_assert_absent "$SHARE/codex-cli-20261123.1" "the older release is removed"

run
h_assert_eq 0 "$rc" "a rerun succeeds"
h_assert_contains "$(cat "$H/out")" "20261124.1 is already installed" "and says it is current"

release 20261125.1
printf 'x' >> "$DL/codex-cli-20261125.1-macos-x86_64.tar.gz"
run
h_assert_eq 1 "$rc" "a mismatched archive is refused"
h_assert_contains "$(cat "$H/out")" "does not match" "and says so"
h_assert_eq "codex-cli-20261124.1" "$(readlink "$SHARE/current")" "the installed release is untouched"

release 20261126.1
rm "$LINK"
printf 'someone else\n' > "$LINK"
run
h_assert_eq 0 "$rc" "installs beside a foreign ~/.local/bin/codex"
h_assert_eq "someone else" "$(cat "$LINK")" "the foreign file is left alone"
h_assert_contains "$(cat "$H/out")" "Leaving $LINK alone." "and says so"
h_assert_contains "$(cat "$H/out")" "export PATH='$SHARE/current/bin'" "PATH bypasses a foreign launcher"
h_assert_contains "$(tail -n 2 "$H/out")" "Run '$SHARE/current/bin/codex'" "a direct command bypasses the foreign file"
h_assert_eq "Codex CLI for Mavericks: Its first run downloads Codex." "$(tail -n 1 "$H/out")" "and says what the first run does"
rm "$LINK"

H_RECEIPT=""
run
h_assert_eq 1 "$rc" "no AquaTransport, no install"
h_assert_contains "$(cat "$H/out")" "AquaTransport is not installed" "and says why"
H_RECEIPT=2026.10.25

release 20261127.1
cat "$I" | sh -s >"$H/out" 2>&1 && rc=0 || rc=$?
h_assert_eq 0 "$rc" "piped into sh, installs the archive ($(cat "$H/out"))"
h_assert_eq "codex-cli-20261127.1" "$(readlink "$SHARE/current")" "piped into sh, current names the release"
h_assert_absent "$H/run.log" "piped into sh, no sudo"

release 20261128.1
H_OSVER=10.15.7 run
h_assert_eq 0 "$rc" "the archive installs on a later macOS too ($(cat "$H/out"))"

PKGNOTE="the codex-cli pkg is also installed; its updater keeps it current, and install.sh --pkg updates it here"
h_assert_fails grep -q -F "$PKGNOTE" "$H/out"
release 20261129.1
mkdir -p "$H/root/usr/local/mavergreen/codex-cli"
: > "$H/root/usr/local/mavergreen/codex-cli/mavergreen.plist"
run
h_assert_eq 0 "$rc" "with the pkg installed, the archive installs anyway ($(cat "$H/out"))"
h_assert_eq "codex-cli-20261129.1" "$(readlink "$SHARE/current")" "with the pkg installed, current names the release"
h_assert_contains "$(cat "$H/out")" "Codex CLI for Mavericks: $PKGNOTE" "with the pkg installed, it says so and how to update it"
h_assert_absent "$H/run.log" "with the pkg installed, no sudo"
rm -rf "$H/root"

# PATH: with ~/.local/bin first, codex resolves to this install and nothing more is said
# platform: sh keeps an assignment before a function call, so PATH is saved and restored around it
saved_path="$PATH"; PATH="$HOME/.local/bin:$PATH"; run; PATH="$saved_path"
h_assert_eq "Codex CLI for Mavericks: done. Run codex.
Codex CLI for Mavericks: Its first run downloads Codex." "$(tail -n 2 "$H/out")" "the short command when codex resolves to this install"
case "$(cat "$H/out")" in *"sudo "*) h_assert_eq "no shared command" "$(cat "$H/out")" "no extra instructions when PATH works" ;; esac

# without it, a copyable PATH line and the optional shared launcher
run
out="$(cat "$H/out")"
h_assert_contains "$out" 'export PATH="$HOME/.local/bin:$PATH"' "a missing directory gets a copyable PATH command"
h_assert_contains "$out" 'Run ~/.local/bin/codex directly' "can run without editing PATH"
h_assert_contains "$out" 'Alternatively, create /usr/local/bin/codex for all users.' "offers the shared launcher"
h_assert_eq "README's export line" "$(grep -qxF 'export PATH="$HOME/.local/bin:$PATH"' "$H_REPO/README.md" && echo "README's export line")" "README shows the same PATH line"

# spec: packaging/install.sh shared_instructions -- run the printed command under a fake root, then use the
#       same launcher as different accounts
mkdir -p "$H/root"
shared="$H/root/usr/local/bin/codex"
recipe="$(printf '%s\n' "$out" | sed -n '/^sudo .*mkdir/,/^CODEX$/p')"
h_assert_contains "$recipe" '/usr/local/bin/codex' "the recipe creates /usr/local/bin/codex"
[ -n "$recipe" ] || exit 1
printf '%s\n' "$recipe" | sed 's|/usr/local|./usr/local|g; s|^sudo ||; s|&& sudo |\&\& |' > "$H/create"
(cd "$H/root" && sh "$H/create") || exit 1
h_assert_ok test -x "$shared"
h_assert_eq "launcher 20261129.1 --version" "$("$shared" --version)" "the current account runs its standalone install"
other="$H/other user"
mkdir -p "$other"
rc=0; HOME="$other" "$shared" 2>"$H/error" || rc=$?
h_assert_eq 1 "$rc" "an account with no install fails clearly"
install_command="$(sed -n '/^curl .*install[.]sh | sh$/p' "$H_REPO/README.md")"
h_assert_eq "$install_command" "$(tail -n 1 "$H/error")" "it gives that account the README's install command on stderr"
h_assert_eq "/usr/local/mavergreen/bin/codex" "$(printf '%s\n' "$recipe" | sed -n 's/^pkg=//p')" "the fallback is the pkg's codex"
fakepkg="$H/fakepkg"
printf '#!/bin/sh\nprintf "pkg <%%s> <%%s>\\n" "$1" "$2"\nexit 37\n' > "$fakepkg"
chmod +x "$fakepkg"
sed "s|^pkg=.*|pkg='$fakepkg'|" "$shared" > "$H/shared-pkg"
rc=0; result="$(HOME="$other" sh "$H/shared-pkg" 'a b' '*')" || rc=$?
h_assert_eq 37 "$rc" "the package's exit status survives"
h_assert_eq 'pkg <a b> <*>' "$result" "a second account reaches the package with its arguments intact"
# the launcher exactly as printed, so the installer recognizes it
printf '%s\n' "$recipe" | sed -n '/^#!\/bin\/sh$/,/^exit 1$/p' > "$shared"
PATH="$H/root/usr/local/bin:$saved_path"; run; PATH="$saved_path"
h_assert_eq "Codex CLI for Mavericks: done. Run codex.
Codex CLI for Mavericks: Its first run downloads Codex." "$(tail -n 2 "$H/out")" "the shared launcher already reaches this install"
rc=0; out="$(sh "$I" 2>&1)" || rc=$?
h_assert_contains "$out" "The shared /usr/local/bin/codex already exists." "an existing shared launcher is named, not offered again"
rm "$shared"
ln -s "$H/untouched" "$shared"
rc=0; (cd "$H/root" && sh "$H/create") 2>/dev/null || rc=$?
h_assert_fails test "$rc" = 0
h_assert_absent "$H/untouched" "the recipe never follows a dangling link"
rm "$shared"
printf 'mine\n' > "$shared"
rc=0; out="$(sh "$I" 2>&1)" || rc=$?
h_assert_contains "$out" "Move the existing /usr/local/bin/codex aside first" "a foreign shared command is flagged"
rc=0; (cd "$H/root" && sh "$H/create") 2>/dev/null || rc=$?
h_assert_fails test "$rc" = 0
h_assert_eq "mine" "$(cat "$shared")" "the recipe refuses to overwrite a shared command"
rm -rf "$H/root"

for _args in --standalone -pkg "--pkg --pkg" "--pkg extra"; do
  # shellcheck disable=SC2086 # split on purpose
  sh "$I" $_args >"$H/out" 2>&1 && rc=0 || rc=$?
  h_assert_eq 2 "$rc" "refuses arguments '$_args'"
  h_assert_eq "usage: install.sh [--pkg]" "$(cat "$H/out")" "'$_args' gets the usage line"
done
h_assert_eq "codex-cli-20261129.1" "$(readlink "$SHARE/current")" "refused arguments change nothing"
h_assert_absent "$H/run.log" "refused arguments run no sudo"

# spec: shipyard scripts/templates/shared-launcher.sh -- the archive goes where the shared launcher looks:
#       $XDG_DATA_HOME/codex-cli when it is absolute, else ~/.local/share/codex-cli
release 20261130.1
rm -rf "$H/xdg"
saved_xdg="${XDG_DATA_HOME-}"; export XDG_DATA_HOME="$H/xdg"; run
out="$(cat "$H/out")"
h_assert_eq 0 "$rc" "an install with an absolute XDG_DATA_HOME succeeds ($out)"
h_assert_eq "codex-cli-20261130.1" "$(readlink "$H/xdg/codex-cli/current" || :)" "an absolute XDG_DATA_HOME holds the archive"
h_assert_eq "$H/xdg/codex-cli/current/bin/codex" "$(readlink "$LINK")" "~/.local/bin/codex goes through XDG_DATA_HOME"
h_assert_eq "codex-cli-20261129.1" "$(readlink "$SHARE/current")" "and ~/.local/share/codex-cli is left as it was"
printf '%s\n' "$out" | sed -n '/^sudo .*mkdir/,/^CODEX$/p' | sed -n '/^#!\/bin\/sh$/,/^exit 1$/p' > "$H/xdg-launcher"
h_assert_eq "launcher 20261130.1 --version" "$(sh "$H/xdg-launcher" --version 2>&1)" "the shared launcher looks in XDG_DATA_HOME too"
export XDG_DATA_HOME=relative/xdg; run
h_assert_eq "codex-cli-20261130.1" "$(readlink "$SHARE/current")" "a relative XDG_DATA_HOME is ignored"
h_assert_eq "launcher 20261130.1 --version" "$(sh "$H/xdg-launcher" --version 2>&1)" "and so is it by the shared launcher"
if [ -n "$saved_xdg" ]; then XDG_DATA_HOME="$saved_xdg"; else unset XDG_DATA_HOME; fi

h_done
