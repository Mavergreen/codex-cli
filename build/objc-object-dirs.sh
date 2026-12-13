#!/bin/sh
# platform: host-agnostic -- plain sh and awk
#   usage: objc-object-dirs.sh MAP TARGET_DIR
#          Prints, one per line, in map order and once each, the directories under TARGET_DIR that the
#          object files of link map MAP came from and that still exist: the --object-dir list Drydock's
#          analyzer takes beside the map, to find an object by name when its recorded path is gone.
#          Cargo before 1.100 put every object in TARGET_DIR/TRIPLE/release/deps; 1.100 gives each unit
#          its own TARGET_DIR/TRIPLE/release/build/CRATE/HASH/out, so the list is read from the map, not
#          named. An archive member, path(member), counts as its archive. Prints nothing when no object
#          is under TARGET_DIR. Exit 1 when MAP is unreadable, 2 on bad usage.
# spec: Drydock src/objc/attest.c locate -- the recorded path, else its basename in exactly one --object-dir
set -eu
[ $# -eq 2 ] || { echo "usage: objc-object-dirs.sh MAP TARGET_DIR" >&2; exit 2; }
[ -r "$1" ] && [ -f "$1" ] || { echo "objc-object-dirs: cannot read $1" >&2; exit 1; }
awk -v target="${2%/}/" '
  /^# Object files:/ { objects = 1; next }
  /^# / { objects = 0 }
  objects && sub(/^\[ *[0-9]+\] /, "") {
    sub(/\([^()]*\)$/, "")
    if (index($0, target) != 1) next
    d = $0; sub(/\/[^\/]*$/, "", d)
    if (!(d in seen)) { seen[d] = 1; print d }
  }' "$1" |
while IFS= read -r d; do
  [ ! -d "$d" ] || printf '%s\n' "$d"
done
