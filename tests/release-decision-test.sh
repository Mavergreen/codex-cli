#!/bin/sh
# platform: host-agnostic -- reads the workflow text only
# spec: .github/workflows/release.yml -- version-check decides with shipyard's release-decision.sh
set -eu
W="$(cd "$(dirname "$0")/.." && pwd)/.github/workflows/release.yml"
fail() { echo "FAIL: $1" >&2; exit 1; }
grep -Fq 'release-decision.sh" --product codex-cli --repo "$GITHUB_REPOSITORY"' "$W" || fail "release-decision.sh not called with --product codex-cli"
grep -Fq 'echo "tag=$t"; echo "publish=$pub"; echo "mode=$mode"' "$W" || fail "version-check outputs tag, publish, mode not mapped"
if grep -Eq 'release-needed\.sh|release-mode\.sh' "$W"; then fail "hand-rolled publish decision remains"; fi
grep -Fq 'LOCAL_RELEASE: ${{ inputs.local_release }}' "$W" || fail "LOCAL_RELEASE not passed"
grep -Fq 'GH_TOKEN: ${{ github.token }}' "$W" || fail "GH_TOKEN not passed"
# spec: shipyard SKILL.md "Release workflow" -- publish on push: release-decision.sh alone decides, for a push,
#       a dispatch and the nightly reconcile alike (maintainer's choice, 2026-12-25)
if grep -Fq '|| pub=no' "$W"; then fail "a push still cannot publish: the dispatch-only gate remains"; fi
# spec: shipyard SKILL.md "A green PR means merging it publishes" -- a pull request is held to what main would decide
grep -Fq 'release-decision.sh" --product codex-cli --repo "$GITHUB_REPOSITORY" --as-main' "$W" || fail "no --as-main decision for a pull request"
grep -Fq -- '--if-merged-publishes "$as_main_publish"' "$W" || fail "check-release-version.sh not held to the merge's decision"
grep -Fq 'as_main_publish: ${{ steps.tag.outputs.as_main_publish }}' "$W" || fail "version-check does not output as_main_publish"
# QUEUE 385: a pull request whose merge publishes builds that version, and never publishes itself
grep -Fq 't="$as_main_version"; mode="$as_main_mode"; pub=no' "$W" || fail "a pull request does not build the version its merge cuts"
grep -Fq "needs.version-check.outputs.as_main_publish == 'yes'" "$W" || fail "the key scan does not run where a merge would publish"
echo "ok release-decision"
