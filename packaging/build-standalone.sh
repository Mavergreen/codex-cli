#!/bin/sh
# platform: host-agnostic -- shipyard's stage_standalone.sh, fetch_product_tar.sh and check-standalone-archive.sh run on any host
#   usage: build-standalone.sh VERSION OUT-DIR
#          The standalone archive, the release's primary form: OUT-DIR/codex-cli-VERSION-macos-x86_64.tar.gz,
#          whose path it prints. VERSION is the release's YYYYMMDD.N. It holds tree/ as committed at
#          HEAD (the launcher, the installer, the key and the pins), less the pkg-only libexec/mavergreen,
#          plus the README, share/codex-cli/version, and each requirement packaging/codex-cli.standalone-bundled
#          names, unpacked from the standalone archive of that product's pinned release
#          (components/SHORT/version) without fetch_product_tar.sh's stamps. Unpacked anywhere, it runs Codex with nothing else from Mavergreen.
#          build-pkg.sh derives the pkg from it. CODEX_STANDALONE_BUNDLES=DIR takes each SHORT's tree from
#          DIR/SHORT instead of its release (the tests).
set -eu
U="usage: build-standalone.sh VERSION OUT-DIR"
[ $# -eq 2 ] || { echo "$U" >&2; exit 2; }
V=$1
OUTDIR=$2
REPO=$(cd "$(dirname "$0")/.." && pwd)
# spec: shipyard scripts/source-date-epoch.sh -- the archive's mtime is this repo's commit time
export MAVERICKS_ROOT="${MAVERICKS_ROOT:-$REPO}"
die() { echo "build-standalone: $*" >&2; exit 1; }
. "$REPO/build/msc.sh"
printf '%s\n' "$V" | grep -Eq '^[0-9]{8}\.[1-9][0-9]*$' || die "version '$V' is not YYYYMMDD.N"
[ -s "$REPO/README.md" ] || die "no $REPO/README.md"
work=$(mktemp -d "${TMPDIR:-/tmp}/codex-cli-standalone.XXXXXX")
trap 'rm -rf "$work"' EXIT
ROOT=$work/root
T=$ROOT/usr/local/mavergreen/codex-cli
install -d "$T" "$T/share/doc/codex-cli"
if command -v git >/dev/null 2>&1 && git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1; then
  if [ -n "$(git -C "$REPO" status --porcelain -- tree)" ]; then
    echo "build-standalone: tree/ has uncommitted changes, which this archive leaves out (it stages tree/ as committed at HEAD)" >&2
  fi
  git -C "$REPO" archive -o "$work/tree.tar" HEAD tree
  tar -xf "$work/tree.tar" -C "$work"
  rm -f "$work/tree.tar"
  cp -Rp "$work/tree/." "$T/"
  rm -rf "$work/tree"
else
  echo "build-standalone: no git here; staging tree/ as it is on disk, tracked or not" >&2
  cp -Rp "$REPO/tree/." "$T/"
fi
# spec: shipyard scripts/derive_pkg_tree.sh -- the uninstall hook names the install location; only the pkg carries it
rm -rf "$T/libexec/mavergreen"
# spec: INGREDIENTS.md "Packaging" -- the installed README is the repo's own, as in mavergreen-gh, so the
#       archive and the pkg derived from it carry whatever the maintainer's edit of it leaves
install -m 0644 "$REPO/README.md" "$T/share/doc/codex-cli/README.md"
printf '%s\n' "$V" > "$T/share/codex-cli/version"
while read -r short path || [ -n "$short" ]; do
  [ -n "$short" ] || continue
  if [ -n "${CODEX_STANDALONE_BUNDLES:-}" ]; then
    [ -d "$CODEX_STANDALONE_BUNDLES/$short" ] || die "no $short in CODEX_STANDALONE_BUNDLES ($CODEX_STANDALONE_BUNDLES)"
    src="$CODEX_STANDALONE_BUNDLES/$short"
  else
    pin="$REPO/components/$short/version"
    [ -f "$pin" ] || die "no components/$short/version to bundle $short from"
    src="$work/fetched/$short"
    mkdir -p "$work/fetched"
    # spec: shipyard fetch_product_tar.sh -- no fallback between platforms, so each names the one its release publishes
    case "$short" in
      ed25519) plat=macos-universal ;;
      *) plat=macos-x86_64 ;;
    esac
    sh "$SHIPYARD_SCRIPTS/fetch_product_tar.sh" --platform "$plat" "$short" "$(tr -d '[:space:]' < "$pin")" "$src" >/dev/null
  fi
  mkdir -p "$T/$path"
  cp -Rp "$src/." "$T/$path/"
  # fetch_product_tar.sh's trust stamps, and a pkg tree's manifest from CODEX_STANDALONE_BUNDLES, are not the product's
  rm -f "$T/$path/mavergreen.plist" "$T/$path/.mavergreen-archive-sha256" "$T/$path/.mavergreen-tree-verified"
done < "$REPO/packaging/codex-cli.standalone-bundled"
find "$ROOT" -name '._*' -delete
mkdir -p "$OUTDIR"
OUT=$OUTDIR/codex-cli-$V-macos-x86_64.tar.gz
sh "$SHIPYARD_SCRIPTS/stage_standalone.sh" "$ROOT" codex-cli "$V" x86_64 "$OUT" >&2
# spec: shipyard check-standalone-archive.sh -- with the product's requires (--plist), a file may name a
#       required product's /usr/local/mavergreen path, as Agent Command Shims' env.sh does for its default
#       bin (the launcher always sets AGENT_COMMAND_SHIMS_BIN). The pkg's manifest is staged later, from
#       this archive, so the requires are written here from the same file, with no host plist tool.
{
  printf '<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n'
  printf '<plist version="1.0">\n<dict>\n\t<key>requires</key>\n\t<array>\n'
  while read -r short _url || [ -n "$short" ]; do
    [ -n "$short" ] || continue
    printf '\t\t<string>%s</string>\n' "$(printf '%s' "$short" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g')"
  done < "$REPO/tree/share/codex-cli/requires"
  printf '\t</array>\n</dict>\n</plist>\n'
} > "$work/requires.plist"
sh "$SHIPYARD_SCRIPTS/check-standalone-archive.sh" --plist "$work/requires.plist" "$OUT" >&2 || { rm -f "$OUT"; die "check-standalone-archive.sh refused $OUT"; }
echo "$OUT"
