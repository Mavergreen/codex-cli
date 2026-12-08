#!/bin/sh
# platform: macOS-only -- the launcher exists to run Codex on Mac OS X 10.9

# spec: INGREDIENTS.md "Computer use" -- installing codex-cli gives Codex the computer-use-macosx MCP
#       server as a -c override on every launch, as claude-code passes --mcp-config: nothing is written
#       to the user's config, so uninstalling leaves nothing behind. A user entry that sets the
#       server's own command or url wins; `enabled = false` in the user's entry turns it off.
cx_computer_use_server() {
  if [ -d "$CX_BUNDLED/computer-use-macosx" ]; then
    _cx_cu="$CX_BUNDLED/computer-use-macosx/bin/computer-use-macosx"
  else
    _cx_cu="$CX_MG/computer-use-macosx/bin/computer-use-macosx"
  fi
  [ -x "$_cx_cu" ] || return 1
  if [ -f "$CX_HOME/config.toml" ] && cx_config_sets_server "$CX_HOME/config.toml" computer-use-macosx; then
    return 1
  fi
  printf '%s\n' "$_cx_cu"
}

# succeeds when FILE gives mcp_servers.NAME a command or url, in any of TOML's spellings: a
# [mcp_servers.NAME] table, dotted keys, or an inline table; quotes and spaces around key parts are ignored
cx_config_sets_server() {
  awk -v want="mcp_servers.$2" '
    function norm(s) { gsub(/["\047[:space:]]/, "", s); return s }
    /^[[:space:]]*\[\[/ { table = "-"; next }
    /^[[:space:]]*\[/ {
      h = $0; sub(/^[[:space:]]*\[/, "", h); sub(/\][^]]*$/, "", h); table = norm(h); next
    }
    /=/ {
      if (table == "-") next
      k = $0; sub(/=.*/, "", k); k = norm(k)
      v = $0; sub(/^[^=]*=/, "", v)
      full = (table == "") ? k : table "." k
      if (full == want ".command" || full == want ".url") { found = 1; exit }
      if (full == want && v ~ /(^|[{,[:space:]])["\047]?(command|url)["\047]?[[:space:]]*=/) { found = 1; exit }
    }
    END { exit found ? 0 : 1 }
  ' "$1"
}

# prints $1 as a TOML basic string
cx_toml_string() {
  printf '"%s"\n' "$(printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g')"
}
