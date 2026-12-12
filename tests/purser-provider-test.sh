#!/bin/sh
# platform: host-agnostic
# spec: Purser Provider Protocol v1 (Mavergreen/purser DESIGN.md)
set -eu
. "$(dirname "$0")/lib/harness.sh"
h_setup

PROV="$H_REPO/tree/share/purser/providers/codex"
h_assert_ok test -x "$PROV"

cat > "$H/bin/fake-curl" <<'CURL'
#!/bin/sh
cat > "$H/curl.cfg"
[ ! -f "$H/curl.body" ] || cat "$H/curl.body"
printf '\n%s' "$(cat "$H/curl.code" 2>/dev/null || echo 200)"
exit "$(cat "$H/curl.rc" 2>/dev/null || echo 0)"
CURL
chmod +x "$H/bin/fake-curl"

PURSER_CODEX_CURL="$H/bin/fake-curl"
PURSER_VERSION="20261211.1"
export PURSER_CODEX_CURL PURSER_VERSION

run_prov() { "$PROV" > "$H/out" 2> "$H/err" && rc=0 || rc=$?; }
jq_get() { /usr/bin/perl -MJSON::PP -e 'my $d = JSON::PP->new->utf8->decode(do { local $/; <STDIN> }); my $v = eval $ARGV[0]; print defined($v) ? $v : "UNDEF"' "$1" < "$H/out"; }

# spec: Mavergreen/purser DESIGN.md -- missing auth.json -> not signed in
run_prov
h_assert_eq 0 "$rc" "not signed in exits 0"
h_assert_eq "error" "$(jq_get '$d->{status}')" "not signed in status"
h_assert_eq 'Not signed in: run "codex" to sign in' "$(jq_get '$d->{message}')" "not signed in message"

# spec: Mavergreen/purser DESIGN.md -- API key mode -> explicit guidance
mkdir -p "$HOME/.codex"
printf '{"auth_mode":"apikey","OPENAI_API_KEY":"sk-test"}\n' > "$HOME/.codex/auth.json"
run_prov
h_assert_eq "error" "$(jq_get '$d->{status}')" "apikey mode status"
h_assert_eq "Codex is using an API key; usage limits apply only to ChatGPT sign-in" "$(jq_get '$d->{message}')" "apikey mode message"

# spec: Mavergreen/purser DESIGN.md -- ChatGPT login with both windows (primary=5h, secondary=weekly)
printf '{"tokens":{"access_token":"cx-tok","account_id":"acct-123"}}\n' > "$HOME/.codex/auth.json"
printf '{"rate_limit":{"primary_window":{"used_percent":14,"limit_window_seconds":18000,"reset_at":1796762400},"secondary_window":{"used_percent":28,"limit_window_seconds":604800,"reset_at":1797084000}}}' > "$H/curl.body"
printf '200' > "$H/curl.code"
run_prov
h_assert_eq "ok" "$(jq_get '$d->{status}')" "valid response status"
h_assert_eq "Codex" "$(jq_get '$d->{name}')" "provider display name"
h_assert_eq "72" "$(jq_get '$d->{remaining_percent}')" "remaining percent from weekly"
h_assert_eq "Weekly" "$(jq_get '$d->{windows}[0]{label}')" "first window is Weekly"
h_assert_eq "28" "$(jq_get '$d->{windows}[0]{used_percent}')" "weekly used percent"
h_assert_eq "1797084000" "$(jq_get '$d->{windows}[0]{resets_at}')" "weekly reset epoch"
h_assert_eq "5-hour" "$(jq_get '$d->{windows}[1]{label}')" "second window is 5-hour"
h_assert_eq "14" "$(jq_get '$d->{windows}[1]{used_percent}')" "5-hour used percent"
h_assert_contains "$(cat "$H/curl.cfg")" 'Authorization: Bearer cx-tok' "bearer token passed via curl stdin config"
h_assert_contains "$(cat "$H/curl.cfg")" 'ChatGPT-Account-Id: acct-123' "account id header sent"

# spec: Mavergreen/purser DESIGN.md -- swapped primary/secondary identified by limit_window_seconds
printf '{"rate_limit":{"primary_window":{"used_percent":70,"limit_window_seconds":604800,"reset_at":1797084000},"secondary_window":{"used_percent":5,"limit_window_seconds":18000,"reset_at":1796762400}}}' > "$H/curl.body"
run_prov
h_assert_eq "30" "$(jq_get '$d->{remaining_percent}')" "swapped windows still pick weekly"
h_assert_eq "70" "$(jq_get '$d->{windows}[0]{used_percent}')" "swapped weekly used"
h_assert_eq "5" "$(jq_get '$d->{windows}[1]{used_percent}')" "swapped 5-hour used"

# spec: Mavergreen/purser DESIGN.md -- missing limit_window_seconds falls back to primary=5h, secondary=weekly, clamping negatives
printf '{"rate_limit":{"primary_window":{"used_percent":-4,"reset_at":1796762400},"secondary_window":{"used_percent":40,"reset_at":1797084000}}}' > "$H/curl.body"
run_prov
h_assert_eq "60" "$(jq_get '$d->{remaining_percent}')" "fallback weekly remaining"
h_assert_eq "0" "$(jq_get '$d->{windows}[1]{used_percent}')" "negative percent clamped to 0"

# spec: Mavergreen/purser DESIGN.md -- 401 -> signed out or expired
printf '{"detail":"unauthorized"}' > "$H/curl.body"
printf '401' > "$H/curl.code"
run_prov
h_assert_eq "error" "$(jq_get '$d->{status}')" "401 error status"
h_assert_eq 'Signed out or expired: run "codex" to sign in again' "$(jq_get '$d->{message}')" "401 error message"

# spec: Mavergreen/purser DESIGN.md -- 403 HTML -> unexpected (not signed out)
printf '<html>forbidden</html>' > "$H/curl.body"
printf '403' > "$H/curl.code"
run_prov
h_assert_eq "error" "$(jq_get '$d->{status}')" "403 html status"
h_assert_eq "Unexpected response from OpenAI" "$(jq_get '$d->{message}')" "403 html message"

# spec: Mavergreen/purser DESIGN.md -- curl failure -> offline
printf '6' > "$H/curl.rc"
run_prov
h_assert_eq "error" "$(jq_get '$d->{status}')" "offline status"
h_assert_eq "Couldn't reach OpenAI (offline?)" "$(jq_get '$d->{message}')" "offline message"

h_done
