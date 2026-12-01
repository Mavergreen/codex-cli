#!/bin/sh
# platform: macOS-only -- optional compatibility probes; no installer, kernel writes or daemon changes
# usage: sh diagnostics/mio-compat/run-unpatched.sh PROBE_BIN_DIR
set -eu
[ "$#" -eq 1 ] || { echo 'usage: run-unpatched.sh PROBE_BIN_DIR' >&2; exit 2; }
case "$(sw_vers -productVersion)" in 10.9.*) ;; *) echo 'unpatched runtime proof needs real Mavericks' >&2; exit 77 ;; esac
state=$(sysctl -n debug.recaulk_kfix.user_attach_trigger 2>/dev/null) || state=absent
case "$state" in 1|2) echo 'kernel capability active; this run cannot prove kernel-independent compatibility' >&2; exit 1 ;; esac
echo "Mavericks user_attach_trigger capability: $state"
bounded() {
  perl -e '
    my $pid = fork; die "fork: $!" unless defined $pid;
    if (!$pid) { setpgrp(0, 0); exec @ARGV or exit 127 }
    $SIG{ALRM} = sub { kill "KILL", -$pid; waitpid($pid, 0); print STDERR "probe outlived 10 seconds\n"; exit 124 };
    alarm 10; waitpid($pid, 0); exit($? & 127 ? 128 + ($? & 127) : $? >> 8);
  ' "$@"
}
bounded "$1/mio-wake-probe"
for mode in read timer read-timer; do bounded "$1/tokio-wait-probe" "$mode"; done
bounded "$1/mio-repeat-probe"
echo 'MIO_COMPAT_UNPATCHED_MAVERICKS_OK'
