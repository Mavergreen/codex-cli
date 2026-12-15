#!/bin/sh
# platform: macOS-only -- the launcher exists to run Codex on Mac OS X 10.9

# spec: INGREDIENTS.md "Computer use" -- use the installed server, or the copy bundled in the archive.
# Name the bundled copy through current when the archive was installed that way, so a daemon's
# command path survives replacement of the archive.
cx_computer_use_server_path() {
  if [ -d "$CX_BUNDLED/computer-use-macosx" ]; then
    _cx_cu="$(cx_tree_for_child)/libexec/codex-cli/bundled/computer-use-macosx/bin/computer-use-macosx"
  else
    _cx_cu="$CX_MG/computer-use-macosx/bin/computer-use-macosx"
  fi
  [ -f "$_cx_cu" ] && [ -x "$_cx_cu" ] || return 1
  printf '%s\n' "$_cx_cu"
}

# Older builds still take a CLI override. Skip it if FILE gives the server a command or URL.
cx_config_sets_server() {
  [ -f "$1" ] || return 1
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
