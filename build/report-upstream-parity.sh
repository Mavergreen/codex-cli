#!/bin/sh
# platform: host-agnostic -- compare two pinned Codex feature registries
# usage: report-upstream-parity.sh OLD_REV OLD_RS NEW_REV NEW_RS LEDGER REVIEW
# The report is advisory, including when a pinned source could not be fetched.
set -eu
[ "$#" -eq 6 ] || {
  echo 'usage: report-upstream-parity.sh OLD_REV OLD_RS NEW_REV NEW_RS LEDGER REVIEW' >&2
  exit 2
}
old_rev=$1 old_table=$2 new_rev=$3 new_table=$4 ledger=$5 review=$6
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
export LC_ALL=C

printf '### Upstream Codex parity\n\n'
printf 'Compare [%s...%s](https://github.com/openai/codex/compare/%s...%s).\n\n' \
  "$old_rev" "$new_rev" "$old_rev" "$new_rev"
work=$(mktemp -d "${TMPDIR:-/tmp}/codex-parity.XXXXXX")
trap 'rm -rf "$work"' EXIT
if ! sh "$here/upstream-features.sh" all "$old_table" > "$work/before" ||
   ! sh "$here/upstream-features.sh" all "$new_table" > "$work/after"; then
  printf '::warning::Incomplete parity report for %s; see the upstream registry error.\n' "$new_rev"
  exit 0
fi

awk '
  function reachable(stage, enabled) {
    return stage == "Experimental" || (enabled == "on" && stage != "Removed" && stage != "Deprecated")
  }
  FILENAME == ARGV[1] {
    before[$1] = $2 " " $3
    old_reachable[$1] = reachable($2, $3)
    next
  }
  {
    after[$1] = $2 " " $3
    new_reachable[$1] = reachable($2, $3)
  }
  END {
    for (key in before)
      if (key in after) {
        if (before[key] != after[key] && (old_reachable[key] || new_reachable[key]))
          print key ": " before[key] " -> " after[key]
      } else if (old_reachable[key])
        print key ": " before[key] " -> absent"
    for (key in after)
      if (!(key in before) && new_reachable[key])
        print key ": absent -> " after[key]
  }
' "$work/before" "$work/after" | sort > "$work/changes"
if [ -s "$work/changes" ]; then
  sed 's/^/- /' "$work/changes"
else
  printf 'No reachable registry changes.\n'
fi

if ! sh "$here/check-upstream-features.sh" "$new_table" "$ledger" > "$work/ledger" 2>&1; then
  printf '\n::warning::Feature ledger findings for %s\n' "$new_rev"
  sed 's/^/- /' "$work/ledger"
fi

if [ -f "$review" ] && grep -Fxq "Reviewed-upstream: $new_rev" "$review" &&
   grep -Fxq "Compared-with: $old_rev" "$review"; then
  printf '\nParity review recorded for %s.\n' "$new_rev"
else
  printf '\n::warning::Parity review pending for %s (compared with %s).\n' "$new_rev" "$old_rev"
fi
