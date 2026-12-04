#!/usr/bin/env bats
# platform: host-agnostic -- compares local synthetic upstream registries

setup() {
  root="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
  . "$root/tests/lib/feature-table.sh"
  old=1111111111111111111111111111111111111111
  new=2222222222222222222222222222222222222222
  before="$BATS_TEST_TMPDIR/before.rs"
  after="$BATS_TEST_TMPDIR/after.rs"
  ledger="$BATS_TEST_TMPDIR/features"
  review="$BATS_TEST_TMPDIR/review"
  feature_table "$before" 48 'prior Stable on' 'switch Stable off' 'preview UnderDevelopment off' 'gone Stable on'
  feature_table "$after" 48 'prior Stable on' 'switch Stable on' 'preview Experimental off' 'added Stable on'
  printf 'prior works\nswitch works\ngone works\n' > "$ledger"
}

report() {
  sh "$root/build/report-upstream-parity.sh" "$old" "$before" "$new" "$after" "$ledger" "$review"
}

@test "new reachability, changed defaults and stages, and removals are advisory" {
  run report
  [ "$status" -eq 0 ]
  [[ "$output" == *'added: absent -> Stable on'* ]] || false
  [[ "$output" == *'switch: Stable off -> Stable on'* ]] || false
  [[ "$output" == *'preview: UnderDevelopment off -> Experimental off'* ]] || false
  [[ "$output" == *'gone: Stable on -> absent'* ]] || false
  [[ "$output" == *'added: reachable upstream, with no verdict'* ]] || false
  [[ "$output" == *"Parity review pending for $new"* ]] || false
}

@test "an unreadable upstream input surfaces an incomplete advisory report" {
  rm "$after"
  run report
  [ "$status" -eq 0 ]
  [[ "$output" == *'Incomplete parity report'* ]] || false
  [[ "$output" == *"$new"* ]] || false
}

@test "a bump with identical flags and an exact review has no pending warning" {
  cp "$before" "$after"
  printf 'prior works\ngone works\n' > "$ledger"
  printf 'Reviewed-upstream: %s\nCompared-with: %s\n' "$new" "$old" > "$review"
  run report
  [ "$status" -eq 0 ]
  [[ "$output" == *'No reachable registry changes.'* ]] || false
  [[ "$output" == *"Parity review recorded for $new"* ]] || false
  [[ "$output" != *'::warning::'* ]] || false
}

@test "a review for the new pin with the wrong comparison baseline remains pending" {
  printf 'Reviewed-upstream: %s\nCompared-with: %s\n' "$new" "$new" > "$review"
  run report
  [ "$status" -eq 0 ]
  [[ "$output" == *"Parity review pending for $new"* ]] || false
}
