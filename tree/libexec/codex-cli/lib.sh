#!/bin/sh
# platform: macOS-only -- the launcher exists to run Codex on Mac OS X 10.9

cx_die() { echo "codex: $*" >&2; exit 1; }
cx_note() { echo "codex: $*" >&2; }

cx_resolve() {
  _cx_rp="$1"
  _cx_hops=0
  while [ -L "$_cx_rp" ]; do
    _cx_hops=$((_cx_hops+1))
    [ "$_cx_hops" -le 40 ] || cx_die "too many symlinks: $1"
    _cx_rt="$(readlink "$_cx_rp")"
    case "$_cx_rt" in
      /*) _cx_rp="$_cx_rt" ;;
      *) _cx_rp="$(dirname "$_cx_rp")/$_cx_rt" ;;
    esac
  done
  _cx_rd="$(CDPATH= cd -P "$(dirname "$_cx_rp")" 2>/dev/null && pwd -P)" || return 1
  printf '%s/%s\n' "$_cx_rd" "$(basename "$_cx_rp")"
}

cx_init() {
  case "${HOME-}" in /*[!/.]*) ;; *) cx_die "HOME must be an absolute path other than / (it is '${HOME-}')" ;; esac
  _cx_p="$(cx_resolve "$1")" || exit 1
  _cx_d="$(dirname "$_cx_p")"
  CX_TREE="$(dirname "$_cx_d")"
  CX_MG="$(dirname "$CX_TREE")"
  CX_HOME="${CODEX_HOME:-$HOME/.codex}"
  case "$CX_HOME" in
    /*) ;;
    *) cx_die "CODEX_HOME must be an absolute path (it is '$CX_HOME')" ;;
  esac
  while :; do case "$CX_HOME" in ?*/) CX_HOME="${CX_HOME%/}" ;; *) break ;; esac; done
  CX_ROOT="$CX_HOME/packages/standalone"
  CX_STATE="$HOME/Library/Application Support/dev.mavergreen.codex-cli"
  # spec: packaging/build-standalone.sh -- the standalone archive carries its requirements here; the
  #       pkg is that tree without them, so a tree with them is the archive's
  CX_BUNDLED="$CX_TREE/libexec/codex-cli/bundled"
  if [ -d "$CX_BUNDLED" ]; then CX_STANDALONE=1; else CX_STANDALONE=0; fi
}

# a requirement is met by the archive's own copy, or else by the installed product
cx_has_required() {
  [ -d "$CX_BUNDLED/$1" ] || [ -f "$CX_MG/$1/mavergreen.plist" ]
}

cx_tree_for_child() {
  _cx_c="$(dirname "$CX_TREE")/current"
  if [ "$(readlink "$_cx_c" 2>/dev/null || :)" = "$(basename "$CX_TREE")" ]; then
    printf '%s\n' "$_cx_c"
  else
    printf '%s\n' "$CX_TREE"
  fi
}

# Codex runs the installer and rg it is handed (patches 0011 and 0012); the archive hands it its own,
# and the pkg leaves Codex the installed products' defaults
cx_export_standalone() {
  [ "$CX_STANDALONE" = 1 ] || return 0
  CODEX_MAVERGREEN_INSTALLER="$CX_TREE/libexec/codex-cli/install.sh"
  export CODEX_MAVERGREEN_INSTALLER
  if [ -d "$CX_BUNDLED/rg" ]; then
    CODEX_MAVERGREEN_RG="$CX_BUNDLED/rg/bin/rg"
    export CODEX_MAVERGREEN_RG
  fi
}

# Each command Codex runs sources CODEX_SHELL_ENV_FILE after its shell's startup files (patch 0019), and
# Agent Command Shims' env.sh puts AGENT_COMMAND_SHIMS_BIN (else the pkg's bin) first on PATH. The pkg
# names the product's env.sh. The archive names a file of the launcher's own that sets the bundled bin
# and sources the bundled env.sh, so a shell_environment_policy that filters the command's environment
# cannot lose the bin; both are named through install.sh's current link when there is one, so an update
# that removes this versioned tree does not take a running Codex's shims with it. One file per tree.
cx_export_shell_env() {
  if [ ! -d "$CX_BUNDLED/agent-command-shims" ]; then
    CODEX_SHELL_ENV_FILE="$CX_MG/agent-command-shims/share/agent-command-shims/env.sh"
    export CODEX_SHELL_ENV_FILE
    return 0
  fi
  _cx_t="$(cx_tree_for_child)"
  _cx_s="$_cx_t/libexec/codex-cli/bundled/agent-command-shims"
  _cx_f="$CX_STATE/shell-env/$(printf '%s' "$_cx_t" | cksum | cut -d' ' -f1).sh"
  _cx_want="$(printf "AGENT_COMMAND_SHIMS_BIN=%s; export AGENT_COMMAND_SHIMS_BIN\n. %s\n" \
    "$(cx_sh_quote "$_cx_s/bin")" "$(cx_sh_quote "$_cx_s/share/agent-command-shims/env.sh")")"
  if [ "$(cat "$_cx_f" 2>/dev/null || :)" = "$_cx_want" ] || {
    mkdir -p "$CX_STATE/shell-env" 2>/dev/null &&
      printf '%s\n' "$_cx_want" 2>/dev/null > "$_cx_f.$$" &&
      mv -f "$_cx_f.$$" "$_cx_f" 2>/dev/null
  }; then
    CODEX_SHELL_ENV_FILE="$_cx_f"
  else
    rm -f "$_cx_f.$$" 2>/dev/null || :
    cx_note "could not write $_cx_f; a shell_environment_policy that drops AGENT_COMMAND_SHIMS_BIN will lose the shims"
    AGENT_COMMAND_SHIMS_BIN="$_cx_s/bin"
    export AGENT_COMMAND_SHIMS_BIN
    CODEX_SHELL_ENV_FILE="$_cx_s/share/agent-command-shims/env.sh"
  fi
  export CODEX_SHELL_ENV_FILE
}

# prints $1 single-quoted for sh
cx_sh_quote() {
  printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"
}

# prints the user's Codex only when its current release is a Mavergreen build; OpenAI's own build
# under the same root would not run on this system
cx_runnable() {
  _cx_release="$(CDPATH= cd -P "$CX_ROOT/current" 2>/dev/null && pwd -P)" || return 1
  [ -f "$_cx_release/bin/codex" ] && [ -x "$_cx_release/bin/codex" ] || return 1
  grep -q '"mavergreenBuild"' "$_cx_release/codex-package.json" 2>/dev/null || return 1
  printf '%s\n' "$_cx_release/bin/codex"
}

# the installer takes its own lock, so launches that seed together serialize and the later ones find the build in place;
# a first run never opens the package's updater (CODEX_INSTALL_NO_UPDATER): it was not what the user asked for
cx_seed() {
  cx_note "installing Codex (first run; this downloads Codex and can take a minute)"
  CODEX_PKG_ROOT="${CODEX_PKG_ROOT:-$CX_TREE}"
  export CODEX_PKG_ROOT
  _cx_out="$(CODEX_NON_INTERACTIVE=1 CODEX_INSTALL_NO_UPDATER=1 /bin/sh "$CX_TREE/libexec/codex-cli/install.sh" 2>&1 </dev/null)" || {
    cx_die "could not install Codex: $(printf '%s\n' "$_cx_out" | tail -n 1)"
  }
  [ -z "$_cx_out" ] || printf '%s\n' "$_cx_out" >&2
  return 0
}

# Codex's HTTPS on 10.9 is native-tls through Wowfunhappy's AquaTransport, and only a release at least
# as new as the pin has the TLS fixes native-tls needs. A pin of "unreleased" means this package was
# built before such a release existed. CODEX_AQUATRANSPORT_VERSION stands in
# for the receipt in tests (empty means no receipt); otherwise one pkgutil call reads it.
cx_require_aquatransport() {
  _cx_url=https://mavericksforever.com/downloads/AquaTransport.dmg
  _cx_pf="$CX_TREE/share/codex-cli/aquatransport-min-version"
  [ -f "$_cx_pf" ] || cx_die "missing $_cx_pf"
  _cx_min="$(tr -d '[:space:]' < "$_cx_pf")"
  [ "$_cx_min" != unreleased ] || cx_die "this codex-cli package needs an AquaTransport release that does not exist yet"
  cx_aq_key "$_cx_min" >/dev/null || cx_die "the AquaTransport minimum '$_cx_min' in $_cx_pf is not YYYY.MM.DD, YYYY.MM.DD.N or unreleased"
  if [ "${CODEX_AQUATRANSPORT_VERSION+set}" = set ]; then
    _cx_have="$CODEX_AQUATRANSPORT_VERSION"
  else
    _cx_have="$(pkgutil --pkg-info Wowfunhappy.AquaTransport 2>/dev/null | sed -n 's/^version: *//p' | head -n 1)"
  fi
  [ -n "$_cx_have" ] || cx_die "AquaTransport is not installed; Codex needs it for TLS on this Mac. Get it from $_cx_url"
  cx_aq_key "$_cx_have" >/dev/null || cx_die "AquaTransport version '$_cx_have' is not YYYY.MM.DD or YYYY.MM.DD.N"
  # a same-day hotfix (Wowfunhappy's YYYY.MM.DD.N) is newer than its day and older than the next
  if cx_aq_older "$_cx_have" "$_cx_min"; then
    cx_die "AquaTransport $_cx_have is too old; Codex needs $_cx_min or newer. Get it from $_cx_url"
  fi
}

# cx_aq_key VERSION: an AquaTransport version, YYYY.MM.DD or a same-day hotfix YYYY.MM.DD.N, as the
# two numbers "YYYYMMDD N" (N is 0 for a plain date), which compare field by field; fails on any other form
cx_aq_key() {
  case "$1" in
    [0-9][0-9][0-9][0-9].[0-9][0-9].[0-9][0-9]) _cx_k_n=0 ;;
    [0-9][0-9][0-9][0-9].[0-9][0-9].[0-9][0-9].*) _cx_k_n="${1#???????????}" ;;
    *) return 1 ;;
  esac
  case "$_cx_k_n" in ''|*[!0-9]*) return 1 ;; esac
  _cx_k_d="${1%"${1#??????????}"}"
  printf '%s %s\n' "$(printf %s "$_cx_k_d" | tr -d .)" "$_cx_k_n"
}

# cx_aq_older A B: A, an AquaTransport version, is older than B; both already passed cx_aq_key
cx_aq_older() {
  set -- $(cx_aq_key "$1") $(cx_aq_key "$2")
  [ "$1" -lt "$3" ] || { [ "$1" -eq "$3" ] && [ "$2" -lt "$4" ]; }
}
