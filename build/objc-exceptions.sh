#!/bin/sh
# platform: host-agnostic -- plain sh over shipyard's deviations.sh and deviation-reason.sh
#   usage: objc-exceptions.sh NAME
#          Prints the analyzer's --exceptions list for the shipped binary NAME (its path inside the
#          artifact directory): one "EVIDENCE<TAB>RECORD_ID<TAB>REVIEW_REASON" line for each
#          "- objc-api:<glob>: evidence=<file>#<record id> <reason>" deviation in INGREDIENTS.md whose
#          glob matches NAME, EVIDENCE the physical path of a plain file inside this repo. Prints
#          nothing when none matches. shipyard's assert_binary_compatible.sh builds the same list for
#          the compat guard, by the same parser and matcher, so build/objc-build-evidence.sh's strict run
#          and the guard excuse the same records; the analyzer still checks each record against the bytes.
#          Exit 0, 2 usage, 4 a malformed declaration or evidence that is no plain file in this repo.
set -eu
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
MAVERICKS_BUILD_DIR=$HERE
export MAVERICKS_BUILD_DIR
. "$HERE/lib.sh"
[ $# -eq 1 ] && [ -n "$1" ] || { echo "usage: objc-exceptions.sh NAME" >&2; exit 2; }
NAME=$1
fail() { echo "objc-exceptions: $*" >&2; exit 4; }
. "$SHIPYARD_SCRIPTS/deviation-reason.sh"
top=$(CDPATH= cd -- "$MAVERICKS_ROOT" && pwd -P)
work=$(mktemp -d "${TMPDIR:-/tmp}/objc-exceptions.XXXXXX")
trap 'rm -rf "$work"' EXIT
# platform: not a pipeline -- a pipeline would hide deviations.sh's failure on a malformed entry
sh "$SHIPYARD_SCRIPTS/deviations.sh" "$top" > "$work/devs" || fail "INGREDIENTS.md declares a malformed deviation"
shipyard_deviation_facts < "$work/devs" > "$work/facts"
shipyard_deviation_reasons "$work/facts" objc-api "$NAME" > "$work/reasons"
tab=$(printf '\t')
while IFS= read -r line; do
  case "$line" in *"$tab"*) fail "objc-api:$NAME: a tab in the declaration" ;; esac
  ref=${line%% *}; why=${line#* }
  case "$ref" in evidence=?*#?*) ;; *) fail "objc-api:$NAME: no evidence=<file>#<record id> in: $line" ;; esac
  ref=${ref#evidence=}; path=${ref%#*}; id=${ref##*#}
  # spec: shipyard scripts/assert_binary_compatible.sh, shipyard_objc_exceptions -- the same paths refused
  case "$path" in /*|..|../*|*/..|*/../*) fail "objc-api:$NAME names evidence $path outside this repo" ;; esac
  file="$top/$path"
  [ -f "$file" ] && [ ! -L "$file" ] || fail "objc-api:$NAME names evidence $path, which is not a plain file in this repo"
  dir=$(CDPATH= cd -- "$(dirname -- "$file")" && pwd -P)
  case "$dir/" in "$top"/*) ;; *) fail "objc-api:$NAME names evidence $path, which resolves outside this repo" ;; esac
  printf '%s\t%s\t%s\n' "$dir/$(basename -- "$file")" "$id" "$why"
done < "$work/reasons"
