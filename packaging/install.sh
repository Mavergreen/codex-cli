#!/bin/sh
# platform: macOS-only -- runs with Mac OS X 10.9's curl, tar, shasum, perl and PlistBuddy
#   usage: curl -fsSL https://github.com/Mavergreen/codex-cli/releases/latest/download/install.sh | sh
#          curl -fsSL https://github.com/Mavergreen/codex-cli/releases/latest/download/install.sh | sh -s -- --pkg
#          By default it installs or updates Codex CLI for Mavericks from its standalone archive, the
#          latest release's codex-cli-<version>-macos-x86_64.tar.gz, checked against that release's
#          SHA256SUMS, as the user and with no sudo. It is unpacked into
#          ~/.local/share/codex-cli/codex-cli-<version> ($XDG_DATA_HOME, when absolute, in place of
#          ~/.local/share), current points at it, and ~/.local/bin/codex at
#          current's launcher, which downloads Codex on first run. The older release is removed. Nothing
#          outside the home directory changes, and the archive bundles what Codex requires.
#          With --pkg it instead installs or updates rg, ed25519, computer-use-macosx, agent-command-shims and Codex CLI for
#          Mavericks as .pkg products, in that order, each from its repo's latest release, with sudo.
#          AquaTransport is not a Mavergreen product: either way it checks for it first, and without a
#          new enough one says where to get it and installs nothing. MAVERGREEN_RELEASES overrides the
#          base URL that holds <repo>/releases/latest/download/; MAVERGREEN_INSTALL_ROOT prefixes
#          /usr/local/mavergreen when it reads what is already installed. With the pkg installed, the
#          default still installs the archive, and says the pkg is there too.

note() { printf 'Codex CLI for Mavericks: %s\n' "$*"; }
die() { printf 'Codex CLI for Mavericks: ERROR: %s\n' "$*" >&2; exit 1; }
usage() { printf 'usage: install.sh [--pkg]\n' >&2; exit 2; }
# aq_key VERSION: an AquaTransport version, YYYY.MM.DD or a same-day hotfix YYYY.MM.DD.N, as the two
# numbers "YYYYMMDD N" (N is 0 for a plain date); fails on any other form.
# spec: tree/libexec/codex-cli/lib.sh cx_aq_key -- the same parse; tests hold both to the same versions
aq_key() {
  case "$1" in
    [0-9][0-9][0-9][0-9].[0-9][0-9].[0-9][0-9]) aqn=0 ;;
    [0-9][0-9][0-9][0-9].[0-9][0-9].[0-9][0-9].*) aqn="${1#???????????}" ;;
    *) return 1 ;;
  esac
  case "$aqn" in ''|*[!0-9]*) return 1 ;; esac
  aqd="${1%"${1#??????????}"}"
  printf '%s %s\n' "$(printf %s "$aqd" | tr -d .)" "$aqn"
}

mg_cmd=codex mg_name='Codex CLI' mg_dir=codex-cli mg_repo=Mavergreen/codex-cli
mg_first_run='Its first run downloads Codex.'
# spec: tests/install-standalone-test.sh -- this text runs as the caller, never the installer.
# spec: shipyard scripts/templates/shared-launcher.sh begin -- the shared-launcher region; change the template, then run "sh $SHIPYARD_SCRIPTS/shared-launcher-splice.sh <this file>", never edit it here
# spec: shipyard tests/shared-launcher-test.sh -- the product defines note() and sets mg_cmd, mg_name, mg_dir and mg_repo (mg_first_run optional) before calling these.
shared_launcher() {
  sed -e "s|@CMD@|$mg_cmd|g" -e "s|@NAME@|$mg_name|g" -e "s|@DIR@|$mg_dir|g" -e "s|@REPO@|$mg_repo|g" <<'LAUNCHER'
#!/bin/sh
case ${XDG_DATA_HOME-} in
  /*) data=$XDG_DATA_HOME ;;
  *) case ${HOME-} in /*) data=$HOME/.local/share ;; *) data= ;; esac ;;
esac
archive=$data/@DIR@/current/bin/@CMD@
if [ -n "$data" ] && [ -f "$archive" ] && [ -x "$archive" ]; then
  exec "$archive" "$@"
fi
pkg=/usr/local/mavergreen/bin/@CMD@
if [ -f "$pkg" ] && [ -x "$pkg" ]; then exec "$pkg" "$@"; fi
echo '@CMD@: To install @NAME@ for Mavericks in this account, run' >&2
echo 'curl -fsSL https://github.com/@REPO@/releases/latest/download/install.sh | sh' >&2
exit 1
LAUNCHER
}

shared_instructions() {
  shared="${MAVERGREEN_INSTALL_ROOT-}/usr/local/bin/$mg_cmd"
  if [ -f "$shared" ] && [ -x "$shared" ] && shared_launcher | cmp -s - "$shared"; then
    note "The shared /usr/local/bin/$mg_cmd already exists. It prefers the current account’s standalone install over the package."
    return
  fi
  note "Alternatively, create /usr/local/bin/$mg_cmd for all users. It runs the current account’s standalone install or falls back to the system package."
  case ":$PATH:" in
    *:/usr/local/bin:*) ;;
    *) note "Your PATH also omits /usr/local/bin, so use /usr/local/bin/$mg_cmd directly." ;;
  esac
  if [ -e "$shared" ] || [ -L "$shared" ]; then
    note "Move the existing /usr/local/bin/$mg_cmd aside first if you intend to replace it."
  fi
  # spec: shipyard tests/shared-launcher-test.sh -- create the destination exclusively, including when an existing link is dangling.
  mg_end="$(printf '%s' "$mg_cmd" | tr '[:lower:]-' '[:upper:]_')"
  sed -e "s|@CMD@|$mg_cmd|g" -e "s|@END@|$mg_end|g" <<'COMMAND'
sudo /bin/mkdir -p /usr/local/bin && sudo /usr/bin/perl -MFcntl=:DEFAULT -e '
  umask 022;
  sysopen(F, "/usr/local/bin/@CMD@", O_WRONLY|O_CREAT|O_EXCL, 0755) or die "$!\n";
  print F <STDIN> or die "$!\n";
  close F or die "$!\n";
' <<'@END@'
COMMAND
  shared_launcher
  printf '%s\n' "$mg_end"
}

# spec: shipyard tests/shared-launcher-test.sh -- report_path TARGET LINK SHARE: done when PATH finds the installation, its link or the shared launcher; else the link left alone, or off PATH.
report_path() {
  selected="$(command -v "$mg_cmd" || :)"
  if [ "$selected" = "$1" ] || { [ "$selected" = "$2" ] && [ "$(readlink "$2" 2>/dev/null || :)" = "$1" ]; } ||
    { [ "$selected" = "${MAVERGREEN_INSTALL_ROOT-}/usr/local/bin/$mg_cmd" ] && shared_launcher | cmp -s - "$selected"; }; then
    note "done. Run $mg_cmd."
  elif [ "$(readlink "$2" 2>/dev/null || :)" != "$1" ]; then
    note "Leaving $2 alone. Put this installation first in this shell with"
    printf '%s\n' "export PATH='$(printf '%s' "$3/current/bin" | sed "s/'/'\\\\''/g")':\"\$PATH\""
    shared_instructions
    note "Run '$(printf '%s' "$1" | sed "s/'/'\\\\''/g")'"
  else
    note "Run ~/.local/bin/$mg_cmd directly, or put it first in this shell with"
    printf '%s\n' 'export PATH="$HOME/.local/bin:$PATH"'
    shared_instructions
  fi
  [ -z "${mg_first_run-}" ] || note "$mg_first_run"
}
# spec: shipyard scripts/templates/shared-launcher.sh end

install_standalone() {
  case "${HOME-}" in /*[!/.]*) ;; *) die "HOME must be an absolute path other than / (it is '${HOME-}')" ;; esac
  # spec: shipyard scripts/templates/shared-launcher.sh -- the shared launcher looks for current in the same place
  case "${XDG_DATA_HOME-}" in
    /*) share="$XDG_DATA_HOME/codex-cli" ;;
    *) share="$HOME/.local/share/codex-cli" ;;
  esac
  link="$HOME/.local/bin/codex"

  mkdir -p "$share" "$(dirname "$link")"
  tmp="$(mktemp -d "$share/.install.XXXXXX")" || die "could not create a temporary directory in $share"
  trap 'rm -rf "$tmp"' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM

  url="$base/codex-cli/releases/latest/download"
  curl -fsSL --proto-redir =https -o "$tmp/SHA256SUMS" "$url/SHA256SUMS" || die "could not fetch $url/SHA256SUMS"
  awk '
    { n = $2; sub(/^\*/, "", n) }
    NF == 2 && $1 ~ /^[0-9a-f]+$/ && length($1) == 64 && n ~ /^codex-cli-[0-9][0-9A-Za-z.+-]*-macos-x86_64\.tar\.gz$/ { print $1, n }
  ' "$tmp/SHA256SUMS" > "$tmp/match"
  count="$(wc -l < "$tmp/match" | tr -d ' ')"
  [ "$count" -eq 1 ] || die "the latest release lists $count codex-cli-<version>-macos-x86_64.tar.gz in SHA256SUMS, not one"
  read -r want asset < "$tmp/match"
  ver="${asset#codex-cli-}"; ver="${ver%-macos-x86_64.tar.gz}"
  dir="codex-cli-$ver"

  if [ "$(readlink "$share/current" 2>/dev/null || :)" = "$dir" ] && [ -x "$share/$dir/bin/codex" ]; then
    note "$ver is already installed"
  else
    note "downloading $asset"
    curl -fL --proto-redir =https --progress-bar -o "$tmp/$asset" "$url/$asset" || die "could not download $url/$asset"
    got="$(shasum -a 256 "$tmp/$asset" | cut -d' ' -f1)"
    [ -n "$got" ] && [ "$got" = "$want" ] || die "$asset does not match $url/SHA256SUMS (wanted $want, got ${got:-nothing})"
    mkdir "$tmp/x"
    tar -xzf "$tmp/$asset" -C "$tmp/x" || die "could not unpack $asset"
    [ -x "$tmp/x/$dir/bin/codex" ] || die "$asset holds no $dir/bin/codex"
    rm -rf "$share/$dir"
    mv "$tmp/x/$dir" "$share/$dir"
    ln -s "$dir" "$tmp/current"
    # platform: 10.9's mv has neither -T nor -h, so perl's rename(2) swaps the link in one step
    perl -e 'rename($ARGV[0], $ARGV[1]) or die "$!\n"' "$tmp/current" "$share/current" || die "could not point $share/current at $dir"
    for old in "$share"/codex-cli-*; do
      [ "$old" = "$share/$dir" ] || rm -rf "$old"
    done
    note "installed $ver in $share/$dir"
  fi

  target="$share/current/bin/codex"
  if [ -L "$link" ] || [ ! -e "$link" ]; then
    ln -s "$target" "$tmp/link"
    perl -e 'rename($ARGV[0], $ARGV[1]) or die "$!\n"' "$tmp/link" "$link" || die "could not link $link"
  fi
  # the archive installs anyway, beside the pkg; it says so, and how to update the pkg too
  if [ -f "${MAVERGREEN_INSTALL_ROOT-}/usr/local/mavergreen/codex-cli/mavergreen.plist" ]; then
    note "the codex-cli pkg is also installed; its updater keeps it current, and install.sh --pkg updates it here"
  fi
  report_path "$target" "$link" "$share"
}

install_pkg() {
  root="${MAVERGREEN_INSTALL_ROOT-}"
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/mavergreen-install.XXXXXX")" || die "could not create a temporary directory"
  trap 'rm -rf "$tmp"' EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM

  plan=""
  for short in rg ed25519 computer-use-macosx agent-command-shims codex-cli; do
    url="$base/$short/releases/latest/download"
    sums="$tmp/$short.SHA256SUMS"
    curl -fsSL --proto-redir =https -o "$sums" "$url/SHA256SUMS" || die "$short: could not fetch $url/SHA256SUMS"
    awk -v s="$short" '
      { n = $2; sub(/^\*/, "", n) }
      NF == 2 && $1 ~ /^[0-9a-f]+$/ && length($1) == 64 && n ~ ("^" s "-[0-9][0-9A-Za-z.+-]*\\.pkg$") { print $1, n }
    ' "$sums" > "$sums.match"
    count="$(wc -l < "$sums.match" | tr -d ' ')"
    [ "$count" -ne 0 ] || die "$short: its latest release lists no $short-<version>.pkg in SHA256SUMS"
    [ "$count" -eq 1 ] || die "$short: its latest release lists $count $short-<version>.pkg in SHA256SUMS, not one"
    read -r want asset < "$sums.match"
    ver="${asset#"$short"-}"; ver="${ver%.pkg}"
    plist="$root/usr/local/mavergreen/$short/mavergreen.plist"
    have=""
    if [ -f "$plist" ]; then
      have="$(/usr/libexec/PlistBuddy -c 'Print :version' "$plist" 2>/dev/null || :)"
    fi
    if [ "$have" = "$ver" ]; then
      note "$short $ver is already installed"
      continue
    fi
    note "downloading $asset"
    curl -fL --proto-redir =https --progress-bar -o "$tmp/$asset" "$url/$asset" || die "$short: could not download $url/$asset"
    got="$(shasum -a 256 "$tmp/$asset" | cut -d' ' -f1)"
    [ -n "$got" ] && [ "$got" = "$want" ] || die "$asset does not match $url/SHA256SUMS (wanted $want, got ${got:-nothing})"
    plan="$plan $asset"
  done

  if [ -n "$plan" ]; then
    # platform: sudo -v wants a tty even when every command needs no password (verifypw=all),
    #       so a passwordless or recently-validated sudo is asked first, non-interactively
    if ! sudo -n true 2>/dev/null; then
      note "installing needs an administrator's password"
      sudo -v || die "could not get administrator rights"
    fi
    for asset in $plan; do
      note "installing $asset"
      sudo /usr/sbin/installer -pkg "$tmp/$asset" -target / || die "installer failed on $asset"
    done
  else
    note "everything is up to date"
  fi

  note "done. Open a new Terminal window, then run codex."
}

main() {
  set -eu
  mode=standalone
  case "$#:${1-}" in
    0:) ;;
    1:--pkg) mode=pkg ;;
    *) usage ;;
  esac
  base="${MAVERGREEN_RELEASES:-https://github.com/Mavergreen}"
  # spec: components/aquatransport/min-version; tests/curl-install-test.sh keeps the two identical
  aqmin=2026.10.25
  aqurl=https://mavericksforever.com/downloads/AquaTransport.dmg

  case "$(uname -s)" in Darwin) ;; *) die "only macOS is supported" ;; esac
  if [ "$mode" = pkg ]; then
    # the pkgs install on 10.9.5 only; the archive also runs on a later Intel Mac
    osver="$(sw_vers -productVersion 2>/dev/null || :)"
    case "$osver" in
      10.9.[5-9]|10.9.[1-9][0-9]*) ;;
      *) die "Mac OS X 10.9.5 is required; this Mac runs ${osver:-an unknown version}" ;;
    esac
  fi
  case "$(uname -m)" in x86_64|amd64) ;; *) die "unsupported arch: $(uname -m)" ;; esac

  # spec: tree/libexec/codex-cli/lib.sh cx_require_aquatransport -- the launcher refuses the same way
  aqhave="$(PATH="$PATH:/usr/sbin" pkgutil --pkg-info Wowfunhappy.AquaTransport 2>/dev/null | sed -n 's/^version: *//p' | head -n 1)"
  aqneed="Codex needs AquaTransport $aqmin or newer for TLS on this Mac: get it from $aqurl, install it, then run this again"
  [ -n "$aqhave" ] || die "AquaTransport is not installed. $aqneed"
  # a same-day hotfix (Wowfunhappy's YYYY.MM.DD.N) is newer than its day and older than the next
  aqhk="$(aq_key "$aqhave")" || die "AquaTransport version '$aqhave' is not YYYY.MM.DD or YYYY.MM.DD.N. $aqneed"
  set -- $aqhk $(aq_key "$aqmin")
  if [ "$1" -lt "$3" ] || { [ "$1" -eq "$3" ] && [ "$2" -lt "$4" ]; }; then
    die "AquaTransport $aqhave is too old. $aqneed"
  fi

  install_$mode
}

main "$@"
