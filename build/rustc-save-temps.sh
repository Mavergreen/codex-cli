#!/bin/sh
# platform: host-agnostic -- runs wherever cargo does, as its RUSTC_WRAPPER
# spec: INGREDIENTS.md "Deviations" (limited debug info) -- cargo's RUSTC_WRAPPER: the shipped binaries'
#       debug maps name their post-LTO objects, which rustc deletes after the link unless it keeps temps;
#       dsymutil reads them. Only those two crates keep theirs, and keeping them changes no code.
case " $* " in
  *" --crate-name codex_code_mode_host "*|*" --crate-name codex "*) ;;
  *) exec "$@" ;;
esac
"$@" -C save-temps || exit
# platform: save-temps also keeps every ThinLTO stage's bitcode, about 38 GB for these two crates
#           against 3 GB of objects, more than a CI runner's disk holds; no debug map names it
name= extra= out= prev=
for a in "$@"; do
  case "$prev" in --crate-name) name=$a ;; --out-dir) out=$a ;; esac
  case "$a" in extra-filename=*) extra=${a#extra-filename=} ;; esac
  prev=$a
done
[ -n "$out" ] && [ -n "$name" ] || exit 0
find "$out" -maxdepth 1 -type f -name "$name$extra.*.bc" -exec rm -f {} +
