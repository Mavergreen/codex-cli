#!/bin/sh
# spec: INGREDIENTS.md "Deviations" (limited debug info) -- cargo's RUSTC_WRAPPER: the shipped binaries'
#       debug maps name their post-LTO objects, which rustc deletes after the link unless it keeps temps;
#       dsymutil reads them. Only those two crates keep theirs, and keeping them changes no code.
case " $* " in
  *" --crate-name codex_code_mode_host "*|*" --crate-name codex "*) exec "$@" -C save-temps ;;
esac
exec "$@"
