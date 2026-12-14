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
grep -Fq '[ "$GITHUB_EVENT_NAME" = workflow_dispatch ] || pub=no' "$W" || fail "a push could publish: deliberate publish lost"
echo "ok release-decision"
